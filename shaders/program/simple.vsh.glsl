out vec2 atlasUV;
out vec2 lightUV;
out vec4 tint;
#if defined(LT_PARTICLES) && defined(IRIS_PARTICLE_PROPERTIES_SUPPORT)
in ivec2 mc_Entity;
flat out int particleId;
out vec2 particleUV;
#endif
#if defined(LT_WEATHER) && defined(LT_OVERWORLD)
out vec3 weatherView;
flat out int rainColumn;
#endif
void main() {
    gl_Position=ftransform();
#if defined(LT_PARTICLES) && defined(IRIS_PARTICLE_PROPERTIES_SUPPORT)
    particleId=mc_Entity.x;
    // QuadParticleRenderState emits bottom right, top right, top left, bottom left.
    int corner=gl_VertexID & 3;
    particleUV=vec2(corner<2 ? 1.0 : 0.0, (corner==0 || corner==3) ? 1.0 : 0.0);
#endif
#if defined(LT_WEATHER) && defined(LT_OVERWORLD)
    weatherView=(gl_ModelViewMatrix*gl_Vertex).xyz;
    // Rain spans exactly U=0..1. Snow drifts with an additional U offset.
    float u=gl_MultiTexCoord0.x;
    rainColumn=(u==0. || u==1.) ? 1 : 0;
#endif
    tint=gl_Color;
#ifndef LT_BASIC
    atlasUV=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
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
