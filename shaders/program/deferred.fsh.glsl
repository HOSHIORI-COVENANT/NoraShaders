#include "/lib/common.glsl"
#include "/lib/sky.glsl"

in vec2 texCoord;
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#include "/lib/field.glsl"
#endif
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D depthtex1;
#ifdef LT_END
// Iris saves depthtex2 before drawing the first-person hand and held item.
// The player model already casts a shadow through the stellar shadow map.
uniform sampler2D depthtex2;
#endif
uniform sampler2D colortex2;
uniform sampler2D colortex3;
const bool colortex2MipmapEnabled = true;
// RGB stores unit-sum chromaticity, alpha stores the first distance moment.
// Filter both together to infer local hue without adding a second light source.
vec3 lightTint(vec3 c,vec3 P,vec3 lampRGB) {
    if(max(lampRGB.r,max(lampRGB.g,lampRGB.b))<1e-6) return c;
    vec3 base=lampBase();
    vec3 response=lampRGB/base;
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
    float coverage;
    vec4 field=worldLamps(playerPosition(P),coverage);
    vec3 chroma=field.rgb/max(.0001,field.a);
    // Match the screen-space path: zero spill leaves base lighting intact.
    vec3 target=mix(base,chroma*1.11,COLOR_SPILL);
    float weight=smoothstep(.0001,.18,field.a);
    vec3 nearby=mix(base,target,weight);
    if(coverage>=.999 && field.a>.0001)
        return max(vec3(0),c+response*(nearby-base));
#endif
    // Use visible emitters outside the volume or when image stores are unavailable.
    float d=length(P);
    float radius=clamp(.5*viewHeight*gbufferProjection[1].y/max(-P.z,.5),1.,.36*viewHeight);
    vec3 acc=vec3(0.);
    for(int i=0;i<3;++i) {
        float px=radius*(.66*exp2(float(i)));
        float lod=max(0.,log2(px));
        vec2 ofs=vec2(.37*px)/screenSize();
        vec4 t=textureLod(colortex2,texCoord+ofs,lod)+textureLod(colortex2,texCoord-ofs,lod)
             +textureLod(colortex2,texCoord+vec2(ofs.x,-ofs.y),lod)
             +textureLod(colortex2,texCoord+vec2(-ofs.x,ofs.y),lod);
        float weight=dot(t.rgb,vec3(1.));
        if(weight>1e-5) {
            float dz=abs(t.a/weight-d);
            acc+=t.rgb*(1.-smoothstep(1.,5.4,dz))/(.20+weight);
        }
    }
    float sum=dot(acc,vec3(1.));
    vec3 hue=acc/max(.001,max(acc.r,max(acc.g,acc.b)));
    float influence=COLOR_SPILL*sum/(sum+.127);
    vec3 tint=mix(base,1.08*hue,influence);
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
    if(field.a>.0001) tint=mix(tint,nearby,coverage);
#endif
    return max(vec3(0),c+response*(tint-base));
}
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 litColor;

float occluderDepth(ivec2 pixel) {
#ifdef LT_END
    return texelFetch(depthtex2,pixel,0).r;
#else
    return texelFetch(depthtex1,pixel,0).r;
#endif
}

// Cosine-weighted directional occlusion and a one-bounce estimate using
// nearby visible receiver/emitter pairs. Work in view space throughout.
vec3 contactLighting(vec3 c,vec3 P,vec3 N,bool matte) {
#if AO_SAMPLES > 0
    float radius=mix(0.78,2.35,smoothstep(1.0,30.0,-P.z));
    float pixels=min(0.115,0.5*gbufferProjection[1].y*radius/max(-P.z,0.10));
    float spin=dither(gl_FragCoord.xy)*2.0*PI;
    vec2 axis=vec2(cos(spin),sin(spin));
    float occlusion=0.0;
    vec3 bounce=vec3(0);
    for(int i=0;i<AO_SAMPLES;++i) {
        float t=(float(i)+0.65)/float(AO_SAMPLES);
        vec2 offset=axis*(pixels*t*t+1.35/viewHeight)*vec2(viewHeight/viewWidth,1.0);
        axis=mat2(-0.737369,0.675490,-0.675490,-0.737369)*axis;
        ivec2 q=ivec2((texCoord+offset)*screenSize());
        if(any(lessThan(q,ivec2(0))) || any(greaterThanEqual(q,ivec2(screenSize())))) continue;
        float z=occluderDepth(q);
        if(z>=1.0) continue;
        vec3 Q=viewPosition((vec2(q)+0.5)/screenSize(),z);
        vec3 delta=Q-P;
        float dist=length(delta);
        if (dist<0.012 || dist>radius) continue;
        vec3 toward=delta/dist;
        float weight=max(0.0,dot(N,toward)-0.065)*(1.0-dist/radius);
        occlusion+=weight;
#ifdef LT_END
        // Behind the hand the world depth is valid, but its colour is hidden.
        if(z!=texelFetch(depthtex1,q,0).r) continue;
#endif
        vec4 other=texelFetch(colortex1,q,0);
        vec3 emitter=mat3(gbufferModelView)*decodeNormal(other.xy);
        float cosine=saturate(dot(-toward,emitter));
        vec3 incoming=texelFetch(colortex0,q,0).rgb;
        bounce+=weight*cosine*min(incoming,vec3(2.8));
    }
    occlusion=saturate(occlusion*1.82/float(AO_SAMPLES));
    bounce*=1.38*INDIRECT_LIGHT/float(AO_SAMPLES);
    // Additive bounce produces a moving veil on nearly black surfaces.
    return c*(1.0-0.66*occlusion)+bounce*((matte?0.:.09)+min(c,vec3(0.64)));
#else
    return c;
#endif
}

