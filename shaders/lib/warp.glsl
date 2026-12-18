#ifndef LT_WARP
#define LT_WARP
// Concentrate samples around the camera. Keep z linear for blocker distances.
float shadowWarp(vec2 p) { return 0.22 + 0.78*length(p); }
vec3 shadowUV(vec3 p) { return vec3(p.xy/shadowWarp(p.xy),p.z)*0.5+0.5; }
#endif
