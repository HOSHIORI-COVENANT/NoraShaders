#ifndef LT_SKY
#define LT_SKY
// Trilinear value noise on a 3D lattice. Both the cloud shell and celestial
// sphere use directions in world space, without a planar horizon singularity.
float noise3D(vec3 p) {
    ivec3 i=ivec3(floor(p));
    vec3 f=fract(p);
    f=f*f*(3.0-2.0*f);
    // Keep both Z slices and every shared corner integral until hash12.
    const ivec2 stride=ivec2(53,113);
    ivec2 q=i.xy+stride*i.z;
    ivec2 r=q+stride;
    vec4 a=vec4(hash12(q),hash12(q+ivec2(0,1)),hash12(r),hash12(r+ivec2(0,1)));
    vec4 b=vec4(hash12(q+ivec2(1,0)),hash12(q+1),hash12(r+ivec2(1,0)),hash12(r+1));
    vec4 c=mix(a,b,f.x);
    vec2 d=mix(c.xz,c.yw,f.y);
    return mix(d.x,d.y,f.z);
}
const mat3 tumble=mat3(0.0,0.8,0.6,-0.8,0.36,-0.48,-0.6,-0.48,0.64);
#ifdef LT_OVERWORLD
#include "/lib/atmosphere.glsl"
#elif defined(LT_END)
#include "/lib/cosmos.glsl"
#else
vec3 horizonRadiance(vec3 dir) {
    vec3 haze=abyssPalette(vec3(.064,.009,.012),vec3(.006,.042,.073),
            vec3(.080,.006,.022),vec3(.046,.012,.102),vec3(.047,.042,.058));
    return (haze+toLinear(fogColor)*.035)*NETHER_LIGHT*(1.0-.36*dir.y);
}
vec3 skyRadiance(vec3 dir,bool detailed) { return horizonRadiance(dir); }
#endif
#endif
