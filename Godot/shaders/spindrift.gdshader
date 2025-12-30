shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/canopy.gdshaderinc"
global uniform vec4 bw_climate;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform float clock;
uniform float reach;
uniform vec3 sun;
uniform float lightning;
uniform float breeze;
uniform bool detail=true;
varying float age;
varying float opacity;
varying float scale;
varying float vapor;
varying vec3 hue;

void vertex(){
    float life=UV2.y;
    age=fract(clock/life+COLOR.r);
    float t=age*life;
    vapor=COLOR.b;
    vec3 velocity=NORMAL*COLOR.a*8.;
    vec3 wind=vec3(.662,.0,.238)*breeze;
    vec3 acceleration=vapor>.5?wind*.471:vec3(.17*breeze,-9.81,.1*breeze);
    vec3 at=VERTEX+velocity*t+.5*acceleration*t*t;
    velocity+=t*acceleration;
    vec3 eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(at,1.)).xyz;
    vec3 sight=normalize(eye);
    mat3 cam=mat3(INV_VIEW_MATRIX);
    float range=length(eye);
    float glint=pow(max(.0,dot(sight,sun)),18.);
    hue=mix(vec3(.767,.839,.898),vec3(.941,.901,.842),clamp(sun.y,.0,1.)*(1.-bw_climate.z));
    hue*=mix(vec3(1.),vec3(.125,.177,.223),bw_climate.x)*(.914-.23*bw_climate.z);
    hue+=lightning*.53;
    scale=UV2.x;
    if(vapor>.5){
        bool cloud=vapor>.8;
        float fade=1.-smoothstep(cloud?477.:reach*.64,cloud?610.:reach*1.31,range);
        float plume=smoothstep(.015,.123,age)*(1.-smoothstep(.16,.918,age));
        scale*=.416+age*1.026;
        float density=cloud?.043+.069*smoothstep(45.,177.,range):.112;
        opacity=density*(.39+.64*COLOR.g)*plume*fade*(1.+bw_climate.w*.38);
        float a=COLOR.r*6.283+age*.579;
        mat2 spin=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        vec2 radial=spin*UV;
        VERTEX=at+(cam[0]*radial.x+cam[1]*radial.y)*scale;
        hue*=.94+.52*glint;
    }else{
        float fade=1.-smoothstep(detail?37.:19.,detail?83.:41.,range);
        float spray=smoothstep(.0,.089,age)*(1.-smoothstep(.554,.97,age));
        opacity=(.47+.413*COLOR.g)*spray*fade;
        vec2 path=vec2(dot(velocity,cam[0]),dot(velocity,cam[1]));
        vec2 along=normalize(path+vec2(.001));
        vec2 across=vec2(along.y,-along.x);
        vec2 q=along*UV.y*(.716+.172*length(path))+across*UV.x*.537;
        VERTEX=at+(cam[0]*q.x+cam[1]*q.y)*scale*(1.+.81*smoothstep(11.,39.,range));
        hue*=1.374+glint*2.01;
    }
    opacity*=smoothstep(.394,1.48,range);
    if(opacity<.002){VERTEX=at;}
}

void fragment(){
    float r=dot(UV,UV);
    float weight=opacity;
    if(vapor>.5){
        vec2 uv=UV*3.14+COLOR.r*19.641;
        float large=bw_noise(grain,uv+age*.417);
        float small=bw_noise(grain,uv*2.173+large-age*.397);
        float wisp=bw_noise(grain,uv*4.484+small+age*.831);
        float shape=.527*large+.302*small+.171*wisp;
        weight*=smoothstep(.26,.736,shape)*1.916*pow(max(.0,1.-r),1.547);
        if(detail){
            float z=textureLod(depth,SCREEN_UV,.0).r;
            float face=-PROJECTION_MATRIX[3][2]/(z+PROJECTION_MATRIX[2][2]);
            weight*=smoothstep(.003,.46*scale,VERTEX.z-face);
        }
    }else{
        weight*=1.-smoothstep(.0,1.,r);
    }
    ALBEDO=hue;
    ALPHA=clamp(weight,.0,.897);
}
