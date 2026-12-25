#version 330 compatibility
#define LT_OVERWORLD
#define LT_LIT
// Iris 1.5.2 draws particles through textured_lit on Minecraft 1.19.3.
#if MC_VERSION == 11903 && defined(MC_RENDER_STAGE_PARTICLES)
#define LT_LEGACY_PARTICLES
#endif
#include "/program/simple.fsh.glsl"
