#include "res://shaders/canopy.gdshaderinc"
global uniform vec4 bw_climate;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform vec3 sun;
uniform float breeze;
uniform float lightning;
uniform bool detail=true;

// MODEL_MATRIX includes the multimesh transform. Its XZ vectors encode
// the signed dimensions of the paw and Y.xz is the water-plane gradient.
vec3 event_local(mat3 basis,vec3 offset){
    vec3 q=offset-(basis[1]-vec3(.0,1.,.0))*offset.y;
    return vec3(dot(q,basis[0])/dot(basis[0],basis[0]),q.y,dot(q,basis[2])/dot(basis[2],basis[2]));
}

vec3 wash_color(float sheen){
    vec3 skylight=mix(vec3(.917,.951,.955),vec3(.586,.661,.721),bw_climate.z);
    skylight=mix(skylight,vec3(.847,.66,.505),bw_climate.y*.42);
    skylight*=mix(vec3(1.),vec3(.082,.148,.271),bw_climate.x);
    return skylight*(.731+.627*sheen)+lightning*vec3(.483,.538,.724);
}

vec3 grit_color(float glow){
    vec3 ochre=mix(vec3(.376,.297,.192),vec3(.281,.224,.17),bw_climate.z);
    ochre*=mix(vec3(1.),vec3(.12,.16,.23),bw_climate.x)*(1.-.19*bw_climate.w);
    return ochre*(.693+.448*glow)+lightning*vec3(.34,.386,.417);
}

float strike_fan(float ray,float seed){
    return ray+.457*sin(ray*2.+seed*6.283)+.132*cos(ray*5.-seed*4.12);
}

vec2 strike_dir(mat3 basis,float angle){
    return normalize(basis[0].xz*sin(angle)+basis[2].xz*cos(angle));
}

vec2 strike_rim(mat3 basis,float angle){
    return basis[0].xz*sin(angle)+basis[2].xz*cos(angle);
}

float strike_lift(float ray,float seed,float force){
    float spread=.951+.163*sin(ray*3.4-17.8*seed)-.082*cos(ray*7.+seed*3.);
    return spread*sqrt(max(.1,force));
}
