#ifndef LT_COMMON
#define LT_COMMON
#include "/lib/settings.glsl"
#ifdef LT_END
#include "/lib/stellar.glsl"
// colortex1.a is RGBA8. Code 16 is above the geometry threshold (.05)
// and below the start of the reflective material range (.1).
const float endObsidianTag=16./255.;
bool endObsidian(float tag) { return abs(tag-endObsidianTag)<.5/255.; }
#endif

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 fogColor;
uniform float rainStrength;
uniform float wetness;
uniform float frameTimeCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform float far;
uniform float nightVision;
uniform float blindness;
uniform float darknessFactor;
uniform ivec2 eyeBrightnessSmooth;
uniform int isEyeInWater;
uniform int moonPhase;
#define LT_MOON_PHASE

const float PI = 3.14159265359;
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec2 saturate(vec2 x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x*x; }
float pow5(float x) { return x*x*x*x*x; }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 toLinear(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }
vec3 unitOr(vec3 v, vec3 fallback) {
    float d = dot(v,v);
    return d > 1e-10 ? v * inversesqrt(d) : fallback;
}
vec2 screenSize() { return vec2(viewWidth,viewHeight); }
float hash12(vec2 p) {
    vec3 h = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
    h += dot(h,h.yzx + 33.33);
    return fract((h.x + h.y)*h.z);
}
float valueNoise2D(vec2 p) {
    // Finish corner offsets in integer space so both cells hash the same
    // point even when the driver contracts floating-point multiply-adds.
    ivec2 i = ivec2(floor(p));
    vec2 f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash12(i), hash12(i+ivec2(1,0)), f.x),
               mix(hash12(i+ivec2(0,1)),hash12(i+ivec2(1)),f.x),f.y);
}
// Stationary interleaved gradient noise avoids temporal sparkle in still views.
float dither(vec2 p) { return fract(52.9829189*fract(dot(p,vec2(0.06711056,0.00583715)))); }
vec3 viewPosition(vec2 uv, float depth) {
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv,depth)*2.0-1.0,1.0);
    return p.xyz / max(p.w,1e-7);
}
vec3 playerPosition(vec3 viewPos) { return (gbufferModelViewInverse*vec4(viewPos,1.0)).xyz; }
vec3 worldDirection(vec3 v) { return mat3(gbufferModelViewInverse)*v; }
vec3 cameraOffset() { return gbufferModelViewInverse[3].xyz; }
vec2 encodeNormal(vec3 n) {
    n /= abs(n.x)+abs(n.y)+abs(n.z);
    vec2 v = n.z < 0.0 ? (1.0-abs(n.yx))*(step(vec2(0.0),n.xy)*2.0-1.0) : n.xy;
    return v*0.5+0.5;
}
vec3 decodeNormal(vec2 uv) {
    vec2 p = uv*2.0-1.0;
    vec3 n = vec3(p,1.0-abs(p.x)-abs(p.y));
    n.xy -= (step(vec2(0.0),n.xy)*2.0-1.0)*max(-n.z,0.0);
    return normalize(n);
}

vec3 sunDir, moonDir, lightDir;
void initLight() {
    sunDir = unitOr(worldDirection(sunPosition),vec3(0,1,0));
    moonDir = unitOr(worldDirection(moonPosition),-sunDir);
    if (dot(moonDir,sunDir) > 0.0) moonDir=-sunDir;
#ifdef LT_END
    lightDir=starAxis();
#else
    lightDir = unitOr(worldDirection(shadowLightPosition),sunDir);
#endif
}

uniform int worldTime;
float eyeSky() { return saturate(float(eyeBrightnessSmooth.y)/240.0); }
// All keys are cyclic. The clock distinguishes the east and west halves
// of the orbit while the actual sun and shadow positions drive direction.
float clockBand(float center,float inner,float outer) {
    float dt=abs(mod(float(worldTime)-center+12000.0,24000.0)-12000.0);
    return 1.0-smoothstep(inner,outer,dt);
}
float dawnBlue() { return clockBand(22600.0,240.0,1450.0); }
float sunrise() { return clockBand(300.0,420.0,3400.0); }
float sunset() { return clockBand(11700.0,500.0,3600.0); }
float dayAmount() { return clockBand(6000.0,4500.0,7680.0); }
float bodyRadius(float altitude) {
    return mix(.051,.038,smoothstep(.015,.46,altitude));
}
// Upper limb fades out over the last solar radius, even off screen.
float solarLimb() {
    float radius=bodyRadius(sunDir.y);
    return smoothstep(-radius,radius,sunDir.y);
}
bool solarShadow() { return dot(lightDir,sunDir)>0.; }
float twilight() { return max(sunrise(),sunset()); }
#ifdef LT_NETHER
uniform float ltSoul;
uniform float ltCrimson;
uniform float ltWarped;
uniform float ltBasalt;
vec3 abyssPalette(vec3 waste,vec3 soul,vec3 crimson,vec3 warped,vec3 basalt) {
    float total=ltSoul+ltCrimson+ltWarped+ltBasalt;
    return (waste*max(1.0-total,0.0)+soul*ltSoul+crimson*ltCrimson+
           warped*ltWarped+basalt*ltBasalt)/max(1.0,total);
}
vec3 abyssLight() {
    return abyssPalette(vec3(.122,.052,.055),vec3(.032,.102,.164),
       vec3(.157,.029,.052),vec3(.107,.052,.205),vec3(.084,.078,.105));
}
#endif
vec3 lampBase() {
#ifdef LT_NETHER
    return vec3(.044,.028,.032)+vec3(.58,.197,.097)*LAVA_POWER;
#else
    return vec3(1.04,.655,.356);
#endif
}
vec3 sunlightColor() {
    vec3 c=vec3(4.03,3.78,3.39);
    c=mix(c,vec3(4.90,2.44,1.01),sunrise());
    c=mix(c,vec3(5.30,1.62,0.47),sunset());
    return c*smoothstep(-.075,.155,sunDir.y)*(1.0-.92*rainStrength);
}
vec3 directLight() {
#ifdef LT_OVERWORLD
    float phase=.5+.5*cos(float(moonPhase)*(.25*PI));
    float moonlight=mix(.075,1.,phase)*smoothstep(.01,.32,moonDir.y);
    // Only the body which owns this shadow map can supply its direct light.
    // The sky handles the remaining twilight independently.
    if(solarShadow()) return sunlightColor()*smoothstep(.0,.055,sunDir.y);
    return vec3(.082,.138,.26)*moonlight*(1.0-rainStrength);
#elif defined(LT_END)
    return stellarLight();
#else
    return vec3(0);
#endif
}
vec3 skylightColor() {
#ifdef LT_NETHER
    return abyssLight();
#elif defined(LT_END)
    return vec3(.17,.228,.32);
#else
    vec3 night=mix(vec3(.019,.036,.077),vec3(.069,.109,.233),dawnBlue());
    vec3 day=mix(vec3(.286,.435,.69),vec3(.28,.328,.405),rainStrength);
    day=mix(day,vec3(.246,.233,.307),sunrise());
    day=mix(day,vec3(.265,.154,.159),sunset());
    return mix(night,day,dayAmount());
#endif
}
#endif
