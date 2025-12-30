shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/stampede.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
varying float wet;
varying float opacity;
varying float age;
varying float seed;
varying vec2 shape;
varying vec2 world;
varying vec3 white;

void vertex(){
    mat3 axes=mat3(MODEL_MATRIX);
    vec3 center=MODEL_MATRIX[3].xyz;
    age=INSTANCE_CUSTOM.x;
    float force=INSTANCE_CUSTOM.y;
    wet=INSTANCE_CUSTOM.z;
    seed=INSTANCE_CUSTOM.w;
    float v=sqrt(force);
    vec2 size=vec2(length(axes[0]),length(axes[2]));
    vec2 reach=wet>.5?size+vec2(1.687+3.62*v*(1.-exp(-1.684*age))):size*1.511;
    vec2 offset=axes[0].xz*UV.x*(reach.x/size.x)+axes[2].xz*UV.y*(reach.y/size.y);
    shape=wet>.5?UV*reach:UV*1.511;
    world=center.xz+offset;
    float ground=bw_height(world);
    float top=center.y+dot(axes[1].xz,offset);
    float rise=ground+.039;
    float rate=1.-smoothstep(1.196,2.631,age);
    float glance=clamp(dot(normalize(CAMERA_POSITION_WORLD-center),sun),.0,1.);
    white=wash_color(glance*glance);
    if(wet>.5){
        float roll=length(shape)-v*3.927*(1.-exp(-1.852*age));
        float crest=(1.-smoothstep(.0,1.041,abs(roll-.803)))*(1.-smoothstep(.193,.846,age));
        rise=top+.048+.191*crest*v;
        rate*=smoothstep(.009,.193,top-ground+.061);
    }
    opacity=rate*smoothstep(.0,.069,age)*min(1.,1.37*force);
    opacity*=1.-smoothstep(detail?72.:36.,detail?116.:79.,length(CAMERA_POSITION_WORLD-center));
    VERTEX=event_local(axes,vec3(offset.x,rise-center.y,offset.y));
}

float pad(vec2 p,vec2 half_size){
    return 1.-smoothstep(.718,1.141,length(p/half_size));
}

void fragment(){
    float weight=opacity;
    vec2 shift=world+vec2(seed*13.,.0);
    float rough=bw_noise(grain,shift*1.867+age*.141*wet);
    float sand=bw_noise(grain,shift*6.131+rough*.727+age*.646*wet);
    float smudge=.606*(rough-.5)+.394*(sand-.5);
    if(wet>.5){
        float spread=length(shape)+.696*smudge;
        float radius=2.243+3.133*(1.-exp(-1.691*age));
        float wave=spread-radius;
        float rings=.5+.5*cos(12.731*wave+1.151*rough);
        float fine=bw_noise(grain,shift*21.741+1.76*sand-age*.941);
        float film=bw_noise(grain,shift*51.434+sand+3.14*fine+age*.773);
        float bubbles=smoothstep(.368,.746,.27*fine+.23*sand+.19*rough+.31*film);
        float band=1.-smoothstep(.09,.66,abs(wave+.386));
        float rim=(1.-smoothstep(.026,.16,abs(wave)))*(.253+.641*rough);
        float wake=(1.-smoothstep(.0,2.23,abs(wave+.447)))*smoothstep(.63,.986,rings);
        float center=(1.-smoothstep(.354,radius,spread))*(1.-smoothstep(.19,1.51,age));
        float foam=bubbles*(.713*band+.651*center+.281*wake);
        float silhouette=1.-smoothstep(.761,.987,length(UV));
        weight*=silhouette*(foam+rim*.419+wake*.164)*(1.-smoothstep(.331,1.934,age));
        ALBEDO=white*(.381+.403*fine+.673*film+.216*rim);
    }else{
        // Compressed loam with four toe dimples and the furrow from a claw.
        vec2 q=shape+vec2(.142*smudge,.103*(sand-.5));
        float track=pad(q+vec2(.0,.239),vec2(.816,.663));
        for(int j=0;j<4;j++){
            float x=(float(j)-1.5)*.459;
            float y=.613-.414*x*x;
            track=max(track,pad(q-vec2(x,y),vec2(.234,.478)));
            track=max(track,pad(q-vec2(1.28*x,y+.423),vec2(.083,.341)));
        }
        ALBEDO=grit_color(.3)*(.147+.093*sand);
        weight*=track*(.361+.341*rough+.16*bw_climate.w);
    }
    ALPHA=clamp(weight,.0,.896);
}
