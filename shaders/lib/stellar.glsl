#ifndef NORA_STELLAR
#define NORA_STELLAR
// Sky portrait, caster projection and incident rays share one celestial axis.
vec3 starAxis() { return normalize(vec3(-.53,.34,-1.)); }
vec3 stellarClip(vec3 p) {
    vec3 L=starAxis();
    vec3 x=normalize(cross(vec3(0,1,0),L));
    return vec3(dot(x,p)/shadowDistance,dot(cross(L,x),p)/shadowDistance,-dot(L,p)/256.);
}
vec3 stellarLight() {
#if STAR_TYPE == 1
    vec3 color=vec3(1.,.79,.49);
#elif STAR_TYPE == 2
    vec3 color=vec3(1.,.36,.18);
#elif STAR_TYPE == 3
    vec3 color=vec3(.32,.59,1.);
#elif STAR_TYPE == 4
    vec3 color=vec3(.82,.89,1.);
#elif STAR_TYPE == 5 || STAR_TYPE == 6
    vec3 color=vec3(.36,.73,1.);
#elif STAR_TYPE == 7
    // Emission from the accretion disk only.
    vec3 color=vec3(.63,.27,.11);
#else
    vec3 color=vec3(.73,.83,1.);
#endif
    return color*(1.82*STAR_POWER/(.23+STAR_POWER));
}
#endif
