#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#extension GL_ARB_shader_image_load_store : require
#endif
#include "/lib/emitters.glsl"
uniform vec3 cameraPosition;
uniform mat4 shadowModelViewInverse;
#ifndef LT_OVERWORLD
uniform float frameTimeCounter;
#endif
#include "/lib/settings.glsl"
#ifdef LT_OVERWORLD
uniform mat4 shadowModelView;
#include "/lib/wind.glsl"
#elif defined(LT_END)
#include "/lib/stellar.glsl"
#endif
in vec4 at_midBlock;
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
layout(rgba16f) uniform writeonly image3D ltBlocks;
#endif
#include "/lib/warp.glsl"
in vec2 mc_Entity;
out vec2 atlasUV;
out vec2 lampCoord;
out vec4 tint;
out float incidence;
flat out int material;
void main() {
    vec3 p=(shadowModelViewInverse*gl_ModelViewMatrix*gl_Vertex).xyz;
#ifdef LT_OVERWORLD
    vec3 bend=windOffset(p,at_midBlock.xyz,int(mc_Entity.x));
    gl_Position=gl_ProjectionMatrix*(gl_ModelViewMatrix*gl_Vertex+shadowModelView*vec4(bend,0.));
#elif defined(LT_END)
    gl_Position=vec4(stellarClip(p),1.);
#else
    gl_Position=vec4(2.,2.,2.,1.);
#endif
    gl_Position.xy /= shadowWarp(gl_Position.xy);
    atlasUV = (gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    tint = gl_Color;
    material = lampMaterial(int(mc_Entity.x),at_midBlock.xyz,gl_Normal);
    lampCoord=material==lantern ? lanternCoords(at_midBlock.xyz,gl_Normal) : vec2(0.);
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
    // All corners of a given block write the same value to the same cell.
    // Rebuilding each shadow pass also removes lights that were switched off.
    if(isLamp(material)) {
        vec3 center=p+at_midBlock.xyz/64.0;
        ivec3 cell=ivec3(floor(center+fract(cameraPosition)))+ivec3(32,16,32);
        if(all(greaterThanEqual(cell,ivec3(0))) && all(lessThan(cell,ivec3(64,32,64)))) {
            float weight=material==101?.025:material==119?.05:material==118?.32:1.;
            if(material==iceCrystal) weight=crystalWeight;
            // Gain belongs in RGB: the spread pass divides out the alpha weight.
            vec3 radiance=lampHue(material)*(material==endRod ? endRodGain : 1.);
            if(isWick(material)) {
                // Vanilla light levels already rise from 3 to 12. Lift single
                // flames more, without letting them overpower adjacent lamps.
                int index=material-singleCandle;
                weight=.21+.20*float(index);
                float gain=vec4(3.6,2.55,1.95,1.55)[index];
                radiance*=gain*candlePulse(center,cameraPosition,frameTimeCounter);
            }
            imageStore(ltBlocks,cell,vec4(radiance,weight));
        }
    }
#endif
#ifdef LT_END
    incidence=max(0.,dot(mat3(shadowModelViewInverse)*gl_NormalMatrix*gl_Normal,starAxis()));
#else
    incidence=max(0.,(gl_NormalMatrix*gl_Normal).z);
#endif
}
