shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded,skip_vertex_transform;
#include "res://shaders/stampede.gdshaderinc"

varying vec3 water_color;
varying float strength;
varying float thread;

void vertex(){
    vec3 home=MODEL_MATRIX[3].xyz;
    float age=INSTANCE_CUSTOM.x;
    float force=INSTANCE_CUSTOM.y;
    float pad=INSTANCE_CUSTOM.z;
    float seed=fract(INSTANCE_CUSTOM.w);
    float stroke=INSTANCE_CUSTOM.w-seed;
    float pull=stroke<-.5?1.:0.;
    float skim=abs(stroke)<.5?1.:0.;
    vec2 run=MODEL_MATRIX[2].xz;
    float elapsed=max(.0,age-.037*fract(UV2.y));
    float ray=VERTEX.x+seed*6.283+fract(UV2.y)*.46;
    float energy=sqrt(force);
    vec2 fan=vec2(cos(ray),sin(ray));
    vec2 along=fan*VERTEX.z*energy*(1.-.541*pull)+run*(.133+.151*pull);
    vec2 rim=fan*pad*(.941-.341*pull+.126*fract(UV2.y));
    vec3 velocity=vec3(along.x,VERTEX.y*energy*(1.+.286*pull-.417*skim),along.y);
    thread=step(1.5,UV2.y);
    float lag=thread*UV.y*min(.152,elapsed)*(.52+.48*fract(UV2.y));
    float t=elapsed-lag;
    vec3 relative=vec3(rim.x,.009,rim.y)+velocity*t;
    relative.y-=4.905*t*t;
    velocity.y-=9.81*t;
    vec4 pos=VIEW_MATRIX*vec4(home+relative,1.);
    vec3 eye_vel=mat3(VIEW_MATRIX)*velocity;
    vec2 tangent=normalize(eye_vel.xy+vec2(.0001));
    vec2 side=vec2(tangent.y,-tangent.x);
    float d=length(pos.xyz);
    float radius=UV2.x*energy*(1.172+1.64*smoothstep(2.16,16.,d));
    vec2 uv=side*UV.x*.589;
    if(thread>.5)uv*=.6+.4*UV.y;
    else uv+=tangent*(UV.y*2.-1.)*(.72+.331*length(eye_vel.xy));
    pos.xy+=uv*radius;
    float gate=smoothstep(.0,.059,relative.y)*(1.-smoothstep(.571,.656,age));
    gate*=smoothstep(.016,.086,age)*(1.-smoothstep(17.,26.,d))*smoothstep(.135,.613,d);
    gate*=1.-thread*smoothstep(.044,.223,age);
    gate*=1.-skim*.426;
    strength=gate;
    if(gate<.001)pos=VIEW_MATRIX*vec4(home,1.);
    VERTEX=pos.xyz;
    float tint=.514+.782*fract(UV2.y)+.226*(1.-smoothstep(.012,.027,radius));
    water_color=wash_color(.0)*tint;
}

void fragment(){
    float radial=UV.x*UV.x;
    float along=UV.y*2.-1.;
    radial+=along*along*(1.-thread);
    float edge=1.-smoothstep(.17,1.,radial);
    float sparkle=1.-smoothstep(.0,.37,abs(UV.x-.243));
    float body=.38+.641*sparkle+.54*radial;
    ALBEDO=water_color*body;
    ALPHA=min(.881,strength*edge*(.673+.372*sparkle)*(1.-.421*thread));
}
