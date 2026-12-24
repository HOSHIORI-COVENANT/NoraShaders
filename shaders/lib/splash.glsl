// Iris 1.11.7 has no particle IDs. Rain, splash and fishing share these sprites.
bool waterSprite(vec4 texel) {
    ivec3 rgb=ivec3(texel.rgb*255.+.5);
    return texel.a>.99 && rgb.b==204 && (rgb.rg==ivec2(71,106)
        || rgb.rg==ivec2(24,72) || rgb.rg==ivec2(0,54));
}

in vec2 splashParity;

bool splashPixel(ivec2 pos,ivec3 rgb) {
    vec4 c=texelFetch(gtexture,pos,0);
    return c.a>.99 && ivec3(c.rgb*255.+.5)==rgb;
}

// Faithful 64x Release 16 uses 32x32 splash frames. Match two opaque
// landmarks per frame, even if the current fragment is transparent.
int faithfulSplashFrame(vec2 atlasPixel,ivec2 size,out vec2 particleUV) {
    // Parity can run backwards on either axis. Only the correct orientation
    // gives a constant sprite origin across the quad on both axes.
    vec2 forward=fwidth(atlasPixel-32.*splashParity);
    vec2 reverse=fwidth(atlasPixel-32.*(1.-splashParity));
    if(any(greaterThan(min(forward,reverse),.5*fwidth(splashParity)+.001))) return -1;
    particleUV=mix(splashParity,1.-splashParity,lessThan(reverse,forward));
    // Both the HD artwork and the replacement beads fit in this region.
    if(particleUV.y<.70 || particleUV.x<.15 || particleUV.x>.70) return -1;
    ivec2 base=ivec2(round(atlasPixel-32.*particleUV));
    if(any(lessThan(base,ivec2(0))) || any(greaterThan(base+32,size))) return -1;
    const ivec3 lightBlue=ivec3(73,106,203);
    const ivec3 blue=ivec3(30,74,203);
    const ivec3 darkBlue=ivec3(1,57,203);
    if(splashPixel(base+ivec2(9,26),lightBlue) && splashPixel(base+ivec2(12,31),darkBlue)) return 0;
    if(splashPixel(base+ivec2(9,26),blue)) {
        if(splashPixel(base+ivec2(19,29),darkBlue)) return 1;
        if(splashPixel(base+ivec2(7,29),darkBlue)) return 3;
    }
    if(splashPixel(base+ivec2(19,24),blue) && splashPixel(base+ivec2(19,25),darkBlue)) return 2;
    return -1;
}

// Match the occupied cells in each original 8x8 frame, not individual HD texels.
bool splashCell(int frame,ivec2 cell) {
    if(frame==0) return cell==ivec2(2,6) || cell==ivec2(4,6) || cell==ivec2(3,7);
    if(frame==1) return cell==ivec2(2,6) || cell==ivec2(4,7);
    if(frame==2) return cell==ivec2(4,6);
    return cell==ivec2(2,6) || cell==ivec2(2,7);
}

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
