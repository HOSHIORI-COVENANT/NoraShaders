// A tilted arc of luminous gas seen through cold dust, on a unit sphere.
float dustField(vec3 p) {
    float v=0.0, amp=.51;
    for(int i=0;i<6;++i) {
        v+=amp*noise3D(p);
        p=tumble*p*2.11+vec3(2.7,6.5,1.8);
        amp*=.51;
    }
    return v;
}
vec3 deepStars(vec3 dir,float frequency,float rarity,float size) {
    vec3 p=frequency*dir;
    vec3 i=floor(p);
    vec2 key=i.xy+vec2(317.,177.)*i.z;
    float seed=hash12(key);
    if(seed<rarity) return vec3(0);
    vec3 center=.24+.52*vec3(hash12(key+1.37),hash12(key+7.31),hash12(key-14.26));
    vec3 d=fract(p)-center;
    float power=(seed-rarity)/(1.0-rarity);
    float w=max(size,.58*frequency/max(viewHeight,300.));
    float r=dot(d,d)/(w*w);
    vec3 color=mix(vec3(.44,.71,1.0),vec3(1.0,.70,.39),smoothstep(.16,.82,center.z));
    return color*(.25+power*power*2.8)*(exp(-r)+.037*exp(-r*.095));
}
vec3 horizonRadiance(vec3 dir) {
    return vec3(.012,.028,.056)*(.62+.38*dir.y);
}
vec3 galacticSky(vec3 dir,bool detailed) {
    // A rotating celestial sphere behind the fixed northwest primary.
    vec3 pole=starAxis();
    float a=frameTimeCounter*(2.*PI/1800.);
    dir=dir*cos(a)+cross(pole,dir)*sin(a)+pole*dot(pole,dir)*(1.-cos(a));
#if GALAXY == 1
    dir=tumble*dir;
#elif GALAXY == 2
    dir=dir.zyx*vec3(-1.,1.,1.);
#endif
    vec3 sky=vec3(.0018,.0041,.011);
    float side=dot(dir,normalize(vec3(-.38,.90,.21)));
    vec3 p=dir*4.3+vec3(4.1,8.83,2.1);
    float warp=dustField(p*.77);
    float arc=side+.53*(warp-.5);
    float band=exp(-13.0*arc*arc);
    if (!detailed) return sky+vec3(.032,.097,.147)*band*(.3+warp);
    float gas=dustField(p*2.4+2.6*warp);
    float grain=dustField(tumble*p*7.1+vec3(3.6*gas,0,warp));
    float ink=smoothstep(.43,.72,grain+.58*(gas-.47));
    float stripe=arc+.28*(gas-.45);
    float spine=exp(-78.*stripe*stripe);
    float cavity=exp(-6.5*ink*ink);
    float intensity=band*(.21+3.5*sq(gas))*(.21+1.4*spine);
    float warm=smoothstep(.36,.67,warp+.21*dir.x);
    vec3 rim=mix(vec3(.014,.23,.36),vec3(.51,.152,.049),warm);
    vec3 veil=mix(vec3(.033,.057,.185),vec3(.16,.036,.081),warm);
#if GALAXY == 1
    rim=mix(vec3(.28,.036,.038),vec3(.74,.34,.076),warm);
    veil=vec3(.123,.028,.042);
#elif GALAXY == 2
    rim=mix(vec3(.021,.34,.262),vec3(.046,.112,.47),warm);
    veil=vec3(.009,.084,.124);
#elif GALAXY == 3
    intensity*=.085;
    veil*=.12;
#endif
    sky+=veil*band*(.33+.7*grain);
    sky+=intensity*(rim*(.17+.9*cavity)+vec3(.44,.47,.58)*spine*sq(grain));
    sky*=(.25+.75*cavity)*(.46+.39*smoothstep(-.54,.69,dir.x));
    sky+=deepStars(dir,231.,.58,.113)*(.09+.48*band)*(.35+.65*cavity);
    sky+=deepStars(dir,101.,.74,.083)*(.22+.71*band);
    sky+=deepStars(dir,42.,.74,.068)*1.28;
    return sky;
}
#include "/lib/stars.glsl"
vec3 skyRadiance(vec3 dir,bool detailed) {
    vec3 star=starAxis();
    float side=dot(dir,star);
    if(side<.87 || STAR_POWER<=0.) return galacticSky(dir,detailed);
    vec3 right=normalize(cross(star,vec3(0,1,0)));
    vec3 up=cross(right,star);
    vec2 uv=vec2(dot(dir,right),dot(dir,up));
    float fade=smoothstep(.87,.965,side);
#if STAR_TYPE == 7
    // Deflect the sky on the celestial sphere and fade the entire object
    // (including the occultation) as brightness approaches zero.
    float r=length(uv);
    float lens=.0036*fade/max(.001,r*r)*smoothstep(0.,.14,STAR_POWER);
    vec3 bent=normalize(dir-lens*(uv.x*right+uv.y*up));
    return singularity(uv,galacticSky(bent,detailed),fade);
#else
    return galacticSky(dir,detailed)+STAR_POWER*fade*starLight(uv);
#endif
}
