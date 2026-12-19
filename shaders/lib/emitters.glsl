#ifndef LT_EMITTERS
#define LT_EMITTERS
const int endRod = 127;
const float endRodGain = 1.85;
// 128..131 encode the number of flames. Wax uses a shader-only material.
const int singleCandle=128;
const int candleCake=132;
const int litWax=133;
const int lantern=134;
const int iceCrystal=135;
const int icicle=136;
// A level-four crystal contributes less to the tint than a full lamp.
const float crystalWeight=4.0/15.0;
bool isWick(int id) { return id>=singleCandle && id<candleCake; }
float candlePulse(vec3 pos,vec3 camera,float time) {
    // A stable phase per block, independent of the camera and shadow pass.
    vec3 cell=mod(floor(pos+fract(camera))+mod(floor(camera),256.),256.);
    float phase=dot(cell,vec3(.73,2.17,1.31));
    float t=time*(6.2831853/3600.);
    return 1.+.046*sin(4391.*t+phase)+.027*sin(9713.*t+2.3*phase);
}
// at_midBlock is measured in 1/64 blocks. On all six orientations the
// narrow shaft has two offsets of 4, while the wider socket has two of 8.
int lampMaterial(int id, vec3 mid, vec3 normal) {
    if (id==endRod && all(greaterThan(abs(mid),vec3(6.)))) return -1;
    // Only the four vertical faces of the 6 x 7 housing have glass panes.
    // The cap and chains have narrower footprints than the housing.
    if(id==lantern && (abs(normal.y)>.5 || min(abs(mid.x),abs(mid.z))<10.)) return -1;
    if(id==candleCake) {
        // The cake corners are 7 texels from the centre, the candle only 1.
        if(max(abs(mid.x),abs(mid.z))>12.) return -1;
        id=singleCandle;
    }
    // Crossed wick quads have diagonal normals. If those are snapped to a
    // cardinal axis, their endpoints still lie off the 4-unit wax texel grid.
    if(isWick(id) && abs(normal.x*normal.z)<.15) {
        vec2 grid=mod(abs(mid.xz),4.);
        if(min(grid.x,grid.y)<.5) return litWax;
    }
    return id;
}
// Face coordinates in model texels. Hanging lanterns sit one texel higher,
// but the two models share the same corner signs about the housing centre.
vec2 lanternCoords(vec3 mid,vec3 normal) {
    float x=abs(normal.x)>.5 ? mid.z : mid.x;
    return vec2(x*.25,mid.y>14. ? 3.5 : -3.5);
}
bool isLamp(int id) { return isWick(id) || id==endRod || id==lantern || id==iceCrystal || id==122 || id==101 || id==104 || id==105 || (id>=111 && id<=120); }
// Linear emission chromaticities, kept independent of texture packs.
vec3 lampHue(int id) {
    if(id==101 || id==119) return vec3(1.,.19,.026);
    if(id==122) return vec3(.73,.334,.078);
    if(id==120) return vec3(1.,.30,.072);
    if(id==104) return vec3(1.,.655,.245);
    if(id==105 || id==lantern) return vec3(1.,.397,.102);
    if(id==111) return vec3(.37,.87,1.);
    if(id==112) return vec3(.038,.57,1.);
    if(id==113) return vec3(1.,.73,.265);
    if(id==114) return vec3(.37,1.,.51);
    if(id==115) return vec3(1.,.425,.73);
    if(id==116) return vec3(.643,.542,1.);
    if(id==endRod) return vec3(1.,.62,.31);
    if(id==iceCrystal) return vec3(.31,.55,1.);
    if(isWick(id)) return vec3(1.,.53,.205);
    if(id==117) return vec3(1.,.315,.083);
    if(id==118) return vec3(1.,.034,.012);
    return vec3(0.);
}
float lampMask(vec3 a,int id,vec2 coord) {
    if(id==lantern) {
        vec2 edge=vec2(2.72,2.5)-abs(coord);
        return smoothstep(-.09,.09,min(edge.x,edge.y));
    }
    if(id==endRod || isWick(id)) return 1.;
    if(id==iceCrystal) return crystalWeight;
    float peak=max(a.r,max(a.g,a.b));
    // Cutouts are bright yellow, the rind stays orange. The ratio
    // survives the face shading used by both vanilla and HD textures.
    if(id==122) return smoothstep(.405,.65,a.g/max(.001,a.r))*smoothstep(.075,.28,a.g);
    if(id==119) return smoothstep(.13,.66,a.r)*.49;
    if(id==105 || id==112 || id==118) return smoothstep(.16,.76,peak);
    return smoothstep(.026,.42,peak);
}
#endif
