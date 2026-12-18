#ifndef LT_RAYS
#define LT_RAYS
#include "/lib/shadows.glsl"
#include "/lib/sky.glsl"

uniform sampler2D depthtex1;
#ifdef LT_WATER
uniform sampler2D colortex4;
#define LT_OPAQUE colortex4
#else
uniform sampler2D colortex0;
#define LT_OPAQUE colortex0
#endif

float edgeConfidence(vec2 uv) {
    vec2 edge = min(uv,1.0-uv);
    return smoothstep(0.005,0.068,min(edge.x,edge.y));
}
float sceneZ(vec2 uv) {
    float depth = texelFetch(depthtex1,ivec2(uv*screenSize()),0).r;
    if (depth >= 1.0) return 1e6;
    return -viewPosition(uv,depth).z;
}
// March along the projected line. Interpolate reciprocal w, since view depth
// is not affine in screen space. A sign change brackets the first crossing.
vec4 screenRay(vec3 origin, vec3 dir, float jitter) {
#if REFLECTION_STEPS > 0
    vec3 O = (gbufferModelView*vec4(origin,1.0)).xyz;
    vec3 D = mat3(gbufferModelView)*dir;
    if (O.z > -0.09) return vec4(0);
    float span = min(144.0,far);
    if (D.z>0.0) span = min(span,(-0.065-O.z)/D.z);
    vec4 a = gbufferProjection*vec4(O,1.0);
    vec4 b = gbufferProjection*vec4(O+D*span,1.0);
    vec2 start = 0.5+0.5*a.xy/a.w;
    vec2 delta = 0.5+0.5*b.xy/b.w-start;
    vec2 limit = (mix(vec2(0.001),vec2(0.999),step(vec2(0),delta))-start)
               /(sign(delta)*max(abs(delta),vec2(1e-7))+vec2(1e-10));
    if (abs(delta.x)<1e-6) limit.x=1.0;
    if (abs(delta.y)<1e-6) limit.y=1.0;
    float endT = clamp(min(limit.x,limit.y),0.0,1.0);
    float pixels = length(delta*screenSize());
    if (endT*pixels<2.0) return vec4(0);
    float first = 1.35/pixels;
    float prevT = 0.0;
    bool inFront = false;
    for (int i=0;i<REFLECTION_STEPS;++i) {
        float f = (float(i)+0.45+0.55*jitter)/float(REFLECTION_STEPS);
        float t = mix(first,endT,f*(0.36+0.64*f));
        vec2 uv = start+t*delta;
        if (any(lessThanEqual(uv,vec2(0))) || any(greaterThanEqual(uv,vec2(1)))) break;
        float rayZ = 1.0/mix(1.0/a.w,1.0/b.w,t);
        float z = sceneZ(uv);
        float gap = rayZ-z;
        if (gap>=0.0 && inFront) {
            float lo=prevT, hi=t;
            for (int j=0;j<7;++j) {
                float mid=0.5*(lo+hi);
                float zMid=1.0/mix(1.0/a.w,1.0/b.w,mid);
                if (zMid<sceneZ(start+delta*mid)) lo=mid;
                else hi=mid;
            }
            uv = start+delta*hi;
            float hitZ=1.0/mix(1.0/a.w,1.0/b.w,hi);
            float error=abs(hitZ-sceneZ(uv));
            // On an almost edge-on surface a one-pixel move can cover
            // several blocks of view depth. Inspect both sides of the bracket.
            vec2 otherUV=start+delta*lo;
            float otherError=abs(hitZ-sceneZ(otherUV));
            if (otherError<error) { uv=otherUV; error=otherError; }
            float thickness=0.22+min(3.5,0.0012*hitZ*hitZ);
            float confidence = edgeConfidence(uv)*(1.0-smoothstep(thickness*0.5,thickness,error))
                             * smoothstep(1.5,4.5,hi*pixels);
            if (confidence>0.01) {
                // A bilinear sample at a leaf silhouette blends with the
                // sky behind it. Fetch the visible surface at the hit pixel.
                vec3 c=texelFetch(LT_OPAQUE,ivec2(uv*screenSize()),0).rgb;
                return vec4(min(c,vec3(12.0)),confidence);
            }
        }
        inFront = gap < 0.0;
        prevT=t;
    }
#endif
    return vec4(0);
}

