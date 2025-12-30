shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled,fog_disabled;

// One transparent pass. The opaque ground underneath supplies the exact
// stone, leaf litter, light and shadow colours, including at dusk.
uniform sampler2D scene : hint_screen_texture,filter_nearest,repeat_disable;
#include "res://shaders/relief.gdshaderinc"
uniform sampler2D atlas : filter_linear,repeat_disable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D anatomy : filter_nearest,repeat_disable;
global uniform vec2 bw_light_slope;
uniform vec3 bounds[8];
uniform float grid_size;
uniform float clock;
uniform float rain;
uniform vec2 lifetime;
uniform vec4 sense;
varying flat vec4 stamp;
varying flat vec4 effects;
varying flat vec3 joints;
varying vec3 soil;
varying vec2 local;

void vertex(){
    vec2 side=MODEL_MATRIX[0].xz;
    vec2 fore=MODEL_MATRIX[2].xz;
    vec2 anchor=MODEL_MATRIX[3].xz;
    bool drag=INSTANCE_CUSTOM.x>23.5;
    vec3 shape=bounds[min(7,int(INSTANCE_CUSTOM.x/3.))];
    vec2 center=anchor+(drag?0.:shape.z)*fore;
    vec2 extent=drag?.61*vec2(length(side))+.5*abs(fore):shape.x*abs(side)+shape.y*abs(fore);
    vec2 lo=floor((center-extent)*2.);
    vec2 hi=ceil((center+extent)*2.);
    // Green and blue select a lattice tile on very large footprints.
    if(!drag){lo+=round(COLOR.gb*8.)*grid_size;}
    vec2 grid=min(lo+VERTEX.xz,hi);
    vec2 at=grid*.5;
    soil=vec3(at.x,bw_height(at),at.y);
    vec2 v=at-anchor;
    float det=side.x*fore.y-side.y*fore.x;
    local=vec2(v.x*fore.y-v.y*fore.x,side.x*v.y-side.y*v.x)/det;
    stamp=INSTANCE_CUSTOM;
    float age=max(0.,clock-stamp.z);
    float ttl=stamp.w<.5?lifetime.x:lifetime.y;
    float fade=1.-smoothstep(.51,1.,age/ttl);
    float scan=0.;
    if(stamp.w>.5 && sense.w>.0){
        float t=sense.w;
        float range=distance(anchor,sense.xy);
        float wave=t-range/max(1.,sense.z);
        scan=smoothstep(-.06,.14,wave)*(1.-smoothstep(.69,3.37,wave));
        scan*=1.-smoothstep(11.,min(20.,max(12.,sense.z)),range);
        scan*=1.-smoothstep(5.,16.,age);
    }
    float carried=(1.-COLOR.a)*(1.-smoothstep(.31,5.87,age));
    effects=vec4(fade*COLOR.r,scan,length(fore)/length(side),carried);
    joints=vec3(COLOR.gb*2.-1.,length(fore));
    // Same triangles as the terrain, raised by only a few millimetres.
    POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(soil+vec3(0.,.003,0.),1.);
}

float oval(vec2 p,vec2 radius){
    return (length(p/radius)-1.)*min(radius.x,radius.y);
}
float line(vec2 p,vec2 a,vec2 b,float r,float s){
    vec2 v=b-a;
    float t=clamp(dot(v,p-a)/max(dot(v,v),.000001),0.,1.);
    return length(p-a-v*t)-mix(r,s,t);
}
float join(float a,float b,float k){
    float h=max(k-abs(a-b),0.)/k;
    return min(a,b)-h*h*.25*k;
}

float hoof(vec2 p,int count){
    // Raised frog and heel of a single hoof, or the split, pointed toes
    // of a cloven hoof. Rear dewclaws leave shallower separated pits.
    float heel=oval(vec2(abs(p.x)-.091,p.y+.184),vec2(.029,.036));
    if(count==1){
        float wall=oval(p-vec2(.0,.039),vec2(.165,.199));
        float gap=oval(p+vec2(.0,.026),vec2(.101,.171));
        float frog=line(p,vec2(.0,-.116),vec2(.0,.088),.058,.007);
        return min(max(wall,-gap),frog);
    }
    float split=abs(p.x)-(.083+.097*p.y);
    float taper=clamp(1.-.89*p.y,.61,1.19);
    float d=oval(vec2(split,p.y-.053),vec2(.071*taper,.174));
    if(count==3){
        d=oval(vec2(abs(p.x)-.134-.039*p.y,p.y-.012),vec2(.049*taper,.141));
        d=min(d,oval(p-vec2(.0,.068),vec2(.061*taper,.186)));
    }
    return min(d,heel);
}

