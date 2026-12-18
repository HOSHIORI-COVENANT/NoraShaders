// Flatten the 64 x 32 x 64 volume to eight columns of 64 x 64 slices.
#ifdef LT_AXIS_X
uniform sampler3D ltSources;
#else
uniform sampler2D colortex8;
#endif
/* RENDERTARGETS: 8 */
layout(location=0) out vec4 spread;
vec4 cellAt(ivec3 c) {
    if(any(lessThan(c,ivec3(0)))||any(greaterThanEqual(c,ivec3(64,32,64))))return vec4(0);
#ifdef LT_AXIS_X
    vec4 s=texelFetch(ltSources,c,0);
#ifdef LT_NETHER
    // The block lightmap already carries lava light. Keep its large pools
    // from overpowering nearby small fixtures in the hue calculation.
    if(s.a<.09) return vec4(0.);
#endif
    return vec4(s.rgb*s.a,s.a);
#else
    return texelFetch(colortex8,c.xz+64*ivec2(c.y%8,c.y/8),0);
#endif
}
void main(){
    ivec2 t=ivec2(gl_FragCoord.xy);
    ivec3 cell=ivec3(t.x%64,t.x/64+8*(t.y/64),t.y%64);
#ifdef LT_AXIS_X
    const ivec3 axis=ivec3(1,0,0);
#elif defined(LT_AXIS_Z)
    const ivec3 axis=ivec3(0,0,1);
#else
    const ivec3 axis=ivec3(0,1,0);
#endif
    vec4 sum=cellAt(cell);
    for(int i=1;i<=7;++i) {
        float w=exp(-.104*float(i*i));
        sum+=w*(cellAt(cell+axis*i)+cellAt(cell-axis*i));
    }
    spread=sum;
}
