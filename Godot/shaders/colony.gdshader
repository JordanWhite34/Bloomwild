shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never;
uniform float clock=0.;
uniform float night=0.;
uniform sampler2D woodland : filter_linear_mipmap,repeat_disable;
uniform vec3 sun=vec3(.294,.867,.403);
uniform vec4 gale=vec4(.638,.77,.0,.0);
uniform float density=1.;
uniform int kind;
uniform float size=1.;
uniform vec3 tint;
#include "res://shaders/relief.gdshaderinc"
uniform sampler2D grain : filter_linear,repeat_enable;
varying vec3 hue;
varying float opacity;
varying vec2 pos;
varying float phase;
varying float wing;
// Integral of a linearly varying local velocity since this particle
// entered the cell. Respawn only when it has faded at the ground.
vec2 carried(float seconds){
    return seconds*(gale.xy+seconds*gale.zw);
}

void vertex(){
    vec4 id=INSTANCE_CUSTOM;
    vec3 local=VERTEX;
    pos=UV;
    phase=id.w*6.283185;
    float t=clock;
    // Keep world-space motion and CPU culling tied to the same origin.
    vec3 center=MODEL_MATRIX[3].xyz;
    vec3 pt=center;
    float a=.0;
    float r=.0;
    float k=1.;
    float fade=1.;
    opacity=1.;
    hue=tint;
    wing=abs(local.x);
    mat3 camera=mat3(INV_VIEW_MATRIX);
    vec3 x=camera[0];
    vec3 y=camera[1];
    vec3 z=camera[2];
    if(kind==0 || kind==1){
        // Airborne seed down and rain use periodic world cells so that
        // turning around does not slide the weather along with the lens.
        bool drops=kind==1;
        float w=drops?31.11:47.694;
        float h=drops?13.:5.132;
        // Whole cycles line up at phase wrap, with a separate lifetime
        // for each particle, independent of its horizontal coordinates.
        float cycles=floor(drops?197.+91.*id.w:20.+8.*id.w);
        float age=fract(1.-id.z+t*(cycles/6.283185307));
        float lifetime=256./cycles;
        vec2 flow=carried(age*lifetime)*(drops?1.34:.649);
        vec2 motion=vec2(sin(id.z*63.1+t*38.),cos(id.x*87.64+t*27.));
        vec2 grid=id.xy*w+flow+motion*(drops?.031:.188);
        pt.xz=mod(grid-center.xz+w*.5,w)-w*.5+center.xz;
        float ground=bw_height(pt.xz);
        float extra=(1.-age)*h;
        pt.y=max(.0,ground)+extra;
        float dist=length(pt-CAMERA_POSITION_WORLD);
        fade=smoothstep(.39,2.63,dist)*(1.-smoothstep(w*.296,w*.476,dist));
        fade*=smoothstep(.0,.29,extra)*(1.-smoothstep(h*.73,h,extra));
        if(drops){
            float stretch=.091+.163*id.w;
            vec2 slope=-gale.xy*(1.34*lifetime/h);
            local=x*local.x*.0059+normalize(vec3(slope.x,1.,slope.y))*local.y*stretch;
            hue=vec3(.59,.724,.771)*(1.-night*.447);
            opacity=.306*density;
        }else{
            k=(.011+.022*id.z)*size*(1.+night*.226);
            float flash=.671+.31*sin(t*88.+phase*7.441+pt.x*2.);
            float glow=.19+smoothstep(.08,.91,flash);
            opacity=flash*.927;
            hue=mix(tint,vec3(.549,1.18,.623),night)*(1.+glow*night*1.16);
            local=(x*local.x+y*local.y)*k;
        }
    }else if(kind==2 || kind==3){
        // Differential wingbeat and banking for moths and long-winged gliders.
        bool insects=kind==2;
        a=(insects?.823:.095)*(t*(.684+id.r*.546)+id.g*9.43)+id.w*5.29;
        r=(insects?1.128:13.82)*(.36+id.b*1.293)*size;
        float flap=t*(insects?24.17:5.136)*(.72+id.w*.663)+phase;
        float rise=sin(2.417*a+phase+id.z*72.483);
        float roll=.33*sin(1.847*a+.214*phase);
        pt.xz+=vec2(cos(a),sin(a)*.639)*r;
        pt.y+=(insects?.761:3.427)*(id.g-.5+.387*rise+.083*sin(flap*.5))*size;
        if(!insects){
            pt.z+=1.918*id.w;
            pt.y+=3.861*id.x;
        }
        k=(.628+.757*id.w)*size;
        float stroke=insects?.887:.465;
        float y0=local.y;
        float wave=sin(flap-.419*wing);
        local.y+=wing*wave*stroke;
        local.x*=1.-.264*abs(wave);
        local.xy=mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*local.xy;
        local=(vec3(-cos(a),.0,-sin(a))*local.x+vec3(.0,local.y,0.)+vec3(-sin(a),.0,cos(a))*local.z)*k;
        hue*=.77+.497*id.x;
        hue*=mix(1.37,.526,smoothstep(.61,1.,abs(UV.x*2.-1.)));
        if(insects)hue*=.848+night*.466;
        opacity=insects?.93:.967;
    }else if(kind==4){
        // Falling leaf litter with a corkscrew descent.
        float cycles=floor(29.+9.*id.w);
        float age=fract(1.-id.z+t*(cycles/6.283185307));
        vec2 grid=id.xy*34.13+.614*carried(age*(256./cycles))+.244*vec2(sin(t*41.+phase),cos(t*54.+phase));
        pt.xz=mod(grid-center.xz+17.065,34.13)-17.065+center.xz;
        float ground=bw_height(pt.xz);
        float y0=1.-age;
        pt.y=max(.0,ground)+7.23*y0;
        fade=smoothstep(.0,.073,y0)*(1.-smoothstep(.7,1.,y0))*(1.-smoothstep(10.,16.,length(pt-center)));
        // Mix the crowns at release and downwind. The samplers share
        // the water renderer's tree survey. Empty ridgelines stay clear.
        vec2 origin=pt.xz-.614*carried(age*(256./cycles));
        vec2 origin_uv=(origin+vec2(1600.,1792.))/3200.;
        vec2 leaf_uv=(pt.xz+vec2(1600.,1792.))/3200.;
        float wood=textureLod(woodland,origin_uv,2.).g*.794+textureLod(woodland,leaf_uv,3.).g*.206;
        fade*=smoothstep(.008,.198,wood)*density;
        fade*=smoothstep(1.86,4.72,length(pt-INV_VIEW_MATRIX[3].xyz));
        // Roll about the long axis, then tip into the breeze. The folded
        // halves see different amounts of sunlight as the leaf tumbles.
        float yaw=t*139.+phase;
        float roll=t*88.+phase+.887*sin(t*155.+phase);
        float pitch=.51*sin(t*106.+phase)+.231*sin(t*207.+phase);
        float curl=.306*sign(pos.x-.5)+pos.y*.82-.16;
        vec3 blade=normalize(vec3(-curl,1.,.71*pos.y-.172));
        mat2 twist=mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)));
        mat2 lean=mat2(vec2(cos(pitch),sin(pitch)),vec2(-sin(pitch),cos(pitch)));
        mat2 turn=mat2(vec2(cos(yaw),-sin(yaw)),vec2(sin(yaw),cos(yaw)));
        local.xy=twist*local.xy;
        local.yz=lean*local.yz;
        local.xz=turn*local.xz;
        blade.xy=twist*blade.xy;
        blade.yz=lean*blade.yz;
        blade.xz=turn*blade.xz;
        local*=.055+.049*id.w;
        float light=abs(dot(blade,sun));
        float red=fract(5.41*id.g+3.76*id.w);
        hue=mix(vec3(.211,.166,.045),vec3(.531,.178,.046),red);
        hue=mix(hue,vec3(.587,.419,.102),smoothstep(.59,.97,id.r));
        hue*=mix(.387,1.25,light)*(.82+.294*id.b)*(1.-.817*night);
    }else if(kind==9){
        // A warm column under an old tree. Real folded leaves, with
        // different curl, spin, and updraft at each distance from its eye.
        float seconds=t*density;
        float height=fract(id.b+seconds*(.163+.157*id.g));
        float yaw=phase+seconds*(.934+.335*id.g)+height*2.67;
        float r0=.837+2.54*id.r+height*.83;
        vec3 radial=vec3(cos(yaw),0.,sin(yaw));
        vec3 travel=normalize(vec3(-radial.z,.82+1.24*id.r,radial.x));
        float wave=seconds*(3.17+2.6*id.b)+phase;
        vec3 across=normalize(radial*cos(wave)+cross(travel,radial)*sin(wave));
        vec3 normal=cross(across,travel);
        pt+=radial*(r0+.314*sin(wave*.862))+vec3(.0,height*14.2,.0);
        local=(across*local.x+normal*local.y+travel*local.z)*(.092+.097*id.w);
        float illumination=.375+.696*abs(dot(normal,sun));
        hue=mix(vec3(.322,.155,.038),vec3(.914,.598,.173),id.g)*illumination*(1.-.614*night);
        fade=smoothstep(.009,.133,height)*(1.-smoothstep(.671,1.,height));
        opacity=(1.-smoothstep(43.,70.,length(pt-CAMERA_POSITION_WORLD)))*.938;
    }else if(kind==6 || kind==7){
        // Steam and clinkers have the same source but different trajectories.
        bool spark=kind==7;
        float u=fract(id.x+t*(spark?.324+.162*id.z:.077+.033*id.z));
        float theta=id.y*6.283+2.91*u;
        float spread=.144+u*(.733+1.711*id.z);
        vec2 wind=gale.xy*(3.45*u*u);
        pt.xz+=size*(spread*vec2(cos(theta),sin(theta))*(spark?.997:.63)+wind);
        pt.y+=size*(spark?u*(7.51-4.44*u):u*(7.77+1.19*id.w));
        k=(spark?.008+.013*id.z:.451+u*1.61+.36*id.w)*size;
        local=k*(x*local.x+y*local.y*(spark?1.82:1.146));
        opacity=(spark?.896:.103)*smoothstep(.0,.244,u)*(1.-smoothstep(.537,1.,u));
        fade=smoothstep(1.41,4.1,length(pt-CAMERA_POSITION_WORLD));
        if(spark)hue*=1.3+.78*id.w;
        else hue=mix(vec3(.418,.322,.286),vec3(.697,.717,.727),u)*(1.-.713*night);
    }else if(kind==8){
        float q=t*.092+phase;
        float u=fract(.5+id.x+.11*sin(q));
        pt.xz+=vec2((id.z-.5)*13.7,(id.y-.5)*10.2)+vec2(.967*sin(q),.51*cos(q));
        pt.y+=.144+.695*id.x+.141*sin(2.117*q);
        local=x*local.x*(2.287+3.89*id.y)+y*local.y*(.317+.694*id.z);
        opacity=(.076+.054*id.w)*density;
        hue*=.59-.445*night;
        float dist=length(pt-CAMERA_POSITION_WORLD);
        fade=smoothstep(3.1,7.4,dist)*(1.-smoothstep(33.,46.,dist));
    }else{
        // Lift chaff in spirals through a column of cool ground mist.
        // A few broad, translucent billows show the direction from afar.
        float u=fract(id.z+t*(.161+.152*id.x));
        float angle=t*(1.42+.34*id.z)+phase+u*3.74;
        float radius=(.423+.728*id.r+.41*u)*size;
        vec3 radial=vec3(cos(angle),0.,sin(angle));
        pt+=radius*radial+vec3(.258*sin(t+phase),5.45,.148*cos(t*2.+phase))*u;
        float wisp=step(.684,id.g);
        wing=wisp;
        vec3 tangent=vec3(-radial.z,.639+.756*u,radial.x);
        vec3 seed=(tangent*local.x*mix(.021,.062,id.g)+y*local.y*.016)*(.74+.26*sin(phase+t*5.32));
        vec3 fog=x*local.x*(.469+.529*id.z)+y*local.y*(.411+.786*id.g);
        local=mix(seed,fog,wisp);
        fade=smoothstep(.012,.146,u)*(1.-smoothstep(.621,1.,u));
        float distance_fade=1.-smoothstep(49.,93.,length(pt-CAMERA_POSITION_WORLD));
        opacity=distance_fade*mix(.581+.134*sin(t*4.+phase),.109,wisp);
        hue=mix(hue*mix(vec3(.83,.52,.14),vec3(.995,.973,.816),id.w),vec3(.69,.777,.78),wisp)*(1.-.591*night);
    }
    opacity*=fade;
    POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pt+local,1.);
}
void fragment(){
    float a=opacity;
    if(kind==0){
        float d=length(pos*2.-1.);
        a*=.813*exp(-8.86*d*d)+.159*exp(-2.6*d*d);
    }
    if(kind==1)a*=smoothstep(.0,.27,pos.y)*(1.-smoothstep(.67,1.,pos.y));
    if(kind==5){
        vec2 q=pos*2.-1.;
        float n=texture(grain,pos*.314+vec2(phase,.067*clock)).r;
        float billow=exp(-3.912*dot(q,q))*(.32+1.34*n);
        float husk=1.-smoothstep(.146,.912,abs(q.x)+abs(q.y)*.614);
        a*=mix(husk,billow,wing);
    }
    vec3 pigment=hue;
    if(kind==4 || kind==9){
        float x=abs(2.*pos.x-1.);
        float y=pos.y;
        vec2 freckle=texture(grain,pos*vec2(.058,.172)+phase).gb;
        float rib=1.-smoothstep(.018,.104,x);
        float pin=abs(fract(y*7.67-x*(.71-x*.264)+.28)-.5);
        float vein=(1.-smoothstep(.007,.082,pin))*(1.-x);
        float fold=.826+.217*step(.5,pos.x);
        pigment*=fold*(.788+.393*freckle.x+.34*vein+.47*rib);
        pigment*=1.-.284*smoothstep(.89,1.,x)-.44*smoothstep(.68,.842,freckle.y);
        a*=.953;
    }
    if(kind==6 || kind==8){
        vec2 q=pos*2.-1.;
        vec2 u=q*.047+vec2(clock*.0071,phase);
        float ripple=texture(grain,u).b+.441*texture(grain,u*2.17+phase).b;
        a*=max(.0,1.-smoothstep(.11,1.,length(q)+.244*ripple-.121))*(.641+.371*ripple);
    }
    if(kind==7)a*=1.-smoothstep(.0,1.,length(pos*2.-1.));
    if(kind==2){
        float veins=abs(sin(16.*pos.x-4.*pos.y));
        a*=.864+.118*veins;
    }
    ALBEDO=pigment;
    ALPHA=clamp(a,0.,1.);
}

