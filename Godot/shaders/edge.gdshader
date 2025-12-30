shader_type canvas_item;
render_mode unshaded;
uniform float vignette=1.;
uniform float pain=0.;
uniform float hungry=0.;
uniform float sense=0.;
uniform float compose=0.;
uniform float dim=0.;
void fragment(){
    vec2 p=UV;
    vec2 a=2.*(p-.5);
    float corners=smoothstep(.71,1.98,dot(a,a));
    float base=.383*corners;
    float top=.461*pow(max(.0,1.-p.y*4.31),1.51);
    float floor_t=.532*pow(max(.0,1.-(1.-p.y)*4.21),1.73);
    float left_top=.329*(1.-smoothstep(.027,.34,p.x))*(1.-smoothstep(.073,.423,p.y));
    float bottom=.19*(1.-smoothstep(.05,.31,abs(p.x-.5)))*smoothstep(.719,1.,p.y);
    float blood=clamp(corners*.751*hungry+pain*(.13+.724*corners),.0,1.);
    vec3 ink=vec3(.022,.051,.048);
    ink=mix(ink,vec3(.513,.04,.016),blood*.811);
    ink+=vec3(.013,.237,.258)*sense;
    float opacity=base*.62+top+floor_t+left_top+bottom;
    float out_alpha=clamp(opacity*vignette+corners*.088+blood*.41+dim,.0,.931);
    COLOR=vec4(ink,out_alpha);
}

