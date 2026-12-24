#ifndef LT_ATMOSPHERE_GLSL
#define LT_ATMOSPHERE_GLSL
#ifdef LT_DISK_COVERAGE
flat in float visibleSun;
#endif
// Broad sunset color can remain above the ridge. The concentrated glow
// must vanish with the visible disk, also for fog over opaque terrain.
vec3 horizonWithSun(vec3 dir,float exposureToSun) {
    float toward=saturate(dot(dir,sunDir));
    float focus=pow(toward,12.)*exposureToSun;
    toward*=mix(1.,mix(.53,1.,exposureToSun),smoothstep(.62,.98,toward));
    vec3 night=mix(vec3(.011,.026,.066),vec3(.11,.161,.317)+vec3(.245,.073,.045)*pow(toward,6.),dawnBlue());
    vec3 day=vec3(.57,.83,1.12);
    day=mix(day,mix(vec3(.42,.39,.53),vec3(1.45,.68,.33),toward),sunrise());
    day=mix(day,mix(vec3(.374,.19,.274),vec3(1.12,.303,.095),toward),sunset());
    vec3 air=mix(night,day,dayAmount());
    air+=focus*(vec3(.81,.46,.21)*sunrise()+vec3(1.38,.465,.082)*sunset());
    return mix(air,mix(vec3(.01,.02,.04),vec3(.26,.331,.40),dayAmount()),rainStrength*.95);
}
vec3 horizonRadiance(vec3 dir) {
#ifdef LT_DISK_COVERAGE
    return horizonWithSun(dir,visibleSun);
#else
    return horizonWithSun(dir,solarLimb());
#endif
}
// Sparse points in a 3D lattice intersected by the celestial sphere. There
// are no seams at the poles or at edges of projected cube faces.
vec3 ltStarField(vec3 dir) {
    // Align the entire star field to the daily orbit, including /time changes.
    float a=2.*PI*(float(worldTime)/24000.-.75);
    vec3 axis=vec3(0.,-sin(radians(sunPathRotation)),cos(radians(sunPathRotation)));
    dir=dir*cos(a)+cross(axis,dir)*sin(a)+axis*dot(axis,dir)*(1.-cos(a));
    vec3 p = dir * 145.0;
    vec3 cell = floor(p);
    vec2 key = cell.xy + vec2(89.0, 173.0) * cell.z;
    float seed = hash12(key);
    if (seed < 0.86) return vec3(0.0);
    vec3 center = 0.23 + 0.54 * vec3(hash12(key + 37.7), hash12(key + 81.3),
                                     hash12(key + 16.2));
    vec3 offset = fract(p) - center;
    float strength = (seed - 0.86) / 0.14;
    float profile = exp2(-dot(offset, offset) * (103.0 - 63.0 * strength));
    profile*=.92+.08*sin(36.*seed+frameTimeCounter*(2.*PI/3.));
    vec3 tint = mix(vec3(0.65, 0.80, 1.0), vec3(1.0, 0.85, 0.67), center.z);
    return tint * profile * (0.11 + 0.91 * strength * strength);
}

// Shallow basins and a rim, fixed on the lunar surface.
float lunarBasin(vec2 uv,vec2 center,float scale) {
    float r=length(uv-center)/scale;
    return .16*exp(-sq((r-1.)*5.))-.14*(1.-smoothstep(.55,1.,r));
}
vec3 ltLunarDisk(vec3 dir,float radius,float phaseAngle,bool detailed) {
    // Use the orbit normal so the markings stay aligned as the moon crosses the zenith.
    vec3 axis=vec3(0.,-sin(radians(sunPathRotation)),cos(radians(sunPathRotation)));
    vec3 right=unitOr(cross(moonDir,axis),vec3(1,0,0));
    vec3 up=cross(right,moonDir);
    vec2 uv=vec2(dot(dir,right),dot(dir,up))/radius;
    float z=sqrt(max(0.,1.-dot(uv,uv)));
    float light=z*cos(phaseAngle)-uv.x*sin(phaseAngle);
    float rock=.94;
    if(detailed) {
        float fine=valueNoise2D(uv*23.6+2.7)-.5;
        float maria=valueNoise2D(uv*2.8+7.9)+.34*valueNoise2D(uv*6.1)+.15*fine;
        rock+=.15*fine-.41*smoothstep(.49,.84,maria);
        rock+=lunarBasin(uv,vec2(.33,-.49),.129)+lunarBasin(uv,vec2(-.58,.23),.18)
             +lunarBasin(uv,vec2(-.21,-.61),.086)+lunarBasin(uv,vec2(.53,.21),.074);
    }
    float lit=smoothstep(-.012,.09,light)*(.56+.44*sqrt(max(light,0.)));
    // Earthshine keeps the unlit hemisphere visible even at new moon.
    vec3 dark=vec3(.024,.043,.084)*(1.+.52*pow5(1.-z));
    return rock*(dark+vec3(1.14,1.34,1.57)*lit);
}