float footprint(vec2 p,int row,float nail){
    int kind=row/3;
    int count=row-kind*3+(kind==4?1:(kind==2 || kind==5)?2:3);
    if(kind==4){return hoof(p,count);}
    // Metacarpal pad. The upper point and paired heel lobes stay clear
    // of the digital pads, even on a five-toed foot.
    vec2 q=vec2(abs(p.x),p.y);
    float d=oval(q-vec2(.0,.006),vec2(.116,.111));
    d=join(d,oval(q-vec2(.087,-.049),vec2(.059,.073)),.03);
    d=join(d,oval(q+vec2(0.,.081),vec2(.051,.054)),.014);
    if(kind==1){d=oval(q-vec2(.0,.013),vec2(.118,.127));}
    if(kind==2){d=oval(q+vec2(.0,.023),vec2(.101,.18));}
    if(kind==5){d=oval(q-vec2(.0,.009),vec2(.058,.079));}
    if(kind==3){d=oval(q-vec2(0.,.112),vec2(clamp(.133+.32*p.y,.064,.226),.163));}
    for(int i=0;i<5;i++){
        if(i>=count){break;}
        vec4 toe=texelFetch(anatomy,ivec2(i,row),0);
        vec2 root=toe.xy;
        vec2 axis=normalize(root);
        float width=count==5?.034:count==4?.042:.055;
        if(kind<3){
            vec2 a=axis;
            a.x*=.653;
            vec2 delta=p-root+a*(kind==2?.064:.026);
            vec2 v=vec2(dot(delta,vec2(a.y,-a.x)),dot(delta,a));
            float r=kind==2?.106:kind==1?.081:.069;
            d=min(d,oval(v,vec2(width,r)));
        }else{
            // Flexible rays, knuckle pads and, for a gecko, a broad tip.
            float thick=kind==5?.024:kind==7?.021:.031;
            float t=dot(p,axis)/length(root);
            float scale=1.+.118*cos(26.*t);
            vec2 base=root*(kind==5?.09:.19);
            d=join(d,line(p,base,root,.041*scale,thick*scale),.013);
            d=min(d,length(p-root)-(kind==7?.052:.034));
        }
        if(abs(nail)>.01){
            vec2 reach=toe.zw*abs(nail);
            vec2 end=root+reach;
            vec2 from=root+reach*(kind<3?.62:.16);
            float r=kind==1?.022:.015;
            if(nail<.0){
                vec2 mid=mix(from,end,.68)+vec2(-.014,.004);
                d=min(d,line(p,from,mid,r*1.28,r));
                d=min(d,line(p,mid,end,r,.004));
            }else{
                d=min(d,line(p,from,end,r,.004));
            }
        }
    }
    return d;
}

