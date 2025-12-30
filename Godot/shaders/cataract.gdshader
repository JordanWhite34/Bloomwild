shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/canopy.gdshaderinc"
#include "res://shaders/wetsurface.gdshaderinc"
global uniform vec4 bw_climate;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform float clock;
uniform float reach=135.;
uniform vec3 sun;
uniform float lightning;
uniform float breeze=1.;
uniform bool detail=true;
uniform int water_layer=0;
instance uniform vec3 bed_center;
varying vec3 world;
varying vec3 world_normal;
varying float blend_distance;

void vertex(){
    float time=UV.y-clock;
    if(water_layer<2){
        float eddy=bw_noise(grain,vec2(UV2.x*3.7,time*8.91));
        float efflux=bw_noise(grain,vec2(UV2.x*11.71,time*15.13));
        float heave=(eddy-.5)*.28+.048*cos(16.2*time+UV.x*4.72)+.211*(efflux-.5);
        float ripple=heave*(.67+COLOR.g*1.177+COLOR.r*.56);
        VERTEX+=NORMAL*ripple*(.62+.46*COLOR.b);
        VERTEX.xz+=vec2(.67,.27)*breeze*(.083+.21*eddy)*COLOR.r;
        VERTEX.xz+=vec2(.31,-.19)*(efflux-.5)*COLOR.r;
    }
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_normal=MODEL_NORMAL_MATRIX*NORMAL;
    blend_distance=length(CAMERA_POSITION_WORLD-bed_center);
}
float fleck(vec2 p){
    vec2 q=fract(p);
    return texture(grain,(floor(p)+q*q*(3.-2.*q)+.5)/256.,-.38).g;
}
void fragment(){
    vec3 outside=normalize(world_normal);
    vec3 ray=normalize(CAMERA_POSITION_WORLD-world);
    float exposed=dot(outside,ray);
    if(exposed<.0){outside=-outside;}
    float edge=abs(UV.x);
    float age=UV.y-clock;
    float spray=COLOR.g;
    float airborne=COLOR.r;
    float range=length(VERTEX);
    float far=smoothstep(36.,179.,range);
    float wet=bw_climate.w;
    float night=bw_climate.x;
    float sunset=bw_climate.y;
    float cloud=bw_climate.z;
    float sunlit=clamp(sun.y+.27,.0,1.)*(1.-.84*cloud);
    float shade=bw_shade(grain,world);
    float current=COLOR.b;
    vec2 sweep=vec2(UV2.x,age);
    float globs=fleck(sweep*vec2(2.517,3.986)+current);
    // Fold the travel coordinate before stretching bubbles into capillaries.
    float knot=fleck(sweep*vec2(5.273,17.38)+globs);
    float strand=UV2.x+.187*globs+.059*knot;
    float thread=fleck(vec2(strand*14.92,age*4.51));
    float islands=fleck(vec2(UV2.x*2.56,UV2.y*.991));
    float mouth=.542+.186*knot+.214*globs-.151*islands+.117*wet;
    float crack=fleck(vec2(UV.x*6.7+globs*.48+current*.44,UV2.y*.153));
    float braid=smoothstep(.21,.66,crack+.237*(thread-.5)+.19*(knot-.5));
    float slots=mix(.21,1.,braid);
    float foam=clamp(.234+.286*airborne+.384*spray+.321*islands+.21*current+.483*thread
                     +.266*globs+.293*knot+.142*braid-.774,.02,.944);
    float mist=COLOR.a;
    float scar=.0;
    float rim=1.-smoothstep(mouth-.131,mouth+.167,edge);
    float opacity=rim*mist;
    float tail=smoothstep(reach-47.,reach-3.,blend_distance);
    if(water_layer==2){
        float crossflow=.316+.66*(.5+.5*cos(18.41*UV.x+2.721*islands));
        float body=smoothstep(.014,.91,foam+.164*crossflow);
        foam=mix(.084+.07*current,.62+.316*thread,body);
        float distance_fade=tail*(1.-smoothstep(603.,762.,blend_distance));
        float wall=(1.-smoothstep(.703,.978,edge+.23*(islands-.5)))*mist;
        scar=(1.-rim)*wall*.39;
        opacity=distance_fade*(opacity*(.311+.526*body+.214*spray)*mix(.146,1.,braid)+scar);
    }else{
        float split=fleck(vec2(strand*31.472,age*8.127)+.31*thread);
        float fine=fleck(vec2(strand*72.691,age*22.18)+globs);
        float granules=fleck(vec2(strand*12.,age*41.93));
        float turbulence=clamp(.11+.373*airborne+.79*spray+.164*granules,.0,1.);
        float vortices=fleck(vec2(strand*5.6+knot*.772,age*17.92+globs*1.43));
        float curl=fleck(vec2(strand*18.67+vortices,age*62.3+vortices*1.793));
        float beads=fleck(vec2(strand*79.3+.87*curl,age*268.71+vortices*1.516));
        float froth=turbulence*(.37*(vortices-.5)+.516*(curl-.5)+.757*(beads-.52));
        foam=clamp(foam+.463*(split-.54)+.331*(fine-.52)+.38*(granules-.53)*spray+froth,.02,1.);
        opacity*=clamp(.998+turbulence*(.77*curl+.584*vortices-.714),.14,1.);
        if(water_layer==1){
            opacity*=smoothstep(.297,.792,split*.71+granules*.29+spray*.339)*.614;
            opacity*=1.-smoothstep(.51*reach,.724*reach,blend_distance);
            foam=.419+.581*foam;
        }else{
            // Respond in the shallow reaches. A suspended curtain or the
            // lower-detail vista stays independent of disturbance below.
            if(wet_count>0 && airborne<.42){
                vec3 roll=contact_wave(world.xz,granules)*(1.-smoothstep(.0,.42,airborne));
                outside=normalize(outside+vec3(roll.x,.0,roll.y));
                foam=min(1.,foam+roll.z*(.547+.514*beads));
            }
            float aerated=smoothstep(.0,.341,foam+.143*(granules-.52));
            opacity*=mix(.43,.856,aerated)*(1.-tail);
            opacity*=mix(.78,.124+.876*slots,airborne*.925);
            opacity*=1.-airborne*.856*(1.-smoothstep(.29,.647,.36*thread+.27*split+.46*globs));
        }
        if(detail){
            vec3 tangent=cross(outside,abs(outside.y)>.954?vec3(.0,.0,1.):vec3(.0,1.,.0));
            tangent=normalize(tangent);
            outside=normalize(outside+.512*tangent*(split+fine-.971)+.549*cross(tangent,outside)*(knot+granules-1.));
        }
    }
    vec3 reflection=reflect(-ray,outside);
    float glare=pow(max(.0,dot(reflection,sun)),92.)*sunlit;
    float f=pow(max(.0,1.-abs(dot(outside,ray))),3.);
    float sky=smoothstep(-.42,.31,reflection.y);
    vec3 pool=mix(vec3(.027,.053,.061),vec3(.262,.365,.447),sky*(.32+.68*f));
    float scatter=clamp(spray*.123+foam+.077*f+.124*far,.0,1.);
    vec3 bubble=mix(vec3(.287,.38,.412),vec3(.842,.903,.937),foam);
    bubble=mix(bubble,vec3(1.,.931,.792),sunset*.431+sunlit*.211);
    vec3 water=mix(pool,bubble,scatter);
    water*=.631+.43*thread+.291*globs;
    water*=.833-.134*cloud+.216*sunlit*(.43+.57*max(.0,dot(sun,outside)))-.18*shade;
    water+=glare*vec3(1.32,1.26,1.15)*(.211+.89*(1.-scatter));
    water*=mix(vec3(1.),vec3(.064,.082,.12),night);
    water=mix(water,vec3(.027,.032,.037)*(.43+islands),clamp(scar*3.31,.0,1.));
    ALBEDO=water+lightning*vec3(.63,.81,.94);
    ALPHA=clamp(opacity,.0,.979);
}