#if CLOUD_QUALITY > 0
float cloudMass(vec3 p,bool fine) {
    float m=.52*noise3D(p);
    p=tumble*p*2.04+4.8;
    m+=.265*noise3D(p);
    p=tumble*p*2.13-9.51;
    m+=.13*noise3D(p);
    if(!fine) return m+.0425;
    p=tumble*p*2.08+2.71;
    m+=.062*noise3D(p)+.023*noise3D(tumble*p*2.33+7.15);
    return m;
}
vec3 ltCloudDeck(vec3 sky,float exposureToSun,vec3 dir,bool detailed) {
    // The view ray meets a curved shell. March along its thickness instead
    // of stretching a horizontal texture across the skyline.
    float h=max(185.,690.-cameraPosition.y);
    float secant=2./(dir.y+sqrt(dir.y*dir.y+.17));
    // Two co-moving scales change cloud shape, not just screen position.
    float theta=frameTimeCounter*CLOUD_SPEED*(2.*PI/3600.);
    vec3 wind=vec3(sin(theta*4.)*2.45,cos(theta*10.)*.43,cos(theta*4.)*2.45);
    vec3 shear=vec3(sin(theta*12.),.42*sin(theta*24.),cos(theta*12.));
    vec3 center=vec3(cameraPosition.x,0.,cameraPosition.z)*.00173+wind+vec3(4.4,9.9,27.3);
    center+=dir*(h*.00173*secant);
    float broad=noise3D(center*.67+4.4+.31*shear);
    center+=.49*vec3(broad,noise3D(center+7.8+.35*shear),noise3D(center-2.48-.27*shear));
    float cover=.234*rainStrength+.23*(broad-.5)-.037+.055*sin(theta*18.);
    // Independent high-frequency erosion breaks up the rim without
    // smearing it into parallel stripes near the horizon.
    if(detailed) {
        vec3 cut=tumble*center*16.2+1.5*shear;
        float edge=.55*noise3D(cut)+.3*noise3D(tumble*cut*2.1)+.15*noise3D(cut*4.6);
        cover+=(edge-.5)*.118;
    }
    vec3 key=sunDir.y>-.11?sunDir:moonDir;
    float mu=saturate(dot(dir,key));
    float forward=.33*pow(mu,8.)+.85*pow(mu,48.);
    if(sunDir.y>-.11) forward*=exposureToSun;
    vec3 fill=mix(vec3(.009,.019,.044),vec3(.356,.438,.566),dayAmount());
    fill=mix(fill,vec3(.091,.103,.19),dawnBlue()*.72);
    fill=mix(fill,vec3(.30,.225,.263),sunrise()*.92);
    fill=mix(fill,vec3(.224,.103,.11),sunset()*.95);
    fill*=1.-.57*rainStrength;
    vec3 keyColor=sunlightColor()*.37+vec3(.011,.023,.047)*(1.-dayAmount());
    keyColor+=vec3(.29,.105,.05)*dawnBlue()*sq(mu)*(1.-rainStrength);
    float veil=smoothstep(.005,.19,dir.y);
    float alpha=0.;
    vec3 sum=vec3(0.);
#if CLOUD_QUALITY == 3
    const int count=8;
#elif CLOUD_QUALITY == 2
    const int count=5;
#else
    const int count=2;
#endif
    int layers=detailed?count:1;
    for(int i=0;i<layers;++i) {
        float z=(float(i)+.5)/float(layers);
        vec3 p=center+(z-.5)*(.31*dir*min(2.8,secant)+vec3(.04,.25,.0));
        float shape=cloudMass(p,detailed)+cover-.44*sq(z-.45);
        float density=smoothstep(.40,.70,shape);
        if(density<.001) continue;
        float shade=cloudMass(p+key*.33,false)+cover-.39*sq(z+.49*key.y-.45);
        float light=exp(-2.82*smoothstep(.38,.74,shade)-.84*density*(1.-z));
        vec3 layer=fill*(.72+.60*z)+keyColor*(.105+light*(.89+forward));
        float absorbed=(1.-alpha)*(1.-exp(-(3.74+rainStrength*2.)*density/float(layers)));
        sum+=layer*absorbed;
        alpha+=absorbed;
    }
    // Diffuse edges and retain some forward scatter through thin cloud.
    // Forward scattering through the night cloud deck preserves the
    // moon's outline through haze. Storm clouds still obscure it.
    float scatter=.23*(1.-rainStrength)*smoothstep(.972,.999,dot(dir,moonDir));
    return mix(sky,sky*(1.-alpha)+sum,veil*(.97-scatter));
}
#endif
vec3 atmosphereRadiance(vec3 dir, bool detailed,float beam) {
#ifdef LT_DISK_COVERAGE
    float exposureToSun=visibleSun;
#else
    float exposureToSun=beam*solarLimb();
#endif
    vec3 horizon=horizonWithSun(dir,exposureToSun);
    if (dir.y < -0.02) return horizon;
    float altitude = max(dir.y, 0.0);
    float mu = dot(dir, sunDir);
    float day = dayAmount();
    float dusk = sunset();
    float rain = rainStrength;
    float clearAir = 1.0 - rain;
    vec3 zenith = mix(vec3(0.0020, 0.0055, 0.018), vec3(0.052, 0.201, 0.52), day);
    zenith *= 0.86 + 0.19 * mu * mu;
    zenith=mix(zenith,vec3(.019,.043,.126),dawnBlue()*.87);
    zenith=mix(zenith,vec3(.095,.158,.317),sunrise()*.89);
    zenith=mix(zenith,vec3(.076,.044,.145),dusk*.93);
    zenith = mix(zenith, horizon * 0.59, rain);
    float haze = exp2(-5.22 * pow(altitude, 0.90));
    vec3 sky = mix(zenith, horizon, haze);
    float solarRadius = length(dir - sunDir);
    float lunarRadius = length(dir - moonDir);
    float phaseAngle = 0.0;
#ifdef LT_MOON_PHASE
    phaseAngle = float(moonPhase) * (0.25 * PI);
#endif
    float night = 1.0 - smoothstep(-0.23, -0.035, sunDir.y);
    float moon=smoothstep(-.04,.095,moonDir.y)*(1.-smoothstep(-.09,.08,sunDir.y));
    float lunarLight=(.5+.5*cos(phaseAngle))*moon;
    float size=MOON_SIZE*bodyRadius(moonDir.y);
    float edge=max(.00015,.78/max(viewHeight,240.));
    float silhouette=1.-smoothstep(size-edge,size+edge,lunarRadius);
    if (detailed && night > 0.001 && dir.y > 0.018) {
        sky += ltStarField(dir) * night * clearAir * clearAir
             * smoothstep(0.018, 0.31, dir.y) * (1.0 - 0.48 * lunarLight);
    }
    float limb = smoothstep(-0.003, 0.003, dir.y);
    float radius=bodyRadius(sunDir.y);
    if(!detailed) radius*=.48;
    float disk=1.-smoothstep(radius*.94,radius*1.05,solarRadius);
    // A broad forward lobe and a narrow aureole keep the disk distinct.
    float forward = 0.115 / (1.0 + 28.0 * solarRadius * solarRadius)
                  + 0.67 / (1.0 + 340.0 * solarRadius * solarRadius);
    vec3 solar=sunlightColor()+vec3(1.2,.43,.11)*twilight()*smoothstep(-.12,.012,sunDir.y)*(1.-rain);
    // Per-pixel sky depth already clips the disk. Only its scattered
    // radiance is proportional to the fraction seen above the ridge.
    sky+=solar*(forward*exposureToSun+beam*disk*(detailed?5.3:.82)*clearAir)*limb;
    float halo=1./(1.+115.*lunarRadius*lunarRadius);
    sky+=vec3(.061,.103,.183)*lunarLight*clearAir*limb*halo;
    if(silhouette>0. && moon>0.) {
        vec3 surface=ltLunarDisk(dir,size,phaseAngle,detailed);
        sky=mix(sky,surface,moon*limb*silhouette*clearAir);
    }
#if CLOUD_QUALITY > 0
    if (dir.y > 0.003) sky = ltCloudDeck(sky, exposureToSun, dir, detailed);
#endif
    return sky;
}
vec3 skyRadiance(vec3 dir,bool detailed) {
    return atmosphereRadiance(dir,detailed,1.);
}

#endif
