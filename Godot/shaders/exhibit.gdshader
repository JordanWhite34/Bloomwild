shader_type canvas_item;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform vec3 upper_color=vec3(.051,.094,.112);
uniform vec3 halo_color=vec3(.311,.388,.377);
uniform vec3 floor_color=vec3(.062,.094,.103);
void fragment(){
    vec2 p=(UV-vec2(.586,.402))*vec2(1.081,1.0);
    float d=length(p);
    float fog=smoothstep(-.64,.71,sin(1.92*p.x-1.52*p.y));
    vec3 c=mix(halo_color,upper_color,smoothstep(.025,.754,d-.043*fog));
    c=mix(c,floor_color,smoothstep(.47,1.,UV.y)*.98);
    c+=.018*(texture(grain,UV*vec2(5.,3.)).rgb-.5);
    c+=.013*(texture(grain,UV*.039).r-.5);
    COLOR=vec4(c,1.);
}
