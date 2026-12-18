#ifndef NORA_RAIN
#define NORA_RAIN

// A fresh seed for every flight or impact, independent of frame rate.
vec3 dropHash(vec3 key) {
    vec3 h=fract(key*vec3(.1031,.1030,.0973));
    h+=dot(h,h.yxz+33.33);
    return fract((h.xxy+h.yxx)*h.zyx);
}
vec3 dropLight(vec2 lm) {
    return vec3(.009,.014,.023)+lm.y*(skylightColor()*1.68+.24*directLight())
         +vec3(1.,.72,.49)*sq(lm.x)*LAMP_POWER;
}

#ifdef LT_WEATHER
// Retain the game's clipped columns for roofs, terrain and biome edges.
// The two streams use different velocities and do not tile along the height.
float streaks(vec3 view,float u) {
    vec3 p=playerPosition(view);
    vec2 radial=floor(p.xz+fract(cameraPosition.xz));
    vec2 cell=mod(radial+floor(mod(cameraPosition.xz,4096.)),4096.);
    float height=p.y+cameraPosition.y;
    float dist=length(view);
    vec2 axis=vec2(-radial.y,radial.x)/max(.3,length(radial));
    vec3 seed=dropHash(vec3(cell,19.));
    float wind=dot(axis,vec2(.155,.068))*WIND_STRENGTH;
    float gust=.91*frameTimeCounter-dot(cell,vec2(.13,.07));
    vec2 breeze=wind*vec2(.23*sin(gust),.253*cos(gust));
    float pixel=max(.0001,fwidth(u));
    float opacity=0.;
    for(int i=0;i<2;i++) {
        float speed=5.7+2.2*seed.x+1.2*float(i);
        float track=(height+speed*frameTimeCounter)*1.22+seed.y;
        float dy=(fract(track)-.5)/1.22;
        float jitter=seed.z-.5;
        seed=seed.yzx;
        if(abs(dy)>.126) continue;
        vec3 r=dropHash(vec3(cell,floor(track)+float(i)*173.));
        float len=.078+.121*r.y;
        float t=dy/len;
        // Drift the centre as it falls. Shear the tail in the same direction.
        float drift=wind*(.7+.3*r.z)+.024*jitter;
        float lean=drift+breeze.x;
        float center=fract(r.x-drift*(height-dy)-speed*breeze.y);
        float dx=u-center+lean*dy;
        float radius=(.0011+.0021*r.z)*(1.-.35*t);
        float width=max(.7*pixel,radius);
        float line=exp2(-1.65*sq(dx/width))*radius/width;
        float tail=smoothstep(-.54,-.28,t)*(1.-smoothstep(-.18,.63,t));
        opacity+=line*tail*(.14+.23*r.z);
    }
    return opacity*smoothstep(.34,1.15,dist)*(1.-smoothstep(6.,11.,dist))
        *smoothstep(0.,.06,min(u,1.-u));
}
#endif

#ifdef LT_TERRAIN
uniform int biome_precipitation;
// Rain impacts only on surfaces receiving unobstructed skylight. Use
// local coordinates to retain sub-centimetre detail far from spawn.
vec3 impacts(vec3 pos,float sky,bool water) {
    float dist=length(pos-cameraOffset());
    float wet=rainStrength*smoothstep(.932,.998,sky);
    if(wet<.003 || biome_precipitation!=1 || dist>(water?22.:11.)) return vec3(0.);
    const float scale=2.25;
    vec2 grid=(pos.xz+mod(cameraPosition.xz,1024.))*scale;
    vec2 home=floor(grid);
    vec2 offset=fract(grid);
    vec3 result=vec3(0.);
    // Ground only needs the four closest cells for the short splash.
    // Water also sums waves crossing in from the other neighbours.
    vec2 start=water?vec2(-1.):floor(offset-.5);
    int count=water?3:2;
    for(int y=0;y<count;y++) for(int x=0;x<count;x++) {
        vec2 stepCell=start+vec2(x,y);
        vec2 cell=mod(home+stepCell,1024.*scale);
        vec3 schedule=dropHash(vec3(cell,31.));
        float cycles=5700.+floor(3900.*schedule.x);
        float clock=frameTimeCounter*(cycles/3600.)+schedule.y;
        vec3 key=vec3(cell,mod(floor(clock),cycles));
        vec3 scatter=dropHash(key);
        vec2 delta=(offset-stepCell-scatter.xy)/scale;
        if(dot(delta,delta)>(water?.195:.0074)) continue;
        vec3 shape=dropHash(key.yzx+vec3(3.7,19.1,43.));
        float age=fract(clock)-.13*shape.z;
        float strength=smoothstep(scatter.z,scatter.z+.16,wet);
        if(strength<=0. || age<=0.) continue;
        float r=length(delta);
        float mass=.36+.64*shape.x;
        float t=age/(.54+.32*mass);
        if(t>=1.) continue;
        vec2 dir=delta/max(.003,r);
        // The broken crown flashes briefly, then collapses into the wake.
        if(t<.32 && r<.086) {
            float a=t/.32;
            float crown=exp2(-sq((r-.043*mass*sqrt(a))/.009));
            float fragment=sin(9.*dot(dir,shape.xy)+shape.z*13.);
            float drift=.061+.016*dot(dir,scatter.xy-.5);
            float spark=exp2(-sq((r-drift*a)/.005))*smoothstep(.52,1.,fragment);
            result.z+=strength*mass*4.*a*(1.-a)*(crown*(.29+.16*fragment)+.74*spark);
        }
        if(water && RAIN_RIPPLES>0.) {
            // A broad leading crest followed by weaker, shorter waves.
            float front=(.18+.19*shape.y)*t*(1.16-.16*t);
            float band=.012+.011*mass+.011*t;
            float d=(r-front)/band;
            if(d>2.5 || d< -5.) continue;
            float wave=sin(d*2.48)*exp2(-sq(d*(d>0.?1.12:.48)));
            float envelope=smoothstep(0.,.10,t)*(1.-t)*(1.-t*t);
            result.xy+=dir*(wave*envelope*strength*mass*.162);
            // A faint broken sky reflection on the outer, upwind crest.
            float rim=max(0.,wave)*(.55+.45*dot(dir,vec2(.8,.6)));
            result.z+=.092*rim*envelope*strength*mass*RAIN_RIPPLES;
        }
    }
    result.xy*=RAIN_RIPPLES*(1.-smoothstep(5.,22.,dist));
    result.z*=1.-smoothstep(4.,11.,dist);
    return result;
}
#endif
#endif
