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
void main() {
#ifdef LT_SKIP
    discard;
#else
#if defined(LT_WEATHER) && defined(LT_OVERWORLD)
    if(rainColumn==1) {
        initLight();
        float opacity=streaks(weatherView,atlasUV.x)*tint.a*RAIN_STREAKS;
        if(opacity<.001) discard;
        scene=vec4(dropLight(lightUV),min(.48,opacity));
        return;
    }
#endif
    vec4 c=tint;
#ifndef LT_BASIC
    c*=texture(gtexture,atlasUV);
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
