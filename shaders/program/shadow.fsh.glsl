#include "/lib/emitters.glsl"
uniform sampler2D gtexture;
uniform float alphaTestRef;
in vec2 atlasUV;
in vec2 lampCoord;
in vec4 tint;
in float incidence;
flat in int material;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 caster;
void main() {
    vec4 albedo = texture(gtexture,atlasUV)*tint;
    if (material == 100 || material == 107 || albedo.a < max(0.12,alphaTestRef)) discard;
    // Shadow-space reflection cache. Reserve the top code for emissive blocks.
    float mask=isLamp(material) ? 1. : 0.;
    if(material==122 || material==lantern || material==iceCrystal)
        mask=lampMask(pow(max(albedo.rgb,vec3(0.)),vec3(2.2)),material,lampCoord);
    float energy=mix(.88*incidence,1.,material==101?0.:mask);
    caster=vec4(mix(albedo.rgb,lampHue(material),.5*mask),energy);
}
