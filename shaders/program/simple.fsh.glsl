#include "/lib/common.glsl"
in vec2 atlasUV;
in vec2 lightUV;
in vec4 tint;
uniform float alphaTestRef;
#ifndef LT_BASIC
uniform sampler2D gtexture;
#endif
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 scene;
#if defined(LT_WEATHER) && defined(LT_OVERWORLD)
#include "/lib/rain.glsl"
in vec3 weatherView;
flat in int rainColumn;
#endif
#ifdef LT_PARTICLES
#include "/lib/splash.glsl"
#endif
void main() {
#ifdef LT_SKIP
    discard;
#elif defined(LT_WEATHER) && defined(LT_OVERWORLD)
    initLight();
    if(rainColumn==1) {
        float opacity=streaks(weatherView,atlasUV.x)*tint.a*RAIN_STREAKS;
        if(opacity<.001) discard;
        scene=vec4(dropLight(lightUV),min(.48,opacity));
    } else {
        float opacity=snowfall(weatherView)*tint.a;
        if(opacity<.001) discard;
        vec3 snow=vec3(.022,.026,.032)+lightUV.y*(1.32*skylightColor()+.16*directLight())
                 +vec3(.67,.47,.28)*sq(lightUV.x)*LAMP_POWER;
        scene=vec4(snow,min(.73,opacity));
    }
#else
    vec4 c=tint;
#ifndef LT_BASIC
#if defined(LT_PARTICLES) && defined(IRIS_PARTICLE_PROPERTIES_SUPPORT)
    // Draw across the quad before testing the resource pack's sprite alpha.
    if(rainStrength>.001 && (particleId==rainParticle || particleId==splashParticle)) {
        initLight();
        scene=splashBead(splashOffset(particleUV,particleId),lightUV);
        return;
    }
#endif
    vec4 texel=texture(gtexture,atlasUV);
#if defined(LT_PARTICLES) && !defined(IRIS_PARTICLE_PROPERTIES_SUPPORT)
    if(rainStrength>.001 && waterSprite(texel)) {
        initLight();
        scene=splashBead(fract(atlasUV*vec2(textureSize(gtexture,0)))-.5,lightUV);
        return;
    }
#endif
    c*=texel;
#endif
    if(c.a<max(alphaTestRef,0.002)) discard;
#ifdef LT_DAMAGE
    scene=c;
#else
    c.rgb=toLinear(c.rgb);
#ifdef LT_LIT
    initLight();
    c.rgb*=vec3(0.075)+lightUV.y*(skylightColor()+directLight()*0.19)+vec3(.94,.625,.354)*sq(lightUV.x)*LAMP_POWER;
#endif
#ifdef LT_WEATHER
    c.a*=0.54;
#endif
#ifdef LT_EMISSION
    c.rgb*=2.45;
#endif
    scene=c;
#endif
#endif
}
