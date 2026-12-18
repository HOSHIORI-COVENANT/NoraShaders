#extension GL_ARB_shader_image_load_store : require
#include "/lib/emitters.glsl"
uniform vec3 cameraPosition;
uniform mat4 shadowModelViewInverse;
#include "/lib/settings.glsl"
#ifdef LT_OVERWORLD
uniform mat4 shadowModelView;
#include "/lib/wind.glsl"
#elif defined(LT_END)
#include "/lib/stellar.glsl"
#endif
in vec4 at_midBlock;
layout(rgba8) uniform writeonly image3D ltBlocks;
#include "/lib/warp.glsl"
in vec2 mc_Entity;
out vec2 atlasUV;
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
    material = lampMaterial(int(mc_Entity.x),at_midBlock.xyz);
    // All corners of a given block write the same value to the same cell.
    // Rebuilding each shadow pass also removes lights that were switched off.
    if(isLamp(material)) {
        ivec3 cell=ivec3(floor(p+at_midBlock.xyz/64.0+fract(cameraPosition)))+ivec3(32,16,32);
        if(all(greaterThanEqual(cell,ivec3(0))) && all(lessThan(cell,ivec3(64,32,64)))) {
            float weight=material==101?.025:material==119?.05:material==118?.32:1.;
            imageStore(ltBlocks,cell,vec4(lampHue(material),weight));
        }
    }
#ifdef LT_END
    incidence=max(0.,dot(mat3(shadowModelViewInverse)*gl_NormalMatrix*gl_Normal,starAxis()));
#else
    incidence=max(0.,(gl_NormalMatrix*gl_Normal).z);
#endif
}
