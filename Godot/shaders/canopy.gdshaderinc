// Project the drifting low layer in moons.gdshader from the sun onto
// the island. Use the same noise field and omit the high-frequency wisps.
// xy = flow, z = weather density, w = available direct light.
global uniform vec4 bw_clouds;
global uniform vec2 bw_light_slope;
const vec2 BW_SCALE=vec2(1.374,2.152);
const float BW_HEIGHT=39.6;
float bw_noise(sampler2D source,vec2 pos){
    vec2 a=fract(pos);
    return textureLod(source,(floor(pos)+a*a*(3.-2.*a)+.5)/256.,0.).g;
}
float bw_shade(sampler2D field,vec3 surface){
    if(bw_clouds.w<.001){return 0.;}
    vec2 planet=(surface.xz+(BW_HEIGHT-surface.y)*bw_light_slope)*BW_SCALE/BW_HEIGHT+bw_clouds.xy;
    vec2 q=(planet+bw_noise(field,planet*1.76+bw_clouds.xy)*.62)*.543;
    mat2 rot=mat2(vec2(.84,-.54),vec2(.54,.84))*2.166;
    float value=.046;
    float amp=.45;
    for(int layer=0;layer<4;layer++){
        value+=amp*bw_noise(field,q);
        q=rot*q+vec2(3.,-1.);
        amp*=.566;
    }
    return smoothstep(.476-.224*bw_clouds.z,.728-.115*bw_clouds.z,value)*bw_clouds.w;
}
vec3 bw_fill(vec3 color,float amount){
    return color*mix(vec3(1.),vec3(.882,.987,1.12),amount);
}
