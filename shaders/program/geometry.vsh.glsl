#ifdef LT_TERRAIN
#include "/lib/emitters.glsl"
in vec2 mc_Entity;
in vec4 at_midBlock;
out vec2 lampCoord;
out float waxTop;
#ifdef LT_OVERWORLD
#include "/lib/settings.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferModelView;
uniform vec3 cameraPosition;
#include "/lib/wind.glsl"
#endif
#endif
out vec2 atlasUV;
out vec2 lightUV;
out vec4 tint;
out vec3 viewPos;
out vec3 viewNormal;
flat out int material;
void main() {
    gl_Position=ftransform();
    viewPos=(gl_ModelViewMatrix*gl_Vertex).xyz;
    viewNormal=gl_NormalMatrix*gl_Normal;
    atlasUV=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    vec2 raw=(gl_TextureMatrix[1]*gl_MultiTexCoord1).xy;
    lightUV=clamp((raw*256.0-8.0)/240.0,0.0,1.0);
    tint=gl_Color;
#ifdef LT_TERRAIN
    int blockId=int(mc_Entity.x);
    material=lampMaterial(blockId,at_midBlock.xyz,gl_Normal);
    // Interpolate from base to rim on each candle, including shorter stems.
    waxTop=material==litWax ? step(at_midBlock.y,blockId==candleCake ? -2. : 30.) : 0.;
    lampCoord=vec2(0.);
    if(material==lantern) lampCoord=lanternCoords(at_midBlock.xyz,gl_Normal);
    if(material==endRod) {
        // Drop the long axis. The remaining offsets span [-1,1] on the tube.
        vec3 m=at_midBlock.xyz*.25;
        lampCoord=abs(m.y)>1.5 ? m.xz : (abs(m.x)>1.5 ? m.yz : m.xy);
    }
#ifdef LT_OVERWORLD
    vec3 pos=(gbufferModelViewInverse*vec4(viewPos,1.)).xyz;
    viewPos+=mat3(gbufferModelView)*windOffset(pos,at_midBlock.xyz,material);
    gl_Position=gl_ProjectionMatrix*vec4(viewPos,1.);
#endif
#else
    material=-1;
#endif
}
