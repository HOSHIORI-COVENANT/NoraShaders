#ifndef LT_SHADOWS
#define LT_SHADOWS
#include "/lib/warp.glsl"
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform sampler2D shadowtex0;
uniform sampler2D shadowcolor0;

vec3 shadowClip(vec3 playerPos) {
#ifdef LT_END
    return stellarClip(playerPos);
#else
    return (shadowProjection*shadowModelView*vec4(playerPos,1.0)).xyz;
#endif
}
vec3 shadowRay(vec3 dir) {
#ifdef LT_END
    return stellarClip(dir);
#else
    return mat3(shadowProjection)*mat3(shadowModelView)*dir;
#endif
}
float shadowZScale() {
#ifdef LT_END
    return .5/256.;
#else
    return max(1e-6,.5*abs(shadowProjection[2].z));
#endif
}
float mapCoverage(vec3 q) {
    vec3 bd = abs(q*2.0-1.0);
    return 1.0-smoothstep(0.946,0.998,max(max(bd.x,bd.y),bd.z));
}
float casterDepth(vec2 uv) {
    ivec2 size = textureSize(shadowtex0,0);
    return texelFetch(shadowtex0, clamp(ivec2(uv*vec2(size)),ivec2(0),size-1),0).r;
}
float shaftVisibility(vec3 clip, float outside) {
    vec3 uv = shadowUV(clip);
    float fade = mapCoverage(uv);
    if (fade < 0.001) return outside;
    return mix(outside,step(uv.z-0.000025,casterDepth(uv.xy)),fade);
}
float sunVisibility(vec3 pos,vec3 normal,float skyLight,vec2 pixel) {
#ifdef LT_NETHER
    return 0.0;
#else
    float approx = smoothstep(0.78,0.985,skyLight);
#ifdef LT_OVERWORLD
    // A high sky lightmap value alone does not mean that a low sun
    // clears the horizon. Use a conservative fallback beyond the map.
    approx*=mix(.14,1.,smoothstep(.025,.34,abs(lightDir.y)));
#endif
    float distFade = smoothstep(0.74,0.98,length(pos)/shadowDistance);
    if (distFade > 0.999 || skyLight < 0.018) return approx;
    vec3 sc = shadowClip(pos);
    float warp = shadowWarp(sc.xy);
    float texel = 1.0/float(shadowMapResolution);
    float worldTexel = 2.0*shadowDistance*texel*warp;
    float cosL = saturate(dot(normal,lightDir));
    float slope = sqrt(max(0.0,1.0-cosL*cosL));
    float dz = shadowZScale();
    vec3 bias = normal*(worldTexel*(0.38+1.2*slope)+0.012) + lightDir*0.012;
    vec3 q = shadowUV(shadowClip(pos+bias));
    float coverage = (1.0-distFade)*mapCoverage(q);
    if (coverage <= 0.0) return approx;

    float angle = 2.0*PI*dither(pixel);
    vec2 axis = vec2(cos(angle),sin(angle));
    const mat2 turn = mat2(-0.737369,0.675490,-0.675490,-0.737369);
    float width = 1.15;
#if SHADOW_SAMPLES >= 8
    float sum = 0.0;
    float blockers = 0.0;
    for (int j=0;j<5;++j) {
        float delta = q.z-casterDepth(q.xy+axis*(texel*(0.75+float(j)*0.83)));
        if (delta>max(dz*worldTexel*3.0,0.00002)) {
            sum += delta;
            blockers += 1.0;
        }
        axis = turn*axis;
    }
    float separation = sum/max(dz*blockers,1e-6);
    width += min(3.8,separation*0.012/max(worldTexel,0.01));
#endif
    float lit = 0.0;
    for (int i=0;i<SHADOW_SAMPLES;++i) {
        float r = sqrt((float(i)+0.5)/float(SHADOW_SAMPLES))*width;
        float depth = casterDepth(q.xy+axis*(texel*r));
        lit += step(q.z-(0.000008+dz*worldTexel*slope*max(0.0,r-1.0)),depth);
        axis = turn*axis;
    }
    return mix(approx,lit/float(SHADOW_SAMPLES),coverage)*smoothstep(0.02,0.38,skyLight);
#endif
}
#endif
