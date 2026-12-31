shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 anatomy;
uniform int exposed_skin=0;
#include "res://shaders/shank.gdshaderinc"
#include "res://shaders/canopy.gdshaderinc"
#include "res://shaders/dermis.gdshaderinc"
#include "res://shaders/horn.gdshaderinc"
#include "res://shaders/folds.gdshaderinc"
#include "res://shaders/body_shade.gdshaderinc"
#include "res://shaders/pull.gdshaderinc"
#include "res://shaders/fibers.gdshaderinc"
uniform float coldlight=0.;
uniform float iridescence=0.;
uniform float center_y;
uniform vec4 coat_length;
uniform float marking_scale = 1.;
uniform int pattern;
uniform int surface_type;
uniform vec3 saddle;
uniform vec3 under_color;
// Feeding groups carry pigment on a common anatomical mesh. Reconstruct
// its underside transition in the native swatches before applying marks.
uniform vec4 wild_root = vec4(0.);
uniform vec3 wild_tip;
uniform vec3 wild_coat;
#include "res://shaders/markings.gdshaderinc"
uniform float hair_length = .81;
uniform sampler2D ink_texture : filter_linear,repeat_disable;
uniform sampler2D noise_tile : filter_linear_mipmap,repeat_enable;
uniform sampler2D relief : filter_linear_mipmap,repeat_enable;
uniform bool painted=false;
uniform bool model_preview=false;
uniform sampler2D model_delta : filter_linear,repeat_disable;
varying float displacement;
uniform bool simple=false;
instance uniform float conceal=0.;
instance uniform float variety : hint_range(-1.,1.)=0.;
instance uniform float pain: hint_range(0.,1.) = 0.;
instance uniform float moonwash=0.;
instance uniform float wet: hint_range(0.,1.) = 0.;
instance uniform float sense: hint_range(0.,1.) = 0.;
instance uniform vec3 outline_tint = vec3(.13,.47,.34);
instance uniform float outdoor=0.;
instance uniform float player_light=0.;
instance uniform float juvenile=0.;
varying vec3 pose_world;
varying vec4 skin;
varying vec4 coords;

// Thin-film interference. The optical path shortens toward the edge of
// the animal, so every hue slides toward the blue as the view turns.
vec3 film_color(float path,float facing){
    float inside=sqrt(1.-(1.-facing*facing)*.462);
    return .5+.5*cos(6.2832*(path*inside*vec3(1.,1.196,1.427)+vec3(.0,.03,.08)));
}

