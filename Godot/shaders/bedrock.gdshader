shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/canopy.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D strata_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool detail=true;
uniform float rain=0.;
varying vec3 point;
varying vec3 up;

void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    up=MODEL_NORMAL_MATRIX*NORMAL;
}

#include "res://shaders/facies.gdshaderinc"
void fragment(){
    vec3 p=point;
    float cloud=bw_shade(grain,p);
    float close=1.-smoothstep(17.,46.,length(VERTEX));
    vec3 tint=mix(vec3(.228,.253,.269),vec3(.426,.393,.342),COLOR.g);
    tint*=.714+.373*UV2.y;
    vec3 base;
    vec3 normal;
    float rough,spec,shade;
    bw_rock(p,normalize(up),tint,COLOR.r,COLOR.b,COLOR.a,COLOR.g-.5,
            detail,close,rain,base,normal,rough,spec,shade);
    NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
    ALBEDO=bw_fill(pow(base,vec3(2.16)),cloud);
    AO=(.341+.659*UV2.x)*shade*(1.-.38*cloud);
    AO_LIGHT_AFFECT=.281+.603*cloud;
    ROUGHNESS=rough;
    SPECULAR=spec;
}
