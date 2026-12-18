#include "/lib/common.glsl"
#include "/lib/lighting.glsl"
#if defined(LT_TERRAIN) && defined(LT_OVERWORLD)
#include "/lib/rain.glsl"
#endif
#ifdef LT_WATER
#include "/lib/water.glsl"
#endif
uniform sampler2D gtexture;
uniform float alphaTestRef;
#ifdef LT_ENTITY
uniform vec4 entityColor;
#endif
in vec2 atlasUV;
in vec2 lightUV;
in vec4 tint;
in vec3 viewPos;
in vec3 viewNormal;
flat in int material;
#ifdef LT_SURFACE
/* RENDERTARGETS: 0,1,2,3 */
layout(location=2) out vec4 sourceField;
layout(location=3) out vec4 receiver;
layout(location=1) out vec4 geometry;
#else
/* RENDERTARGETS: 0 */
#endif
layout(location=0) out vec4 scene;
void main() {
    initLight();
    vec4 albedo=texture(gtexture,atlasUV)*tint;
#ifdef LT_ENTITY
    albedo.rgb=mix(albedo.rgb,entityColor.rgb,entityColor.a);
#endif
    vec3 pos=playerPosition(viewPos);
    vec3 N=unitOr(worldDirection(viewNormal),vec3(0,1,0));
    vec2 lm=saturate(lightUV);
#ifdef LT_WATER
    if(material==100) {
        scene=vec4(waterSurface(pos,N,lm,tint.rgb),1.0);
        return;
    }
#endif
    if(albedo.a<max(alphaTestRef,0.002)) discard;
    float coat=surfaceFilm(pos,N,lm.y,material);
#ifdef LT_HAND
    const bool inHand=true;
#else
    const bool inHand=false;
#endif
    vec3 color=shadeSurface(toLinear(albedo.rgb),N,pos,lm,material,coat,inHand);
#if defined(LT_TERRAIN) && defined(LT_OVERWORLD) && defined(LT_SURFACE)
    if(rainStrength>.003 && N.y>.95 && !isLamp(material))
        color+=.37*dropLight(lm)*impacts(pos,lm.y,false).z;
#endif
#ifdef LT_WATER
    if(material==107 || material==109) {
        vec3 V=unitOr(cameraOffset()-pos,N);
        if (dot(V,N)<0.0) N=-N;
        float f=0.042+0.958*pow5(1.0-saturate(dot(V,N)));
        vec3 r=reflectedScene(pos,N,reflect(-V,N),lm.y);
        float alpha=albedo.a+f*(1.0-albedo.a);
        color=(color*albedo.a*(1.0-f)+r*f)/max(0.01,alpha);
        albedo.a=alpha;
    }
#endif
    scene=vec4(color,albedo.a);
#ifdef LT_SURFACE
    geometry=vec4(encodeNormal(N),lm.y,0.1+coat);
#ifdef LT_END
    if(material==123) geometry.a=endObsidianTag;
#endif
    sourceField=vec4(0.);
    if(isLamp(material)) {
        vec3 hue=lampHue(material);
        float w=lampMask(toLinear(albedo.rgb),material,lampCoord);
        // Bias the distant screen-space tint toward the thin, bright shaft.
        // Scale the distance moment with RGB to preserve the depth estimate.
        if(material==endRod) w*=endRodGain;
#ifdef LT_NETHER
        if(material==101 || material==119) w=0.;
#endif
        sourceField=vec4(hue/dot(hue,vec3(1.)),length(viewPos))*w;
    }
    // Iris draws banner dyes through *_translucent (colour only) over
    // opaque cloth. Store the fraction of each channel due to lamps.
    // A later dye modulates both lamp and ambient light by the same factor.
    vec3 lampShare=diffuseLamp*lampBase()/max(color,vec3(1e-6));
    receiver=vec4(saturate(lampShare),keyFraction);
#endif
}
