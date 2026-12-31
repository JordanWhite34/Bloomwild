shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,diffuse_burley,specular_disabled;
#include "res://shaders/canopy.gdshaderinc"
// Photographs of the smallest tree meshes. See tests/bake_woodline.gd.
uniform sampler2D sheet : filter_linear_mipmap,repeat_disable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform float forms=6.;
uniform vec2 center;
uniform float extent=321.;
uniform float night=0.;
varying flat vec2 cell;
varying flat vec3 tint;
varying vec2 card;
varying vec3 p;
void vertex(){
    vec3 at=MODEL_MATRIX[3].xyz;
    vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
    vec2 gap=at.xz-center;
    vec3 aim=CAMERA_POSITION_WORLD-at;
    vec2 facing=normalize(aim.xz+vec2(.0001,.0));
    float turn=INSTANCE_CUSTOM.y;
    float side=step(.5,fract(turn*2.));
    float mirror=turn<.5?1.:-1.;
    float keep=step(extent*extent,dot(gap,gap));
    vec3 right=vec3(facing.y,.0,-facing.x);
    card=vec2(VERTEX.x,VERTEX.y);
    p=at+(right*VERTEX.x*size.x+vec3(.0,VERTEX.y*size.y,.0))*keep;
    VERTEX=(VIEW_MATRIX*vec4(p,1.)).xyz;
    cell=vec2(INSTANCE_CUSTOM.x,side);
    UV=vec2(card.x*mirror+.5,1.-card.y);
    // A rounded crown catches light from above and from its own side.
    vec3 round_normal=normalize(vec3(facing.x,.0,facing.y)*.62+right*card.x*1.7+vec3(.0,.38+.5*card.y,.0));
    NORMAL=normalize((VIEW_MATRIX*vec4(round_normal,.0)).xyz);
    // Match the seasonal colour of the same root in botany.gdshader.
    float exposure=sin(.34*at.x-.197*at.z+sin(at.x*.081)*2.76);
    float cast=sin(.137*at.z-.318*at.y);
    tint=vec3(1.+(.108*exposure+.093*cast)*.637,1.+.049*cast,1.-(.137*exposure+.077*cast)*.637);
}
void fragment(){
    vec2 grid=vec2(forms,2.);
    vec2 pixels=vec2(textureSize(sheet,0));
    vec2 uv=clamp(UV,vec2(.004),vec2(.996));
    vec2 st=(cell+uv)/grid;
    float lod=clamp(log2(max(length(dFdx(UV)*pixels/grid),length(dFdy(UV)*pixels/grid))),.0,5.);
    vec4 leaf=textureLod(sheet,st,lod);
    // Small mips average away thin tops. Lower the cut to keep the mass.
    if(leaf.a<mix(.46,.27,smoothstep(.0,3.5,lod)))discard;
    vec3 c=pow(leaf.rgb,vec3(2.2))*tint;
    float cloud=bw_shade(grain,p);
    c*=1.24;
    ALBEDO=bw_fill(c,cloud);
    ROUGHNESS=.93;
    AO=(.86+.14*card.y)*(1.-.396*cloud);
    AO_LIGHT_AFFECT=.17+.716*cloud;
    EMISSION=c*(vec3(.131,.112,.076)*(1.-.73*night)*(1.-.396*cloud)+.018);
}
