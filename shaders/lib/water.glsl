#ifndef LT_WATER_LIB
#define LT_WATER_LIB
#include "/lib/raytrace.glsl"

// Analytic slopes for crossing wave trains. Fade short capillaries as their
// projected wavelengths approach a pixel to keep distant water stable.
vec2 waveSlope(vec2 p,float dist) {
    float time = frameTimeCounter;
    vec2 bent = p+0.42*vec2(valueNoise2D(p*0.68+time*0.12),valueNoise2D(p*0.42-time*0.09));
    float mid=1.0-smoothstep(24.0,105.0,dist);
    float fine=1.0-smoothstep(6.0,39.0,dist);
    vec2 s = vec2(0.027,0.013)*cos(dot(bent,vec2(2.15,1.05))+time*1.57)
           + vec2(-0.014,0.024)*cos(dot(bent,vec2(-2.67,4.52))-time*2.11)
           + vec2(0.017,0.008)*cos(dot(bent,vec2(6.42,3.77))-time*2.72);
    s += mid*(vec2(0.013,-0.011)*cos(dot(bent,vec2(10.9,-9.1))+time*3.65)
             +vec2(0.008,0.017)*cos(dot(bent,vec2(8.47,18.8))-time*4.62));
    // Small chop travels across the swell. Break its phase locally so no
    // repeating lattice appears over long sun and moon reflections.
    vec2 q = bent + vec2(valueNoise2D(p*2.7-time*0.32),valueNoise2D(p*3.8+time*0.24))*0.11;
    s += fine*(vec2(-0.006,0.004)*cos(dot(q,vec2(-33.1,18.4))+time*5.1)
              +vec2(0.003,0.005)*cos(dot(q,vec2(13.4,46.6))+time*6.37)
              +vec2(0.005,-0.001)*sin(dot(q,vec2(47.3,-9.5))+time*6.81));
    s += (fine+0.40*mid)*0.019*vec2(valueNoise2D(p*5.9+time*0.42)-0.5,
                                       valueNoise2D(p*7.2-time*0.51)-0.5);
    float distant=1.0-0.68*smoothstep(19.0,66.0,dist);
    return s*WAVE_STRENGTH*distant*(1.0+0.50*rainStrength);
}
vec3 waterSurface(vec3 pos,vec3 face,vec2 lm,vec3 tint) {
    vec3 V=unitOr(cameraOffset()-pos,vec3(0,1,0));
    if (dot(face,V)<0.0) face=-face;
    vec3 world=pos+cameraPosition;
    bool top=abs(face.y)>0.60;
    vec2 plane=top ? world.xz : vec2(world.x+world.z,world.y+frameTimeCounter*1.33);
    vec2 slope=waveSlope(plane,length(pos));
    float splash=0.;
#ifdef LT_OVERWORLD
    if(rainStrength>.003 && face.y>.6 && isEyeInWater==0) {
        vec3 impact=impacts(pos,lm.y,true);
        slope+=impact.xy;
        splash=impact.z;
    }
#endif
    vec3 N=normalize(face+(top ? vec3(slope.x,0,slope.y) : vec3(slope.x,slope.y,-slope.x))*sign(face.y+0.01));
    float NV=saturate(dot(N,V));
    vec3 R=reflect(-V,N);
    if (dot(R,face)<0.0) R=reflect(R,face);
    float opening=projectedSun(pos,R);
    vec3 reflection=reflectedScene(pos,face,R,lm.y,opening);
    vec2 uv=gl_FragCoord.xy/screenSize();
    float depth=textureLod(depthtex1,uv,0.0).r;
    float dist=length(pos-cameraOffset());
    float path=depth>=1.0 ? 42.0 : max(0.0,length(viewPosition(uv,depth))-dist);
    float originalPath=path;

    // Perturb the refracted ray relative to the undisturbed interface.
    // Clip against the opaque depth so the shore never folds over the water.
    float eta=isEyeInWater==1 ? 1.333 : 0.7502;
    vec3 T=refract(-V,N,eta);
    vec3 T0=refract(-V,face,eta);
    vec3 bend=mat3(gbufferModelView)*(T-T0);
    vec2 offset=bend.xy*vec2(gbufferProjection[0].x,gbufferProjection[1].y)
               * (0.66*min(path,6.0)/max(1.0,dist+path*0.20));
    vec2 candidate=uv+clamp(offset,vec2(-0.042),vec2(0.042))*edgeConfidence(uv);
    float sampleDepth=textureLod(depthtex1,candidate,0.0).r;
    vec3 floorView=viewPosition(candidate,sampleDepth);
    float altPath=length(floorView)-dist;
    bool valid = altPath>0.0 && floorView.z < (gbufferModelView*vec4(pos,1.0)).z
              && edgeConfidence(candidate)>0.0;
    if (top && isEyeInWater!=1 && valid && sampleDepth<1.0)
        valid=playerPosition(floorView).y<pos.y+0.06;
    if(valid) {
        uv=candidate;
        path=sampleDepth>=1.0 ? 42.0 : min(42.0,altPath);
    }
    vec3 floorColor=textureLod(colortex4,uv,0.0).rgb;
    bool below=isEyeInWater==1;
    float fresnel=0.02037+0.97963*pow5(1.0-NV);
    if (below) {
        fresnel=dot(T,T)<0.001 ? 1.0 : 0.02037+0.97963*pow5(1.0-saturate(dot(-face,T)));
        path=0.0;
    }
    vec3 extinction=vec3(0.42,0.123,0.072)*WATER_DENSITY;
    vec3 transmittance=exp(-extinction*min(path,60.0));
    float waterSky=lm.y;
#ifdef LT_END
    // The End can report zero skylight even outdoors. Use the same stellar
    // shadow test as terrain and only fill in missing skylight on exposed water.
    float light=sunVisibility(pos,vec3(0,1,0),1.,gl_FragCoord.xy);
    waterSky=max(waterSky,light);
    if(STAR_POWER<=0.) light=0.; // No caustics without a star.
#else
    float light=sunVisibility(pos,vec3(0,1,0),waterSky,gl_FragCoord.xy);
#endif
#ifdef LT_OVERWORLD
    if(solarShadow()) light*=opening;
#endif
    vec3 waterLight = skylightColor()*waterSky*waterSky+directLight()*light*0.18
                    + vec3(.87,.54,.29)*pow(lm.x,2.6)*LAMP_POWER+0.012;
    vec3 inScatter=vec3(0.013,0.143,0.137)*waterLight*mix(vec3(1.0),tint,0.30);
    if (!below && top && path<12.0) {
        vec2 bed=playerPosition(viewPosition(uv,valid?sampleDepth:depth)).xz+cameraPosition.xz;
        vec2 folds=waveSlope(bed*1.7,dist*0.52);
        float caustic=pow(1.0-saturate(abs(folds.x+folds.y)*19.0),6.0);
        floorColor *= 1.0+0.55*caustic*light*dayAmount()*exp(-path*0.27);
    }
    vec3 transmitted=floorColor*transmittance+inScatter*(1.0-transmittance);
    vec3 color=mix(transmitted,reflection,fresnel);
#ifdef LT_OVERWORLD
    color+=.62*dropLight(lm)*splash;
#endif
    if (!below) {
        float glint = 0.65*mix(0.28,1.0,dayAmount());
        color += glint*directLight()*light*ggxLobe(N,V,lightDir,0.117+0.085*rainStrength,vec3(0.02037));
        float foam=1.0-smoothstep(0.01,0.17,originalPath);
        color += waterLight*foam*smoothstep(0.39,0.75,valueNoise2D(plane*5.8+frameTimeCounter*0.37))*0.26;
    }
    return color;
}
#endif
