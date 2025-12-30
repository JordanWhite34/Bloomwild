shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform float cover=1.;
varying vec3 p;
void vertex(){
    float d=length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    VERTEX*=smoothstep(19.,39.,d)*(1.-smoothstep(156.,184.,d))*cover;
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    float light=1.;
    if(UV.x>=.0){
        vec2 patch=vec2(p.x+p.y*.514,p.z+p.y*.866);
        float leaf=textureLod(grain,patch*.056,.0).g;
        float fringe=textureLod(grain,patch*.109,.0).r;
        vec2 uv=(UV-.5)*vec2(1.9,1.63);
        if(dot(uv,uv)>.061+.743*leaf+.654*fringe)discard;
        light=.31+1.14*leaf+.697*fringe;
    }
    ALBEDO=pow(COLOR.rgb,vec3(2.13))*light;
    ROUGHNESS=.931;
}