// March toward the actual light, testing the camera-visible surface at
// each projected point. Offscreen blockers remain the shadow map's job.
float keyOcclusion(vec3 P,vec3 N) {
#ifdef LT_NETHER
    return 0.;
#else
    vec3 L=mat3(gbufferModelView)*lightDir;
#ifdef LT_END
    const int steps=10;
    float reach=18.;
    float strength=.66;
#else
    if(!solarShadow() || sunDir.y<=0. || sunDir.y>.41 || visibleSun>.995) return 0.;
    const int steps=14;
    float reach=min(far,320.);
    float strength=1.-visibleSun;
#endif
    vec3 start=P+N*max(.046,-P.z*.0008);
    vec4 O=gbufferProjection*vec4(start,1.);
    vec4 D=gbufferProjection*vec4(L,0.);
    float prev=0.;
    for(int j=1;j<=steps;j++) {
        float t=reach*sq(float(j)/float(steps));
        vec4 q=O+D*t;
        if(q.w<.08) break;
        vec2 uv=.5+.5*q.xy/q.w;
        vec2 edge=min(uv,1.-uv);
        float margin=min(edge.x,edge.y);
        if(margin<=0.) break;
        float z=occluderDepth(ivec2(uv*screenSize()));
        float separation=q.w+viewPosition(uv,z).z;
        float thickness=.35+abs(L.z)*(t-prev)*1.18;
        if(z<1. && separation>max(.028,.001*q.w) && separation<thickness)
            return strength*smoothstep(.0,.035,margin);
        prev=t;
    }
    return 0.;
#endif
}
void main() {
    initLight();
    ivec2 pixel=ivec2(gl_FragCoord.xy);
    vec4 base=texelFetch(colortex0,pixel,0);
    float depth=texelFetch(depthtex1,pixel,0).r;
#ifdef LT_END
    // The hand writes colour and depth but leaves the world material underneath.
    if(depth!=occluderDepth(pixel)) {
        litColor=vec4(base.rgb,1.);
        return;
    }
#endif
    vec3 P=viewPosition(texCoord,depth);
    if(depth>=1.0) {
        vec3 sky=skyRadiance(normalize(worldDirection(P)),true);
        litColor=vec4(base.rgb+sky*(1.0-saturate(base.a)),1.0);
        return;
    }
    vec4 g=texelFetch(colortex1,pixel,0);
    vec3 N=mat3(gbufferModelView)*decodeNormal(g.xy);
#ifdef LT_END
    bool matte=endObsidian(g.a);
#else
    const bool matte=false;
#endif
    // Reconstruct from the final blended colour, never the white underlay.
    // Capture before direct-light occlusion so it cannot dim lamp energy.
    vec4 receiver=texelFetch(colortex3,pixel,0);
    vec3 lampRGB=base.rgb*receiver.rgb;
    float key=receiver.a;
    if(!matte && key>.008 && g.a>.05 && -P.z>.25) base.rgb*=1.-key*keyOcclusion(P,N);
    vec3 c=lightTint(base.rgb,P,lampRGB);
    if(g.a>0.05 && -P.z>0.25) c=contactLighting(c,P,N,matte);
    litColor=vec4(c,1.0);
}
