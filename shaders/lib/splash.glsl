#ifdef IRIS_PARTICLE_PROPERTIES_SUPPORT
flat in int particleId;
in vec2 particleUV;
const int rainParticle=201;
const int splashParticle=202;

// Use the original 8x8 footprint as local units, regardless of atlas resolution.
// The two outer drops flank a lower centre drop on water entry.
vec2 splashOffset(vec2 uv, int id) {
    vec2 q=uv*8.0;
    if(id==splashParticle) {
        if(abs(q.x-3.5)<.5) return q-vec2(3.5,7.5);
        return q-vec2(q.x<3.5 ? 2.5 : 4.5,6.5);
    }
    return q-(q.x<3.5 ? vec2(2.5,6.5) : vec2(4.5,7.5));
}
#else
// Older Iris versions expose only the untinted vanilla sprite colours.
bool waterSprite(vec4 texel) {
    ivec3 rgb=ivec3(texel.rgb*255.+.5);
    return texel.a>.99 && rgb.b==204 && (rgb.rg==ivec2(71,106)
        || rgb.rg==ivec2(24,72) || rgb.rg==ivec2(0,54));
}
#endif

vec4 splashBead(vec2 p,vec2 lm) {
    p.x*=1.28;
    float d2=dot(p,p);
    if(d2>.145) discard;
    float edge=1.-smoothstep(.032,.145,d2);
    vec2 glint=p+vec2(.075,.115);
    float reflection=exp2(-dot(glint,glint)*80.);
    vec3 light=vec3(.018,.026,.04)+lm.y*(skylightColor()+.19*directLight())
              +vec3(.78,.56,.35)*sq(lm.x)*LAMP_POWER;
    return vec4(light*(.48+reflection+.8*d2),edge*(.31+.23*reflection)*tint.a);
}
