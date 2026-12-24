out vec2 atlasUV;
out vec2 lightUV;
out vec4 tint;
#ifdef LT_PARTICLES
uniform sampler2D gtexture;
out vec2 splashParity;
#endif
#if defined(LT_WEATHER) && defined(LT_OVERWORLD)
out vec3 weatherView;
flat out int rainColumn;
#endif
void main() {
    gl_Position=ftransform();
#if defined(LT_WEATHER) && defined(LT_OVERWORLD)
    weatherView=(gl_ModelViewMatrix*gl_Vertex).xyz;
    // 26.3 gives rain exactly U=0..1. Snow drifts with an additional U offset.
    float u=gl_MultiTexCoord0.x;
    rainColumn=(u==0. || u==1.) ? 1 : 0;
#endif
    tint=gl_Color;
#ifndef LT_BASIC
    atlasUV=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
#ifdef LT_PARTICLES
    // Opposite edges of a 32px sprite always have opposite parity, even
    // for unaligned atlas origins. This works with any quad vertex order.
    vec2 corner=round(atlasUV*vec2(textureSize(gtexture,0)));
    splashParity=mod(floor(corner/32.),2.);
#endif
#else
    atlasUV=vec2(0.0);
#endif
#ifdef LT_LIT
    vec2 raw=(gl_TextureMatrix[1]*gl_MultiTexCoord1).xy;
    lightUV=clamp((raw*256.0-8.0)/240.0,0.0,1.0);
#else
    lightUV=vec2(0.0,1.0);
#endif
}
