shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/canopy.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
#include "res://shaders/succession.gdshaderinc"
uniform sampler2D field : filter_linear,repeat_disable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D tussocks : filter_linear_mipmap,repeat_disable;
uniform vec3 creature;
uniform vec2 foraged=vec2(9999.);
uniform vec2 observer;
uniform vec3 prints[6];
uniform vec4 track_field;
uniform sampler2D track_bends : filter_linear,repeat_disable;
uniform vec2 spine_extent;
uniform vec3 spine_path[6];
uniform vec3 tread_area;
uniform vec4 heavy_paws[6];
uniform vec4 shock_gust;
uniform vec4 talus;
#include "res://shaders/breeze.gdshaderinc"
uniform float rain=0.;
uniform float night=0.;
varying vec3 tint;
varying vec3 world;
varying vec2 chart_uv;
varying flat float chart;
varying float spring;
varying float straw;
varying float rise;
varying flat float layer;
uniform vec2 meadow_axis=vec2(.0,1.);

float noise2(vec2 pos){
    vec2 a=fract(pos);
    return textureLod(grain,(floor(pos)+a*a*(3.-2.*a)+.5)/256.,0.).b;
}

void vertex(){
    // Reconstruct the same jittered cell after a shift by a whole grid
    // step. Spacing and jitter are independent for each plant community.
    float spacing=INSTANCE_CUSTOM.x;
    float extent=INSTANCE_CUSTOM.y;
    layer=INSTANCE_CUSTOM.z;
    vec2 local=MODEL_MATRIX[3].xz;
    vec2 at=vec2(meadow_axis.y,-meadow_axis.x)*local.x+meadow_axis*local.y;
    vec2 cell=floor(observer/spacing+.5)+at;
    vec2 code=cell+floor(layer*vec2(136.413,95.761));
    vec4 hash=textureLod(grain,(code+.5)/256.,0.);
    vec2 origin=(cell+(hash.rg-.5)*1.179)*spacing;
    vec2 ground_uv=bw_map_uv(origin);
    vec4 soil=textureLod(field,ground_uv,0.);
    float y=bw_height(origin);
    float distance_from_focus=length(origin-observer);
    float sight=length(vec3(origin.x,y+.113,origin.y)-CAMERA_POSITION_WORLD);
    bool bank=layer>8.5;
    bool upland=layer>9.5;
    bool skirt=layer<.5 || bank;
    bool seed=layer>=3.5 && layer<5.5;
    bool floor_cover=layer>5.5 && !bank;
    bool litter=layer>6.5 && layer<7.5;
    bool sorrel=layer>7.5 && !bank;
    float transition=1.-smoothstep(extent*(skirt?.709:.642),extent-.681*spacing,distance_from_focus);
    if(bank){
        // Pick up the outgoing clumps before they have fallen to half
        // their height. A variable handover hides the outline of the ring.
        float previous=INSTANCE_CUSTOM.w;
        float d=distance_from_focus/previous;
        transition*=smoothstep(.598+.095*hash.r,.846+.108*hash.g,d);
    }
    // Light and water affect entire plant communities. A narrow and a
    // wide noise field are misaligned to avoid a visible repeat interval.
    float wide=noise2(origin*.119+vec2(.267,.717));
    float clump=noise2(origin*.596+wide*.781);
    float swath=noise2(origin*vec2(1.284,.751)+vec2(2.771,4.114)*wide);
    vec4 stand=textureLod(succession,bw_stand(origin),0.);
    float shaded=stand.g;
    float pruned=stand.b*(1.-.417*shaded);
    float dense=.413*clump+.312*wide+.275*swath+.101*(stand.r-.5)-.064*pruned;
    float e=smoothstep(.041,.386,soil.a+.161*(swath-.5)+.076*(hash.g-.5));
    float tall=smoothstep(.171,.784,dense);
    float dry=smoothstep(.116,.312,soil.r-soil.b+.081*(wide-.5));
    dry=clamp(.686*dry+.246*(1.-stand.r)+.167*pruned,.0,1.);
    float shore=1.-smoothstep(.136,.683,y);
    float watermeadow=1.-smoothstep(63.,152.,length(origin-vec2(-14.,16.)));
    float mature=clamp(.413*dry+.449*wide+.361*clump+.241*hash.a-.292,.0,1.);
    float fresh=clamp(.163+.391*(1.-dry)+.319*swath+.314*(1.-wide)+.174*shore-.246,.0,1.);
    fresh=clamp(fresh+.191*(stand.r-.5)+.053*shaded,.0,1.);
    mature=clamp(mature+.219*(stand.a-.427)+.08*pruned,.0,1.);
    // Ripened seed heads are clustered on late stretches of the bank.
    float ripe=smoothstep(.396,.793,.484*swath+.280*wide+.236*clump+.072*hash.g);
    float ripe_patch=smoothstep(.365,.817,.591*wide+.297*clump+.143*swath);
    // Haircap moss and shed leaves can cross the edge of the trail.
    float mask=floor_cover?mix(.539,.983,e):e;
    if(litter)mask=.96+.18*clump;
    if(skirt)mask*=smoothstep(.041,.336,dense+.142*(hash.r-.5));
    else if(layer<1.5)mask*=smoothstep(.171,.549,clump+.246*hash.a);
    else if(layer<2.5)mask*=smoothstep(.189,.591,fresh+.267*hash.b);
    else if(layer<3.5)mask*=smoothstep(.246,.669,mature+.167*hash.a);
    else if(seed)mask*=smoothstep(.381,.674,.314*swath+.223*wide+.248*clump+.217*hash.b+.086*ripe);
    else if(litter)mask*=smoothstep(.416,.689,.547*swath+.311*hash.b+.241*wide);
    else if(sorrel)mask*=smoothstep(.491,.826,.417*fresh+.316*clump+.331*hash.b);
    else mask*=smoothstep(.173,.461,.516*clump+.281*fresh+.29*hash.r);
    mask*=smoothstep(-.017,.196,y+.061*hash.g);
    mask*=smoothstep(1.69,2.73,length(origin-vec2(-4.1,4.5)));
    // A scoured riverbank cannot support litter and ground-cover rosettes
    // across its submerged apron. Keep the dry stone margins colonised.
    if(floor_cover && soil.a<.12 && soil.b>soil.r){
        mask*=smoothstep(.021,.12,soil.a);
    }
    // Short turf under wind and shade. Litter and moss persist where
    // taller grasses recede. Tilt only the own growth, never the root.
    if(!floor_cover){
        float short_grass=clamp(.534*pruned+.319*shaded+.088*(1.-stand.a),.0,.738);
        mask*=1.-short_grass*(skirt?.754:(seed?.996:.82));
    }else if(litter){
        mask*=.344+.656*shaded;
    }
    mask*=transition;
    if(!floor_cover){
        // An anchored root stays put when a lens parts the long blades.
        mask*=smoothstep(.147,.731,sight);
    }
    mask*=float(ground_uv.x>.0 && ground_uv.y>.0 && ground_uv.x<1. && ground_uv.y<1.);
    float size=mask*mix(.232,.576,tall)*(.717+.762*hash.b);
    if(seed)size+=mask*(.166+.127*hash.r);
    if(bank)size=mask*mix(.227,.576,tall)*(.791+.521*hash.b);
    if(floor_cover)size=mask*(.951+.814*hash.a);
    // Density and height are constant across a clump. A missing plant
    // never needs wind, animal contacts, relief, atlas or pigmentation.
    if(size<.017 || mask<.065){
        world=vec3(origin.x,y-.512,origin.y);
        VERTEX=world-MODEL_MATRIX[3].xyz;
        tint=vec3(.0);
        chart_uv=vec2(.0);
        chart=-1.;
        spring=.0;
        straw=.0;
        rise=.0;
    }else{
        vec2 offset=origin-creature.xz;
        float pressure=(1.-smoothstep(.241,1.181,length(offset)))*(1.-smoothstep(.348,1.291,abs(y-creature.y)));
        float latitude=UV.y;
        float free=UV.x;
        float wind_flex=free*free;
        float yaw=hash.a*6.28318531+wide*2.111+(skirt?latitude*.316:.0);
        mat2 rotate=mat2(vec2(cos(yaw),sin(yaw)),vec2(-sin(yaw),cos(yaw)));
        float width=size;
        if(skirt)width=(.743*size+.284*mask)*mix(.903,1.191,hash.r);
        else if(!floor_cover && !seed)width=size*mix(.811,1.236,hash.r);
        // Wet meadows retain long green culms in the hollows. Bent blades
        // and seed stalks project well above the protective sheath of leaves.
        float horizon=smoothstep(6.81,18.16,distance_from_focus);
        float wet=watermeadow*(1.-.36*dry);
        float reach=1.429+.514*wet+.194*ripe;
        if(skirt)reach*=1.-.173*horizon;
        if(seed)reach=1.333+.364*wet+.241*ripe;
        if(floor_cover)reach=1.;
        if(!floor_cover)width*=1.094+.19*wet+.081*tall;
        if(bank){
            // Independent card widths avoid implausibly sparse coverage on
            // the shorter, drier shoulder of a hill. All plants stay rooted.
            width=spacing*mix(1.343,1.749,hash.r)*smoothstep(.0,.357,mask);
            reach=1.391+.348*wet+.151*ripe;
        }
        vec2 root=rotate*(VERTEX.xz*width);
        // Wind lays long culms down first. Oat heads trail their stalks.
        // Low rosettes and old litter have little exposed surface to lift.
        float gust=bw_gust(origin,.681*hash.a+.491*free);
        float exposure=seed?1.13:(floor_cover?.31:(.933+.138*fresh));
        float wave=gust*mix(.664,1.029,wide)*wind.z*exposure;
        float sway=wave*(.296*free+.704*wind_flex);
        vec2 flow=wind.xy*(.178*sway*size*mix(1.,reach,.67));
        float fall=(.091*max(.0,wind.z-1.)+.014*wave+.013*wave*wave)*wind_flex;
        if(!skirt && length(offset)<2.184){
            for(int i=0;i<6;i++){
                vec2 q=prints[i].xz-origin;
                float step_size=(1.-smoothstep(.07,.379,length(q)))*(1.-smoothstep(.081,.357,abs(prints[i].y-y)));
                pressure=max(pressure,step_size);
            }
        }
        vec2 away=normalize(offset+.0001)*pressure*size*free*.461;
        if(spine_extent.y>.001 && !floor_cover && dot(offset,offset)<81.){
            // Project each tussock root onto the current tail and trunk.
            // Its closest segment sets folding, pressure and push direction.
            vec3 start=spine_path[0];
            for(int n=1;n<6;n++){
                vec3 end=spine_path[n];
                vec2 axis=end.xz-start.xz;
                float t=clamp(dot(origin-start.xz,axis)/max(dot(axis,axis),.00001),0.,1.);
                vec3 center_line=mix(start,end,t);
                vec2 delta=origin-center_line.xz;
                float radius=spine_extent.x*(n==1?mix(.38,.768,t):n==2?mix(.768,1.,t):1.);
                float dist=dot(delta,delta);
                float touch=1.-smoothstep(.264,1.64,dist/max(.031,radius*radius));
                touch*=spine_extent.y*(1.-smoothstep(.546,1.278,abs(y-center_line.y)));
                if(touch>pressure){
                    pressure=touch;
                    away=delta*inversesqrt(.017+dist)*touch*size*free*.726;
                }
                start=end;
            }
        }
        if(track_field.w>.0 && !floor_cover && dot(offset,offset)<225.){
            // One contact field for the herd. Filter at root position so
            // neighbouring culms part together without sliding uphill.
            vec2 marks_uv=(origin-track_field.xy)*track_field.w+vec2(.5);
            vec4 lay=textureLod(track_bends,marks_uv,0.);
            if(lay.b>.006){
                float since=max(.0,track_field.z-lay.a/lay.b);
                float stiff=mix(.916,1.047,hash.g);
                float rise_time=since*stiff*(1.-.133*rain);
                // The head springs up first. A stem bent under a heavier
                // pad takes several seconds to straighten all the way.
                float rebound=1.-.248*smoothstep(.108,.736,rise_time);
                rebound*=1.-smoothstep(.611,4.82,rise_time);
                rebound*=1.-smoothstep(144.,225.,dot(offset,offset));
                float crush=lay.b*rebound;
                float lean=1.-smoothstep(.0,.39,pressure);
                away+=lay.rg*lean*rebound*size*(.54*free+.22*wind_flex);
                pressure=max(pressure,crush);
                flow*=1.-.716*crush;
            }
        }
        if(talus.w>.0 && !floor_cover){
            // Brush bends radially where stone fragments strike the ground.
            vec2 off=origin-talus.xy;
            float d2=dot(off,off);
            float touch=(1.-smoothstep(.73,1.53,d2*talus.z))*talus.w;
            if(touch>pressure){
                pressure=touch;
                away=off*inversesqrt(.051+d2)*touch*size*free*.839;
            }
        }
        if(tread_area.z>.0 && !floor_cover){
            // One test culls the whole animal. A grounded foot lays the
            // culms flat towards its edge. No root is displaced.
            vec2 delta_tread=origin-tread_area.xy;
            if(dot(delta_tread,delta_tread)<tread_area.z){
                for(int j=0;j<6;j++){
                    vec4 pad=heavy_paws[j];
                    vec2 radial=origin-pad.xy;
                    float d2=dot(radial,radial);
                    float weight=pad.w*(1.-smoothstep(.217,1.863,d2*pad.z));
                    if(weight>pressure){
                        pressure=weight;
                        away=radial*inversesqrt(.067+d2)*weight*size*free*.746;
                    }
                }
            }
            if(shock_gust.w>.0){
                // A short compression and a slower recoil. Adjacent blades
                // share the same travel time but differ in stiffness.
                vec2 radial=origin-shock_gust.xy;
                float range_to_ring=length(radial);
                float lag=shock_gust.z-range_to_ring+.463*(swath-.5);
                float bow=smoothstep(-1.53,.713,lag)*(1.-smoothstep(.918,4.623,lag));
                float recoil=smoothstep(3.39,5.11,lag)*(1.-smoothstep(5.26,8.91,lag));
                float impulse=shock_gust.w*(.763+.22*hash.b)*(1.-pressure);
                away+=radial/max(.16,range_to_ring)*(bow-.296*recoil)*impulse*size*free*.893;
                pressure+=bow*impulse*.584;
            }
        }
        if(!floor_cover)pressure=max(pressure,1.-smoothstep(1.21,2.32,length(origin-foraged)));
        float push=pressure*(floor_cover?.287:.843);
        float h=VERTEX.y*size*reach*(1.-push)*(1.-fall);
        if(!floor_cover){
            // Keep the body legible even when viewed through a patch of tall oats.
            vec2 path=creature.xz-CAMERA_POSITION_WORLD.xz;
            float f=clamp(dot(origin-CAMERA_POSITION_WORLD.xz,path)/max(.012,dot(path,path)),.0,1.);
            float gap=length(origin-CAMERA_POSITION_WORLD.xz-f*path);
            // A lens on a rising bank can sit between the roots and the seed
            // heads. Part the stems in the narrowing path from chest to lens.
            // Ease back to their normal height below the line of sight.
            float chest_height=mix(CAMERA_POSITION_WORLD.y,creature.y+.94,f)-y;
            float risk=1.-smoothstep(.81,1.736,chest_height);
            float aisle=(1.-smoothstep(.151+.518*f,.858+f*.597,gap))*risk;
            float near_lens=(1.-smoothstep(.859,1.989,sight))*risk;
            float slide=(1.-smoothstep(.224,1.179,gap))*smoothstep(.373,.886,f);
            h*=1.-max(.483*slide,.922*max(aisle,near_lens));
            away+=normalize(origin-creature.xz+.001)*slide*size*free*.231;
        }
        float foot=(floor_cover?.003:-.023)*(1.-free);
        vec2 place=origin+root+flow+away;
        // Ground litter follows the relief at each vertex. The sunken base
        // of upright clumps seals small gaps in sloped and eroded ground.
        if(floor_cover && mask>.054)y=bw_height(place);
        if(bank && mask>.054){
            float edge=bw_height(place);
            // Allow the top to follow the slope, without drawing upright
            // growth over steep outcrops or the wet lip of an exposed shelf.
            float cliff=smoothstep(.323,.858,abs(y-edge)/spacing);
            float shore_edge=smoothstep(-.014,.218,edge);
            h*=shore_edge*(1.-cliff);
            y=edge;
            foot-=.081*(1.-free);
        }
        h+=foot;
        world=vec3(place.x,y+h,place.y);
        VERTEX=world-MODEL_MATRIX[3].xyz;
        // The sun catches the tilted side of a moving swath.
        vec2 normal=rotate*NORMAL.xz-wind.xy*(.227*sway);
        NORMAL=normalize(vec3(normal.x*.614,.644+abs(NORMAL.y)*.479,normal.y*.627));
        float profile=floor(UV2.y*.5)-1.;
        float blade_y=clamp(UV2.y-2.*(profile+1.),.0,1.);
        if(profile>=0. && profile<16.){
            // Choose young, dry or marsh fans without altering their hinges.
            float variant=floor(mod(profile+floor(hash.a*11.39+hash.g*5.471),8.));
            profile=variant;
            if(mature+latitude*.186>.716)profile=8.+mod(variant,4.);
            if(fresh+latitude*.164>.617)profile=12.+mod(variant,4.);
        }else if(seed && profile>=16.){
            // A matched pair of flower sprays grows from each stalk. Vary
            // their silhouette, preserving the arch of oats and club grass.
            float section=mod(floor(hash.a*13.+hash.g*7.+latitude*8.433),4.);
            if(layer<4.5)profile=section<1.?16.:(section<3.?18.+section-1.:23.);
            else profile=section<1.?17.:19.+section;
        }
        chart=profile;
        chart_uv=vec2(UV2.x,blade_y);
        // Buried sheaths are dark. New blades stay blue green in river
        // hollows while high, dry patches turn russet and pale barley.
        float weathered=clamp(.414*dry+.386*ripe_patch+.366*mature+.153*hash.a-.209*shore-.181,.0,1.);
        float green=clamp(.613*fresh+.317*(1.-clump)+.129*(1.-ripe_patch),.0,1.);
        vec3 turf=mix(soil.rgb,vec3(.225,.302,.172),.473);
        vec3 crown=mix(vec3(.452,.457,.246),vec3(.324,.426,.242),green);
        crown=mix(crown,vec3(.563,.441,.279),weathered);
        crown=mix(crown,vec3(.517,.421,.277),ripe*watermeadow*.491);
        vec3 hue=mix(turf*.696,crown,smoothstep(-.11,.98,free));
        hue=mix(hue,COLOR.rgb,.291);
        if(layer>1.5 && layer<2.5)hue=mix(hue,vec3(.323,.371,.211)*(.576+.684*free),.447);
        if(layer>2.5 && layer<3.5)hue=mix(hue,vec3(.478,.371,.231)*(.482+.584*free),.557);
        if(floor_cover)hue=mix(turf,COLOR.rgb,litter?.734:.529);
        if(seed){
            hue=mix(hue,COLOR.rgb,.531);
            float old=clamp(.217*weathered+.454*hash.r+.238*ripe+.294*latitude-.109,.0,1.);
            vec3 stalk=mix(vec3(.339,.309,.196),vec3(.637,.501,.324),old);
            hue=mix(hue,stalk,.819*smoothstep(.347,.926,free));
        }
        float verge=.821+.172*smoothstep(.0,.243,h);
        float dry_end=smoothstep(.596,.974,free);
        hue=mix(hue,vec3(.598,.474,.304),.271*dry_end*weathered);
        hue*=.891+.117*clump+.164*(hash.b-.5)+.125*(latitude-.5);
        hue*=1.-.097*rain;
        float diffuse=dot(hue,vec3(.321,.548,.131));
        hue=mix(hue,vec3(diffuse),.136);
        // A foot flattens the upright blades into shade. Short moss and
        // the underside of a grounded leaf already receive contact shade
        // from both the root and the surrounding rock.
        bool moss=layer>5.5 && layer<6.5;
        hue*=1.-pressure*(moss?.083:.316);
        rise=clamp(free*1.127,.0,1.);
        spring=clamp(fresh+.071*clump,.0,1.);
        straw=weathered;
        hue*=mix(vec3(.969,.994,.934),vec3(1.052,.927,.936),.316*watermeadow+.667*ripe_patch);
        if(!floor_cover && !seed){
            vec3 spent=mix(vec3(.334,.277,.174),vec3(.591,.499,.287),rise);
            hue=mix(hue,spent,clamp(.057+.114*watermeadow+.197*ripe+.146*weathered-.061*shore,.0,.49));
        }
        if(!floor_cover)hue=bw_meadow(hue,stand,clump-.5);
        if(bank){
            // The open hillside reflects the surrounding ground. Fade
            // colour, width and height into it before the last band ends.
            float ambient=smoothstep(24.,112.,distance_from_focus);
            hue=mix(hue,soil.rgb*(.856+.214*rise),.438+.336*ambient);
            verge=.938+.069*rise;
        }else if(skirt){
            hue=mix(hue,soil.rgb*(.751+.218*rise),.346*horizon);
        }
        if(moss){
            hue=mix(hue,max(vec3(.223,.235,.107),hue),.731);
            verge=.938;
        }
        tint=hue*verge;
    }
}

