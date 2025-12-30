shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never;
uniform float exposure=1.04;
varying vec4 tint;
void vertex(){tint=COLOR;}
void fragment(){
    vec4 lit=tint;
    float f=UV.y;
    if(f<1.5){
        float d=abs(f*2.-1.);
        lit.a*=1.-smoothstep(.0,.967,d);
        lit.rgb*=.731+.871*exp(-6.*d);
    }else if(f<3.5){
        float d=length(vec2(UV.x*2.-1.,(f-2.)*2.-1.));
        lit.a*=.74*exp(-6.*d*d)+.26*exp(-2.*d*d);
    }else if(f<5.5){
        float d=abs(UV.x*2.-1.);
        lit.a*=pow(1.-smoothstep(.0,1.,d),2.)*(1.-(f-4.));
    }
    ALBEDO=lit.rgb*exposure;
    ALPHA=lit.a;
}

