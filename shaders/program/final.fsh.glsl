#include "/lib/common.glsl"
// Iris parses these symbolic values before native shader compilation.
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA8;
const int colortex2Format = RGBA16F;
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = RGBA16F;
const int colortex7Format = RGBA16F;
const int shadowcolor0Format = RGBA8;
*/
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
/*
const int colortex8Format = RGBA16F;
*/
const float voxelDistance = 48.0;
#endif
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex1ClearColor = vec4(0.0, 0.0, 0.0, 0.0);

uniform sampler2D colortex0;
uniform sampler2D colortex5;
uniform sampler2D colortex6;
uniform sampler2D colortex7;
in vec2 texCoord;
layout(location=0) out vec4 outColor;

float edgeLuma(vec3 color) {
    float l=luminance(color);
    return sqrt(l/(l+1.0));
}
vec3 resolveEdges(vec2 uv) {
    vec3 center=texture(colortex0,uv).rgb;
#if EDGE_AA == 1
    vec2 dx=vec2(1.0/viewWidth,0.0),dy=vec2(0.0,1.0/viewHeight);
    float x=edgeLuma(center);
    float a=edgeLuma(texture(colortex0,uv-dx-dy).rgb);
    float b=edgeLuma(texture(colortex0,uv+dx-dy).rgb);
    float c=edgeLuma(texture(colortex0,uv-dx+dy).rgb);
    float d=edgeLuma(texture(colortex0,uv+dx+dy).rgb);
    float lo=min(x,min(min(a,b),min(c,d)));
    float hi=max(x,max(max(a,b),max(c,d)));
    if(hi-lo<max(0.040,hi*0.115)) return center;
    vec2 tangent=vec2(c+d-a-b,a+c-b-d);
    float norm=min(abs(tangent.x),abs(tangent.y))+max(0.018,(a+b+c+d)*0.035);
    vec2 dir=clamp(tangent/norm,-4.0,4.0)/screenSize();
    vec3 inner=0.5*(texture(colortex0,uv-dir*0.1667).rgb+texture(colortex0,uv+dir*0.1667).rgb);
    vec3 wide=inner*0.5+0.25*(texture(colortex0,uv-dir*0.5).rgb+texture(colortex0,uv+dir*0.5).rgb);
    float wideLuma=edgeLuma(wide);
    return mix(center,(wideLuma<lo || wideLuma>hi)?inner:wide,0.83);
#else
    return center;
#endif
}
vec3 tent(sampler2D src, vec2 uv, float radius) {
    vec2 p=radius/vec2(textureSize(src,0));
    vec3 axis=texture(src,uv+vec2(p.x,0)).rgb+texture(src,uv-vec2(p.x,0)).rgb
             +texture(src,uv+vec2(0,p.y)).rgb+texture(src,uv-vec2(0,p.y)).rgb;
    vec3 corners=texture(src,uv+p).rgb+texture(src,uv-p).rgb+
                 texture(src,uv+vec2(p.x,-p.y)).rgb+texture(src,uv+vec2(-p.x,p.y)).rgb;
    return (texture(src,uv).rgb*4.0+axis*2.0+corners)*(1.0/16.0);
}
vec3 film(vec3 c) {
    // A soft toe and a desaturated shoulder retain the hue of bright emitters.
    float y=luminance(c);
    c=mix(c,vec3(y),0.18*smoothstep(1.45,8.0,y));
    vec3 mapped=(c*(2.26*c+0.11))/(c*(2.18*c+0.67)+0.21);
    float l=luminance(mapped);
    mapped=mix(vec3(l),mapped,COLOR_SATURATION);
    return pow(saturate(mapped),vec3(1.0/2.2));
}
void main() {
    initLight();
    vec3 c=resolveEdges(texCoord);
    vec3 bloom=tent(colortex5,texCoord,0.91)*0.30+tent(colortex6,texCoord,1.12)*0.36
              +tent(colortex7,texCoord,1.24)*0.34;
    float exposure=EXPOSURE;
#ifdef LT_OVERWORLD
    exposure*=mix(1.35,0.92,dayAmount())*mix(1.20,1.0,smoothstep(0.05,0.80,eyeSky()));
#elif defined(LT_NETHER)
    exposure*=.88;
#else
    exposure*=1.12;
#endif
    vec2 ndc=texCoord*2.0-1.0;
    float vignette=1.0-0.086*dot(ndc,ndc);
    vec3 sRGB=film((c+bloom*BLOOM_STRENGTH)*exposure*vignette);
    sRGB+=(dither(gl_FragCoord.xy)-0.5)/255.0;
    outColor=vec4(saturate(sRGB),1.0);
}