void fragment(){
    vec3 n=NORMAL;
    if(!FRONT_FACING)n=-n;
    if(dot(n,VIEW)<.0)n=-n;
    vec3 upright=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
    vec3 sun=normalize(mat3(VIEW_MATRIX)*vec3(bw_light_slope.x,1.,bw_light_slope.y));
    float distant=smoothstep(4.91,21.3,length(VERTEX));
    float paper=.0;
    float height=.0;
    float back=.0;
    vec3 c=tint;
    if(chart>=-.5){
        vec2 span=vec2(240.,496.);
        bool bank=layer>8.5;
        bool seed=chart>=16. && chart<24.;
        float slot=chart;
        float stretch=bank?(layer>9.5?7.:4.):1.;
        vec2 uv=vec2(min(chart_uv.x,.9999)*stretch,chart_uv.y);
        // Take derivatives on the unwrapped coordinates. Sampling
        // across a chart edge must never blur an entire plant.
        vec2 dx=dFdx(uv)*span;
        vec2 dy=dFdy(uv)*span;
        if(bank){
            float band=floor(uv.x);
            uv.x=fract(uv.x);
            slot=mod(chart+5.*band+2.*mod(band,2.),16.);
            float offset=fract((slot+1.)*.7913);
            uv.y*=.996+.378*offset;
            if(uv.y>1.)discard;
            c*=.908+.167*offset;
        }
        vec2 xy=vec2(mod(slot,8.)*.125,floor(slot*.125)*.25);
        vec2 sample_pos=xy+(vec2(8.)+uv*span)/2048.;
        float area=abs(dx.x*dy.y-dx.y*dy.x);
        float footprint=max(1.,max(sqrt(area),.347*max(length(dx),length(dy))));
        float lod=clamp(log2(footprint)-(seed?.728:.827),.0,3.893);
        vec4 tissue=textureLod(tussocks,sample_pos,lod);
        // At 16:1 reduction the seed-head silhouettes double in area
        // at a .19 threshold. A higher cutoff keeps the fine rachis and
        // gaps between spikelets as they recede towards the river.
        float threshold=seed?.316:(chart<16.?(bank?.214:.243):.331);
        float cutoff=mix(.447,threshold,smoothstep(1.391,4.137,lod));
        if(tissue.a<cutoff)discard;
        float reflectance=tissue.g-.447;
        paper=tissue.b-.32;
        height=tissue.r-.469;
        float fade=1.-.392*clamp(lod*.217,.0,1.);
        c*=1.+reflectance*fade*(seed?.691:1.037);
        if(!bank && chart<24.){
            // Expose pale hulls between the awns and the dark side of
            // the crease on young blades only at a readable footprint.
            float fine=1.-smoothstep(.834,3.38,lod);
            float rank=seed?.317:.156;
            float rib=rank*height+.114*reflectance;
            c*=1.+fine*(rib+.149*(rise-.548));
            c*=vec3(1.)+vec3(-.111,.012,.093)*fine*spring*(1.-paper);
        }
        if(chart<24.){
            vec3 old=mix(vec3(.237,.216,.143),vec3(.501,.421,.266),rise);
            c=mix(c,old*(.889+.251*reflectance),clamp((paper+.134*straw)*.516,.0,.536));
            c*=vec3(1.+.143*paper,1.+.051*paper,1.-.084*paper);
            back=seed?.049:.081;
        }else{
            c*=.936+.161*paper;
            c*=1.+.197*height;
        }
        vec2 bump=vec2(-dFdx(height),dFdy(height));
        n=normalize(n+vec3(bump,.0)*.48*fade);
    }else{
        float across=abs(chart_uv.x-.5)*2.;
        float groove=exp(-14.*across*across);
        float margin=smoothstep(.764,1.,across);
        float f=sin(23.113*across+.827*chart_uv.y);
        float grainy=texture(grain,vec2(chart_uv.x*.0417,chart_uv.y*.537)+world.xz*.014).g-.5;
        float shade=1.-smoothstep(.041,.693,fwidth(chart_uv.x));
        c*=1.+shade*(.19*groove-.136*margin+.113*f+.148*grainy);
        height=(groove*.28+.11*f+.139*grainy)*shade;
        vec2 ridge=vec2(-dFdx(height),dFdy(height));
        n=normalize(n+vec3(ridge,.0)*.46);
        back=.107;
    }
    float underside=max(.0,dot(-n,sun))*bw_clouds.w;
    vec3 flank=n*sign(dot(upright,n));
    NORMAL=normalize(mix(flank,upright,.287+.379*distant));
    float cloud=bw_shade(grain,world);
    bool near_soil=layer>5.5 && layer<6.5;
    if(near_soil){
        // These small rosettes are laid on, and shaded by, the bank.
        // Keep a diffuse skylight lobe around the growth axis rather
        // than clipping the thin dark margins to opaque black.
        NORMAL=normalize(mix(NORMAL,upright,.492));
        c=max(c*.952+.037*vec3(.993,1.,.814),vec3(.203,.21,.129)*(1.+.123*paper));
    }
    vec3 pigment=pow(clamp(c,vec3(.017),vec3(.919)),vec3(2.142));
    ALBEDO=bw_fill(pigment,cloud);
    RIM=.023+.033*rise;
    RIM_TINT=.556;
    ROUGHNESS=clamp(.797-.162*rain-.067*spring+.061*paper-.091*height,.45,.879);
    SPECULAR=.076+.071*rain+.019*spring;
    if(chart>-.5)SPECULAR*=.413;
    if(layer<5.5){
        // A layer of water beads along the exposed blade ridges. Straw
        // stays comparatively matte, including in heavy rain.
        float film=(1.-distant)*rise*rain*clamp(.631+.968*height-.784*paper,.0,1.);
        ROUGHNESS-=.115*film;
        SPECULAR+=.064*film;
    }
    AO=(.658+.297*rise)*(1.-.373*cloud);
    AO_LIGHT_AFFECT=.169+.687*cloud;
    float glow=(near_soil?.126:.0)+back+(.062+.183*underside)*(.291+.681*rise);
    EMISSION=pigment*glow*vec3(1.,.893,.647)*(1.-.676*night)*(1.-.47*cloud);
}
