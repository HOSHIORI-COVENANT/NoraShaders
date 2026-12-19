#ifndef LT_LIGHTING
#define LT_LIGHTING
#include "/lib/shadows.glsl"
#include "/lib/emitters.glsl"
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;

float surfaceFilm(vec3 p, vec3 n, float skyLight, int id) {
    if (id == 123 || id == endRod || isWick(id) || id==litWax || id==iceCrystal) return 0.0;
    // Icicles use crossed quads. A full ice reflection exposes both planes.
    if (id == icicle) return 0.18;
    if (id == 106) return 0.82;
    if (id == 109) return 0.60;
    float coat = id == 108 ? 0.30 : 0.0;
#ifdef LT_OVERWORLD
    if (wetness > 0.005 && skyLight > 0.78 && n.y > 0.85 && id != 110 && id != 102 && id != 103 && (id<124 || id>126)) {
        vec2 xz = (p+cameraPosition).xz;
        float pools = 0.73*valueNoise2D(xz*0.46)+0.27*valueNoise2D(xz*1.63);
        float rainFilm = wetness*smoothstep(0.80,0.98,skyLight)*PUDDLE_STRENGTH;
        coat = max(coat,min(0.74,rainFilm*(0.12+0.58*smoothstep(0.39,0.61,pools))));
    }
#endif
    return coat;
}
// GGX with correlated Smith visibility. For dielectric surfaces F0 is neutral.
vec3 ggxLobe(vec3 N, vec3 V, vec3 L, float roughness, vec3 f0) {
    vec3 H = unitOr(V+L,N);
    float nv = max(0.025,dot(N,V)), nl = saturate(dot(N,L));
    float nh = saturate(dot(N,H)), vh = saturate(dot(V,H));
    float a2 = sq(sq(roughness));
    float D = a2/(PI*sq(nh*nh*(a2-1.0)+1.0));
    float vis = 0.5/max(0.001,nl*sqrt(nv*nv*(1.0-a2)+a2)+nv*sqrt(nl*nl*(1.0-a2)+a2));
    vec3 F = f0+(1.0-f0)*pow5(1.0-vh);
    return F*min(65.0,D*vis*nl);
}
vec3 diffuseLamp=vec3(0);
float keyFraction=0.;
#ifdef LT_TERRAIN
in vec2 lampCoord;
in float waxTop;
#else
const vec2 lampCoord=vec2(0.);
#endif
vec3 lanternGlow(vec2 coord,vec3 albedo,float distanceToEye) {
    // Keep the stepped contour up close and fade it out before it aliases.
    float pixelsPerTexel=viewHeight*gbufferProjection[1].y/(32.*max(.1,distanceToEye));
    vec2 stepped=(floor(coord*4.)+.5)*.25;
    vec2 p=mix(coord,stepped,smoothstep(4.,10.,pixelsPerTexel));
    float radius=length(vec2(p.x,(p.y-.20)*.94));
    float gold=1.-smoothstep(1.72,2.92,radius);
    float core=1.-smoothstep(.96,2.04,radius);
    vec3 glass=mix(vec3(1.35,.235,.025),vec3(3.1,1.44,.245),gold);
    glass=mix(glass,vec3(8.0,6.4,3.85),core);
    // Preserve the animated texture without letting face shading dim the core.
    return glass*(.86+.14*albedo.g)*LAMP_POWER;
}
vec3 shadeSurface(vec3 a, vec3 N, vec3 pos, vec2 lm, int id, float coat, bool isHand) {
#ifdef LT_TERRAIN
    if(isWick(id)) {
        float pulse=candlePulse(pos,cameraPosition,frameTimeCounter);
        vec3 flame=mix(lampHue(id),vec3(1.,.76,.46),.70);
        return flame*(5.6*pulse*LAMP_POWER);
    }
    if(id==endRod) {
        // Warm white centre, amber edges. Average the profile as the
        // tube becomes subpixel to keep distant rods from flickering.
        float core=1.-smoothstep(1.02,1.98,dot(lampCoord,lampCoord));
        float pixels=.0625*viewHeight*gbufferProjection[1].y/max(.1,length(pos));
        core=mix(.68,core,smoothstep(1.,4.,pixels));
        float detail=smoothstep(.36,1.,luminance(a));
        vec3 tube=mix(vec3(1.,.48,.16),vec3(1.,.76,.48),core);
        return tube*(1.48+core*(2.55+2.0*detail))*LAMP_POWER;
    }
#endif
    vec3 V = unitOr(cameraOffset()-pos,N);
    bool plant = id == 102 || id == 103 || (id>=124 && id<=126);
    bool metal = id == 106;
    // Lift dark mineral flecks without raising true black or reflecting the sky.
    if(id==123) a=mix(a,sqrt(a),.075);
    float sky = lm.y;
    float hemi = N.y*0.5+0.5;
    float lamp = pow(lm.x,2.6);
    float held = saturate(float(max(heldBlockLightValue,heldBlockLightValue2))/15.0);
    float handLight = held*held/(1.0+dot(pos,pos)*0.18);
    lamp = max(lamp,handLight*(isHand ? 0.72 : 0.98));
    vec3 local=lampBase()*lamp*LAMP_POWER;
    vec3 indirect = vec3(0.008,0.010,0.015) + local;
    vec3 direct = vec3(0);
    vec3 glint = vec3(0);
#ifdef LT_OVERWORLD
    vec3 skyTerm = skylightColor()*(0.36+0.64*hemi);
    vec3 groundBounce = sunlightColor()*vec3(0.078,0.066,0.049)*(1.0-hemi);
    groundBounce*=smoothstep(.09,.45,sunDir.y);
    indirect += (skyTerm+groundBounce)*pow(sky,1.85);
    float nl = dot(N,lightDir);
    if ((nl>0.0 || plant) && sky>0.018) {
        float vis = isHand ? smoothstep(0.50,0.95,sky) : sunVisibility(pos,nl<0.0?-N:N,sky,gl_FragCoord.xy);
        vec3 key = directLight()*vis;
        float wrap = plant ? (0.26+0.70*abs(nl)) : max(nl,0.0);
        direct = key*wrap;
        if (plant) direct += key*vec3(1.0,0.86,0.41)*pow(saturate(dot(-V,lightDir)),6.0)*0.52;
        float rough = mix(0.78,0.21,saturate(coat*1.38));
        if (id == 110) rough = 0.46;
        vec3 f0 = metal ? mix(vec3(0.16),a,0.60) : vec3(mix(0.025,0.048,coat));
        if(id==123) {
            rough=mix(.81,.57,smoothstep(.003,.083,a.b));
            f0=vec3(.012,.011,.015);
        }
        glint = key*ggxLobe(N,V,lightDir,rough,f0);
    }
#elif defined(LT_NETHER)
    indirect = abyssLight()*(0.64+0.63*hemi)
        +vec3(.06,.014,.006)*LAVA_POWER*(1.0-hemi)*(.95-.72*ltSoul-.60*ltWarped)
        +toLinear(fogColor)*0.028;
    // Two opposing lobes separate cave walls. Warm pools light the
    // underside of the canopy while cooler biomes have a high side light.
    float floorLight=exp2(-.033*max(pos.y+cameraPosition.y-32.,0.));
    float glow=.58+.42*valueNoise2D((pos.xz+cameraPosition.xz)*.095+frameTimeCounter*.016);
    vec3 key=abyssPalette(vec3(.43,.142,.083),vec3(.102,.368,.545),
         vec3(.54,.132,.134),vec3(.366,.179,.77),vec3(.31,.32,.44));
    float chill=clamp(ltSoul+ltWarped+ltBasalt,0.,1.);
    vec3 keyDir=normalize(mix(vec3(-.76,-.46,.37),vec3(.63,.72,.29),chill));
    direct=key*glow*(.18+.82*saturate(dot(N,keyDir)));
    direct+=vec3(.36,.092,.038)*LAVA_POWER*floorLight*(1.-.8*chill)*saturate(-N.y);
    indirect=indirect*NETHER_LIGHT+local+vec3(.007,.006,.009);
    direct*=NETHER_LIGHT;
    if(id==121) a*=vec3(.84,.67,.87);
#else
    indirect += skylightColor()*(.54+.54*hemi);
    float cosine=saturate(dot(N,lightDir));
    if(cosine>0. && STAR_POWER>0.) {
        float vis=isHand?1.:sunVisibility(pos,N,1.,gl_FragCoord.xy);
        vec3 key=stellarLight()*vis;
        direct=key*cosine;
        // Fresnel approaches white at grazing angles even with very low F0.
        // Obsidian in the End receives diffuse starlight and cast shadows only.
        if(id!=123) glint=key*ggxLobe(N,V,lightDir,.55,vec3(.022));
    }
#endif
    float darken = metal ? 0.53 : (1.0-coat*0.26);
    vec3 lit = a*darken*(indirect + direct/PI)+glint;
#ifdef LT_TERRAIN
    if(id==litWax) {
        // A translucent warm rim, leaving the dye and the base in normal lighting.
        float rim=sq(sq(waxTop))*candlePulse(pos,cameraPosition,frameTimeCounter);
        lit+=(a*.52+vec3(.042,.023,.012))*lampHue(singleCandle)*rim*LAMP_POWER;
    }
#endif
    // The deferred visibility ray may attenuate only direct illumination.
    if(!isLamp(id)) keyFraction=saturate(luminance(a*darken*direct/PI+glint)/max(.0001,luminance(lit)));
    diffuseLamp=a*lamp*darken*LAMP_POWER;
    if(isLamp(id)) {
        // The fixture's own light replaces diffuse self-light. Keep the
        // texture and its frame visible even when its lightmap is saturated.
        vec3 hue=lampHue(id);
        float mask=lampMask(a,id,lampCoord);
        if(id==iceCrystal) {
            // Keep the facets visible in daylight and lift them gently in caves.
            vec3 glow=mix(a,hue*a.b,.45)*mask*LAMP_POWER;
            diffuseLamp=vec3(0.);
            return max(lit,glow)+a*nightVision*vec3(.44,.60,.46);
        }
        if(id==lantern) {
            vec3 frame=a*(.45*indirect+direct/PI)+.35*glint;
            lit=mix(frame,lanternGlow(lampCoord,a,length(pos)),mask);
            diffuseLamp=vec3(0.);
            return lit+a*nightVision*vec3(.44,.60,.46);
        }
        if(id==122) {
            vec3 rind=a*(indirect*.47+direct/PI)+.35*glint;
            vec3 candle=vec3(1.,.488,.096)*(.32+.61*a.g)*LAMP_POWER;
            lit=mix(rind,candle,mask);
            diffuseLamp=vec3(0.);
            return lit+a*nightVision*vec3(.44,.60,.46);
        }
        float peak=max(a.r,max(a.g,a.b));
        float intensity=(id==101 ? 1.48*LAVA_POWER : 1.08)*LAMP_POWER;
        if(id==104 || id==120) {
            // Emitter radiance is independent of the Nether skylight.
            intensity=(id==120 ? 1.81 : 1.94)*LAMP_POWER;
            peak=sqrt(peak);
        }
        vec3 core=mix(a,hue*peak,.69)*intensity;
        vec3 shell=a*(.21*indirect+.29*direct/PI)+.21*glint;
        lit=shell*(1.-.70*mask)+core*(.25+.75*mask);
        diffuseLamp=vec3(0.);
    }
    return lit+a*nightVision*vec3(0.44,0.60,0.46);
}
#endif
