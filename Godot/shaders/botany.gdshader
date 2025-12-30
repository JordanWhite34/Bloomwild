shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/canopy.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D lamina : filter_linear_mipmap,repeat_disable;
uniform sampler2D crowns : filter_linear_mipmap,repeat_disable;
uniform vec3 creature;
uniform vec2 observer;
uniform bool photograph=false;
instance uniform float fruit_center=0.;
uniform bool relief_maps=false;
uniform vec3 chest;
uniform vec3 snout;
uniform vec3 hips;
uniform float clearance=.841;
uniform sampler2D bark_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_arm : filter_linear_mipmap_anisotropic,repeat_enable;
#include "res://shaders/breeze.gdshaderinc"
uniform float night=0.;
uniform float rain=0.;
uniform float shrink=0.;
uniform bool grass=false;
uniform bool is_nest=false;
uniform bool rock=false;
uniform bool forage=false;
uniform bool tiny=false;
uniform bool silhouette=false;
uniform bool close_up=false;
varying vec3 p;
varying float breeze;
varying float luminous;
varying float illumination;
varying vec3 tint;
varying float shade;
varying vec3 obj;
varying float phase;
varying float near_fade;
#include "res://shaders/facies.gdshaderinc"

float noise2(vec2 t){
    vec2 a=fract(t);
    return texture(grain,(floor(t)+a*a*(3.-2.*a)+.5)/256.,-.387).b;
}
float deposits(vec3 point){
    // Slice a volume at consecutive lattice depths. None of the three
    // axes can smear a speckle into a line over a rounded shell.
    float layer=floor(point.z);
    float t=fract(point.z);
    vec2 at=point.xy+vec2(41.,157.)*layer;
    return mix(noise2(at),noise2(at+vec2(41.,157.)),t*t*(3.-2.*t));
}
// Cut a view to each end of the actual posed animal. A separate
// near-plane test protects the camera when walking through a crown.
float visibility(vec3 at,vec3 aim,vec3 eye,float radius){
    vec3 ray=aim-eye;
    float k=dot(at-eye,ray)/max(.01,dot(ray,ray));
    float gap=length(at-eye-k*ray);
    float extent=mix(1.78,radius,clamp(k,0.,1.));
    return (1.-smoothstep(.995,1.058,k))*(1.-smoothstep(extent*.821,extent*1.336,gap));
}
void vertex(){
    obj=VERTEX;
    vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 at=MODEL_MATRIX[3].xyz;
    vec2 heading=world.xz-creature.xz;
    float d=length(at.xz-observer);
    float dist=length(heading);
    float affected=(1.-smoothstep(.14,1.471,dist))*(1.-smoothstep(.73,1.71,abs(world.y-creature.y)));
    float strength=UV.x;
    float v=bw_gust(world.xz,world.y*.731);
    breeze=strength;
    luminous=clamp(-UV.y,0.,2.);
    illumination=UV.y>3.?.091:clamp(UV.y,0.,1.);
    tint=COLOR.rgb;
    phase=sin(at.x*.882+at.z*.541+at.y*.833);
    tint*=vec3(1.+phase*.061,1.+phase*.034,1.-phase*.037);
    if(grass){
        float depth=length(at-CAMERA_POSITION_WORLD);
        float factor=smoothstep(.0,.881,COLOR.a);
        tint=mix(tint*.481*vec3(.76,.841,.619),tint*vec3(1.494,1.328,1.044),factor);
        tint*=1.+.169*phase+.121*(v-.781)*wind.z;
        VERTEX.y*=1.-.671*affected;
        if(depth>13.6)VERTEX.y*=1.-smoothstep(13.6,22.,depth);
        VERTEX.xz+=normalize(heading+.0001)*affected*strength*2.213;
        NORMAL=normalize(vec3(NORMAL.x*.186,.927,NORMAL.z*.164));
    }else if(tiny){
        float cut=1.-smoothstep(shrink*.74,shrink,d);
        VERTEX.y*=cut;
        VERTEX.xz*=cut;
        VERTEX.y*=1.-.671*affected;
    }else if(forage){
        VERTEX.y+=sin(air_phase*95.+phase*4.)*luminous*.044;
    }
    shade=max(.38,1.-.267*affected);
    if(UV2.y>1.5 && UV2.y<3.1){
        // The whole petiole follows the gust. Free edges flutter in its wake.
        float flutter=.052*sin(209.*air_phase+3.446*world.y+world.x*1.967+world.z*7.141);
        float young=smoothstep(.01,.87,UV2.y-2.);
        VERTEX.y+=flutter*young*strength*wind.z*2.927;
        shade*=mix(.787,1.064,young);
        // One root shares its seasonal colour across every level of detail.
        float exposure=sin(.34*at.x-.197*at.z+sin(at.x*.081)*2.76);
        float cast=sin(.137*at.z-.318*at.y+phase*.83);
        float hue=UV2.x>33.5?.637:1.;
        tint*=vec3(1.+(.108*exposure+.093*cast)*hue,1.+.049*cast,1.-(.137*exposure+.077*cast)*hue);
        if(UV2.x>33.5){
            // Bleaching follows outer growth. Long axes share their local
            // shade across all the shoots descending from a single fork.
            float crown=.5+.5*cos(.917*obj.x-.831*obj.y+.761*obj.z+.273*phase);
            float age=.5+.5*sin(.424*obj.z+.294*world.x-.349*world.y+.71*phase);
            shade*=.827+.114*crown+.193*age;
            tint*=vec3(.944+.104*age,.971+.071*age,.959+.071*crown);
        }
    }else if(UV2.y>=6. && UV2.y<7.1){
        float age=sin(at.z*2.391+at.x*.648+at.y*.311);
        tint*=vec3(1.+.085*age,1.+.141*age,1.-.157*age);
    }
    // Return the shared heading to each planted model's own frame.
    // Keep the authored flex at every fork, for all detail tiers and
    // their shadows. Moth feet use this same bend in pollinators.gd.
    vec3 lean=vec3(wind.x,-.093*v,wind.y)*mat3(MODEL_MATRIX);
    vec3 axis=MODEL_MATRIX[0].xyz;
    float inv_scale=inversesqrt(max(dot(axis,axis),.00000001));
    VERTEX+=lean*(v*strength*wind.z*inv_scale);
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    near_fade=0.;
    if(!photograph && !silhouette && !grass && dot(heading,heading)<491.){
        vec3 eye=CAMERA_POSITION_WORLD;
        near_fade=max(visibility(p,chest,eye,clearance*1.13),visibility(p,snout,eye,clearance*.831));
        near_fade=max(near_fade,visibility(p,hips,eye,clearance*.861));
        near_fade=max(near_fade,1.-smoothstep(1.37,2.239,length(p-eye)));
        if(tiny)near_fade*=smoothstep(.06,.77,p.y-creature.y);
        if(forage)near_fade*=1.-smoothstep(.712,.986,dot(p-eye,chest-eye)/max(.01,dot(chest-eye,chest-eye)));
    }
    if(!silhouette && !is_nest){
        float lens=length(p-CAMERA_POSITION_WORLD);
        if(tiny || grass){
            // An entire rosette clears the near plane together, so clipped
            // petals do not remain in front of the camera.
            float base=length(at-CAMERA_POSITION_WORLD);
            near_fade=max(near_fade,1.-smoothstep(.81,1.593,min(lens+.192,base)));
        }else if(photograph && fruit_center>.0){
            // Keep a fruiting rosette intact. When it sits immediately
            // between the lens and a close focus, clear the whole plant
            // instead of burning a screen-door pattern into the picture.
            vec3 root=at+MODEL_MATRIX[1].xyz*fruit_center;
            vec3 aim=chest-CAMERA_POSITION_WORLD;
            float range=length(aim);
            vec3 delta=root-CAMERA_POSITION_WORLD;
            float along=dot(delta,aim)/max(.01,range);
            vec3 side=delta-along*aim/max(.01,range);
            float span=length(MODEL_MATRIX[1].xyz);
            float gap=min(3.732,.51+.236*range);
            bool between=along<range-.391*span && along<gap+1.03*span;
            // The fruit is the subject when the focal point is inside
            // its cluster. Keep all its leaves, even when orbiting it.
            vec3 focus_offset=root-chest;
            bool beyond=dot(focus_offset,focus_offset)>.393*span*span;
            near_fade=(beyond && (along<.613*span || (between && dot(side,side)<.473*span*span)))?1.:0.;
        }else if(photograph && !rock){
            float range=length(chest-CAMERA_POSITION_WORLD);
            float open=min(3.732,.51+.236*range);
            near_fade=max(near_fade,1.-smoothstep(open,open+.984,lens));
        }
    }
    if(is_nest)near_fade=max(near_fade,1.-smoothstep(1.38,3.126,length(p-CAMERA_POSITION_WORLD)));
}
void fragment(){
    if(near_fade>.817)discard;
    if(!tiny && !grass && !silhouette && (!photograph || fruit_center<=.0) && length(p-CAMERA_POSITION_WORLD)<1.356)discard;
    if(near_fade>.143){
        float dither=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
        if(dither<smoothstep(.141,is_nest?.677:.804,near_fade))discard;
    }
    float camera_gap=length(VERTEX);
    float detail=1.-smoothstep(9.,41.,camera_gap);
    vec3 c=tint;
    vec3 n=NORMAL;
    if(!FRONT_FACING)n=-n;
    float rough=.784;
    float stone_spec=-1.;
    float ao=1.;
    float soft=.081;
    float zone=UV2.y;
    vec2 pos=vec2(UV2.x,fract(zone));
    vec3 leaf_light=vec3(0.);
    // Charted leaves use a measured transverse offset on a bent surface.
    // The same chart cuts out branches, tears and holes from the main,
    // shadow and distant meshes. Keep the footprint inside its atlas cell.
    bool blade=(zone>1.91 && zone<3.1) || (zone>=6. && zone<7.1);
    bool spray=blade && pos.x>=33.5 && !tiny && !forage;
    bool bole=zone>=3.91 && zone<5.127;
    float wood_detail=1.-smoothstep(21.,71.,camera_gap);
    if(blade && pos.x>1.5){
        float shape=floor((pos.x-1.5)*.5);
        vec2 uv=vec2(pos.x-2.-2.*shape,pos.y);
        bool treetop=shape>=32.;
        vec2 size=treetop?vec2(496.,1008.):vec2(240.,496.);
        vec2 origin=treetop?vec2(mod(shape,4.)*.25,floor((shape-32.)*.25)*.5):
                              vec2(mod(shape,8.)*.125,floor(shape*.125)*.25);
        vec2 st=origin+(vec2(8.)+clamp(uv,vec2(-.011,-.006),vec2(1.011,1.006))*size)/2048.;
        vec2 dx=dFdx(uv)*size;
        vec2 dy=dFdy(uv)*size;
        float footprint=max(1.,max(length(dx),length(dy)));
        // A transverse blade seen almost edge-on can have a very large
        // gradient along one axis only. Preserve its narrow silhouette by
        // selecting the mip from both gradients. Distant branch textures
        // retain air between internodes instead of becoming solid sheets.
        float area=abs(dx.x*dy.y-dx.y*dy.x);
        float fine=clamp(sqrt(area),footprint*.33,footprint);
        float lod=clamp(log2(mix(footprint,fine,spray?.871:.431))-.24,.0,5.67);
        // Filter several pixel-scale needles together but keep the holes
        // between branchlets. A shallower bias prevents distant highlights
        // glittering as the leaf twists around the moving camera.
        float bias=spray?.429:.0;
        // At distance a conifer needle is smaller than a subpixel.
        // Group it with the next needles, then preserve the gaps
        // between shoots with the alpha of the coarser mip level.
        bool conifer=treetop && shape<34.;
        float falloff=conifer?smoothstep(32.,106.,camera_gap):.0;
        vec4 tissue=treetop?textureLod(crowns,st,clamp(lod-.582+.117*falloff,.0,4.371+.517*falloff)):
                             textureLod(lamina,st,clamp(lod-bias,.0,spray?4.081:5.67));
        float thin=step(16.,shape);
        float limit=mix(.483,.326-.044*thin,smoothstep(2.15,5.67,lod));
        if(spray)limit=mix(.501,.461,smoothstep(2.4,5.67,lod));
        if(treetop){
            // Let a few perforated side sprays remain visible in the
            // smallest silhouettes. Irregular edges follow the twig.
            float fine_edge=texture(grain,uv*vec2(.021,.066)+shape*.173,-.63).b;
            limit=mix(.511,.501,smoothstep(3.591,5.67,lod))-.014*falloff;
            limit+=(fine_edge-.511)*.151*smoothstep(3.17,5.11,lod);
        }
        if(tissue.a<limit)discard;
        bool petal=zone>5.1;
        float fresh=tissue.g-.476;
        float stress=tissue.b-.403;
        float height=tissue.r-.501;
        float t=pos.y;
        // Cold, glossy tips and a papery, darker base. Dehydrated or
        // damaged areas pick up ochre, especially along the cut edge.
        if(!petal){
            float dry=smoothstep(.063,.331,stress+phase*.026);
            if(spray)stress=clamp(stress,-.227,.286);
            c*=vec3(1.+.526*stress,1.-.103*stress,1.-.497*stress);
            c=mix(c,c*vec3(1.235,.874,.638),.61*dry);
            c*=1.+(spray?1.067:1.183)*fresh+.243*height;
            if(spray){
                float veil=texture(grain,vec2(p.x*.0137+.0036*p.y,p.z*.0114-.0096*p.y)).g;
                float inside=1.-smoothstep(.001,.946,t);
                float margin=smoothstep(.389,.816,tissue.a);
                c*=.934+.073*t+.323*(veil-.5)+.074*margin;
                c*=vec3(1.+.119*stress,1.+.031*inside,.977+.119*stress);
                // Cold blue needles pale towards the bud. Subtle yellow
                // growth along the sun-facing side is visible from below.
                bool needles=(shape>=28. && shape<30.) || (shape>=32. && shape<34.);
                if(needles){
                    float bud=smoothstep(.519,.924,t+.331*fresh+.296*height);
                    c*=vec3(.984+.129*bud,1.003+.077*bud,.957+.036*bud);
                    c.rg+=vec2(.025,.019)*smoothstep(.027,.22,stress);
                }
                // Interior twigs receive light from between neighbouring
                // branches. Keep small specular responses on wet tips.
                float value=dot(c,vec3(.276,.612,.112));
                c=mix(c,vec3(value),.136);
                c*=1.-.27*smoothstep(.471,.845,value);
                ao*=.819+.138*t;
            }
            rough=.622+.254*stress-.199*fresh;
            if(spray)rough+=.107;
            soft=spray?.034:.114;
            ao*=.786+.196*t;
        }else{
            float throat=1.-smoothstep(-.241,.024,stress);
            c=mix(c,c*vec3(1.084,.541,.593),throat*.87);
            c*=1.+.844*fresh+.127*height;
            rough=.648-.081*t-.083*fresh;
            soft=.186;
            ao=.821+.163*t;
        }
        // Tissue relief lives in the existing atlas. A raised midrib
        // carries less light than the membrane and holds a narrow wet
        // highlight. Dry cuts and older straw retain a diffuse finish.
        if(tiny && lod<3.8){
            float close_detail=1.-smoothstep(1.24,3.8,lod);
            float vein=clamp(3.12*height+.83*fresh,-.36,.88);
            float cut=clamp(3.14*stress-.47*height,.0,1.);
            float wax=close_detail*(1.-cut);
            c*=1.+close_detail*(.169*vein-.107*cut+.103*fresh);
            rough+=close_detail*(.091*cut-.083*vein)-.057*rain*wax;
            if(shape==5. || shape==13. || shape==24. || shape==25.){
                // Fern pinnae are cool under the rachis, pale out at
                // their tips. Leave the older amber fringes intact.
                c*=mix(vec3(1.),vec3(.786,1.031,1.139),wax*(1.-.47*t));
            }
            ao*=1.-close_detail*(.157-.131*t);
        }
        if(dot(n,VIEW)<.0)n=-n;
        vec3 upright=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
        if(!silhouette){
            // Project height gradients onto the tangent plane. Screen space
            // differentials wrap with the whole folded, wind-deformed leaf.
            vec3 delta=vec3(-dFdx(height),dFdy(height),.0);
            delta-=dot(delta,n)*n;
            n=normalize(n+delta*(1.697*detail*(1.-smoothstep(3.1,5.1,lod))));
            vec3 sun=normalize(mat3(VIEW_MATRIX)*vec3(bw_light_slope.x,1.,bw_light_slope.y));
            float transmitted=max(.0,dot(-n,sun))*bw_clouds.w;
            transmitted*=clamp(.843-height-.35*fresh,.143,1.);
            leaf_light=vec3(1.,.932,.631)*(.119+.583*transmitted)*(.761+.286*t)*(1.-.786*night);
        }else{
            leaf_light=vec3(.131,.112,.076)*(1.-.73*night);
        }
        if(spray){
            // A folded bough receives light on many underlying leaves.
            // Interpolate their normals through the volume of the crown,
            // supporting both curled tips and the submerged, shaded side.
            vec3 fan=vec3(obj.x,.143*obj.y+.169,obj.z);
            fan=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*fan);
            vec3 outer=normalize(fan+upright*.473);
            float volume=detail*(1.-smoothstep(2.74,5.51,lod));
            float scatter=.631-.223*volume+.081*(1.-t);
            n=normalize(mix(n,outer,scatter));
            // Keep the bough's edge cool and soft under overcast light.
            leaf_light*=.689+.253*t;
            leaf_light+=vec3(.044,.049,.041)*(.681+.376*t)*(1.-.813*night);
        }
        n=normalize(mix(n,upright,petal?.101:spray?.183:mix(.213,.331,smoothstep(2.,5.,lod))));
    }else if(zone>1.91 && (!silhouette || (relief_maps && wood_detail>.013 && bole))){
        // A large tree can change tier while its roots still occupy
        // hundreds of pixels. Shade its mapped bark by camera distance.
        vec2 coord=pos;
        float u=abs(pos.x-.5)*2.;
        float y=pos.y;
        float embolus=.0;
        float blot=noise2(vec2(coord.x*7.87,coord.y*6.214)+obj.y*.921+obj.z*.317)-.5;
        float cell=noise2(coord*vec2(48.,72.)+p.xy*.317)-.5;
        float scratch=noise2(coord*vec2(124.,166.))-.5;
        float long_grain=noise2(coord*vec2(59.138,11.358)+blot*.83)-.5;
        if(zone>=39.9){
            // Bunched longitudinal hyphae on the stipe. The fine fibres
            // become tan flecks where they lift from the stem surface.
            float helix=coord.x*37.+.163*sin(11.4*y+blot)+.671*blot;
            float fibre=cos(helix*6.283185)*(1.-smoothstep(.094,.371,fwidth(helix)));
            float blotch=smoothstep(.146,.481,cell*.676+blot*.316+long_grain*.549);
            float dirt=1.-smoothstep(.093,.524,y+.197*long_grain+.146*blot);
            c*=.947+.126*blot+.341*long_grain+.123*cell+.087*fibre-.131*dirt;
            c=mix(c,vec3(.276,.183,.094),blotch*(.469+.273*dirt));
            c=mix(c,vec3(.718,.624,.531),.233*smoothstep(.31,.97,y));
            rough=.681+.171*scratch;
            leaf_light=vec3(.114,.102,.074)*y*(1.-.86*night);
            soft=.177;
            embolus=.119*fibre+.061*scratch+.092*blot+.153*long_grain-.181*blotch;
        }else if(zone>=37.9){
            // The remnant veil is a ragged, translucent band around a
            // young fruiting body. Its dry splits follow the fibres.
            float fold=coord.x*96.271+.819*y+.759*blot;
            float fibre=sin(fold)*(1.-smoothstep(.734,3.61,fwidth(fold)));
            c*=.889+.237*blot+.116*cell+.163*fibre+.164*y;
            leaf_light=vec3(.183,.157,.128)*(.94-.82*night);
            rough=.711+.121*scratch;
            soft=.144;
            embolus=.256*fibre+.117*cell+.132*scratch;
        }else if(zone>=35.9){
            // Radial venation in the floating pad. The small cross veins
            // link adjacent forks, fading to a tougher brown edge.
            float q=coord.x*14.+.115*blot+.013*cell+.23*cos(coord.x*21.+2.41*y);
            float span=abs(fract(q)-.5);
            float vein_weight=1.-smoothstep(.16,.61,fwidth(q));
            float rib=(1.-smoothstep(.013,.081,span))*vein_weight;
            float row=y*14.617-1.311*span+.207*blot;
            float cross_rib=1.-smoothstep(.021,.092,abs(fract(row)-.5));
            float branches=(1.-smoothstep(.012,.079,abs(fract(q*2.11+y*.251)-.5)));
            float vein=(.211*rib+.081*cross_rib+.093*branches)*vein_weight*smoothstep(.043,.281,y);
            float ring=smoothstep(.875,.994,y+.037*cell);
            float mark=smoothstep(.217,.432,blot+.394*cell+.233*scratch);
            c=mix(c,c*vec3(1.287,.782,.62),.638*mark+.229*ring);
            c*=.923+.216*blot+.142*cell+.133*scratch+vein+.209*ring-.196*mark;
            embolus=1.44*vein+.088*blot+.089*cell+.113*long_grain-.087*mark+.091*ring;
            rough=.433+.168*blot+.196*ring;
            soft=.117;
        }else if(zone>=33.9){
            // Overlapping scales of a conifer seed cone, staggered by
            // half a turn between adjacent ranks along the rachis.
            float rank=y*9.;
            float offset=fract(coord.x*8.+.5*floor(rank)+.059*blot)-.5;
            float tooth=fract(rank)-.487+offset*offset*.963;
            float grain_line=1.-smoothstep(.017,.164,abs(tooth));
            float shade_scale=1.-smoothstep(-.226,.027,tooth);
            c*=1.117+.287*blot+.241*cell+.281*scratch+.317*grain_line-.224*shade_scale;
            c+=vec3(.114,.078,.046)*grain_line;
            rough=.696+.073*long_grain;
            embolus=.167*cell+.233*grain_line-.216*shade_scale;
        }else if(zone>=31.9){
            // Annual growth rings cross the radial fibres of the bracket.
            // The rim wraps into a paler, rough spore-bearing underside.
            float growth=y*53.72+1.41*blot+.45*cell+.16*scratch;
            float veil=1.-smoothstep(.312,2.41,fwidth(growth));
            float band=cos(growth)*veil;
            float edge=smoothstep(.512,.687,y);
            float pore=smoothstep(.14,.441,cell+scratch*.431);
            c*=.998+.207*blot+.131*long_grain+.153*cell+.197*band*(1.-edge)-.184*edge*pore;
            rough=.607+.125*blot+.181*edge;
            soft=.081;
            embolus=.107*long_grain+.063*scratch+.168*band*(1.-edge)-.201*pore*edge;
        }else if(zone>=29.9){
            // Dry grass and fleece around the floor of the bower.
            float fibres=sin(48.4*coord.x+long_grain*.421+1.82*y);
            c*=.928+.141*blot+.158*long_grain+.106*cell+.079*fibres;
            rough=.759;
            soft=.164;
            embolus=.083*fibres+.062*scratch+.121*long_grain;
        }else if(zone>=27.9){
            // Bands of silt exposed in the marl below a fossil.
            vec2 at=vec2(obj.x+obj.z*.817,obj.y+obj.z*.173-obj.x*.128);
            float bed=noise2(at*vec2(6.24,63.81)+blot*.832)-.5;
            float mica=noise2(at*129.813+cell)-.5;
            float chip=smoothstep(.21,.379,bed+mica*.318+blot*.683);
            c*=1.021+.227*blot+.243*bed+.162*mica+.183*cell-.173*chip;
            rough=.837-.221*mica;
            embolus=.211*bed+.187*mica-.14*chip+.163*scratch;
        }else if(zone>=25.9){
            // A second rank of barbs catches light at grazing angles.
            float row=y*547.81-21.174*coord.x+1.426*blot;
            float feather=cos(row)*(1.-smoothstep(.67,3.8,fwidth(row)));
            float shine=pow(1.-clamp(dot(n,VIEW),.0,1.),2.4);
            c*=.937+.118*feather+.174*blot+.124*cell+.084*scratch;
            c+=vec3(.037,.107,.121)*shine;
            rough=.432+.123*blot;
            soft=.276;
            embolus=.128*feather+.084*scratch+.147*long_grain;
        }else if(zone>=23.9){
            float cell_wall=abs(fract(y*22.71+blot*.87)-.5);
            float cell_edge=1.-smoothstep(.016,.113,cell_wall);
            float pollen=smoothstep(.179,.394,cell+.274*blot+.174*scratch);
            c*=.972+.133*blot+.143*cell+.101*long_grain+.079*cell_edge+.178*pollen;
            soft=.251;
            rough=.367+.073*scratch;
            embolus=.211*pollen+.092*cell+.108*cell_edge;
        }else if(zone>=21.9){
            float tendon=noise2(coord*vec2(10.4,83.1)+blot*.796)-.5;
            float seam=smoothstep(.256,.469,tendon*.973+cell*.276+blot*.386);
            c*=.947+.159*blot+.119*scratch+.176*cell+.253*tendon;
            c=mix(c,vec3(.729,.604,.397),.597*seam);
            rough=.541+.157*cell;
            embolus=.249*tendon+.088*seam+.126*scratch;
        }else if(zone>=19.9){
            float pock=smoothstep(.201,.401,cell+.267*scratch-.373*blot);
            c*=.967+.132*blot+.174*long_grain+.107*cell+.074*scratch-.164*pock;
            rough=.672+.107*blot;
            embolus=.138*cell+.076*scratch+.081*long_grain-.083*pock;
        }else if(zone>=17.9){
            // Aragonite laid down by the mantle. Interference colour
            // travels across the ridges as the observer turns the shell.
            float glancing=1.-clamp(dot(n,VIEW),.0,1.);
            float phase_shift=glancing*11.3+y*3.7+.491*blot;
            vec3 prism=cos(vec3(phase_shift)+vec3(.0,2.094,4.189));
            float line=y*227.813+.817*sin(coord.x*27.)+.471*blot;
            float growth=sin(line)*(1.-smoothstep(1.,3.1,fwidth(line)));
            c*=.97+.117*growth+.187*blot+.116*long_grain+.077*scratch;
            c+=prism*(.016+.071*glancing);
            rough=.297+.118*blot;
            embolus=.103*growth+.142*cell+.081*long_grain+.053*scratch;
            soft=.139;
        }else if(zone>=15.9){
            // Uneven deposits of pigment collect at the broad end. Use
            // continuous object coordinates, including at the broken lip.
            vec3 shell_at=obj+vec3(.051,.121,.079)*phase;
            float stain=deposits(shell_at*7.45);
            float fleck=deposits(shell_at.zyx*21.85+stain*.53);
            float blotch=deposits(shell_at.xzy*47.18+fleck*.418);
            float spot=stain*.311+fleck*.421+blotch*.268-.108*y+.046*cell;
            float shells=smoothstep(.519,.653,spot);
            float pin=smoothstep(.654,.806,deposits(shell_at*114.32)+spot*.181-.112);
            vec3 accent=c.b>c.g?vec3(.196,.091,.151):c.g>c.r?vec3(.067,.147,.166):vec3(.224,.151,.107);
            c=mix(c,accent*(1.16+.381*blot),.759*shells+.163*pin);
            c*=.953+.174*cell+.081*scratch+.158*(stain-.5)-.287*pin;
            rough=.513+.093*blot;
            embolus=.072*cell+.094*scratch-.024*shells-.041*pin;
            soft=.116;
        }else if(zone<3.1 || (zone>=6. && zone<7.1) || zone>=14.){
            bool petal=zone>5.1 && zone<8.;
            // The two ranks of veins leave the midrib alternately. Fade
            // sub-pixel veins on the way to the middle distance.
            float young=1.-smoothstep(.004,.029,fwidth(y));
            float row=7.63*y-u*(1.481-.617*u)+.117*blot+.161*sin(4.83*u);
            row+=.327*step(.5,coord.x);
            float veins=abs(fract(row)-.5);
            float branches=abs(fract(row*2.891+.654*u+.016*cell)-.5);
            float rib=(1.-smoothstep(.013,.066,u))*(1.-y*.638);
            float ribs=(1.-smoothstep(.014,.109,veins))*(1.-.718*u);
            float net=(1.-smoothstep(.038,.21,branches))*(1.-.671*veins);
            float rim=smoothstep(.852,.993,u+.053*cell+.083*blot);
            float damage=smoothstep(.314,.481,blot-.21*cell+.076*long_grain);
            float marks=.143*blot+.078*cell+.146*long_grain+.083*scratch;
            if(!petal){
                c=mix(c,c*vec3(1.13,.761,.647),.546*damage);
                c*=vec3(1.+.071*phase,1.-.018*phase,1.-.043*phase);
                c=mix(c,c*vec3(1.214,1.153,.939),.549*rim);
                c*=.982+marks+young*(.197*rib+.143*ribs+.041*net)-.147*damage;
                embolus=young*(.273*rib+.097*ribs+.043*net)+.162*marks-.077*damage-.072*rim;
            }else{
                // Fine radial striations and a dark nectar guide.
                float guide=.5+.5*cos(42.14*u+.963*y+blot*.347);
                float throat=(1.-smoothstep(.08,.519,y))*(.367+.633*guide);
                c*=1.+.107*rim+marks+.163*long_grain+young*(.132*guide-.046);
                c=mix(c,c*vec3(1.176,.657,.643),.663*throat);
                embolus=young*(.131*rib+.083*guide)+.124*long_grain;
            }
            // A leaf transmits more light between its vascular bundles.
            vec3 sun=normalize(mat3(VIEW_MATRIX)*vec3(bw_light_slope.x,1.,bw_light_slope.y));
            if(dot(n,VIEW)<0.)n=-n;
            float through=max(.0,dot(-n,sun))*bw_clouds.w;
            through*=1.-young*(.53*rib+.264*ribs)-.184*rim;
            soft=petal?.234:.128;
            rough=(petal?.557:.644)+.103*blot+.041*long_grain;
            ao=.747+.203*y;
            vec3 upright=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
            n=normalize(mix(n,upright,petal?.122:.262));
            leaf_light=vec3(1.,.828,.543)*(.117+.449*through)*(.693+.313*y)*(1.-.746*night);
        }else if(zone<5.1){
            float distortion=blot*.023+.013*long_grain;
            vec2 plank=vec2(coord.x+distortion,coord.y);
            float flutes=noise2(plank*vec2(36.,6.064))-.5;
            float layer=noise2(plank*vec2(111.,12.473))-.5;
            float crevice=smoothstep(.024,.182,.019-abs(layer)+flutes*.376-.014*blot);
            float grains=noise2(plank*vec2(220.,21.17))-.5;
            // Moss extends unevenly into damp patches between the roots.
            float rainward=dot(normalize(mat3(INV_VIEW_MATRIX)*n),vec3(.486,.697,.53));
            float foot=1.-smoothstep(.074,1.947,obj.y+.448*phase+.431*blot-.271*rainward);
            float damp=smoothstep(.179,.456,blot+long_grain*.226+.105*cell+.173*foot);
            float scar=smoothstep(.159,.347,grains+.162*cell)*(1.-crevice);
            c*=1.034+.231*blot-.287*crevice+.301*flutes+.187*layer+.118*grains+.087*scratch;
            c+=vec3(.053,.042,.031)*(.487+.693*scar);
            c=mix(c,vec3(.284,.347,.171)*(.941+.217*scratch+.596*cell),(.332+.366*foot)*damp);
            ao=.746+.182*y-.151*crevice+.075*blot;
            rough=.815+.062*layer;
            embolus=.211*layer+.186*grains+.321*flutes-.251*crevice+.116*cell;
            if(relief_maps && wood_detail>.013){
                // Bark scale is measured in metres on old-growth trunks.
                // Fine vertical grooves follow the same flutes at the root
                // and the scar where a high branch breaks out of the bole.
                float repeat_y=UV.y>3.?max(.168,UV.y-3.):1.;
                float old=step(3.,UV.y);
                vec2 outer=vec2(plank.x*2.,-plank.y*3.17*repeat_y);
                // Irregular bark plates bend gently with the grain. Keep
                // a whole number of revolutions and match the join around
                // the stem, including a small amount of axial shear.
                outer+=vec2(.123*outer.y,.173*phase)+vec2(.028,-.024)*blot;
                outer.x+=.064*phase+.064*sin(outer.y*3.331+.41*phase);
                vec3 bark=texture(bark_diff,outer).rgb;
                vec2 fine=texture(bark_normal,outer).rg-.5;
                vec2 raw=texture(bark_arm,outer).rg;
                float patina=dot(bark,vec3(.24,.61,.15))-.213;
                c*=1.037+clamp(2.413*patina,-.419,.681);
                c=mix(c,bark*vec3(1.134,1.137,1.173),.226);
                // Moss accumulates in sheltered crevices, above root flares
                // and on the rainward side of a trunk. Its UVs continue
                // over the dark seams between neighboring strips of bark.
                vec2 mat_uv=vec2(p.x*.536+p.z*.821,p.y*.774+p.z*.214);
                vec2 carpet=mat_uv+vec2(.026*blot,.023*cell);
                float mat_grain=texture(grain,mat_uv*.0233).b-.5;
                float weather=.097*rainward+.19*mat_grain+.064*old;
                vec3 moss=texture(lichen_diff,carpet).rgb;
                float wet=smoothstep(.449,.817,.249+.394*foot+.143*damp+.152*crevice-.471*patina+.197*blot+.063*cell+weather);
                float spores=smoothstep(.047,.221,moss.g-moss.b+.074*mat_grain);
                vec3 cushion=moss*vec3(.718,.774,.678);
                cushion=mix(cushion,cushion*vec3(.917,1.127,.784),spores);
                c=mix(c,cushion,wet*.713);
                // Discontinuous, desaturated crustose lichen brightens
                // the rainward rim of the older exposed plates.
                float crust=smoothstep(.241,.397,weather+.114*blot+.131*scar-.144*wet+.191*spores);
                c=mix(c,moss*vec3(.954,.972,.837),.429*crust);
                // Distant curls of bark share a mip. Preserve the broad
                // creases and pale exposed wood between them instead of
                // collapsing the whole branch to the shadow colour.
                vec3 weathered=bark*vec3(1.314,1.439,1.541);
                weathered+=vec3(.032,.035,.033)*(.96+blot);
                float silver=.121+.152*smoothstep(.061,.356,flutes+.29*blot);
                c=mix(c,weathered,silver*(1.-.704*wet));
                c+=vec3(.023,.024,.021)*(.796+.584*cell+.471*long_grain);
                float muted=dot(c,vec3(.281,.631,.088));
                c=mix(c,vec3(muted),.104+.097*foot);
                fine=mix(fine,texture(lichen_normal,carpet).rg-.5,wet*.71);
                raw=mix(raw,texture(lichen_arm,carpet).rg,wet*.69);
                ao*=min(1.,.536+raw.r*.587);
                rough=mix(rough,raw.g,.56);
                // Reconstruct the grain directions from the local bark
                // coordinates. Grooves wrap the trunk and follow each fork.
                vec2 ax=dFdx(outer),ay=dFdy(outer);
                vec3 px=dFdx(VERTEX),py=dFdy(VERTEX);
                vec3 tangent=px*ay.y-py*ax.y;
                vec3 along=py*ax.x-px*ay.x;
                float handed=sign(ax.x*ay.y-ay.x*ax.y);
                tangent*=inversesqrt(max(.000000000001,dot(tangent,tangent)));
                along*=inversesqrt(max(.000000000001,dot(along,along)));
                n=normalize(n+(fine.x*tangent-fine.y*along)*handed*wood_detail*1.043);
            }
        }else if(zone<9.3){
            float g=noise2(coord*vec2(53.2,7.212)+blot)-.5;
            float edge=smoothstep(.69,.92,y+.161*g);
            float specks=smoothstep(.236,.419,blot+.45*cell+.371*scratch);
            float rad=pos.x*68.+.621*g;
            float rind=(1.-smoothstep(.016,.064,abs(fract(rad)-.5)))*edge;
            rind*=1.-smoothstep(.181,.651,fwidth(rad));
            // Small islands of pale tissue cling to the older cap. These
            // change from dark mottling to raised flakes at close range.
            float islands=smoothstep(.14,.414,g*.433+.311*long_grain+.281*cell+.341*blot);
            float cream=smoothstep(.184,.361,cell+blot*.433+.361*scratch)*islands;
            c*=.971+.194*blot+.196*long_grain+.114*cell+.123*scratch+.107*edge+.278*specks-.229*rind;
            c=mix(c,vec3(.726,.613,.472),cream*.674*detail);
            rough=.601+.141*blot+.201*cream;
            soft=.117;
            embolus=.091*cell+.187*blot+.117*specks+.123*g-.195*rind+.237*cream;
        }else if(zone<11.41){
            float phase_line=coord.x*(tiny?361.283:527.31)+.624*cos(y*4.3)+.76*blot;
            float ridge=sin(phase_line)*.5*(1.-smoothstep(.37,2.738,fwidth(phase_line)));
            c*=.937+.14*blot+.061*scratch+(tiny?.271:.381)*ridge;
            embolus=.164*ridge+.103*blot;
            soft=.147;
            rough=.696;
        }else{
            float pock=smoothstep(.186,.433,cell+.324*scratch);
            c*=.96+.139*blot+.06*cell+.077*long_grain+.067*scratch-.114*pock;
            rough=.343+.146*blot;
            embolus=.176*cell+.053*scratch+.121*long_grain-.061*pock;
            soft=.103;
        }
        vec2 relief=vec2(-dFdx(embolus),dFdy(embolus));
        n=normalize(n+vec3(relief,.0)*detail*.743);
    }else if(silhouette && bole){
        // Furrows carry onto the middle-distance branch model, even
        // when the close bark and lichen maps are switched off.
        vec2 bark=vec2(pos.x*.189+phase,pos.y*.063+phase);
        float seam=texture(grain,bark).b-.5;
        float patch=texture(grain,p.xz*.0081+vec2(p.y*.0024,p.y*.0137)).g-.5;
        vec3 growth=c;
        if(relief_maps && camera_gap<156.){
            float repeat_y=UV.y>3.?max(.168,UV.y-3.):1.;
            vec3 furrows=texture(bark_diff,vec2(pos.x*1.537,-pos.y*1.361*repeat_y)).rgb;
            growth=mix(growth,furrows*vec3(1.148,1.319,1.382),.544);
        }
        c=growth*(.963+.318*seam+.247*patch);
        float low=1.-smoothstep(.08,2.46,obj.y+.481*phase);
        c=mix(c,vec3(.269,.296,.188),.462*smoothstep(.073,.51,patch+.278*low));
        c+=vec3(.032,.034,.028)*(.876+.478*patch);
        rough=.901;
        soft=.021;
    }else if(silhouette && zone>=8. && zone<11.411){
        // Water stains break up the cap without a regular crosshatch
        // in the distance. Filter the gills as they become subpixel.
        float gills=UV2.x*527.31+.64*cos(pos.y*4.183);
        float ribs=.078*cos(gills)*(1.-smoothstep(.497,2.86,fwidth(gills)));
        vec2 patch=vec2(p.x+.39*p.y,p.z-.631*p.y);
        float stain=texture(grain,patch*.0291).b-.5;
        float pores=texture(grain,patch*.1477+vec2(.33*stain)).g-.5;
        c*=.972+.284*stain+.163*pores+(zone>=10.?ribs:.0);
        rough=.716+.117*stain;
    }else if(silhouette && zone>=2. && zone<3.15){
        vec3 upright=normalize((VIEW_MATRIX*vec4(.0,1.,.0,0.)).xyz);
        n=normalize(mix(n,upright,.354));
        leaf_light=vec3(.118,.107,.073)*(1.-.651*night);
        ao=.916;
        rough=.641;
    }else if(grass){
        n=FRONT_FACING?n:-n;
        rough=.877;
        soft=.344;
        ao=.681+smoothstep(.0,.116,breeze)*.319;
    }else if(!silhouette && rock && relief_maps){
        vec3 axis=normalize(mat3(INV_VIEW_MATRIX)*n);
        vec3 normal;
        bool mineral=zone<-.93;
        float growth=mineral?UV2.x:.43;
        float water=mineral?(-1.-zone):.28;
        float foot=1.-smoothstep(-.033,.87,obj.y);
        water+=.123*foot;
        bw_rock(p,axis,tint,water,growth,mineral?.847:.493,phase*.5,true,detail,rain,
                c,normal,rough,stone_spec,ao);
        n=normalize(mat3(VIEW_MATRIX)*normal);
        ao*=1.-.216*foot;
        soft=.012;
    }else if(!silhouette){
        vec2 uv=vec2(p.x+.58*p.z,p.y+.37*p.z);
        float patch=noise2(uv*2.184)-.5;
        float line=noise2(uv*vec2(15.1,5.6)+vec2(1.682*patch,.431*patch))-.5;
        float pore=noise2(uv*63.28+.748*line)-.5;
        float wide=noise2(uv*.477+line*.133)-.5;
        float emboss=(pore+.786*line)*.313;
        float wood=(1.-smoothstep(.012,.069,breeze))*(1.-smoothstep(.14,.259,tint.g-tint.r));
        float bark=noise2(uv*vec2(31.2,4.262)+.91*patch)-.5;
        float mottle=noise2(uv*17.179+vec2(1.42*line,1.184*patch));
        float twig=smoothstep(.622,.868,mottle);
        c*=.957+patch*.254+line*.151+pore*.154+wood*bark*.256+wide*.179;
        c+=twig*vec3(.072,.077,.046);
        if(forage)c=mix(c,tint,.421);
        if(tiny)soft=.231;
        if(!tiny && !forage){
            ao=clamp(.7+obj.y*.083+.224*wide,.419,1.);
            c=mix(c,c*vec3(.728,.761,.680),.248*wood);
            soft=.271*(1.-wood);
        }
        emboss+=wood*bark*.263;
        rough-=illumination*.43;
        vec2 g=vec2(dFdx(emboss),dFdy(emboss));
        n=normalize(n+vec3(-g.x,g.y,0)*detail*.597);
    }
    if(bole){
        // The sky lights the backs of these cylindrical trunks. A weak
        // floor of reflected light keeps the split visible under a crown.
        vec3 sky_normal=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
        n=normalize(mix(n,sky_normal,.113));
        leaf_light=vec3(.091,.101,.107)*(.961-.849*night);
        rough=max(rough,.814);
    }
    NORMAL=n;
    vec3 material=pow(clamp(c,vec3(.014),vec3(1.14)),vec3(2.16))*shade;
    float cloud=bw_shade(grain,p);
    ALBEDO=bw_fill(material,cloud);
    ROUGHNESS=stone_spec>=.0?rough:clamp(rough-rain*.228,.143,.924);
    SPECULAR=stone_spec>=.0?stone_spec:blade?.169+illumination*.18+.113*rain:.251+illumination*.29;
    if(spray)SPECULAR*=.414;
    RIM=soft;
    RIM_TINT=.642;
    AO=ao*(1.-.396*cloud);
    AO_LIGHT_AFFECT=.17+.716*cloud;
    float pulsing=.89+.095*cos(air_phase*66.+p.y*.844);
    EMISSION=material*(leaf_light*(1.-.396*cloud)+.018+luminous*(.76+(forage?.644:2.14)*night)*pulsing);
}

