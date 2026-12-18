#include "/lib/common.glsl"
#include "/lib/raytrace.glsl"
uniform sampler2D colortex1;
in vec2 texCoord;
/* RENDERTARGETS: 0,4 */
layout(location=0) out vec4 lit;
layout(location=1) out vec4 opaqueCopy;
void main() {
    initLight();
    ivec2 pixel=ivec2(gl_FragCoord.xy);
    vec3 c=texelFetch(colortex0,pixel,0).rgb;
    vec4 g=texelFetch(colortex1,pixel,0);
    float film=max(g.a-0.1,0.0);
    float depth=texelFetch(depthtex1,pixel,0).r;
    if(film>0.035 && depth<1.0) {
        vec3 v=viewPosition(texCoord,depth);
        vec3 V=-normalize(worldDirection(v));
        vec3 N=decodeNormal(g.xy);
        vec3 P=playerPosition(v);
        vec3 R=reflect(-V,N);
        vec3 radiance=reflectedScene(P,N,R,g.z);
        float edge=pow5(1.0-saturate(dot(N,V)));
        bool metal=film>0.78;
        vec3 f0=metal ? mix(vec3(0.24),saturate(c*1.45),0.65) : vec3(0.06);
        vec3 fresnel=mix(f0,vec3(1),edge);
        if(!metal) fresnel+=0.045*film;
        c=mix(c,radiance,saturate(fresnel*film));
    }
    lit=opaqueCopy=vec4(c,1.0);
}
