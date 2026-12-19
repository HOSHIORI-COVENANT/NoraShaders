#include "/lib/common.glsl"
#include "/lib/shadows.glsl"
#include "/lib/sky.glsl"
in vec2 texCoord;
uniform sampler2D colortex0;
#ifdef LT_END
uniform sampler2D colortex1;
#endif
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 atmosphere;

float forwardPhase(float mu,float g) {
    return (1.0-g*g)/(4.0*PI*pow(max(0.01,1.0+g*g-2.0*g*mu),1.5));
}
// Explicit front-to-back Beer-Lambert integration. Sample visibility in the
// same space as the shadow renderer to let light shafts track moving casters.
vec3 aerial(vec3 c,vec3 dir,float dist,bool sky) {
    float outside=smoothstep(0.03,0.83,eyeSky());
    float visibility=smoothstep(0.04,0.99,eyeSky());
    float range=min(dist, min(far,208.0));
    float mu=clamp(dot(dir,lightDir),-1.0,1.0);
    vec3 origin=cameraOffset();
    vec3 start=shadowClip(origin);
    vec3 ray=mat3(shadowProjection)*mat3(shadowModelView)*dir;
    float jitter=dither(gl_FragCoord.xy);
    bool water=isEyeInWater==1;
    float density=FOG_DENSITY*(0.00165+0.0062*rainStrength+0.0013*(1.0-dayAmount())+0.0028*dawnBlue()+0.00145*sunrise()+0.0007*sunset());
    vec3 sigma=vec3(0.82,0.94,1.15);
    vec3 ambient=horizonRadiance(dir)*(0.11+0.36*outside);
#ifdef LT_OVERWORLD
    float opening=solarShadow()?mix(1.,visibleSun,smoothstep(.62,.94,mu)):1.;
#else
    float opening=1.;
#endif
    vec3 sun=opening*directLight()*(0.032+0.39*forwardPhase(mu,0.68))*(1.0-0.5*rainStrength);
    if (water) {
        range=min(dist,42.0);
        density=0.102*WATER_DENSITY;
        sigma=vec3(2.85,1.12,0.82);
        ambient=vec3(0.018,0.16,0.192)*(0.12+0.88*outside)*skylightColor()+vec3(0.002,0.008,0.011);
        sun*=vec3(0.09,0.46,0.53);
    } else if (sky) {
        // The procedural sky already accounts for long-range scattering.
        range=min(range,42.0)*(1.0-smoothstep(0.1,0.8,dir.y));
    }
    if (range<0.12 || density<0.000001) return c;
    vec3 sum=vec3(0);
    vec3 transmission=vec3(1);
    float last=0.0;
    for (int i=0;i<FOG_STEPS;++i) {
        float u=(float(i)+1.0)/float(FOG_STEPS);
        float next=range*u*(0.35+0.65*u);
        float t=mix(last,next,jitter);
        float dt=next-last;
        last=next;
        float vis=shaftVisibility(start+ray*t,visibility*opening);
        float local=density;
        if(!water) {
            float height=cameraPosition.y+origin.y+dir.y*t;
            float layer=exp2(-clamp((height-64.0)*0.022,-1.2,3.0));
            local*=0.42+0.58*layer;
            local*=0.18+0.82*max(outside,vis);
        }
        vec3 stepT=exp(-dt*local*sigma);
        sum+=transmission*(1.0-stepT)*(ambient+vis*sun);
        transmission*=stepT;
    }
    return c*transmission+sum;
}

