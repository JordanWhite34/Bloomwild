shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D pore : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float sensed=.0;
varying vec3 at;
void vertex(){
    at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec4 age=texture(pore,at.xz*.59+vec2(.0,at.y*.61));
    vec4 crack=texture(pore,at.xz*2.32+vec2(at.y*.49,.0));
    float ring=.5+.5*cos(UV.y*71.+age.g*4.691+crack.r);
    float lamella=smoothstep(.079,.772,age.b+.112*ring);
    float abrasive=smoothstep(.676,.909,age.a+.364*(crack.a-.5));
    float edge=smoothstep(.814,.958,UV.y+.087*crack.g);
    float grain=(age.r*.625+.375*crack.b-.459)+.281*ring;
    vec3 c=mix(vec3(.033,.019,.014),vec3(.211,.106,.057),lamella);
    c=mix(c,vec3(.442,.281,.135),.819*abrasive+.147*edge);
    c+=vec3(.289,.222,.104)*edge;
    float low=.181*age.b+.768*crack.r+.186*ring;
    c*=COLOR.rgb*(.542+.546*low);
    vec3 n=FRONT_FACING?NORMAL:-NORMAL;
    vec3 grad=dFdx(low)*vec3(1.,0.,0.)-dFdy(low)*vec3(.0,1.,0.);
    NORMAL=normalize(n-.259*grad);
    ALBEDO=c;
    SPECULAR=.431;
    ROUGHNESS=clamp(.456-.092*grain-.15*abrasive,.232,.707);
    EMISSION=vec3(.81,.342,.08)*sensed*(.24+.512*edge+.136*ring);
}

