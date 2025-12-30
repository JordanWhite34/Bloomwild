shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform vec3 paws[6];
uniform vec4 extra_feet[64];
uniform int extra_count;
varying vec3 world_pos;
float noise_value(vec2 p){
    vec2 a=fract(p);
    return texture(grain,(floor(p)+a*a*(3.-2.*a)+.5)/256.).r;
}
float ridges(vec2 p){
    return .6*noise_value(p)+.28*noise_value(p*2.1)+.09*noise_value(p*4.82)+.03*noise_value(p*9.18);
}
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    vec2 p=world_pos.xz;
    float r=length(p);
    float v=atan(p.y,p.x);
    float fade=1.-smoothstep(2.36,4.99,r);
    float sand=texture(grain,p*.386).b;
    float flow=ridges(p*3.28);
    float ledge=ridges(p*vec2(3.3,14.2)+flow*2.381);
    float speckles=smoothstep(.62,.86,ledge)*sand;
    vec3 c=mix(vec3(.027,.036,.051),vec3(.128,.157,.147),ledge*.48+flow*.516);
    c+=.014*(sand-.5)+.055*speckles;
    c*=.771+.219*smoothstep(-3.1,2.7,-p.x);
    float arc=abs(r-2.93);
    float small=abs(r-2.828);
    float stroke=max(.003,fwidth(r));
    float line=(1.-smoothstep(0.,stroke*1.55,arc))*.91+(1.-smoothstep(0.,stroke,small))*.529;
    float ring=abs(fract(v*22.91831+.5)-.5);
    float long_mark=step(.488,cos(v*24.));
    float barrel=1.-smoothstep(.007,.012+fwidth(v)*21.,ring);
    line+=smoothstep(2.92,2.93,r)*(1.-smoothstep(2.97+long_mark*.078,3.014+long_mark*.078,r))*barrel;
    line+=smoothstep(2.691,2.699,r)*(1.-smoothstep(2.827,2.841,r))*.42*(1.-smoothstep(.005,.026+fwidth(v),abs(fract(v*3.81972+.5)-.5)));
    float ao=.411*exp(-dot(p*vec2(1.086,.571),p*vec2(1.086,.571)));
    for(int i=0;i<6;i++){
        vec2 rel=(p-paws[i].xz)*vec2(5.1,3.933);
        ao+=.879*exp(-dot(rel,rel))*clamp(1.22-3.1*paws[i].y,0.,1.);
    }
    for(int i=0;i<extra_count;i++){
        vec4 foot=extra_feet[i];
        vec2 rel=(p-foot.xy)*foot.z;
        ao+=foot.w*exp(-dot(rel,rel));
    }
    float shade=1.-min(.978,ao);
    ALBEDO=mix(c*.241,vec3(.277,.184,.097),line*.669)*shade;
    SPECULAR=.225;
    EMISSION=vec3(.223,.168,.097)*line*.442*shade;
    METALLIC=.17+.33*line;
    ROUGHNESS=.77-.29*line;
    ALPHA=fade;
}
