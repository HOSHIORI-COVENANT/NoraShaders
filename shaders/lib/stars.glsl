// Celestial portraits in a tangent plane. Distances are angular, so
// objects keep the same proportions at different viewport aspect ratios.
#if STAR_TYPE == 7
vec3 singularity(vec2 uv,vec3 background,float fade) {
    vec2 p=mat2(.966,-.259,.259,.966)*uv/.049;
    float r=length(p);
    float visible=smoothstep(0.,.12,STAR_POWER)*fade;
    float ring=exp(-sq((r-1.043)/.037));
    float echo=exp(-sq((r-1.137)/.094));
    float farSide=smoothstep(-.28,.62,p.y);
    float lift=1.43*exp(-.59*p.x*p.x)*farSide;
    vec2 disk=vec2(p.x,(p.y-lift+.23)/.245);
    float d=length(disk);
    float hot=smoothstep(.65,1.36,d)*(1.-smoothstep(1.38,3.89,d));
    float flow=frameTimeCounter*.18;
    vec2 dir=disk/max(.001,d);
    float line=.38+.62*valueNoise2D(vec2(54.*d+.8*dir.x,5.*dir.y+flow));
    float beam=clamp(.88-.21*p.x,.35,1.48);
    vec3 gas=mix(vec3(1.,.204,.047),vec3(1.9,.91,.42),1.-smoothstep(1.21,2.9,d));
    vec3 light=gas*line*hot*beam*2.6;
    light+=vec3(2.85,1.43,.66)*beam*(ring+.31*echo);
    light+=vec3(.39,.085,.012)*exp(-abs(r-1.1)*2.);
    float shadow=1.-smoothstep(.972,1.034,r);
    float front=1.-smoothstep(-.16,.03,p.y);
    light*=mix(1.-shadow,1.,front*.84);
    background*=1.-visible*max(shadow,.54*hot);
    return background+light*fade*STAR_POWER;
}
#else
vec3 starLight(vec2 uv) {
    float r=length(uv);
#if STAR_TYPE == 0
    float companion=length(uv-vec2(.022,-.019));
    return vec3(.55,.78,1.)*(.0012/(.00046+r*r)+3.4*exp(-sq(r/.006)))
         +vec3(1.,.49,.16)*(.00012/(.00005+companion*companion));
#elif STAR_TYPE >= 1 && STAR_TYPE <= 4
#if STAR_TYPE == 1
    const float size=.032;
    vec3 tint=vec3(1.,.657,.291);
#elif STAR_TYPE == 2
    const float size=.078;
    vec3 tint=vec3(1.,.159,.036);
#elif STAR_TYPE == 3
    const float size=.055;
    vec3 tint=vec3(.143,.489,1.);
#else
    const float size=.011;
    vec3 tint=vec3(.818,.912,1.);
#endif
    float x=r/size;
    float mu=sqrt(max(0.,1.-x*x));
    float disk=1.-smoothstep(.97,1.024,x);
    float time=frameTimeCounter*.008;
    vec3 n=vec3(uv/size,mu);
    float granules=.62*noise3D(n*8.+time)+.38*noise3D(n*27.-time);
    float halo=exp(-2.7*abs(x-1.))+.36/(1.+x*x);
    return tint*(disk*(2.1+3.1*mu)*(.50+granules)+halo*.88);
#else
    float angle=.53;
#if STAR_TYPE == 6
    // A slowly precessing cone with mild modulation, no strobe.
    angle+=.43*sin(.71*frameTimeCounter);
#endif
    float sn=sin(angle),cs=cos(angle);
    vec2 p=mat2(cs,-sn,sn,cs)*uv;
    vec3 tint=vec3(.179,.59,1.);
    vec3 core=vec3(.7,.93,1.)*(9.*exp(-sq(r/.012))+.00039/(.00021+r*r));
    float torus=length(p*vec2(1.,2.65));
    vec3 belt=tint*(.72*exp(-sq((torus-.045)/.014))+.21*exp(-sq((torus-.074)/.008)));
#if STAR_TYPE == 6
    float pulse=.87+.13*sin(1.42*frameTimeCounter);
    float beam=exp(-sq(p.x/(.004+.105*abs(p.y))))*exp(-6.2*abs(p.y));
    return core+belt+vec3(.29,.88,1.)*3.8*pulse*beam;
#else
    float axis=exp(-sq(p.x/.004))*exp(-24.*abs(p.y));
    return core+1.43*belt+tint*.83*axis;
#endif
#endif
}
#endif
