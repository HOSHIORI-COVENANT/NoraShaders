#ifndef LT_EMITTERS
#define LT_EMITTERS
const int endRod = 127;
// at_midBlock is measured in 1/64 blocks. On all six orientations the
// narrow shaft has two offsets of 4, while the wider socket has two of 8.
int lampMaterial(int id, vec3 mid) {
    if (id==endRod && all(greaterThan(abs(mid),vec3(6.)))) return -1;
    return id;
}
bool isLamp(int id) { return id==endRod || id==122 || id==101 || id==104 || id==105 || (id>=111 && id<=120); }
// Linear emission chromaticities, kept independent of texture packs.
vec3 lampHue(int id) {
    if(id==101 || id==119) return vec3(1.,.19,.026);
    if(id==122) return vec3(.73,.334,.078);
    if(id==120) return vec3(1.,.30,.072);
    if(id==104) return vec3(1.,.655,.245);
    if(id==105) return vec3(1.,.397,.102);
    if(id==111) return vec3(.37,.87,1.);
    if(id==112) return vec3(.038,.57,1.);
    if(id==113) return vec3(1.,.73,.265);
    if(id==114) return vec3(.37,1.,.51);
    if(id==115) return vec3(1.,.425,.73);
    if(id==116) return vec3(.643,.542,1.);
    if(id==endRod) return vec3(.78,.68,1.);
    if(id==117) return vec3(1.,.315,.083);
    if(id==118) return vec3(1.,.034,.012);
    return vec3(0.);
}
float lampMask(vec3 a,int id) {
    if(id==endRod) return 1.;
    float peak=max(a.r,max(a.g,a.b));
    // Cutouts are bright yellow, the rind stays orange. The ratio
    // survives the face shading used by both vanilla and HD textures.
    if(id==122) return smoothstep(.405,.65,a.g/max(.001,a.r))*smoothstep(.075,.28,a.g);
    if(id==119) return smoothstep(.13,.66,a.r)*.49;
    if(id==105 || id==112 || id==118) return smoothstep(.16,.76,peak);
    return smoothstep(.026,.42,peak);
}
#endif
