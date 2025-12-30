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
uniform float rain=0.;
instance uniform float wetness=.0;
#include "res://shaders/facies.gdshaderinc"

varying vec3 intact;
varying vec3 rest_normal;
varying vec3 world_point;
varying float fresh;
void vertex(){
    intact=vec3(UV,UV2.x);
    rest_normal=NORMAL;
    world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    fresh=UV2.y;
}
void fragment(){
    // Sample in the unbroken cobble's coordinates. The ochre bands still
    // match across a split and normal detail rotates with the stone.
    vec3 p=intact+vec3(1.84,3.63,6.94);
    float band=.38*bw_vein(grain,p.xz*3.9);
    float seam=abs(fract(2.4*(p.y-.344*p.x+.119*p.z)+band)-.461);
    float line=1.-smoothstep(.011,.052,seam);
    float wave=smoothstep(.063,.319,seam);
    vec3 weathered=mix(vec3(.33,.302,.264),vec3(.274,.274,.257),wave);
    vec3 flint=mix(vec3(.542,.438,.311),vec3(.383,.372,.331),wave);
    vec3 stone=mix(weathered,flint,fresh)+vec3(.179,.133,.086)*line;
    vec3 rgb;
    vec3 mineral_normal;
    float rough;
    float spec;
    float occlusion;
    float wet=max(wetness,.161+rain*.521);
    bw_rock(p*1.719,normalize(rest_normal),stone,wet,.263*(1.-fresh),.571+.38*fresh,.531,true,1.,rain,rgb,mineral_normal,rough,spec,occlusion);
    float cover=bw_shade(grain,world_point);
    NORMAL=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*mineral_normal);
    ALBEDO=bw_fill(pow(clamp(rgb,vec3(.036),vec3(.955)),vec3(2.13)),cover);
    SPECULAR=clamp(spec+.13*fresh,.192,.689);
    ROUGHNESS=clamp(rough-.124*fresh,.227,.931);
    AO=occlusion;
}

