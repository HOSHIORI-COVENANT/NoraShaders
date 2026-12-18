#include "/lib/settings.glsl"
in vec2 texCoord;
#ifdef LT_BRIGHT
uniform sampler2D colortex0;
#define LT_SRC colortex0
/* RENDERTARGETS: 5 */
#elif defined(LT_MEDIUM)
uniform sampler2D colortex5;
#define LT_SRC colortex5
/* RENDERTARGETS: 6 */
#else
uniform sampler2D colortex6;
#define LT_SRC colortex6
/* RENDERTARGETS: 7 */
#endif
layout(location=0) out vec4 glow;
vec3 tap(vec2 d) {
    vec3 c=texture(LT_SRC,texCoord+d).rgb;
#ifdef LT_BRIGHT
    float bright=max(c.r,max(c.g,c.b));
    float shoulder=clamp((bright-0.50)/0.98,0.0,1.0);
    c*=max(max(0.0,bright-0.99),0.49*shoulder*shoulder)/max(bright,0.001);
    c=min(c,vec3(9.0));
#endif
    return c;
}
void main() {
    vec2 s=1.42/vec2(textureSize(LT_SRC,0));
    vec3 sum=tap(vec2(0))*4.0;
    sum+=2.0*(tap(vec2(s.x,0))+tap(vec2(-s.x,0))+tap(vec2(0,s.y))+tap(vec2(0,-s.y)));
    sum+=tap(s)+tap(-s)+tap(vec2(-s.x,s.y))+tap(vec2(s.x,-s.y));
    glow=vec4(sum*(1.0/16.0),1.0);
}
