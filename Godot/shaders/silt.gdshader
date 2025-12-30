shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform sampler2D depths : hint_depth_texture,filter_nearest, repeat_disable;
uniform float clock;
uniform float night;
uniform vec3 volume;
uniform vec3 body;
uniform vec3 home;
uniform vec3 jaw;
uniform float hot;
uniform float stride;
uniform float pace;
uniform vec2 wake;
uniform bool reduced=false;
varying float amount;
varying float key;
varying float bubble;
varying float active_age;
varying float light;
void vertex(){
    vec4 seed=INSTANCE_CUSTOM;
    key=seed.w;
    bubble=key>.815?1.:0.;
    float speed=.095+.14*seed.y;
    float angle=6.283185*seed.w;
    float t=clock*speed;
    vec3 world=vec3(0.);
    float span=1.;
    amount=1.;
    active_age=.0;
    light=.0;
    if(key>.815){
        bool breath=key>.901;
        float time=clock*(.334+.243*seed.x)+seed.y;
        float wave=floor(time);
        float age=fract(time);
        active_age=age;
        float life=breath?1.51+seed.x*.647:2.65;
        world=breath?jaw:home;
        world.y+=age*life*(1.18+.51*seed.y);
        float radius=(breath?.042:.25)+.176*age;
        float wind=7.13*seed.y+5.34*seed.z+3.1*wave;
        world.xz+=radius*vec2(sin(wind+t*5.),cos(wind-t*2.43));
        if(breath){
            world.xz-=wake*age*life*.813;
            amount=smoothstep(.383,.791,sin((clock-age*life)*2.134+seed.x*.64))+.29*pace;
            if(seed.y>.74 && pace>.22){
                world=body-vec3(wake.x,-.13,wake.y)*(age*life+.29);
                world.y+=age*.874-.153;
                world.xz+=vec2(sin(wind)*.386,cos(wind)*.337)*age;
            }
        }else{
            world.xz+=vec2(cos(wind),sin(wind))*(.15+seed.x*.748);
            amount=hot;
            light=.471+.4*hot;
        }
        span=clamp(.009+.037*pow(seed.z,2.)+.011*age,.008,.072);
        amount*=smoothstep(.0,.081,age)*(1.-smoothstep(.61,.991,age));
    }else{
        // A wrapping volume anchored to the island, with an outer fade
        // before each wrap, so motes do not move with the lens.
        vec3 field=vec3(19.,9.,19.);
        vec3 pos=seed.xyz*field+vec3(.52*t+.34*sin(t+angle),.63*t,.33*t+.47*cos(t-angle));
        vec3 rel=mod(pos-volume+.5*field,field)-.5*field;
        world=rel+volume;
        float fall=max(max(abs(rel.x)/9.5,abs(rel.z)/9.5),abs(rel.y)/4.5);
        amount=(1.-smoothstep(.81,.99,fall))*(.107+.363*seed.x);
        span=.0027+.0082*pow(seed.y,2.);
        light=key<.032?.58:.0;
    }
    float dist=length(world-CAMERA_POSITION_WORLD);
    float spread=.0;
    if(dist<1.91){
        spread=(1.-dist/1.91)*.025;
        span+=spread;
        amount*=.006/(.006+spread);
    }
    amount*=smoothstep(.154,.891,dist)*(1.-smoothstep(9.,26.,dist))*(1.-smoothstep(-.321,-.091,world.y));
    if(reduced)amount*=.269;
    vec3 center=(VIEW_MATRIX*vec4(world,1.)).xyz;
    center.xy+=VERTEX.xy*span*vec2(1.,.973+.078*sin(t*7.2));
    POSITION=PROJECTION_MATRIX*vec4(center,1.);
    VERTEX=center;
}
void fragment(){
    vec2 s=UV*2.-1.;
    float r=length(s);
    float alpha=(1.-smoothstep(.0,.846,r))*.617;
    vec3 hue=mix(vec3(.793,.866,.713),vec3(.117,.427,.507),night);
    hue=mix(hue,vec3(.248,1.219,1.073),light);
    if(bubble>.1){
        float rim=(1.-smoothstep(.03,.181,abs(r-.768)));
        float star=(1.-smoothstep(.036,.327,length(s-vec2(-.313,-.497))));
        float deep=(1.-smoothstep(.021,.236,length(s-vec2(.17,.541))));
        alpha=clamp(.413*rim+.71*star+.06*deep,.0,.95);
        hue*=.741-.357*s.y+2.24*star;
    }
    ALBEDO=hue;
    ALPHA=alpha*amount;
}