// A second orthographic ray uses sun-visible geometry, including surfaces
// outside the camera frustum. Reject rays that start behind an occluder.
vec4 lightSpaceRay(vec3 origin,vec3 dir,float jitter) {
#if SHADOW_RAY_STEPS > 0 && REFLECTION_STEPS > 0 && !defined(LT_NETHER)
    vec3 o = shadowClip(origin);
    vec3 d = shadowRay(dir);
    float zScale = shadowZScale();
    float lastT = 0.0;
    bool clear = false;
    float range = min(62.0,shadowDistance*0.52);
    for(int i=0;i<SHADOW_RAY_STEPS;++i) {
        float f=(float(i)+0.75+0.25*jitter)/float(SHADOW_RAY_STEPS);
        float t = 0.13+range*f*f;
        vec3 q=shadowUV(o+d*t);
        if (mapCoverage(q)<0.01) break;
        float delta=(q.z-casterDepth(q.xy))/zScale;
        if(delta>0.04 && clear) {
            float lo=lastT,hi=t;
            for(int k=0;k<5;++k) {
                float mid=0.5*(lo+hi);
                vec3 p=shadowUV(o+d*mid);
                if(p.z>casterDepth(p.xy)) hi=mid;
                else lo=mid;
            }
            q=shadowUV(o+d*hi);
            float mismatch=abs(q.z-casterDepth(q.xy))/zScale;
            float reliability=(1.0-smoothstep(0.16,0.65,mismatch))*mapCoverage(q)
                             * (1.0-smoothstep(0.65*range,range,hi))*smoothstep(0.26,0.9,hi);
            if (reliability < 0.02) break;
            vec4 cache=textureLod(shadowcolor0,q.xy,0.0);
            vec3 irradiance=skylightColor()*0.68+directLight()*min(1.0,cache.a/0.88)/PI;
            if (cache.a>0.95) irradiance=vec3(1.03*LAMP_POWER);
            return vec4(toLinear(cache.rgb)*irradiance,0.88*reliability);
        }
        if (delta>0.15) break;
        clear = delta < -0.02;
        lastT=t;
    }
#endif
    return vec4(0);
}

// Reflections have no fullscreen disk coverage varying. Check the distant
// skyline from the receiver and reuse the result for specular water light.
float projectedSun(vec3 pos,vec3 dir) {
#ifdef LT_OVERWORLD
    if(!solarShadow() || sunDir.y<=0.) return 0.;
    float facing=smoothstep(.74,.96,dot(dir,sunDir))*(1.-smoothstep(.34,.46,sunDir.y));
    if(facing<=0.) return 1.;
    vec4 clip=gbufferProjection*(gbufferModelView*vec4(pos+sunDir*far,1.));
    if(clip.w<=.01) return 1.;
    vec2 center=.5+.5*clip.xy/clip.w;
    vec2 radius=.45*bodyRadius(sunDir.y)*vec2(gbufferProjection[0].x,gbufferProjection[1].y);
    float surfaceZ=-(gbufferModelView*vec4(pos,1.)).z;
    float blocked=0.;
    for(int j=-3;j<=3;j++) {
        vec2 uv=center+radius*vec2(.31*sin(2.4*float(j)),float(j)/3.);
        float z=textureLod(depthtex1,clamp(uv,0.,1.),0.).r;
        if(z<1. && -viewPosition(uv,z).z>surfaceZ+.12)
            blocked+=edgeConfidence(uv);
    }
    return saturate(1.-facing*blocked/7.);
#else
    return 1.;
#endif
}
vec3 reflectedScene(vec3 pos, vec3 N, vec3 dir, float skyLight,float opening) {
    float jitter = 0.5+0.12*(dither(gl_FragCoord.xy)-0.5);
    vec3 origin=pos+N*clamp(length(pos)*0.0009,0.045,0.14);
    vec4 hit=screenRay(origin,dir,jitter);
    if (hit.a>0.995) return hit.rgb;
    vec4 second=lightSpaceRay(origin,dir,jitter);
#ifdef LT_OVERWORLD
    // Apply visibility to the solar lobe alone. Removing diffuse skylight
    // would paint a sharp, dark copy of the ridge over the whole lake.
    float beam=opening*smoothstep(.0,.035,sunDir.y);
    float facing=smoothstep(.93,.985,dot(dir,sunDir));
    if(facing>0. && beam>0.)
        beam*=mix(1.,sunVisibility(pos,N,skyLight,gl_FragCoord.xy),facing);
    vec3 env=atmosphereRadiance(dir,false,beam);
    float openSky = smoothstep(0.22,0.96,skyLight)*smoothstep(-0.20,0.066,dir.y);
    env = mix(vec3(0.009,0.013,0.019)+0.028*skylightColor(),env,openSky);
#else
    vec3 env=skyRadiance(dir,false);
#endif
    return mix(mix(env,second.rgb,second.a),hit.rgb,hit.a);
}
vec3 reflectedScene(vec3 pos,vec3 N,vec3 dir,float skyLight) {
    return reflectedScene(pos,N,dir,skyLight,projectedSun(pos,dir));
}
#endif
