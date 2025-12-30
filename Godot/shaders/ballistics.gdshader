shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/stampede.gdshaderinc"
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
varying vec3 tone;
varying float wet;
varying float cloud;
varying float life;
varying float weight;
varying float radius;

void vertex(){
    mat3 axes=mat3(MODEL_MATRIX);
    vec3 center=MODEL_MATRIX[3].xyz;
    mat3 cam=mat3(INV_VIEW_MATRIX);
    float age=INSTANCE_CUSTOM.x;
    float force=INSTANCE_CUSTOM.y;
    wet=INSTANCE_CUSTOM.z;
    bool chert=INSTANCE_CUSTOM.w>=1.;
    float seed=fract(INSTANCE_CUSTOM.w);
    cloud=UV2.y;
    float ray=strike_fan(VERTEX.x,seed);
    float energy=strike_lift(ray,seed,force);
    float t=max(.0,age-COLOR.b);
    vec2 reach=strike_dir(axes,ray);
    vec2 offset=strike_rim(axes,ray)*(.773+.389*COLOR.g);
    float d=length(CAMERA_POSITION_WORLD-center);
    float gate=smoothstep(.0,.084,t)*(1.-smoothstep(detail?63.:32.,detail?128.:73.,d));
    float height=.0;
    vec3 point;
    float range;
    vec3 wind=vec3(.623,.0,.152)*breeze;
    vec3 eye=normalize(CAMERA_POSITION_WORLD-center);
    float glint=pow(max(.0,dot(eye,sun)),16.);
    radius=UV2.x;
    if(cloud>.5){
        // A slower, low drifting wake of mist or loose loam. Thin at
        // the front to keep the toes visible through the cloud.
        life=t/(1.13+.763*COLOR.g);
        float lift=VERTEX.y*energy;
        float roll=1.-exp(-1.42*t);
        vec2 pos=offset+reach*VERTEX.z*energy*roll;
        height=.119+lift*roll;
        point=vec3(pos.x,height,pos.y)+wind*t*(.693+.79*COLOR.r);
        range=length(CAMERA_POSITION_WORLD-center-point);
        float angle=seed*6.283+COLOR.g*17.92+t*(COLOR.r-.5)*1.317;
        mat2 spin=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
        vec2 r=spin*UV;
        radius*=sqrt(force)*(.487+.846*roll+.533*life);
        point+=(cam[0]*r.x+cam[1]*r.y)*radius;
        float haze=smoothstep(.0,.134,life)*(1.-smoothstep(.214,.981,life));
        gate*=haze*(.62+.76*COLOR.a)*mix(.213*(1.-.683*bw_climate.w),.104,wet);
        // Leave room between the chipped facets and the rolling dust.
        if(chert)gate*=.39;
        tone=wet>.5?wash_color(glint):grit_color(glint+COLOR.g*.43);
        if(!detail && COLOR.r<.312)gate=.0;
    }else{
        life=t;
        float heft=1.-smoothstep(.007,.061,UV2.x);
        float speed=energy*mix(.686+.188*heft,1.,wet);
        vec3 velocity=vec3(reach.x*VERTEX.z,VERTEX.y,reach.y*VERTEX.z)*speed;
        point=vec3(offset.x,.016,offset.y)+t*velocity;
        vec3 accel=wind*.38*heft-vec3(.0,9.81,.0);
        point+=.5*accel*t*t;
        velocity+=t*accel;
        height=point.y-dot(point.xz,axes[1].xz);
        range=length(CAMERA_POSITION_WORLD-center-point);
        vec2 dir=vec2(dot(velocity,cam[0]),dot(velocity,cam[1]));
        vec2 along=normalize(dir+vec2(.001));
        vec2 side=vec2(along.y,-along.x);
        vec2 q;
        if(wet>.5){
            // The projected velocity controls the shutter streak.
            q=along*UV.y*(.726+(.137+.063*COLOR.g)*length(dir))+side*UV.x*.496;
            tone=wash_color(glint)*(.633+.697*COLOR.r+.821*heft+glint*.74);
            gate*=.562+.398*COLOR.a;
        }else{
            radius*=1.133+1.13*COLOR.g;
            float angle=COLOR.r*7.841+t*(7.713+6.748*COLOR.g);
            vec2 roll=vec2(cos(angle),sin(angle));
            q=roll*(UV.x*(.547+.693*COLOR.a))+vec2(roll.y,-roll.x)*UV.y*(.58+.314*cos(angle*2.));
            tone=grit_color(.4+COLOR.g)*(.054+.639*COLOR.r*COLOR.r);
            gate*=.66+.61*COLOR.g;
            if(COLOR.a<.326)gate=.0;
        }
        radius*=.713+1.31*smoothstep(6.,31.,d);
        point+=(cam[0]*q.x+cam[1]*q.y)*radius;
        gate*=smoothstep(-.083,.119,height)*(1.-smoothstep(1.33,2.08,life));
        if(!detail && heft>.83)gate=.0;
    }
    gate*=smoothstep(.216,1.062,range);
    weight=gate;
    VERTEX=event_local(axes,point);
    if(gate<.001)VERTEX=vec3(.0);
}

void fragment(){
    float r=dot(UV,UV);
    float opacity=weight;
    vec3 albedo=tone;
    if(cloud>.5){
        vec2 q=UV*2.766+COLOR.r*16.73;
        float k=bw_noise(grain,q-life*.61);
        float g=bw_noise(grain,q*2.371+k+life*.412);
        float w=bw_noise(grain,q*5.793+g*.76+life*.783);
        float shape=.494*k+.313*g+.193*w;
        opacity*=1.63*smoothstep(.221,.747,shape)*pow(max(.0,1.-r),1.441);
        if(detail){
            float z=textureLod(scene_depth,SCREEN_UV,.0).r;
            float face=-PROJECTION_MATRIX[3][2]/(z+PROJECTION_MATRIX[2][2]);
            opacity*=smoothstep(.011,.441*radius,VERTEX.z-face);
        }
        albedo*=.813+.371*g;
    }else if(wet>.5){
        float edge=dot(UV+vec2(.246*UV.y*UV.y,.0),UV);
        opacity*=1.-smoothstep(.019,.986,edge);
        albedo*=max(.0,.693+.913*UV.y+.676*step(.0,UV.x-.392*UV.y));
    }else{
        float edge=max(max(abs(UV.x*.687+UV.y*.734),abs(UV.y-.37*UV.x)),max(abs(UV.x),abs(UV.y)));
        opacity*=1.-smoothstep(.583,.924,edge);
        albedo*=.718+.47*step(.105,UV.y+.36*UV.x);
    }
    ALBEDO=albedo;
    ALPHA=clamp(opacity,.0,.98);
}