float grain(vec2 p){
    vec2 u=fract(p);
    return texture(noise_tile,(floor(p)+u*u*(3.-2.*u)+.5)/256.,-.75).r;
}
#include "res://shaders/cornea.gdshaderinc"
#include "res://shaders/patagium.gdshaderinc"
#include "res://shaders/distant_coat.gdshaderinc"
vec4 markings(){
    vec2 uv=vec2(coords.x,atan(coords.y,coords.z)/6.28318531+.5);
    vec2 dim=vec2(2048.,768.);
    vec2 origin=vec2(0.);
    if(skin.w>1.5){
        dim=vec2(340.,496.);
        origin=vec2((floor(skin.w+.5)-2.)*340.,768.);
    }
    return texture(ink_texture,(origin+vec2(.6)+(dim-1.2)*uv)/vec2(2048.,1264.));
}
// Sample a one-pixel triangle around the center. The finite differences
// retain the fine specular grain without 2x2 screen-quad block artifacts.
vec3 relief_triangle(vec2 uv,vec2 dx,vec2 dy,vec2 rate,vec4 channel){
    uv-=(dx+dy)/3.;
    float a=dot(channel,textureGrad(relief,uv,dx*rate,dy*rate));
    float b=dot(channel,textureGrad(relief,uv+dx,dx*rate,dy*rate));
    float c=dot(channel,textureGrad(relief,uv+dy,dx*rate,dy*rate));
    return vec3((a+b+c)/3.-.5,b-a,c-a);
}
// Keep the relief in the neutral anatomy as joints turn. The original paint
// coordinates change density between tail, torso, neck and skull. Refit only
// this fine layer in physical units, and wrap whole tiles round every section.
// Native leg strips and purchased limb shafts share the arc-length and
// angular atlas. Older rigid parts are marked x=0, y=0 on every vertex.
bool fitted_shaft(){
    return skin.w>8.5 && skin.w<10.5 && coords.w>.005 && coords.w<.26 && (coords.x>.00001 || abs(coords.y)>.00001);
}
vec3 fibers(float blotch,float crease,float y){
    bool furry=surface_type==2;
    bool plumed=surface_type==3;
    float pitch=furry?1.67/max(.59,hair_length):plumed?2.17:2.71;
    float rings=furry?4.:7.;
    float angle=atan(coords.y,coords.z)/6.28318531;
    vec2 uv;
    if(skin.w<1.5){
        vec4 portion=clamp((coords.x-vec4(0.,.299,.705,.795))/vec4(.299,.406,.09,.205),0.,1.);
        float along=dot(coat_length,portion);
        rings=max(3.,round(rings*anatomy.z));
        uv=vec2(pitch*along,rings*angle);
        // Guard hairs sweep down from the spine as they run towards the tail.
        if(furry){
            float radial=max(1.,length(coords.yz));
            uv.y+=.284*coords.y*skin.z/radial;
            if(coords.w>.263){
                uv.y+=(coords.w-.4)*.1814;
                uv.x-=.163*(radial-1.);
            }
        }
    }else if(skin.w<7.5 || fitted_shaft()){
        rings=furry||plumed?2.:3.;
        float along=coords.w>.005 && coords.w<.26?(coords.w-.01)*50.:coords.x*1.56;
        uv=vec2(-along*pitch,angle*rings);
        if(furry||plumed){
            float side=2.*mod(floor(skin.w+.5),2.)-1.;
            uv.y+=side*(.694*smoothstep(-.572,.228,y)+.126*coords.x);
            if(furry && coords.w>.263)uv+=vec2(.141*(1.-length(coords.yz)),(coords.w-.4)*.111);
        }
    }else{
        // Toes and fitted shafts have no painted cylinder.
        float x=abs(skin.x);
        vec2 paw=vec2(-skin.z+.38*skin.y,x+.41*skin.y);
        vec2 shaft=vec2(skin.y-.23*x,skin.z+.61*x);
        uv=(skin.w<8.5?paw:shaft)*vec2(pitch,2.63);
    }
    uv+=vec2(.047*blotch+.012*crease,.033*blotch+.011*crease);
    vec2 dx=dFdx(uv);
    vec2 dy=dFdy(uv);
    dx.y-=round(dx.y/rings)*rings;
    dy.y-=round(dy.y/rings)*rings;
    vec4 channel=surface_type==0?vec4(1.,0.,0.,0.):furry?vec4(0.,0.,1.,0.)
                :plumed?vec4(0.,0.,0.,1.):vec4(0.,1.,0.,0.);
    // On plumage the softer contour feathers thin into scutes above the feet.
    if(plumed && skin.w>1.5){
        float bare=skin.w>7.5 && !fitted_shaft()?1.:smoothstep(.31,.56,coords.x);
        channel=mix(channel,vec4(1.,0.,0.,0.),bare);
    }
    vec2 rate=furry?vec2(.324,.891):vec2(.891);
    return relief_triangle(uv,dx,dy,rate,channel);
}
// Fawn marks sit in the living coat, before the player's paint. Follow
// the curve of each rib with two irregular broken rows of pale tufts
// and a softer countershade reaching under the flank. This uses only
// neutral space so the same marks survive every pose and detail level.
vec3 first_coat(vec3 c,vec3 p,float strength,float z,float y,float dapple,
        float crease,float blotch,float wash){
    float width=abs(p.x)/max(.17,anatomy.z);
    float flank=smoothstep(.118,.322,width)*(1.-smoothstep(.784,1.19,abs(z+.044)));
    float cover=flank*smoothstep(-.568,-.221,y)*(1.-smoothstep(.291,.541,y));
    float spread=sin(3.137*z+.51*wash)+.214*sin(9.813*z+1.38*y);
    float arc=y-.038*spread-.096*z*z+.024*blotch;
    vec2 group=vec2(z*5.291+.264*sin(12.41*z)+.727*y,arc*6.648);
    group+=vec2(.807,.594)+vec2(.123*blotch,.067*crease);
    group.x+=floor(group.y)*.437;
    vec2 cell=fract(group)-.5;
    vec4 seed=textureLod(noise_tile,(floor(group)+.5)/256.,0.);
    vec2 center=cell-.213*(seed.xy-.5);
    float edge=.08*dapple+.053*crease;
    vec2 q=vec2(center.x-.474*center.y*(wash-.3),center.y);
    q.x*=.633+.271*seed.g;
    float fleck_edge=length(q)+edge;
    float blur=clamp(.391*length(fwidth(vec2(z*5.291,arc*6.648))),.043,.31);
    float row=1.-smoothstep(.283,.399,abs(arc-.012));
    float split=smoothstep(.013,.324,seed.b+.207*blotch+.077*spread);
    float radius=.134+.152*seed.a;
    float spots=(1.-smoothstep(radius-blur,radius+blur,fleck_edge))*split*row;
    float flecks=1.-smoothstep(.093,.293,abs(arc+.071+.073*spread+.027*blotch));
    float hair=smoothstep(.366,.72,wash+.297*blotch+.18*dapple);
    float belly=1.-smoothstep(-.411,.022,y+.041*blotch);
    vec3 warm=vec3(.653,.539,.409);
    vec3 gold=mix(under_color,warm,.661);
    vec3 down=max(c*vec3(1.22,1.176,1.12),gold);
    float amt=strength*cover;
    float luster=clamp(.312*belly+.21*flecks*hair+.789*spots,.0,1.);
    return mix(c,down,amt*luster);
}
void vertex(){
    skin=CUSTOM0;
    coords=CUSTOM1;
    displacement=0.;
    if(pulling>0)fitting_preview(VERTEX,NORMAL,skin.xyz);
    if(model_preview && skin.w>.5 && skin.w<7.5){
        // Edits use the skin coordinates shared by all levels of detail.
        float sheet=round(skin.w)-1.;
        float turn=atan(coords.y,coords.z)/6.28318531+.5;
        vec2 p=vec2(clamp(coords.x,0.,1.)*255.+.5,98.*sheet+1.5+turn*96.)/vec2(256.,686.);
        float d=textureLod(model_delta,p,0.).r*255.-128.;
        float width=anatomy.z*(.54-.3*(1.-smoothstep(0.,.35,coords.x))-.25*smoothstep(.6,.93,coords.x));
        if(sheet>.5)width=mix(.206,.087,smoothstep(.17,.82,coords.x))*(1.-smoothstep(.794,.933,coords.x));
        displacement=d*.00304*width;
        VERTEX+=NORMAL*displacement;
    }
    if(surface_type==2 && skin.w>.5 && skin.w<7.5 && coords.w>.263){
        float water=max(wet,bw_climate.w*outdoor);
        groom_motion(VERTEX,NORMAL,skin,coords,UV,water,TIME,outdoor);
    }else if(!simple && surface_type==3 && skin.w>.5 && skin.w<7.5 && coords.w>.548){
        contour_wind(VERTEX,NORMAL,skin,coords,max(wet,bw_climate.w*outdoor),TIME,outdoor);
    }
    body_contact=.0;
    muscle_tone=.0;
    if(!IN_SHADOW_PASS && skin.w> -7.5 && occluder_count>0){
        body_contact=contact_angle(VERTEX,NORMAL);
        if(skin.w>.37 && skin.w<7.5){
            muscle_tone=muscle_planes(skin,coords,smoothstep(.019,.814,COLOR.a));
        }
    }
    pose_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    // Collapse the obsolete catchlight beads and radial spokes. The original
    // baked fauna (coords.z == 1) retain their legacy geometry.
    if(skin.w < -7.5 && coords.z > 4.5) VERTEX=vec3(0.);
}
void fragment(){
    if(conceal>.001){
        float coverage=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
        if(coverage<conceal)discard;
    }
    vec3 pos=skin.xyz;
    float rain_film=bw_climate.w*outdoor;
    // Alpha holds the join painted by the anatomical fit. Both sides
    // of a moving socket take grain from the same neutral 3D position.
    // Ignore the chart on guard hairs and their optical highlights.
    float seam=1.-smoothstep(.018,.967,COLOR.a);
    vec3 skin_axis=furrow_axis(pos);
    vec3 flank_guide=vec3(1.,.26+.203*sin(3.7*pos.y),.27+.254*sin(pos.z*3.369));
    // Turn back onto the local projection as the hide wraps under
    // the belly or around the hindquarter. Sharing the lateral plane
    // on a rear-facing surface would smear detail along its width.
    float facing=smoothstep(.092,.839,abs(skin_axis.x));
    skin_axis=mix(abs(skin_axis),normalize(flank_guide),.814*seam*facing);
    float x=abs(pos.x);
    float z=pos.z/anatomy.x;
    float y=(pos.y-center_y-anatomy.y*clamp(z,-1.,1.))/anatomy.z;
    vec3 c=COLOR.rgb;
    if (wild_root.w>.5 && skin.w>.37) {
        vec3 shaft=wild_tip-wild_root.rgb;
        float u=clamp(dot(c-wild_root.rgb,shaft)/max(dot(shaft,shaft),.022),.0,1.);
        float dark=clamp(dot(c,vec3(.63,1.25,.25)),.0,1.);
        vec3 source=mix(wild_root.rgb,wild_tip,u);
        vec3 dye=mix(wild_coat,under_color,u);
        c=mix(c,clamp(dye*clamp((c+.018)/(source+.018),vec3(.276),vec3(1.74)),vec3(.0),vec3(1.)),smoothstep(.087,.369,dark));
    }
    bool shaft_layer=fitted_shaft();
    bool leg_skin=(skin.w>1.5 && skin.w<7.5) || shaft_layer;
    if(surface_type==1){
        // Return a little of the warm skin to the dark hock and ankle,
        // retaining the pigment break and the hoof or nail bed.
        float ankle=leg_skin?smoothstep(.371,.859,coords.x):0.;
        ankle+=skin.w>7.5 && !shaft_layer?.741:0.;
        c=mix(c,under_color*.627,.537*ankle);
    }
    float scale=1./max(.1,marking_scale);
    float taper=1.-smoothstep(-.37,.04,pos.z-anatomy.w);
    float torso=1.-step(1.5,skin.w);
    float spine=smoothstep(-.19,.26,y);
    float amount=mix(smoothstep(-.748,-.241,y),smoothstep(-.428,-.18,y),torso)*taper;
    amount=mix(amount,smoothstep(-.629,-.221,y)*taper,seam);
    vec2 st=vec2(z+.176*x,y+.769*x);
    float micro=grain(st*117.)-.5;
    float crease=grain(st*25.)-.5;
    float blotch=grain(st*7.67+.176*crease)-.5;
    float wash=grain(st*4.27+.17*crease);
    float highlight=leg_skin?0.:clamp(coords.w,0.,1.);
    float luminous=max(-coords.w,0.);
    vec3 photophores=vec3(0.);
    bool tuft=surface_type==2 && skin.w>.5 && skin.w<7.5 && coords.w>.263;
    bool plume=surface_type==3 && skin.w>.5 && skin.w<7.5 && coords.w>.548;
    if(tuft || plume)highlight=0.;
    if(tuft){
        // Ribbons begin at full width with a shaded base. Under dense fur
        // that gives depth. On a thinly furred haunch the same base shows
        // as a dark square, so narrow each root and match it to the coat.
        float along_hair=length(coords.yz)-1.;
        float across_hair=abs(coords.w-.4)*9.62;
        float opened=smoothstep(-.02,.27,along_hair);
        if(across_hair>.12+.9*opened+.21*micro)discard;
        c*=mix(leg_skin?1.44:1.17,1.,smoothstep(.0,.47,along_hair));
    }
    bool is_bill=skin.w< -6.5 && skin.w> -7.5 && coords.z>3.5 && coords.w>1.6 && coords.w<3.31;
    bool is_pincer=skin.w< -6.5 && skin.w> -7.5 && coords.z>3.5 && coords.w>3.69;
    if(is_bill || is_pincer)highlight=.101;
    float bump=0.;
    vec2 painted_slope=vec2(0.);
    float rough=.65;
    float soft=0.;
    float distant_relief=0.;
    vec2 relief_slope=vec2(0.);
    float damp=.0;
    float film=.0;
    float occlusion=1.;
    vec3 coal=mix(c*vec3(.413,.441,.488),vec3(.067,.058,.068),.411);
    if(skin.w>.37) {
        float mark=0.;
        float light_spot=0.;
        float strength=mark_detail.x;
        float spread=mark_detail.y-1.;
        float scatter=mark_detail.z;
        float shift=mark_detail.w;
        vec2 ground=st+vec2(shift*.727,shift*.123);
        float ripple=blotch*.581+crease*.168+micro*.043;
        float gap=1.-scatter*(1.-smoothstep(.071,.511,wash+.42*crease+.079*micro));
        if(pattern==0){
            float k=grain(ground*6.71*scale+vec2(.65*crease+1.02*blotch,.34*blotch))
                +.239*spread+.181*scatter*ripple;
            mark=.872*smoothstep(.468,.592,k);
            light_spot=smoothstep(.676,.784,k);
        }else if(pattern==1){
            float phase=z*25.65*scale+1.42*sin(5.17*y-1.528*z)+x*8.948+1.161*blotch+.213*micro
                       +shift*7.841+scatter*(blotch+crease*.451);
            float depth=clamp(.134+.81*spine+.684*wash-.267*abs(y),0.,1.);
            float w=sin(phase)+.288*sin(phase*1.931+2.39*y)+.593*spread;
            mark=smoothstep(.24-depth*.613,.469-depth*.51,w)*depth;
            light_spot=smoothstep(.836,1.014,w)*smoothstep(.45,.822,wash+spine*.28);
        }else if(pattern==2){
            // A mantle with a lighter, fractured midrib. Vary its width
            // with the back, neck and tail instead of projecting a slab.
            float side=abs(coords.y)/max(1.,length(coords.yz));
            float crosscut=sin(15.62*z+3.71*y+shift*10.14+1.381*blotch);
            float line=cos(z*4.36+shift*5.741);
            float field=grain(vec2(ground.x*38.17,ground.y*8.56)+vec2(blotch,.193*crease))-.5;
            float barb=.041*crosscut+.172*field+.055*micro+.093*crease;
            float stripe=(.596*x/max(.36,anatomy.z)+.404*side)*scale
                 +.121*blotch+.058*line+scatter*(barb-.096*ripple)+.31*shift-.272*spread;
            float dorsum=smoothstep(-.132,.427,coords.z)*torso;
            float comb=smoothstep(.12,.47,wash+.262*crosscut+.471*crease+field*.499);
            mark=(1.-smoothstep(.424,.681,stripe))*dorsum;
            light_spot=(1.-smoothstep(.16,.361,stripe))*dorsum*mix(1.,.427+.579*comb,scatter);
            light_spot+=.418*comb*smoothstep(.292,.517,stripe)*(1.-smoothstep(.531,.748,stripe))*dorsum;
        }else if(pattern==4){
            float marble=sin(13.9*scale*(ground.y+.352*ground.x+.286*blotch+.035*micro)+sin(x*21.+crease)+scatter*ripple)+.45*spread;
            mark=smoothstep(.1,.75,marble);
            light_spot=smoothstep(.79,.99,marble);
        }else if(pattern==5){
            vec2 pt=ground*vec2(5.9,5.2)*scale+.17*vec2(blotch,crease)+.068*micro;
            float radius=.619;
            vec2 center=floor(pt);
            for(int j=-1;j<=1;j++){
                for(int k=-1;k<=1;k++){
                    vec2 i=vec2(float(k),float(j));
                    vec2 seed=texture(noise_tile,(center+i+.5)/256.).rg;
                    radius=min(radius,length(fract(pt)-i-.5-(seed-.5)*.671));
                }
            }
            radius=(radius+.19*scatter*ripple)/(.997+.642*spread);
            mark=(1.-smoothstep(.292,.387,radius))*smoothstep(.08,.22,radius+.212*crease);
            light_spot=.67*(1.-smoothstep(.094,.181,radius));
        }else if(pattern==6){
            float along=z+.71*shift;
            float s=y+.321-.986*along*along+.193*blotch+.036*micro+.691*spread+.431*scatter*ripple;
            mark=smoothstep(-.1,.12,s);
            light_spot=smoothstep(.064,.238,s);
            if(surface_type==2){
                vec2 axes=coords.yz/max(1.,length(coords.yz));
                vec3 tip=sable_cape(c,saddle,under_color,along,abs(axes.x),axes.y+.262*spread,
                    skin.w,y,crease,blotch,micro);
                c=mix(c,tip,clamp(strength*gap,0.,1.15));
                mark=0.;
                light_spot=0.;
            }
        }
        // A ribbon of embedded light organs follows the unposed flanks.
        // The spacing and offset controls also move the two satellite rows.
        // In the studio the viewer can inspect their full nocturnal color.
        float lamp=coldlight*mix(1.,smoothstep(.326,.926,bw_climate.x),step(.01,outdoor));
        if(lamp>.001){
            float line=.116+.182*sin(5.497*pos.z/anatomy.x)+.112*blotch;
            vec2 strand=vec2((pos.z+.23*x)*scale*5.317+4.*shift,(y-line)*5.759);
            float row=floor(strand.y+.5);
            strand.x+=.431*row+.127*crease;
            vec2 node=floor(strand+.5);
            float cycle=fract(sin(dot(node,vec2(21.24,18.781)))*931.342);
            vec2 center=fract(strand+.5)-.5;
            center.y+=.163*(cycle-.5)+.062*micro;
            center.x+=.217*(cycle-.5);
            float span=(.167+.067*cycle+.034*spread)/(1.+.466*abs(row));
            float radius=length(center*vec2(.929,.831));
            float tip=1.-smoothstep(span*.476,span*1.237,radius);
            float glow=1.-smoothstep(.0,.48,radius);
            float islands=1.-smoothstep(.38,2.879,abs(row));
            float edge_light=smoothstep(.153,.427,x+.161*pos.y)*amount;
            float density=smoothstep(.096,.263,cycle+.053*mark_flecks+.031*blotch);
            float exposure=(.667+.283*cycle)*edge_light*islands*density;
            vec3 glitter=mix(vec3(.041,.388,.618),vec3(.262,1.,.889),tip);
            photophores=glitter*(tip+.241*glow)*lamp*exposure;
        }
        float softness=pattern==6?.623:pattern==4?.593:pattern==5?.732:surface_type==1?.796:.788;
        if(surface_type==4)softness*=.893;
        float tint_force=amount*strength*gap;
        c=mix(c,coal,min(1.,mark*tint_force*.97*softness));
        c=mix(c,saddle,min(1.,light_spot*tint_force*.817*softness));
        if(pattern!=3){
            float dapples=smoothstep(.779,.907,grain(ground*16.4*scale+.4*blotch)+.196*micro);
            float specks=pattern==6 && surface_type==2?max(0.,mark_flecks-1.):mark_flecks;
            c=mix(c,mix(saddle,under_color,.289),min(1.,dapples*tint_force*.674*specks));
            if(pattern!=6 || surface_type!=2){
                float edge=smoothstep(.255,.357,x+.033*sin(pos.z*24.)+blotch*.062);
                float mask=smoothstep(-.41,.016,pos.z-anatomy.w)*torso*edge*strength;
                c=mix(c,coal,mask*.643);
                c=mix(c,saddle,mask*smoothstep(.46,.87,wash+.31*crease)*.378);
            }
        }
        if(simple && pattern!=3 && (pattern!=6 || surface_type!=2)){
            // Blend the finest pigment edges back toward their local coat.
            float fine=smoothstep(.029,.136,length(fwidth(st))*scale);
            float veil=surface_type==2?.154+.113*fine:.058+.063*fine;
            c=mix(c,COLOR.rgb,amount*veil);
        }
        if(any(notEqual(mark_zones,vec4(0.)))){
            c=coat_regions(c,coal,pos,coords,skin.w,leg_skin,micro,crease,blotch);
        }
        if(juvenile>.001 && skin.w<7.5){
            c=first_coat(c,pos,clamp(juvenile,.0,1.),z,y,micro,crease,blotch,wash);
        }
        if(painted && skin.w<7.5){
            vec4 spot=markings();
            c=mix(c,spot.rgb,spot.a*.966);
            bump+=spot.a*.042;
            painted_slope=vec2(-dFdx(spot.a),dFdy(spot.a))*.056;
        }
        vec3 tile=vec3(0.);
        if(!simple){
            tile=fibers(blotch,crease,y);
            // The body and limb paint charts intentionally have different
            // scales. Continue the grain, in metres, over their boundaries.
            vec2 bridge=vec2(-pos.z+.306*x+.136*pos.y,-pos.y+.339*x-.236*pos.z);
            bridge.x-=.176*cos(2.61*pos.y+.682*pos.z);
            bridge.y+=.111*cos(2.81*pos.z+.879*pos.y);
            bridge=bridge*(surface_type==2?1.57:2.627)+vec2(.039*blotch,.027*blotch);
            vec2 bx=dFdx(bridge);
            vec2 by=dFdy(bridge);
            if(seam>.001){
                vec4 mask=surface_type==0?vec4(1.,0.,0.,0.):surface_type==2?vec4(0.,0.,1.,0.)
                    :surface_type==3?vec4(0.,0.,0.,1.):vec4(0.,1.,0.,0.);
                vec3 local=relief_triangle(bridge,bx,by,vec2(.792),mask);
                tile=mix(tile,local*(surface_type==2?.941:.679),seam);
            }
        }
        float height=tile.x;
        float gloss;
        if(surface_type==0){
            relief_slope=tile.yz*.00157;
            bump+=.29*height;
            rough=.531-.182*height-.05*blotch;
            gloss=.263-.116*height;
            occlusion=1.-.184*smoothstep(.078,.451,-height);
        }else if(surface_type==1){
            relief_slope=tile.yz*.00081;
            bump+=.128*height;
            rough=.681-.167*height+.056*crease;
            gloss=.374-.103*height;
        }else if(surface_type==2){
            relief_slope=tile.yz*.00075;
            bump+=((tuft?.432:.369)+.12*wet)*height;
            rough=.791-.107*height;
            soft=.253;
            gloss=.501-.137*height;
            if(tuft && !simple){
                vec3 filaments=groom_strands(coords,UV,max(wet,rain_film));
                c*=filaments.x;
                bump+=filaments.y;
                rough-=.097*filaments.z;
                gloss-=.141*filaments.z;
            }
        }else if(surface_type==3){
            relief_slope=tile.yz*.00112;
            bump+=.453*height;
            rough=.707-.176*height;
            soft=.177;
            gloss=.518-.111*height;
        }else{
            // A granular amphibian hide. Broken highlights are strongest
            // over the dorsal gland fields and persist longer in creases.
            relief_slope=tile.yz*.00044;
            float glands=smoothstep(.149,.428,height+.429*blotch+.351*micro);
            float flank=1.-smoothstep(-.381,.23,y+.069*blotch);
            bump+=.106*height+.045*crease+.027*glands;
            rough=.453-.074*height-.072*blotch+.094*flank-.072*glands;
            gloss=.283-.054*height+.054*flank-.046*glands;
            soft=.062;
        }
        if(leg_skin){
            float root=1.-smoothstep(.019,.346,coords.x);
            float inset=1.-smoothstep(-.51,.37,coords.z);
            root*=1.-seam*.869;
            occlusion*=1.-.28*inset*root;
            relief_slope*=1.-.348*root;
        }
        if(simple){
            distant_skin(pos,crease,blotch,leg_skin,tuft,c,rough,gloss,occlusion,distant_relief);
        }else if(!simple && (surface_type==1 || surface_type==0 || surface_type==4)){
            bool leathery=surface_type==1;
            // Carry the pores over the ribcage and extended haunch
            // with a single field. Interpolating between two distant
            // coordinates near the joint stretched a pore into a stripe.
            float loose=leg_skin?1.-smoothstep(.453,.717,coords.x):.0;
            float flank=max(seam,loose)*smoothstep(.078,.351,x);
            vec3 grain_dir=pos+vec3(.017*blotch,.013*blotch+.005*crease,.015*blotch-.005*crease+.003*micro);
            grain_dir.x+=.072*pos.y-.029*pos.z;
            grain_dir.y+=.066*cos(2.51*pos.z)+.128*pos.x*pos.x+.044*sin(.65*pos.y-4.*pos.z);
            grain_dir.y+=.083*smoothstep(.28,1.07,z)+.113*pos.z;
            grain_dir.z+=.048*cos(4.02*pos.y+1.33*pos.z)+.031*x-.11*pos.y;
            vec3 pass_axis=mix(skin_axis,vec3(.628,.494,.462),.167*flank);
            vec4 hide=grain_on_skin(grain_dir*vec3(.392,.36,.422),pass_axis,-.137);
            vec4 fine=grain_on_skin(pos*vec3(1.63,1.52,1.69)+.017*blotch,skin_axis,.146);
            // The second atlas is cyclically permuted. Its three
            // projection weights must follow the very same rotation.
            vec3 down=grain_dir.zxy*vec3(.312,.327,.343)+.276;
            down.yz+=vec2(.032*pos.z+.027*x-.009*blotch,.021*pos.z+.026*pos.y);
            vec3 cross_axis=skin_axis.zxy;
            vec4 wrinkles=grain_on_skin(down,cross_axis,-.107);
            // A cross-filing of smaller pores breaks up the ridges.
            // The relief stays fine where the neck and jaw articulate.
            float cranial=torso*smoothstep(.653,.842,coords.x);
            float broken=.484+.138*flank+.247*cranial;
            wrinkles.r=mix(wrinkles.r,.454*wrinkles.g+.241*fine.g+.305*hide.a,broken);
            float pigment=.59*hide.a+.32*fine.a+.091*wrinkles.a;
            float spot=smoothstep(.579,.817,pigment+.128*blotch+.082*crease);
            float light=smoothstep(.754,.925,fine.a+.226*blotch+.117*micro);
            float salt=smoothstep(.489,.895,wrinkles.a+.151*blotch+.188*crease);
            float fissure=1.-smoothstep(.09,.43,hide.g);
            float press=1.-smoothstep(.096,.573,wrinkles.r);
            float grain_height=.59*(hide.r-.5)+.273*(fine.g-.5)+.39*(wrinkles.r-.5)+.19*(hide.g-.5);
            grain_height+=flank*(.256*(fine.g-.5)+.264*(hide.g-.5)+.157*(fine.r-.5));
            grain_height+=cranial*(.248*(fine.g-.5)+.186*(fine.r-.5));
            float depth=leathery?1.:surface_type==0?.642:.446;
            float pits=clamp(.546*press+.26*fissure+.41*(1.-spot)*smoothstep(.46,.87,1.-pigment),.0,1.);
            vec3 mantle=c;
            float chaos=1.+depth*(.287*grain_height+.165*(pigment-.5)+.145*(wrinkles.a-.53)+.067*crease);
            c=patina(c,pits*depth*.726,spot*depth*(.321+.301*salt),light*depth*.524);
            c*=clamp(chaos,.479,1.529);
            // At portrait distances resolve the pores with the existing
            // three-sample relief. A quad derivative of the finest grain
            // leaves pairs of square highlights around the eye and lip.
            if(leathery)relief_slope+=tile.yz*(.00009+.00039*cranial);
            relief_slope+=vec2(dFdx(grain_height),dFdy(grain_height))*(leathery?.00319-.00128*cranial:.00311);
            rough+=.013*depth+.106*press-.132*grain_height-.108*light;
            occlusion*=1.-.204*depth*pits;
            gloss+=.094*depth;
            flank_wear(pos,hide,fine,wrinkles,depth*.761,crease,blotch,press,c,rough);
            // Preserve pore and wrinkle relief while quieting broad pigment clouds
            // across taut muscle planes and the thin skin around the jaw and eye.
            float weathering=leathery?.477-.065*cranial-.032*flank:.706;
            c=mix(mantle*vec3(.927,.942,.956),c,weathering);
            c*=1.+cranial*(.112*(fine.g-.5)+.056*(fine.b-.5));
            if(skin.w<7.5 || shaft_layer){
                vec3 posed=VERTEX/max(.001,length(MODEL_MATRIX[0].xyz));
                dermal_folds(skin,coords,coat_length,posed,depth,seam,crease,blotch,hide,fine,c,relief_slope,rough,occlusion);
            }
        }else if(!simple && surface_type>=2){
            vec3 rg=pos*1.17;
            float scatter=variegated(rg,.135)-.5;
            float fleck=smoothstep(.164,.427,scatter+.158*crease);
            c=patina(c,.346*max(.0,-scatter),fleck*.265,.154*fleck);
            c*=1.+.354*scatter+.171*blotch;
        }
        if(!simple && skin.w>1.5 && !tuft){
            // Wear follows the carpal folds over the ankle and spreads
            // across the toes. Knit the shaft and pads with the same
            // triplanar dirt and scuff pattern in the rest frame.
            float shaft=leg_skin?smoothstep(.617,.886,coords.x):skin.w>8.5?0.:1.;
            if(shaft>.001){
                vec3 hoof=vec3(pos.x,.876*pos.y,pos.z);
                vec4 folds=grain_on_skin(hoof*1.836+.021*blotch,skin_axis,-.539);
                float sand=variegated(pos*4.53+.08*crease,-.139);
                float breakage=(1.-smoothstep(.116,.456,folds.g));
                float grit=smoothstep(.656,.878,sand+.199*blotch+.172*crease);
                float contact=skin.w>7.5 && !shaft_layer?1.-smoothstep(.024,.173,coords.z):.0;
                float ribs=.387*(folds.r-.51)+.28*(folds.g-.5)+.249*(folds.b-.5)+.264*(sand-.53);
                vec3 worn=patina(c,.74*breakage,.414*grit,.258*grit);
                c=mix(c,worn*(1.058+.687*ribs+.139*crease+.103*blotch),shaft*(surface_type==1?.646:.823));
                c=mix(c,vec3(.285,.215,.163)*(.685+.716*sand),.446*contact);
                occlusion*=1.-shaft*(.22*breakage+.249*contact);
                relief_slope+=vec2(dFdx(ribs),dFdy(ribs))*.00367*shaft;
                rough+=shaft*(.109+.091*breakage-.133*grit-.163*ribs);
                gloss+=shaft*(.062+.057*contact-.043*grit);
            }
        }
        if(!simple && plume)contour_vane(coords,blotch,crease,micro,c,relief_slope,rough,occlusion);
        if(!simple && !tuft && !plume && (exposed_skin&7)!=0 && skin.w>1.5 && skin.w<7.5 && coords.x>.523){
            int shaft=int(round(skin.w))-2;
            if((exposed_skin&(1<<(shaft/2)))!=0){
                float forward=shaft%2==0?coords.y:-coords.y;
                tarsal_shields(coords.x,forward,coords.z,blotch,crease,micro,c,relief_slope,rough,occlusion);
            }
        }
        if(!simple && !tuft && !plume && (exposed_skin&8)!=0 && skin.w<1.5 && coords.x<.259){
            caudal_rays(1.-coords.x/.299,coords.z,blotch,crease,micro,c,relief_slope,rough,occlusion);
        }
        if(skin.w<1.5 && coords.w>.072 && coords.w<.257 && !simple){
            // The warm hairless edge of the lip rolls inward to a
            // moist dark line. Its pleats run across the closing edge.
            float lip=smoothstep(.074,.231,coords.w);
            float folds=grain(vec2((pos.z+.621*x)*174.,pos.y*27.)+.77*crease)-.5;
            float wrinkle=sin(174.*(pos.z+.496*x)+1.5*folds+3.378*crease);
            float ribs=.419*folds+.151*wrinkle+.49*micro;
            float pigment=1.-.293*lip+.146*ribs;
            c*=mix(1.,pigment,.79);
            rough=mix(rough,.374+.106*ribs,.83*lip);
            gloss=mix(gloss,.257+.064*ribs,lip);
            relief_slope+=vec2(dFdx(ribs),dFdy(ribs))*.00199;
            soft*=.29;
        }
        // Patches exposed to water darken at different rates. A short
        // residual nap breaks up the specular lobe even on soaked fur.
        float saturation=max(wet,rain_film*(.76+.121*crease+.177*blotch));
        damp=clamp(saturation*(1.+(1.-saturation)*(.443*height+.416*blotch+.201*crease)),.0,1.);
        rough=mix(rough,gloss+.052*crease,damp);
        soft*=1.-.63*damp;
        film=(surface_type==2||surface_type==3?.023:.067)*damp;
        float accent=muscle_tone*(surface_type==1?1.:.618);
        c*=vec3(1.)+accent*vec3(1.108,.967,.854);
        rough-=.168*accent;
        c*=.991+(.082*blotch+.042*crease+.033*micro)*(surface_type==1?.597:1.)+bump;
    }else{
        c*=1.+.078*blotch+.083*micro+.036*crease;
        bump=.081*micro+.037*blotch;
        rough=.611-highlight*.759;
        if(simple && skin.w<-.5 && skin.w>-7.5){
            distant_shell(pos,crease,blotch,max(wet,rain_film),c,rough,occlusion,highlight,bump);
        }else if(!simple && skin.w<-.5 && skin.w>-7.5){
            vec2 uv=vec2(pos.z-anatomy.w+.65*x,y+.13*x);
            float region=-skin.w;
            float grain_a=grain(st*225.+2.81*crease)-.5;
            float grain_b=grain(uv*34.+.411*blotch)-.5;
            float depth=smoothstep(0.,.16,x);
            if(region<1.5){
                // The bare nasal pad has a coarse, damp surface.
                vec2 pt=vec2(pos.x+pos.z*.632,pos.y+pos.z*.699);
                float ridges=grain(pt*123.+2.8*blotch);
                float flakes=smoothstep(.25,.37,ridges)-smoothstep(.58,.79,ridges);
                float groove=exp(-22801.*x*x)*.29;
                c*=.836+flakes*.164+.14*grain_a+.36*grain_b-groove;
                bump=.038*micro+.053*grain_a+.107*ridges-.068*groove;
                float rim=smoothstep(.071,.117,highlight);
                float pore=grain(pt*341.+1.732*ridges);
                float interior=1.-smoothstep(.067,.157,dot(c,vec3(.221,.669,.11)));
                c*=1.-.267*interior+.096*(pore-.5);
                bump+=.133*(pore-.5)+.124*grain_b;
                rough=.561+.067*grain_b+.093*ridges-.171*rim+.129*interior;
                occlusion*=1.-.572*interior;
            }else if(region<2.5){
                float muzz=smoothstep(.248,.376,uv.x);
                float follicles=grain(uv*vec2(55.,75.)+.3*grain_a);
                float spot=smoothstep(.626,.82,follicles)*depth*muzz;
                c*=.959+.126*grain_b+.064*grain_a-.43*spot;
                bump+=.316*grain_a+.09*grain_b-.15*spot;
                rough=.649+grain_a*.15;
            }else if(region<4.5){
                c*=.717+grain_a*.16+.21*grain_b;
                float margin=region>3.5?smoothstep(.109,.15,highlight):0.;
                bump=(bump+.115*grain_a+.136*grain_b)*(1.-.739*margin);
                rough=.617+grain_a*.066-.281*margin;
            }else if(region>5.5 && region<6.5 && coords.z<-.5){
                patagium(coords.xyz,blotch,micro,c,bump,rough,soft);
            }else if(region>5.5 && region<6.5 && coords.z>1.5){
                // A mature primary has a hard shaft and interlocking barbs
                // which meet in a chevron. Coordinates stay with each feather
                // through flexion. Fine lines fade below one screen pixel.
                if(coords.z<4.5){
                    float row=floor(coords.z+.012)-2.;
                    float span=(coords.z-row-2.)*2.439;
                    float reach=coords.x;
                    float across=abs(coords.y);
                    float shaft=1.-smoothstep(.008,.071-.038*reach,across);
                    float arc=reach-across*(.074+.054*across+.014*coords.y);
                    float phase=arc*(137.-37.*row)+span*61.;
                    float grain_v=grain(vec2(phase,1.46*coords.y))-.5;
                    float grooves=cos(6.28*phase+4.2*grain_v)*(1.-smoothstep(.132,.61,fwidth(phase)));
                    float tips=smoothstep(.613,.979,reach);
                    float fray=smoothstep(.582,.997,across+.238*grain_v);
                    float wear=tips*fray;
                    float ridge=smoothstep(.712,.983,reach+.051*grain_v+.066*blotch);
                    float wave=arc*(5.18-.981*row)+.284*span+.031*grain_v+.163*crease;
                    float band=smoothstep(.18,.931,cos(6.28*wave))*(1.-smoothstep(.204,.593,fwidth(wave)));
                    float streak=smoothstep(.268,.57,grain(vec2(phase*.174,90.*span))+.176*blotch);
                    float flakes=streak*fray*ridge;
                    float shafts=shaft*(.68+.32*tips);
                    float center=1.-smoothstep(.012,.046+fwidth(coords.y)*.5,across);
                    float stem=center*(1.-smoothstep(.673,.982,reach));
                    float shadow=smoothstep(.51,.96,across)*(1.-.44*tips);
                    float dust=smoothstep(.56,.91,grain(vec2(arc*9.6,span*18.43))+.19*crease);
                    c*=1.+.442*stem-.212*shadow+.127*dust;
                    c=mix(c,under_color,.139*stem+.094*wear);
                    c=mix(c,under_color,.115*wear+.193*shafts+.082*flakes);
                    c*=.984+.081*shafts+.154*grain_v+.081*grooves-.178*fray;
                    c*=1.+.074*blotch+.047*crease-.162*band*(1.-tips)*(1.-.74*shafts)+.057*streak;
                    bump=.108*grain_v+.162*shaft+.049*grooves-.036*fray-.057*flakes;
                    rough=.788+.052*grain_v-.164*shaft+.064*fray;
                    soft=.064+.058*fray;
                }else{
                    // Rows of short coverts wrap the shoulder and wrist.
                    vec2 xy=vec2(coords.x*31.,coords.y*4.31+(coords.z-5.)*6.128);
                    xy.x+=.266*xy.y;
                    xy.y+=.47*xy.x;
                    float id=floor(xy.y);
                    xy.x+=.5*mod(id,2.);
                    float curve=fract(xy.x)+.74*pow(abs(fract(xy.y)-.5),1.92);
                    float fringe=1.-smoothstep(.009,.212,abs(curve-.931));
                    float coarse=grain(xy*vec2(1.2,7.3))-.5;
                    float fade=1.-smoothstep(.243,.771,fwidth(xy.x));
                    c*=1.+.191*coarse+(.078-.273*fringe)*fade;
                    bump=.105*coarse-.103*fringe*fade;
                    rough=.816+.042*coarse;
                    soft=.085;
                }
            }else if(region>6.5 && coords.z>2.75 && coords.z<3.25){
                // Travel from the inset base to the chipped free edge of
                // each shield. Fine lamellae bend along the growth front.
                float path=coords.x;
                float width=abs(coords.y);
                float radius=path+.173*width*width+.033*blotch;
                vec2 keratin=vec2(.41*coords.y,.491*radius)+vec2(.016*crease,.044*blotch);
                vec4 plate=texture(dermis,keratin+.873*pos.zx,-.436);
                vec4 chips=grain_on_skin(pos*1.729+.037*blotch,skin_axis,-.371);
                float splits=1.-smoothstep(.08,.492,plate.b+.091*crease);
                float cell=1.-smoothstep(.132,.386,chips.g);
                float layer=.5+.5*cos(80.1*radius+5.37*plate.b+3.19*blotch);
                float rim=1.-smoothstep(.0,.081,min(1.-path,1.-width)+.021*micro);
                float exposed=smoothstep(.114,.546,path+.079*crease+.19*width);
                float polish=smoothstep(.681,.939,plate.a+.174*blotch+.092*chips.a)*exposed;
                float relief_height=.571*(plate.b-.5)+.288*(chips.g-.5)+.139*(chips.b-.5)+.083*layer;
                float wear=clamp(.451*rim+.323*polish,.0,1.);
                c*=.874+.326*exposed+.609*relief_height+.244*(plate.a-.5)-.23*cell;
                c=patina(c,.62*splits,polish*.419+.08*rim,wear*.827);
                float stain=1.-smoothstep(.011,.244,path);
                c*=1.-.459*stain;
                relief_slope=vec2(dFdx(relief_height),dFdy(relief_height))*.00784;
                rough=.764+.114*splits-.111*wear-.139*relief_height-.053*layer-.189*rain_film;
                occlusion*=1.-.522*stain-.214*cell;
                highlight=.038+.114*wear;
                horn_wear(pos,skin_axis,coords.xy,plate,chips,layer,crease,blotch,rim,
                    exposed,splits,max(wet,rain_film),c,rough,occlusion,relief_slope);
                soft=.018;
            }else if(region>6.5 && coords.z>3.5){
                // The basal horn has yet to be polished by contact.
                // Lamination runs down the shaft and around the free
                // margin. Shallow crosswise chips reveal pale keratin.
                float u=clamp(coords.x,.0,1.);
                float v=coords.y;
                float arch=u-.099*v*v+.012*blotch+.008*crease;
                vec2 horn=vec2(.832*v,.296*arch)+.043*crease+.021*blotch;
                vec4 lamina=texture(dermis,horn+pos.yz,-.398);
                vec4 chips=grain_on_skin(pos*2.683+.018*crease,skin_axis,-.392);
                float rib=.5+.5*cos(132.*arch+7.23*chips.g+3.01*lamina.g);
                float line=smoothstep(.34,.572,lamina.b+.119*(rib-.5));
                float split=(1.-smoothstep(.081,.391,chips.g+.073*crease));
                float tip=smoothstep(.552,.982,u+.061*grain_a+.097*crease);
                float cuff=1.-smoothstep(.0,.313,u);
                float scuff=smoothstep(.675,.899,chips.a+.19*crease+.117*grain_a);
                float height=.536*(lamina.b-.5)+.197*(chips.g-.5)+.149*(chips.b-.5)+.077*(rib-.5)+.09*(line-.5);
                c=patina(c,.521*split,.234*line,.193*scuff+.109*tip);
                c*=1.06+.592*height+.181*(chips.a-.5)+.112*grain_b-.217*cuff;
                relief_slope=vec2(dFdx(height),dFdy(height))*.00294;
                occlusion*=1.-.54*cuff-.193*split;
                rough=.651-.109*tip+.071*split-.152*scuff-.13*height-.097*rain_film;
                highlight=.079+.059*tip+.092*scuff;
                soft=.019;
                if(is_pincer){
                    // Concentric growth scars on old chitin give way to
                    // fine, parallel scratches along the polished blade.
                    float y=clamp((coords.w-4.)*4.,-1.,1.);
                    float throat=(1.-smoothstep(-.964,-.787,v))*smoothstep(.289,.516,u);
                    float worn=smoothstep(.477,.907,u+.023*blotch+.048*crease);
                    float molting=u+.032*y+.007*v+.017*sin(7.33*u+3.68*y)+.004*blotch;
                    float crimp=1.-smoothstep(.219,.561,27.62*fwidth(molting));
                    float fault=pow(.5+.5*cos(173.55*molting+1.63*chips.g),5.)*crimp;
                    float pocks=1.-smoothstep(.099,.371,chips.g+.144*blotch);
                    float fibres=grain(vec2(8.17*u+1.492*crease,35.59*y+28.313*v+3.827*u));
                    float shell=.4*(fibres-.5)+.126*(y-.21)-.251*fault-.331*pocks+.298*(chips.b-.5);
                    c=c*(1.+.229*shell+.075*crimp-.104*tip)+vec3(.067,.048,.032)*throat;
                    relief_slope=.514*relief_slope+vec2(dFdx(shell),dFdy(shell))*.00151;
                    rough=.491-.181*worn+.036*fault-.073*throat+.116*pocks-.081*shell-.068*rain_film;
                    highlight=.114+.158*worn+.026*throat;
                    soft=.037;
                }else if(is_bill){
                    // Growth striae curve across the bill. Darker tips
                    // carry the worn, glossy cutting margin.
                    bool upper=coords.w<2.5;
                    float across=clamp((coords.w-(upper?2.:3.))*4.,-1.,1.);
                    float vertical=upper?across:-across;
                    float lip=1.-smoothstep(-.876,-.656,vertical+.05*crease);
                    float a=u+.075*v*v-.08*across+.012*blotch+.004*crease;
                    float density=smoothstep(.231,.472,u);
                    float attenuation=1.-smoothstep(.18,.69,68.*fwidth(a));
                    float r=cos(427.26*a+.773*chips.g+1.064*lamina.g);
                    float nick=pow(.5+.5*r,4.)*attenuation;
                    float seam=.5+.5*cos(87.35*a+.393*crease);
                    float furrow=grain(vec2(a*14.814,94.69*across+.71*blotch));
                    float dull=1.-smoothstep(.12,.47,u+.037*blotch);
                    float ridge=(furrow-.5)*.619-.253*nick+.129*seam;
                    vec3 worn_color=mix(c,c*vec3(.696,.687,.714),tip);
                    c=mix(c,worn_color,density)*(1.+.287*ridge-.092*dull);
                    c+=vec3(.053,.044,.034)*lip*(.841+.332*seam);
                    relief_slope=.431*relief_slope+vec2(dFdx(ridge),dFdy(ridge))*.00172;
                    rough=.529+.121*dull-.151*tip-.077*lip-.033*seam-.057*rain_film;
                    highlight=.099+.151*tip+.087*lip+.043*scuff;
                    soft=.064;
                }
            }else if(region>6.5){
                vec2 panel=vec2(pos.z-.191*x+.087*y,y+.161*x-.15*pos.z);
                // Polished keratin breaks into laminae along the beak or
                // claw. Keep the ridges visible under a broad damp highlight.
                vec2 path=panel*vec2(1.74,1.216)+vec2(.039*crease,.012*blotch);
                vec3 shell=relief_triangle(path,dFdx(path),dFdy(path),vec2(.814),vec4(0.,.346,.654,0.));
                float plate=grain(panel*vec2(49.,17.)+.46*crease)-.5;
                float worn=smoothstep(.142,.239,highlight);
                c*=1.+.101*grain_b+.239*shell.x+.092*plate+.051*grain_a;
                relief_slope=.00048*shell.yz;
                rough=.498+.076*plate+.046*grain_b-.171*worn+.083*shell.x+.057*wet;
                soft=.032;
                if(abs(coords.w-.101)<.0001 || abs(coords.w-.122)<.0001 || abs(coords.w-.154)<.0001){
                    // The crowns catch a cooler glint, sheltered roots retain
                    // dentin ochre. Their exposure changes as jaws part.
                    float root=smoothstep(.131,.61,body_contact);
                    c*=mix(vec3(1.012,1.047,1.106),vec3(.816,.724,.692),root);
                    rough-=.097*(1.-root);
                }
            }else{
                float lines=grain(vec2(21.,125.)*vec2(pos.z+.218*x,y-.423*pos.z+.571*x+.021*crease));
                c*=.962+.167*grain_b+.17*(lines-.5)+.097*grain_a;
                bump+=.143*grain_a+.146*lines;
                rough=.724;
                soft=.151;
            }
        }
    }
    bool lens=skin.w<-7.5;
    if(lens){
        rough=.268;
        bump=0.;
        c=COLOR.rgb;
        if(!simple)ocular_stroma(noise_tile,coords.xyz,c);
    }
    vec3 n=NORMAL;
    // A flight feather has the same barbs on its lower face. Face its
    // interpolated normal toward the viewer on either side. A reversed
    // normal would turn the entire trailing edge into a solid rim light.
    bool remex=abs(skin.w+6.)<.36 && coords.z>1.5;
    if(remex){
        if(dot(n,VIEW)<0.)n=-n;
    }else if(!FRONT_FACING && !tuft && !plume)n=-n;
    if(simple && !lens){
        float ridge=skin.w>.37?distant_relief:bump;
        float grain=skin.w>.37?.463:.647;
        vec2 change=vec2(dFdx(ridge),dFdy(ridge));
        n=normalize(n+vec3(clamp(vec2(-change.x,change.y)*grain,vec2(-.137),vec2(.137)),0.));
    }else if(!simple){
        if(skin.w>.37 || (skin.w<-6.5 && skin.w>-7.5)){
            // Project the height gradient into the view-space tangent plane.
            // Bound the slope at grazing angles and on tiny folded triangles.
            vec3 dx=dFdx(VERTEX);
            vec3 dy=dFdy(VERTEX);
            vec3 a=cross(dy,n);
            vec3 b=cross(n,dx);
            float det=dot(dx,a);
            vec3 slope=relief_slope.x*a+relief_slope.y*b;
            float guard=inversesqrt(det*det+6.61*dot(slope,slope)+1.e-15);
            n=normalize(n-slope*sign(det)*guard+vec3(painted_slope,0.));
        }else{
            vec2 deriv=vec2(dFdx(bump),dFdy(bump));
            n=normalize(n+vec3(-deriv.x,deriv.y,0.)*1.331);
        }
    }
    if(model_preview){
        vec3 u=dFdx(VERTEX);
        vec3 v=dFdy(VERTEX);
        vec3 a=cross(v,n);
        vec3 b=cross(n,u);
        float det=dot(u,a);
        vec3 slope=dFdx(displacement)*a+dFdy(displacement)*b;
        n=normalize(n-slope*sign(det)*inversesqrt(det*det+dot(slope,slope)+1.e-16));
    }
    NORMAL=n;
    float warmth=.097*variety;
    c*=vec3(1.+warmth*1.416,1.+warmth*.59,1.-warmth*.788);
    vec3 color=pow(max(vec3(.015),c),vec3(2.12));
    float edge=pow(1.-clamp(dot(VIEW,n),0.,1.),3.45);
    if(iridescence>.001 && !lens && (skin.w>.37 || remex)){
        float facing=clamp(dot(VIEW,n),.0,1.);
        // Barbs carry the strongest film. On fur only the oiled guard
        // hairs catch it, and leather keeps a low bloom along the scutes.
        bool feather=surface_type==3 || remex;
        float gain=feather?1.:surface_type==2?.57:surface_type==1?.61:.87;
        float path=1.61+.53*blotch+.19*crease+(feather?.33*coords.x:.21*coords.z);
        vec3 tint=film_color(path,facing);
        // Shift the hue of the pigment without lifting its value much.
        float value=dot(color,vec3(.213,.715,.072));
        vec3 shine=tint*(value*1.74+.031)+color*.18;
        float cover=iridescence*gain*(.33+.52*pow(1.-facing,1.35))*(1.-.46*damp);
        color=mix(color,shine,clamp(cover,.0,.82));
        rough-=.147*iridescence*gain;
    }
    color*=1.-(skin.w>.37?(surface_type==2?.269:surface_type==3?.212:.178)*damp:.155*wet);
    float cloud=outdoor>.001?bw_shade(noise_tile,pose_world)*outdoor:0.;
    occlusion*=1.-.852*body_contact;
    color*=1.-.256*body_contact;
    ALBEDO=bw_fill(color,cloud);
    ROUGHNESS=clamp(rough-(skin.w>.37||lens?0.:.196*wet),.127,.93);
    SPECULAR=lens?.078:(surface_type==4 && skin.w>.37?.291:.33)+.272*highlight+film;
    RIM=soft*.78;
    RIM_TINT=.61;
    AO=occlusion*clamp(.897+.163*wash+.042*micro,.668,1.)*(1.-.368*cloud);
    AO_LIGHT_AFFECT=clamp(.257*(1.-occlusion)+cloud*.829+.354*body_contact,.0,1.);
    vec3 sky_rim=moonwash*(vec3(.436,.632,.923)*(edge*.11+.011)+color*vec3(.297,.417,.613)*(.863+.342*n.y));
    // A broad, cool bounce on the upper planes gives black markings a
    // readable edge in leaf shade. Keep wet scales and light hides distinct.
    float upness=clamp(dot(n,VIEW_MATRIX[1].xyz)*.5+.51,.0,1.);
    float bounce=player_light*(1.-.742*moonwash)*(.662+.338*upness);
    float rim=.003+.049*edge+.014*upness*upness;
    sky_rim+=bounce*(rim*vec3(.61,.817,.852)+color*(.146+.176*upness));
    if(remex){
        float transmitted=max(.0,.5-.5*dot(n,VIEW_MATRIX[1].xyz));
        sky_rim*=1.-.793*edge;
        sky_rim+=color*(.053+.296*transmitted*transmitted)*(1.-moonwash*.887)*(1.-cloud*.47);
        RIM*=.21;
    }
    if(lens){
        sky_rim+=corneal_light(VIEW,n,VIEW_MATRIX[1].xyz,coords.xyz,edge)*(.89-.627*moonwash);
    }
    sky_rim*=1.-.821*body_contact;
    EMISSION=photophores+color*(luminous*2.48+.027)+pain*vec3(.727,.196,.058)+edge*sense*outline_tint*.944+sky_rim;
    if(skin.w< -1.5 && skin.w> -2.5 && coords.z< -1.5){
        // The gullet is lit indirectly through the mouth. On this
        // recessed fold subpixel shadow-map leaks can be brighter
        // than the tissue. Keep the full directional lobe on the teeth,
        // tongue and palate, but only a faint one at the back.
        float back=1.-smoothstep(.12,.89,abs(coords.y));
        float scar=sin(13.972*coords.x+3.218*coords.y+1.249*blotch);
        float scatter=.788-.198*back+.296*coords.x+.147*blotch+.034*scar;
        vec3 light=vec3(.934,1.312,1.261)*(.931-.477*moonwash);
        light=mix(light,vec3(.418,.916,1.083),moonwash);
        ALBEDO*=.023;
        SPECULAR=.011;
        ROUGHNESS=.779;
        EMISSION=color*scatter*light+pain*vec3(.262,.043,.026)+edge*sense*outline_tint*.821;
    }
}
