shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/relief.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D shingle_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D shingle_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D shingle_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D dune_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D dune_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D dune_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 animal;
uniform vec3 home;
uniform float moon;
varying vec3 p;
varying vec3 axis;

float water_noise(vec2 t) {
    vec2 d=fract(t);
    return textureLod(grain,(floor(t)+d*d*(3.-2.*d)+.5)/256.,.0).r;
}

void vertex(){
    vec2 at=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
    float bottom=bw_height(at);
    float bump=water_noise(at*1.534+.57)-.5;
    float clast=water_noise(at*.617)-.5;
    VERTEX.y=bottom+bump*.157+clast*.27;
    float x=bw_height(at+vec2(.29,.0))-bw_height(at-vec2(.29,.0));
    float z=bw_height(at+vec2(.0,.29))-bw_height(at-vec2(.0,.29));
    NORMAL=normalize(vec3(-x,.58,-z));
    p=vec3(at.x,VERTEX.y,at.y);
    axis=NORMAL;
}

vec2 rotate_uv(vec2 pt,vec2 a){
    return vec2(pt.x*a.x-pt.y*a.y,pt.y*a.x+pt.x*a.y);
}
void fragment(){
    vec2 w=p.xz;
    float shelf=water_noise(w*.132);
    float fracture=water_noise(w*.371)-.5;
    float stain=water_noise(w*.846)-.5;
    float seam=water_noise(w*3.5)-.5;
    float shell=texture(grain,w*.144).a-.5;
    float silt=.44*fracture+.31*stain+.147*seam+.061*shell;
    vec3 surface=normalize(axis);
    vec2 drift=vec2(.9474,.3201);
    vec2 current=rotate_uv(w,drift);
    // Sand scours into lee-side ripples. Sand and gravel share a slope
    // but use independent radii, grain orientations and roughness.
    float spacing=22.4*current.y+1.37*sin(4.93*current.x)+7.61*fracture+2.41*stain;
    float ridge=sin(spacing)+.281*sin(2.*spacing-.134);
    vec2 sand=current*.313+vec2(.071,.031)*silt;
    vec2 cut=rotate_uv(w,vec2(.6843,-.729))*.398;
    vec2 outcrop=rotate_uv(w+p.y*.462,vec2(-.315,.949))*.238;
    vec3 fines=texture(dune_diff,sand).rgb;
    vec3 gravel=texture(shingle_diff,cut).rgb;
    vec3 bedding=texture(lichen_diff,outcrop).rgb;
    float loose=smoothstep(.317,.69,shelf+silt-.733*(1.-surface.y)+.175*fines.r);
    float stone=smoothstep(.07,.324,.231*silt+max(.0,1.-surface.y)+.47*(.441-shelf)+.326*seam+.114*(.46-bedding.r));
    vec3 g=gravel*vec3(.883,1.01,1.042)+vec3(.027,.044,.024);
    vec3 f=fines*vec3(.976,1.,.92)+vec3(.015,.025,.012);
    vec3 rock=bedding*vec3(.871,1.,.986);
    vec3 diffuse=mix(mix(g,f,loose),rock,stone);
    vec2 arm=mix(texture(shingle_arm,cut).rg,texture(dune_arm,sand).rg,loose);
    arm=mix(arm,texture(lichen_arm,outcrop).rg,stone);
    vec2 mud_n=rotate_uv(texture(shingle_normal,cut).rg-.495,vec2(.6843,.729));
    vec2 shell_n=rotate_uv(texture(dune_normal,sand).rg-.5,vec2(.9474,-.32));
    shell_n+=vec2(-.036,.088)*(cos(spacing)+.238*cos(2.*spacing));
    vec2 stone_n=rotate_uv(texture(lichen_normal,outcrop).rg-.5,vec2(-.315,-.949));
    vec2 detail=mix(mix(mud_n*.711,shell_n,loose),stone_n,stone);
    surface=normalize(surface+vec3(detail.x,.0,-detail.y)*1.82);
    float shine=1.+.133*ridge*loose*(1.-stone)+.24*silt;
    vec3 c=pow(max(diffuse,vec3(.007)),vec3(2.12))*shine;
    float d=length((p-animal).xz);
    float shadow=(1.-smoothstep(.0,2.49,d))*(1.-smoothstep(.493,3.9,animal.y-p.y));
    float gap=length((p-home).xz);
    float root=1.-smoothstep(.794,2.18,gap);
    ALBEDO=c*(1.-shadow*.49)*(1.-root*.737);
    NORMAL=normalize(mat3(VIEW_MATRIX)*surface);
    ROUGHNESS=clamp(.184+arm.y*.742,.26,.94);
    AO=arm.x*arm.x;
    SPECULAR=.176;
    EMISSION=ALBEDO*(.069+.041*moon);
}
