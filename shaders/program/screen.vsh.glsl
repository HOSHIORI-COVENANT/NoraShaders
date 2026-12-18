#if defined(LT_DISK_COVERAGE) && defined(LT_OVERWORLD)
#include "/lib/common.glsl"
uniform sampler2D depthtex1;
flat out float visibleSun;
// Integrate sky coverage over the projected solar disk once per fullscreen
// vertex, not for each fog sample. Weights fade at the viewport edges.
float diskCoverage() {
    float above=solarLimb();
    if(above<=0.) return 0.;
    vec3 d=unitOr(sunPosition,vec3(0,0,1));
    if(d.z>-.15) return above;
    vec3 x=normalize(cross(d,vec3(0.,1.,0.)));
    vec3 y=cross(x,d);
    vec3 up=mat3(gbufferModelView)*vec3(0.,1.,0.);
    vec2 seed=vec2(1.,0.);
    float visible=0., weight=0.;
    ivec2 sz=textureSize(depthtex1,0);
    for(int i=0;i<64;i++) {
        float r=bodyRadius(sunDir.y)*sqrt((float(i)+.5)/64.);
        vec3 ray=d+r*(seed.x*x+seed.y*y);
        vec4 clip=gbufferProjection*vec4(ray,0.);
        vec2 uv=.5+.5*clip.xy/clip.w;
        vec2 edge=min(uv,1.-uv);
        float w=smoothstep(0.,.018,min(edge.x,edge.y));
        float z=texelFetch(depthtex1,clamp(ivec2(uv*vec2(sz)),ivec2(0),sz-1),0).r;
        visible+=w*step(1.,z)*smoothstep(-.003,.003,dot(ray,up));
        weight+=w;
        seed=mat2(-.737369,.67549,-.67549,-.737369)*seed;
    }
    return mix(above,visible/max(.001,weight),smoothstep(0.,20.,weight));
}
#endif
out vec2 texCoord;
void main() {
#if defined(LT_DISK_COVERAGE) && defined(LT_OVERWORLD)
    initLight();
    visibleSun=diskCoverage();
#endif
    gl_Position = ftransform();
    texCoord = gl_MultiTexCoord0.xy;
}
