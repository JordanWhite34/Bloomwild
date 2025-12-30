shader_type spatial;
render_mode world_vertex_coords,cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/reef.gdshaderinc"

void fragment(){
    if(missing(FRAGCOORD.xy))discard;
    if(length(at-lens)<(tier.w>1.5?.877:.387))discard;
    vec4 scan=texture(tissue,chart,-.173);
    if(field.w<3.5 && scan.a<.493)discard;
    if(field.w>11.5 && scan.a<.478)discard;
    vec3 n=FRONT_FACING?NORMAL:-NORMAL;
    vec3 ink,raised,glow;
    float rough,ao;
    reef_tissue(n,VIEW,scan,mat3(VIEW_MATRIX)*sunlight,VERTEX,ink,raised,glow,rough,ao);
    ALBEDO=ink;
    NORMAL=raised;
    AO=ao;
    SPECULAR=.307;
    ROUGHNESS=rough;
    EMISSION=glow;
}
