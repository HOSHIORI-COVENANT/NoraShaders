uniform sampler2D colortex8;
vec4 lightSlice(vec2 p,int layer) {
    vec2 tile=vec2(layer%8,layer/8);
    return textureLod(colortex8,(tile*64.+clamp(p,vec2(.5),vec2(63.5)))/vec2(512,256),0.);
}
vec4 worldLamps(vec3 pos,out float coverage) {
    vec3 cell=pos+fract(cameraPosition)+vec3(32,16,32);
    vec3 edge=min(cell,vec3(64,32,64)-cell);
    coverage=smoothstep(1.,7.,min(edge.x,min(edge.y,edge.z)));
    if(coverage<=0.)return vec4(0.);
    int y=int(floor(cell.y-.5));
    return mix(lightSlice(cell.xz,y),lightSlice(cell.xz,y+1),fract(cell.y-.5));
}