void fragment(){
    bool drag=stamp.x>23.5;
    vec2 p=local;
    vec3 grit=texture(grain,soil.xz*.617,-.45).rgb-.5;
    vec3 clods=texture(grain,soil.xz*.134,-.33).rgb-.5;
    // Match Ground's shore, snow belt and marsh. A paw bends grass
    // blades but cuts more deeply into wet silt and loose powder.
    float coast=1.-smoothstep(.18,.83,soil.y+.137*clods.x);
    float frost=smoothstep(97.,159.,soil.y+22.*clods.z+17.*grit.z);
    float fen=smoothstep(424.,528.,soil.z-min(288.,abs(soil.x-40.)*.364)+38.*clods.x);
    float damp=max(rain,max(fen,effects.w));
    float grass=texture(atlas,bw_map_uv(soil.xz)).a;
    grass=smoothstep(.19,.54,grass+.112*clods.y)*(1.-coast);
    float powder=frost*(1.-grass*.71);
    float d=.0;
    float ribs=.0;
    float cover=1.;
    if(drag){
        // Common endpoints and cut angles keep the furrow continuous
        // around a bend. Only exposed ends have a rounded edge.
        vec2 ends=vec2(-p.y-.5,p.y-.5)*effects.z;
        vec2 cap=step(vec2(.96),joints.xy);
        vec2 bevel=joints.xy*(vec2(1.)-cap);
        vec2 cut=ends+p.x*vec2(bevel.x,-bevel.y);
        float seam=max(mix(cut.x,-1.,cap.x),mix(cut.y,-1.,cap.y));
        cover=1.-smoothstep(.001,.018+fwidth(seam)*.54,seam);
        float u=clamp(-cut.x/max(.01,-cut.x-cut.y),.0,1.);
        float travel=stamp.y+u*joints.z;
        // Match the tangents at both cuts with a short Hermite curve.
        float arc=effects.z*u*(1.-u)*mix(-bevel.x,bevel.y,u);
        float tilt=mix(bevel.x,bevel.y,u);
        float side=(p.x-arc)*sqrt(1.+tilt*tilt);
        float lateral=length(vec2(side,max(0.,max(ends.x*cap.x,ends.y*cap.y))));
        d=lateral-.39-.018*sin(3.3*travel);
        ribs=.053*cos(travel*121.+lateral*4.)+.086*cos(lateral*53.)+.137*(1.-smoothstep(.15,.38,lateral));
    }else{
        d=footprint(p,int(stamp.x+.5),stamp.y);
    }
    float px=clamp(fwidth(d)*.58,.002,.058);
    float disturbance=(.012*grit.r+.017*clods.g+.009*grit.b)*(drag?1.7:1.);
    float span=(drag?.049:.024)*(1.+.41*coast+.413*powder+.314*effects.w);
    float aa=max(px,.003);
    float edge=d+disturbance;
    float bed=1.-smoothstep(-aa,aa,edge);
    float lip=smoothstep(-aa,aa,edge)*(1.-smoothstep(span*.19-aa,span+aa,edge));
    float slope=smoothstep(-span*1.7-aa,-aa,edge)*(1.-smoothstep(-aa,aa,edge));
    vec2 dx=dFdx(soil.xz);
    vec2 dy=dFdy(soil.xz);
    vec2 grad=vec2(dFdx(d)*dy.y-dFdy(d)*dx.y,dFdy(d)*dx.x-dFdx(d)*dy.x);
    float sun=dot(grad,bw_light_slope)*sign(dx.x*dy.y-dy.x*dx.y)/max(.000001,length(grad)*length(bw_light_slope));
    float alpha=effects.x*smoothstep(.0,.057,soil.y)*cover;
    if(drag){alpha*=.814;}
    float reveal=effects.y;
    float aura=1.-smoothstep(-.013,.048+aa,edge);
    alpha*=clamp(bed+lip+reveal*aura,0.,1.)*(1.-.45*grass*(1.-reveal));
    if(alpha<.003){discard;}
    vec3 base=textureLod(scene,SCREEN_UV,0.).rgb;
    vec3 stain=mix(vec3(.46,.381,.317),vec3(.596,.492,.369),coast);
    stain=mix(stain,vec3(.308,.246,.214),damp*.76);
    stain=mix(stain,vec3(.338,.491,.547),frost);
    float depth=(.184*grit.y+.136*clods.b+ribs);
    vec3 loam=base*(stain+depth);
    loam+=powder*vec3(.012,.026,.038);
    loam*=1.-slope*(.264+.493*sun);
    // A fresh track leaves a dark wet halo and a thin gleam on the edge.
    loam*=1.-effects.w*.213;
    loam+=base*effects.w*slope*(.047+.292*smoothstep(.071,.398,grit.x));
    vec3 rim=base*(1.11+.56*sun+.39*grit.y)+frost*vec3(.031,.051,.069);
    rim+=vec3(.112,.143,.161)*powder*(.88+.86*clods.y);
    vec3 color=mix(loam,rim,lip/max(.001,lip+bed));
    vec3 signal=stamp.w>2.5?vec3(1.,.236,.102):stamp.w>1.5?vec3(.945,.677,.24):vec3(.221,.921,.711);
    color+=signal*reveal*aura*(.167+.474*lip+.133*bed);
    ALBEDO=max(color,vec3(0.));
    ALPHA=alpha;
}
