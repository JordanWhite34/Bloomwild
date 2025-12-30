shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
uniform float age=.0;
uniform float sky=1.;
uniform bool calm=false;
varying float coverage;
varying vec3 tint;
void vertex(){
    vec4 seed=INSTANCE_CUSTOM;
    float vapor=step(.613,seed.w);
    float t=max(.0,age-seed.z*.586);
    float a=6.2831853*seed.x;
    float lifting=mix(7.14,11.74,seed.y);
    float spread=pow(seed.y,1.92);
    vec3 p=vec3(cos(a),.0,sin(a))*(.047+t*(.34+spread*1.915));
    p.y=t*(lifting-5.727*t);
    float v=1.-exp(-t*1.787);
    p.y=mix(p.y,v*(3.0+3.547*seed.y)+.31*t,vapor);
    p.xz+=vec2(-.16,.69)*t*t;
    p.y*=calm?.763:1.;
    vec4 center=MODELVIEW_MATRIX*vec4(p,1.);
    float glow=smoothstep(.0,.118,t)*(1.-smoothstep(.72,1.74,t))*smoothstep(.0,.43,p.y);
    float size=mix(.043+.069*seed.z,.373+1.69*v,vapor);
    center.xy+=VERTEX.xy*size*vec2(mix(.43,1.,vapor),mix(1.73,1.,vapor));
    POSITION=PROJECTION_MATRIX*center;
    coverage=.76*glow*mix(1.,.129,vapor);
    tint=sky*mix(vec3(.621,.746,.789),vec3(.962,.963,.896),seed.w);
}
void fragment(){
    float r=length(UV-.5)*2.;
    ALBEDO=tint;
    ALPHA=coverage*max(.0,1.-r*r)*(1.-smoothstep(.0,1.,r));
}
