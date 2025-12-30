shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/stampede.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
uniform sampler2D course : filter_linear,repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform float radius;
uniform float progress;
varying vec3 tint;
varying float weight;
varying float mist;
varying float flight;
varying float wet;
varying vec2 cell;
varying float width;

void vertex(){
    vec3 center=MODEL_MATRIX[3].xyz;
    // Each burst stays on the piece of ground it came from. Reuse it
    // when the front has moved far enough for the last burst to fade.
    float bearing=VERTEX.x;
    float delay=VERTEX.y;
    float identity=VERTEX.z;
    float kind=UV2.x;
    bool spray=kind>.5;
    bool haze=kind>.5 && kind<1.5;
    mist=kind;
    float span=6.37+identity*2.16;
    float behind=mod(radius+delay*span,span);
    float location=spray?radius-behind:radius+delay;
    vec2 radial=vec2(cos(bearing),sin(bearing));
    vec2 offset=radial*max(.0,location);
    vec2 p=center.xz+offset;
    float ground=bw_height(p);
    // Longwater is monotone north to south. One linear chart gives both
    // banks and the actual river height in a single vertex texture fetch.
    vec4 run=textureLod(course,vec2((p.y+12.)/58.,.5),.0);
    float within=1.-smoothstep(run.y+.151,run.y+.824,abs(p.x-run.x));
    float water=max(.0,run.z*within);
    wet=smoothstep(.0,.11,water-ground+.022);
    float floor_y=max(ground,water);
    float strength=clamp(1.5-.029*radius,.61,1.);
    float density=bw_noise(grain,p*.736);
    float variation=bw_noise(grain,p*2.371);
    float fade=smoothstep(.02,.093,progress)*(1.-smoothstep(.777,.99,progress));
    float exposure=clamp(dot(normalize(CAMERA_POSITION_WORLD-center),sun),.0,1.);
    float brightness=.2+.544*exposure*exposure;
    vec3 sky=wash_color(brightness);
    vec3 sand=grit_color(brightness);
    vec3 place=vec3(offset.x,floor_y-center.y,offset.y);
    float d=length(CAMERA_POSITION_WORLD-center-place);
    fade*=smoothstep(.176,.982,d)*smoothstep(.0,1.96,location);
    mat3 view=mat3(INV_VIEW_MATRIX);
    width=.0;
    flight=.0;
    if(spray){
        float age=behind/17.618;
        float life=behind/span;
        float noisy=sin(location*13.828+identity*61.235);
        vec2 across=vec2(-radial.y,radial.x);
        vec2 push=radial*(1.424+3.412*COLOR.g)+across*noisy*.791;
        vec3 motion=vec3(push.x,.0,push.y);
        float gate=smoothstep(.0,.164,life)*(1.-smoothstep(.434,.957,life));
        flight=life;
        if(haze){
            float churn=1.-exp(-6.17*age);
            place+=motion*age*.741+vec3(.676,.0,.175)*breeze*age*.719;
            place.y+=.076+(.18+.713*COLOR.r)*churn;
            float a=identity*5.47+life*noisy;
            mat2 spin=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
            width=(.521+.871*COLOR.a)*(.649+.536*churn)*strength;
            vec2 q=spin*UV*width;
            place+=view[0]*q.x+view[1]*q.y;
            float duty=mix(.221*(1.-.756*bw_climate.w),.141,wet);
            gate*=duty*smoothstep(.142,.628,density+.174*variation);
            tint=mix(sand,sky,wet)*(.833+.27*COLOR.g);
        }else{
            float v=(1.176+COLOR.a*1.74+wet*1.741)*(.88+.24*noisy);
            motion.y=v;
            place+=motion*age;
            place.y+=.047-4.905*age*age;
            vec2 dir=vec2(dot(view[0],motion),dot(view[1],motion));
            vec2 along=normalize(dir+vec2(.001));
            vec2 side=vec2(along.y,-along.x);
            vec2 streak=along*UV.y*(.884+wet*.872)+side*UV.x*.65;
            width=(.013+.036*COLOR.r)*strength*mix(1.13,.73,wet);
            place+=(view[0]*streak.x+view[1]*streak.y)*width;
            gate*=(.317+.585*COLOR.g)*smoothstep(.224,.693,variation+wet*.27);
            if(!detail && identity<.487)gate=.0;
            tint=mix(sand*(.164+.397*COLOR.r),sky*(.892+.668*COLOR.r),wet);
        }
        weight=gate*fade;
        cell=UV*3.82+identity*194.27+location*.71;
        VERTEX=weight>.001?place:vec3(.0);
    }else{
        // Interrupted low crest. It rolls over wet shelves and settles
        // against dry gravel without masking the player's warning rings.
        float v=(delay+.194)*2.228;
        float wave=exp(-v*v);
        float y=.033+(.123*density+.167*variation)*wave*strength;
        place.y+=mix(.051,y,wet);
        weight=fade*(.149+.769*wet)*strength;
        tint=mix(sand*.611,sky,wet);
        flight=delay;
        cell=p;
        VERTEX=place;
    }
}

void fragment(){
    float alpha=weight;
    vec3 c=tint;
    if(mist<.5){
        float warp=bw_noise(grain,cell*1.74);
        float granular=bw_noise(grain,cell*5.81+warp*.638);
        float crest=flight+warp*.631+granular*.437-.467;
        float curl=1.-smoothstep(.067,.398,abs(crest));
        float falloff=smoothstep(-2.643,-.814,crest)*(1.-smoothstep(-.351,.334,crest));
        float spikes=bw_noise(grain,cell*19.434+granular*.488);
        float froth=smoothstep(.291,.747,spikes*.521+granular*.479);
        alpha*=curl*(.25+froth*.488)+falloff*(.211+.46*froth);
        alpha*=smoothstep(.01,.19,UV.y)*(1.-smoothstep(.798,.993,UV.y));
        c*=.614+.561*spikes+.193*curl;
    }else if(mist<1.5){
        float k=bw_noise(grain,cell+flight*.493);
        float g=bw_noise(grain,cell*2.741+k*.836-flight*.719);
        float h=bw_noise(grain,cell*5.46+g);
        alpha*=smoothstep(.181,.729,k*.478+g*.322+h*.2)*2.03;
        alpha*=pow(max(.0,1.-dot(UV,UV)),1.673);
        if(detail){
            float z=textureLod(scene_depth,SCREEN_UV,.0).r;
            float surface=-PROJECTION_MATRIX[3][2]/(z+PROJECTION_MATRIX[2][2]);
            alpha*=smoothstep(.003,.483*width,VERTEX.z-surface);
        }
    }else{
        alpha*=1.-smoothstep(.0,.922,dot(UV,UV));
    }
    ALBEDO=c;
    ALPHA=clamp(alpha,.0,.756);
}
