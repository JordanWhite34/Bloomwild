shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/canopy.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform float clock=0.;
uniform float night=0.;
uniform float overcast=0.;
uniform float rain=0.;
uniform vec3 sun;
uniform float breeze=1.;
uniform bool detail=true;
uniform float reach=43.;
varying float age;
varying float vapor;
varying float weight;
varying vec3 hue;
varying vec2 local;
varying float salt;

void vertex(){
    local=UV;
    float life=UV2.y;
    salt=COLOR.r;
    age=fract(clock/life+salt);
    float t=age*life;
    vapor=step(.5,COLOR.b);
    vec3 velocity=NORMAL*COLOR.a*5.5555556;
    float size=UV2.x;
    vec3 wind=vec3(.681,0.,.374)*breeze;
    vec3 accel=vapor>.5?wind*.74:vec3(.116*breeze,-9.81,.071*breeze);
    vec3 at=VERTEX+velocity*t+.5*accel*t*t;
    velocity+=t*accel;
    mat3 camera=mat3(INV_VIEW_MATRIX);
    vec3 x=camera[0];
    vec3 y=camera[1];
    vec3 eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(at,1.)).xyz;
    vec3 dir=normalize(eye);
    float depth=length(eye);
    float dazzle=max(.0,dot(dir,normalize(sun)));
    float fade=smoothstep(.31,1.25,depth)*(1.-smoothstep(.52*reach,reach*.981,depth));
    float strength=COLOR.g;
    hue=mix(vec3(.746,.796,.817),vec3(.946,.931,.878),max(.0,sun.y)*(1.-overcast));
    hue*=mix(vec3(1.),vec3(.168,.223,.331),night)*(1.-.344*overcast);
    if(vapor>.5){
        size*=.495+1.311*age;
        float alpha=smoothstep(.017,.197,age)*(1.-smoothstep(.28,1.,age));
        weight=(.107+.083*strength+.138*rain)*alpha*fade;
        hue*=.862+pow(dazzle,11.)*.411;
        VERTEX=at+(x*UV.x+y*UV.y)*size;
    }else{
        float opacity=smoothstep(.0,.076,age)*(1.-smoothstep(.613,.977,age));
        float dist=1.-smoothstep(11.,22.,depth);
        vec2 v=vec2(dot(velocity,x),dot(velocity,y));
        vec2 along=normalize(v+vec2(.001));
        vec2 across=vec2(along.y,-along.x);
        float stretch=.77+.241*length(v);
        vec2 q=along*(UV.y*stretch)+across*UV.x*.631;
        VERTEX=at+(x*q.x+y*q.y)*size*(1.016+rain*.313)*(1.+.799*(1.-dist));
        hue*=1.076+pow(dazzle,40.)*2.481;
        weight=(.647+.264*strength)*opacity*fade*(.364+.636*dist);
    }
}

void fragment(){
    float d=dot(local,local);
    float alpha=weight;
    if(vapor>.5){
        float t=age*.71;
        float turn=salt*6.283+t;
        vec2 uv=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*local;
        vec2 anchor=uv*2.86+salt*51.7;
        float noise=bw_noise(grain,anchor+t);
        if(detail){
            noise=.613*noise+.242*bw_noise(grain,anchor*2.062-t)+.145*bw_noise(grain,anchor*4.01+t);
            float raw=textureLod(scene_depth,SCREEN_UV,.0).r;
            float z=-PROJECTION_MATRIX[3][2]/(raw+PROJECTION_MATRIX[2][2]);
            alpha*=smoothstep(.012,.296,VERTEX.z-z);
        }
        alpha*=max(.0,.109+1.76*noise)*pow(max(.0,1.-d),1.204);
    }else{
        alpha*=1.-smoothstep(.074,1.,d);
    }
    ALPHA=clamp(alpha,.0,.968);
    ALBEDO=hue;
}