// Project a moving caustic network along the light direction. Keep it on
// submerged, sunlit geometry so it never sticks to the underside of the lake.
vec3 submergedLight(vec3 c,vec3 pos,float dist) {
    if (dist>22.0 || dist<0.48 || lightDir.y<0.04) return c;
    vec3 absolute=pos+cameraPosition;
    vec2 p=absolute.xz-absolute.y*lightDir.xz/max(lightDir.y,0.18);
    float t=frameTimeCounter;
    p+=0.39*vec2(valueNoise2D(p*1.3+t*0.46),valueNoise2D(p*1.1-t*0.27));
    float a=sin(dot(p,vec2(4.7,2.0))+t*1.67);
    float b=sin(dot(p,vec2(1.1,-6.9))+t*1.31);
    float d=cos(dot(p,vec2(6.1,-3.2))-t*1.54);
    float crest=exp2(-32.0*sq(a+b+0.65*d));
    float vis=shaftVisibility(shadowClip(pos+lightDir*0.09),eyeSky());
    float energy=vis*dayAmount()*(1.0-rainStrength)*eyeSky()*exp(-0.085*dist);
    return c*(1.0+vec3(0.31,0.57,0.66)*energy*crest*min(WAVE_STRENGTH,1.0));
}
#ifdef LT_END
// Trace the atmospheric segment up to the first surface. Each sample
// queries the closest opaque blocker along the stellar illumination ray.
vec3 endShafts(vec3 dir,float dist) {
    float u=dot(dir,starAxis());
    if(u<.67 || STAR_POWER<=0. || FOG_DENSITY<=0.) return vec3(0.);
    vec3 start=stellarClip(cameraOffset()), ray=stellarClip(dir);
    float span=min(dist,68.);
    float jitter=dither(gl_FragCoord.xy);
    float integral=0.;
    const int samples=FOG_STEPS/2;
    for(int k=0;k<samples;k++) {
        float t=span*(float(k)+jitter)/float(samples);
        float light=shaftVisibility(start+ray*t,0.);
        integral+=light*exp(-.018*t);
    }
    float phase=smoothstep(.67,.986,u)*(.18+.82/(1.+60.*(1.-u)));
    return stellarLight()*phase*FOG_DENSITY*.00135*span*integral/float(samples);
}
#endif
void main() {
    initLight();
    float depth=texelFetch(depthtex0,ivec2(gl_FragCoord.xy),0).r;
    vec3 c=texelFetch(colortex0,ivec2(gl_FragCoord.xy),0).rgb;
    vec3 p=viewPosition(texCoord,depth);
    float dist=length(p);
    vec3 dir=unitOr(worldDirection(p),vec3(0,0,-1));
    bool sky=depth>=1.0;
    if(isEyeInWater==2) {
        c=mix(c,vec3(1.6,0.21,0.009),1.0-exp(-dist*1.8));
    } else if(isEyeInWater==3) {
        c=mix(c,vec3(0.63,0.80,0.98),1.0-exp(-dist*0.74));
    } else {
#ifdef LT_OVERWORLD
        if(isEyeInWater==1 && !sky && depth==texelFetch(depthtex1,ivec2(gl_FragCoord.xy),0).r)
            c=submergedLight(c,playerPosition(p),dist);
        c=aerial(c,dir,dist,sky);
        float edge=smoothstep(0.69,0.965,length(worldDirection(p).xz)/max(1.0,far));
        float radial=smoothstep(0.78,0.98,dist/max(1.0,far));
        if(!sky && isEyeInWater==0) c=mix(c,horizonRadiance(dir),max(edge,radial)*smoothstep(0.1,0.86,eyeSky()));
#elif defined(LT_NETHER)
        float haze=.017+.007*ltSoul+.014*ltBasalt-.004*ltWarped+.002*ltCrimson;
        float density=0.;
        for(int k=0;k<5;++k) {
            vec3 point=cameraPosition+dir*(min(110.,dist)*(.1+.2*float(k)));
            density+=valueNoise2D((point.xz+vec2(.32,-.47)*point.y)*.054+.013*frameTimeCounter);
        }
        haze*=.50+.19*density;
        float low=exp2(-0.017*max(cameraPosition.y+worldDirection(p).y*0.3-32.0,0.0));
        vec3 air=horizonRadiance(dir)+vec3(.027,.006,.002)*LAVA_POWER*low*(1.0-ltSoul)*(1.0-ltWarped)*(1.0-.8*ltBasalt);
        c=mix(c,air,1.0-exp(-dist*smoothstep(5.,32.,dist)*haze*NETHER_FOG*FOG_DENSITY));
#else
        // The tag belongs to the opaque surface. Don't apply it to water
        // or another translucent layer in front of an obsidian block.
        ivec2 px=ivec2(gl_FragCoord.xy);
        bool matte=!sky && endObsidian(texelFetch(colortex1,px,0).a)
                        && depth==texelFetch(depthtex1,px,0).r;
        if(matte) {
            // Only distance haze, with no angular halo on the pillar.
            c=mix(c,vec3(.009,.011,.018),1.-exp(-dist*.004*FOG_DENSITY));
        } else {
            if(!sky) c=mix(c,horizonRadiance(dir),1.0-exp(-dist*0.006*FOG_DENSITY));
            c+=endShafts(dir,dist);
        }
#endif
    }
    c*=1.0-saturate(blindness)*smoothstep(1.0,6.0,dist);
    c*=1.0-0.92*saturate(darknessFactor)*smoothstep(1.0,17.0,dist);
    atmosphere=vec4(clamp(c,vec3(0),vec3(64.0)),1.0);
}
