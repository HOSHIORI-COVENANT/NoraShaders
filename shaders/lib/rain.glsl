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

// Local coordinates and radius in screen pixels. Unresolved crystals share
// their coverage between pixels instead of turning into bright single dots.
float snowCrystal(vec2 q,float radius,float tilt) {
    float area=radius*radius*tilt;
    float span=max(1.,.9*sqrt(area));
    float small=(1.-smoothstep(.18,1.25,length(q)/span))*min(1.,area);
    float detail=smoothstep(1.6,4.2,radius*sqrt(tilt));
    if(detail<=0.) return small;

    // Fold into one half of a 60-degree sector, then draw the spine and
    // two pairs of side branches. The filter width follows the pixel footprint.
    q=abs(q/vec2(1.,tilt))/radius;
    if(q.y>.57735027*q.x)
        q=vec2(.5*q.x+.8660254*q.y,abs(.8660254*q.x-.5*q.y));
    float spine=max(q.y-(.135-.055*q.x),q.x-1.);
    float inner=max(abs(.8660254*(q.x-.38)-.5*q.y)-.080,q.y-.32);
    float outer=max(abs(.8660254*(q.x-.65)-.5*q.y)-.065,q.y-.19);
    float edge=min(spine,min(inner,outer));
    float aa=.56/(radius*tilt);
    return mix(small,1.-smoothstep(-aa,aa,edge),detail);
}

// Keep the game's precipitation bounds, but place flakes in world space.
// Snow UVs already scroll and drift, so sampling them would move the whole sheet.
float snowfall(vec3 view) {
    // Preset A overrides only snowfall, preserving the four manual values.
#if SNOW_PRESET == 1
    const int sizePct=185, speedPct=20, swayPct=15;
    const float densityPct=30.0;
#else
    const int sizePct=SNOW_SIZE, speedPct=SNOW_SPEED;
    const int swayPct=SNOW_SWAY;
    const float densityPct=SNOW_DENSITY;
#endif
    vec3 p=playerPosition(view);
    vec2 local=p.xz+fract(cameraPosition.xz);
    vec2 radial=floor(local);
    vec2 cell=mod(radial+floor(mod(cameraPosition.xz,4096.)),4096.);
    vec2 axis=vec2(-radial.y,radial.x)/max(.3,length(radial));
    float x=dot(fract(local)-.5,axis);
    float height=p.y+cameraPosition.y;
    float dist=length(view);
    // One block per metre. Projection supplies the inverse-depth scaling.
    float pixel=max(.00001,2.*abs(view.z)/(viewHeight*abs(gbufferProjection[1][1])));
    const float rowsPerBlock=24.;
    const float jitter=.40;
    const float sizeScale=float(sizePct)*.01;
    const float maxRadius=.004*sizeScale;
    // Leave room for the filter on both sides of each jittered row.
    float bound=min(.5*(1.-jitter)/rowsPerBlock,maxRadius+1.35*pixel);
    float wind=WIND_STRENGTH*dot(axis,vec2(.13,.065));
    vec3 seed=dropHash(vec3(cell,47.));
    // Use tenths of a percent. 10% gives three streams, 100% gives thirty.
    const int densityUnits=int(densityPct*10.);
    const int streamCount=(3*densityUnits+99)/100;
    const float streams=float(3*densityUnits)/100.;
    float nearWeight=1.-smoothstep(3.5,6.,dist);
    float opacity=0.;
    for(int i=0;i<streamCount;i++) {
        if(i==2 && nearWeight<=0.) break;
        // Each seed gives three independent speed/offset pairs via swizzling.
        if(i>0 && i%3==0) seed=dropHash(vec3(cell,47.+12.*float(i)));
        // Wrap the row IDs with Iris's one-hour clock. Each row has its own
        // vertical jitter, kept inside the row so a flake never splits in two.
        // Round to a multiple of six to keep both the row and its distance
        // weight continuous across the one-hour clock wrap at every speed.
        float baseCycles=.5*rowsPerBlock*(1560.+floor(1650.*seed.x));
        float cycles=6.*floor(baseCycles*(float(speedPct)/600.)+.5);
        float row=height*rowsPerBlock+frameTimeCounter*(cycles/3600.)+seed.y;
        float weight=(i<2 && mod(floor(row),6.)==0.) ? 1. : nearWeight;
        seed=seed.yzx;
        if(weight<=0.) continue;
        // Skip rows beyond the maximum jitter before computing their hash.
        float rowOffset=fract(row)-.5;
        if(abs(rowOffset)>.5*jitter+bound*rowsPerBlock) continue;
        // Keep the original twelve streams intact. Shift the cell key for
        // additional groups to avoid losing precision in large row IDs.
        vec2 keyCell=cell+float(i/12)*vec2(541.,1297.);
        vec3 r=dropHash(vec3(keyCell,mod(floor(row),cycles)+float(i%12)*4096.*rowsPerBlock));
        if(float(i+1)>streams && fract(dot(r,vec3(31.,17.,53.)))>=fract(streams)) continue;
        float dy=(rowOffset-jitter*(r.y-.5))/rowsPerBlock;
        if(abs(dy)>bound) continue;
        float phase=2.*PI*(r.y+frameTimeCounter/3600.*floor(380.+320.*r.z));
        float sway=(wind*sin(phase)+.042*sin(2.*phase+6.*r.x))*(float(swayPct)*.01);
        float dx=x-(r.x-.5)*.73-sway;
        if(abs(dx)>bound) continue;

        // Keep the world-space size fixed throughout each flight.
        float angle=PI*r.z+.76*sin(phase+5.*r.x);
        vec2 along=vec2(cos(angle),sin(angle));
        vec2 q=vec2(dot(vec2(dx,dy),along),dot(vec2(dx,dy),vec2(-along.y,along.x)));
        float radius=mix(.0025*sizeScale,maxRadius,r.z);
        float tilt=.56+.44*sq(cos(phase+4.*r.z));
        opacity+=weight*snowCrystal(q/pixel,radius/pixel,tilt)*(.55+.15*r.z);
    }
    return opacity*smoothstep(.24,.55,abs(view.z))*(1.-smoothstep(4.,10.,dist))
        *smoothstep(0.,.06,.5-abs(x));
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
