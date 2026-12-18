#ifndef NORA_WIND
#define NORA_WIND
uniform float frameTimeCounter;
uniform float rainStrength;
// Adjacent leaf faces share the same world-space displacement. Two-block
// stems use a single bend profile with matching offsets across the seam.
vec3 windOffset(vec3 pos,vec3 mid,int id) {
    bool leaf=id==102;
    if(!leaf && id!=103 && id!=124 && id!=125) return vec3(0.);
    float range=1.-smoothstep(70.,126.,length(pos));
    if(range<=0. || WIND_STRENGTH<=0.) return vec3(0.);
    float height=clamp(.5-mid.y/64.,0.,1.);
    if(id==124 || id==125) height=(height+(id==125?1.:0.))*.5;
    float flex=leaf?.032:.081*height*height;
    vec3 p=pos+mod(cameraPosition,4096.);
    // Wrap spatial phases and the 3600 s clock at integral cycles.
    vec2 xz=p.xz*(6.2831853/4096.);
    float t=frameTimeCounter*(6.2831853/3600.);
    float gust=.62+.31*sin(dot(xz,vec2(101.,47.))-463.*t);
    float sway=sin(dot(xz,vec2(249.,137.))-1019.*t);
    float ripple=sin(dot(xz,vec2(682.,-384.))+p.y*.78-1831.*t);
    float bend=flex*range*WIND_STRENGTH*(gust+.31*rainStrength);
    return bend*vec3(.32+.8*sway+.23*ripple,leaf?.15*ripple:0.,.37*sway-.32*ripple);
}
#endif
