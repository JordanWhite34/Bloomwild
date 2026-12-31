shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
global uniform vec4 bw_climate;
#include "res://shaders/canopy.gdshaderinc"
#include "res://shaders/impression.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
#include "res://shaders/roots.gdshaderinc"
#include "res://shaders/succession.gdshaderinc"
uniform vec2 focus_xz;
uniform sampler2D mud_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mud_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mud_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D shingle_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D shingle_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D shingle_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D upland : filter_linear_mipmap,repeat_enable;
uniform sampler2D moor : filter_linear_mipmap,repeat_enable;
uniform sampler2D map : filter_linear,repeat_disable;
uniform sampler2D exposure_map : filter_linear_mipmap,repeat_disable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D sward_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D sward_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D sward_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D loam_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D loam_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D loam_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D dune_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D dune_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D dune_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_diff : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D strata_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 prints[6];
uniform vec3 center;
uniform bool detailed=true;
uniform float rainfall=0.;
uniform float clock;
varying vec3 p;
varying vec3 up;
float noise2(vec2 t){
    vec2 a=fract(t);
    return texture(grain,(floor(t)+a*a*(3.-2.*a)+.5)/256.,-.39).r;
}
float fbm(vec2 t){
    return noise2(t)*.49+noise2(t*1.93-.723)*.26+noise2(t*3.872+.26)*.165+noise2(t*8.73)*.085;
}
// Bring neutral, photographic soil into the colour family of this hillside.
// Reduce repetition by changing the underlying species with drainage & slope.
vec3 tone(vec3 c,vec3 reference,vec3 local,float amount){
    vec3 relative=(c-reference);
    float value=dot(relative,vec3(.249,.632,.119));
    vec3 split=relative-value;
    return max(vec3(.017),local*(1.+value*amount)+.723*split+.236*value);
}
// The green channel points toward the top of an OpenGL normal map.
// Carry each scan's individual grain direction into world space before
// blending across turf boundaries. All six use independent rotations.
vec3 bw_tilt(vec2 n, vec2 along){
    return vec3(n.x*along.x+n.y*along.y,.0,n.x*along.y-n.y*along.x);
}
// Erosion relief is specified in metres. Recover the surface gradient
// with a dual basis so the cleavage stays fixed under a moving lens.
// Limit the slope smoothly at grazing angles and degenerate grid edges.
vec3 bw_chisel(vec3 normal,vec3 position,float height){
    vec3 x=dFdx(position), y=dFdy(position);
    vec3 a=cross(y,normal), b=cross(normal,x);
    float det=dot(x,a);
    vec3 rise=dFdx(height)*a+dFdy(height)*b;
    return rise*sign(det)*inversesqrt(det*det+2.11*dot(rise,rise)+1.e-17);
}
void vertex(){
    // Merge alternate vertices into the next 2x lattice before crossing
    // each distance cut. Both sides of a tile edge thus share all samples.
    vec2 origin=MODEL_MATRIX[3].xz;
    float r=length(VERTEX.xz+origin-focus_xz);
    float morph=smoothstep(UV.y-clamp(UV.y*.124,11.,65.),UV.y-3.7,r);
    vec2 parent=floor(VERTEX.xz/(2.*UV.x)+.001)*(2.*UV.x);
    VERTEX.xz=mix(VERTEX.xz,parent,morph);
    vec2 q=VERTEX.xz+origin;
    VERTEX.y=bw_height(q);
    p=vec3(q.x,VERTEX.y,q.y);
    float step_size=clamp(.265+r*.0039,.5,5.47);
    float west=bw_height(q-vec2(step_size,.0));
    float east=bw_height(q+vec2(step_size,.0));
    float north=bw_height(q-vec2(.0,step_size));
    float south=bw_height(q+vec2(.0,step_size));
    up=normalize(vec3(west-east,2.*step_size,north-south));
    NORMAL=up;
}
void fragment(){
    vec2 w=p.xz;
    float distance_to_eye=length(VERTEX);
    float detail=1.-smoothstep(23.,62.,distance_to_eye);
    float grit=texture(grain,w*.495,-.31).r-.5;
    float coarse=noise2(4.361*w)-.5;
    float clod=noise2(w*1.047+.491*coarse)-.5;
    float patches=fbm(w*.512+.186*coarse)-.5;
    vec4 tile=texture(map,bw_map_uv(w+clod*.417+.211*coarse));
    float wild=smoothstep(.186,.402,tile.a+clod*.264+coarse*.144+patches*.212);
    float shore=1.-smoothstep(.171,.82,p.y+.167*coarse+.381*clod);
    float beach=1.-smoothstep(.003,.389,p.y+.071*coarse+.116*clod);
    vec3 ground=normalize(up);
    float slope=1.-ground.y;
    vec4 shelter=texture(exposure_map,(w+vec2(1601.,1793.))/3202.);
    float horizon=smoothstep(12.,68.,distance_to_eye);
    float ridge=smoothstep(.62,.891,shelter.b)*horizon;
    float valley=smoothstep(.368,.744,shelter.g);
    float drainage=clamp((shelter.g-.379)*2.991+.152*(clod+patches),0.,1.);
    float sky_open=smoothstep(.191,.876,shelter.r);
    float elevation=smoothstep(1.91,39.,p.y);
    float highlands=elevation*horizon;
    float basalt=smoothstep(388.,808.,p.x-.7*max(0.,p.z-64.)+48.*patches);
    float snowbelt=max(1.-smoothstep(-776.,-504.,p.z+.412*abs(p.x)+42.*patches),smoothstep(98.,186.,p.y));
    float fen=smoothstep(424.,528.,p.z-min(288.,abs(p.x-40.)*.364)+38.*patches);
    float rock=smoothstep(.046,.169,slope+.048*clod+.1*patches+.049*basalt);
    rock=mix(rock,smoothstep(.274,.727,.27*rock+.734*ridge+.266*clod+.348*patches+.41*elevation+.033*(shelter.a-.458)),horizon*.794);
    vec3 stone=mix(vec3(.393,.357,.315),vec3(.231,.207,.204),basalt);
    stone=mix(stone,vec3(.377,.408,.407),snowbelt);
    stone=mix(stone,mix(vec3(.335,.318,.304),vec3(.251,.263,.285),drainage),.523*highlands);
    vec4 colony=texture(succession,bw_stand(w));
    vec3 grass=tile.rgb;
    float exposed=smoothstep(.131,.579,fbm(w*.069+.256*clod)+.067*clod);
    float river=1.-smoothstep(87.,212.,length(w-vec2(-14.,17.)));
    float rush=1.-smoothstep(.213,2.073,p.y+.239*patches);
    float sharp=clamp(rock*.348+smoothstep(.371,.647,.484*clod+patches+.236*coarse+.416),.0,1.);
    float washline=(1.-smoothstep(.327,1.784,p.y+.236*clod+.053*coarse));
    float moorland=river*.831+.169*snowbelt;
    grass=mix(grass,mix(vec3(.324,.299,.208),vec3(.414,.416,.239),exposed),.321+.426*moorland);
    grass=mix(grass,vec3(.367,.412,.217),fen*.61*wild);
    grass=mix(grass,vec3(.341,.281,.238),basalt*.527);
    grass=mix(grass,grass*vec3(.79,.837,.712),.738*wild*(1.-snowbelt)*(1.-shore));
    grass=bw_meadow(grass,colony,patches);
    vec2 swath=.348*vec2(.798*w.x+.602*w.y,.798*w.y-.602*w.x);
    vec2 rutted=vec2(.299*w.x-.153*w.y,.299*w.y+.153*w.x);
    vec2 grit_uv=.146*vec2(.947*w.x+.321*w.y,.947*w.y-.321*w.x);
    vec3 grit_n=vec3(.0);
    vec3 flakes=vec3(.0);
    vec3 rock_n=vec3(.0);
    vec2 arm=vec2(1.,.87);
    // Keep this scan horizontal. Projecting elevation into the top
    // face can collapse a whole slope to a single streak of pixels.
    vec2 stone_uv=.233*vec2(.91*w.x-.388*w.y,.91*w.y+.388*w.x);
    float moss=smoothstep(.143,.433,patches+.229*clod+.141*coarse);
    float sanded=shore*(1.-river*.934);
    vec3 gravel=texture(loam_diff,rutted).rgb;
    vec3 litter=texture(sward_diff,swath).rgb;
    vec3 sand=texture(dune_diff,grit_uv).rgb;
    vec3 plate=texture(strata_diff,stone_uv).rgb;
    vec3 stem=dot(litter,vec3(.242,.661,.097))<.55?vec3(.984):vec3(1.);
    vec3 path=tone(gravel,vec3(.417,.352,.265),grass,1.447);
    vec3 lawn=tone(litter,vec3(.592,.515,.350),grass,1.77)*stem;
    vec3 beach_sand=tone(sand,vec3(.509,.449,.359),grass,1.734);
    vec3 cliff=tone(plate,vec3(.332,.279,.221),stone,2.48);
    // Project onto cliff axes to avoid stretching the strata on steep faces.
    vec3 sw=pow(abs(up),vec3(6.));
    sw/=max(.0001,sw.x+sw.y+sw.z);
    vec2 wall_x=vec2(p.z*.258,-p.y*.364+w.x*.043);
    vec2 wall_z=vec2(p.x*.258,-p.y*.364+w.y*.043);
    if(rock>.005 && detailed && detail>.0){
        vec3 transverse=texture(strata_diff,wall_x).rgb;
        vec3 frontal=texture(strata_diff,wall_z).rgb;
        vec3 stone_cut=transverse*sw.x+frontal*sw.z+plate*sw.y;
        cliff=mix(cliff,tone(stone_cut,vec3(.332,.279,.221),stone,2.527),detail);
        vec2 face_x=(texture(strata_normal,wall_x).rg-vec2(.505,.503))*sw.x;
        vec2 face_z=(texture(strata_normal,wall_z).rg-vec2(.505,.503))*sw.z;
        rock_n=vec3(face_z.x-.118*face_x.y,face_x.y+face_z.y,face_x.x-.118*face_z.y);
    }
    if(detailed && detail>.0){
        float pads=clamp(moss*.514+.123*coarse,.0,.613);
        wild=max(wild,pads*(1.-rock));
        vec3 soil_n=bw_tilt(texture(loam_normal,rutted).rg-vec2(.495,.5),vec2(.890,-.456));
        vec3 cover_n=bw_tilt(texture(sward_normal,swath).rg-.5,vec2(.798,.602));
        grit_n=mix(soil_n,cover_n,wild);
        flakes=bw_tilt(texture(dune_normal,grit_uv).rg-.5,vec2(.947,.321));
        vec2 bed=(texture(strata_normal,stone_uv).rg-vec2(.505,.503))*sw.y;
        rock_n+=bw_tilt(bed,vec2(.92,-.392));
        arm=mix(texture(loam_arm,rutted).rg,texture(sward_arm,swath).rg,wild);
        arm=mix(arm,texture(dune_arm,grit_uv).rg,sanded);
        vec2 packed_rock=texture(strata_arm,stone_uv).rg;
        arm=mix(arm,packed_rock,rock);
    }
    // The tilt of the fold belt carries continuous layers across adjacent
    // cliffs. Clearer iron lines develop in the surveyed gullies.
    float outwash=fbm(w*.041+vec2(.009,p.y*.057));
    vec2 fault=vec2(.81*w.x+.586*w.y,.81*w.y-.586*w.x);
    float scour=noise2(.027*fault+vec2(.0,.013*p.y))-.5;
    float bed_y=p.y+.091*w.x-.083*w.y+4.27*(outwash-.5)+4.1*scour;
    float exposure=smoothstep(.253,.773,shelter.a);
    float canyon=smoothstep(.116,.625,slope+.336*(shelter.b-.41));
    // Broader terrace transitions keep upland grass on the shelves and
    // expose ribs of rock where the soil has been washed out.
    float shoulder=clamp(.315*exposure+.323*ridge+.367*canyon+.54*(outwash-.5)+.33*patches-.367*valley,.0,1.);
    float seam=.316+.651*canyon+.39*shoulder+.471*scour-.406*tile.a+.411*patches;
    rock=mix(rock,max(canyon*.821,smoothstep(.226,.828,seam)),.712*horizon*elevation);
    float ledge=.0;
    float rubble=.0;
    if(horizon>.003){
        // Layers are fractured on different scales. Broad variations in
        // grain run down steep drainages. Bedding planes run across them.
        vec2 warp=vec2(scour,patches);
        float block=noise2(fault*.219+warp*.273+p.y*.017)-.5;
        float shelf=noise2(vec2(fault.x*.048+fault.y*.022,bed_y*.328)+.174*warp)-.5;
        float lip=noise2(vec2(.121*fault.y,bed_y*1.087+.327*block+.486*shelf))-.5;
        float stripe=smoothstep(-.191,.244,shelf+.247*lip-.253*block);
        // The projected scan supplies the chipped edges of each slab.
        // Compress it vertically and shear along the folded base.
        vec2 u=vec2(w.x*.037+w.y*.013,-bed_y*.156);
        vec2 v=vec2(w.y*.036-w.x*.017,-bed_y*.113);
        vec3 cut=texture(strata_diff,u+vec2(.354,.711)+warp*.021).rgb;
        vec3 transverse=texture(strata_diff,v+vec2(.367,.172)+warp*.018).rgb;
        vec3 face=mix(cut,transverse,smoothstep(.081,.722,abs(ground.x)-.41*abs(ground.z)));
        float grain_height=dot(face,vec3(.245,.642,.113))-.287;
        float cleft=1.-smoothstep(.014,.116,abs(block+.18*shelf+.063*clod));
        float furrow=1.-smoothstep(-.092,.034,grain_height+.071*block);
        float fissure=max(.813*cleft,furrow*(.296+.541*stripe));
        float notch=clamp(.617*valley+.428*furrow+.443*cleft+.217*scour,.0,1.);
        float iron=smoothstep(.187,.711,.521*stripe+.39*block+.108*scour+.341*exposure-.361*drainage);
        float mineral=smoothstep(.053,.293,grain_height+.098*shelf+.119*block);
        vec3 slate=mix(stone*vec3(.806,.884,.986),stone*vec3(1.129,1.037,.913),iron);
        slate+=vec3(.127,.112,.086)*mineral;
        slate+=.317*(face-vec3(.332,.28,.222));
        float band=.855+.181*stripe+.198*shelf+.138*lip+.434*block+.119*scour;
        slate*=clamp(band+.723*grain_height-.242*fissure-.174*notch+.142*exposure,.493,1.583);
        // Vegetation follows sheltered runnels and pauses on flatter
        // benches. The adjacent fault stays exposed to daylight.
        float garden=smoothstep(.034,.343,.214-.783*slope+.209*valley+.384*(outwash-.5)+.442*patches-.334*block+.111*clod);
        vec3 scrub=mix(vec3(.224,.225,.143),vec3(.375,.334,.201),.344+.397*stripe+.39*block);
        slate=mix(slate,mix(scrub,lawn*.827,.246),.87*garden*(1.-basalt)*smoothstep(.48,2.38,p.y));
        cliff=mix(cliff,slate,horizon*.873);
        rubble=clamp(.45*block+.246*lip+.791*grain_height-.097*fissure,.0,.274);
        ledge=.283*shelf+.171*lip+.363*grain_height-.091*notch-.107*fissure+.092*stripe;
    }
    // At long range a field survey replaces the little scanned leaves.
    // Sample in metres with two scales, avoiding texture repetition across a valley.
    vec2 hill=vec2(w.x*.01467+w.y*.00837,w.y*.01467-w.x*.00837)+clod*.00037;
    hill+=vec2(.027*(outwash-.5),.032*scour)+.006*patches;
    vec3 mosaic=texture(moor,hill).rgb;
    vec3 gravelly=texture(upland,vec2(hill.y*.627,hill.x*.713)+p.y*.0027).rgb;
    float cover_grain=dot(mosaic,vec3(.328,.556,.116));
    float earth_grain=dot(gravelly,vec3(.391,.483,.126));
    float distance_mask=smoothstep(6.,48.,distance_to_eye);
    // Thin soil holds straw and gravel in patches. Moist gullies
    // stay green while exposed shelves turn dry and ochre.
    float broken_ground=smoothstep(.337,.572,earth_grain+.164*scour+.262*rubble+.079*patches);
    float tussock=smoothstep(.254,.563,cover_grain+.233*patches+.142*scour+.197*(outwash-.5));
    float moist=clamp(.777*drainage+.382*valley+.173*rainfall+.42*(outwash-.46),.0,1.);
    vec3 straw=mix(vec3(.392,.342,.212),vec3(.276,.359,.185),.204+.643*moist);
    vec3 dry_hills=mix(straw,grass,.283-.144*elevation);
    dry_hills=bw_meadow(dry_hills,colony,patches);
    dry_hills=mix(dry_hills,mix(stone,vec3(.329,.288,.224),.498),.764*broken_ground);
    float hummock=1.147*(cover_grain-.349)+.715*(earth_grain-.288)+.453*(outwash-.529);
    dry_hills*=clamp(.965+.922*hummock+.372*(tussock-.5)+.549*rubble+.223*scour,.562,1.54);
    lawn=mix(lawn,dry_hills,distance_mask);
    path=mix(path,dry_hills*.93,distance_mask);
    cliff*=(.802+earth_grain*.626+.266*(outwash-.453));
    cliff=mix(cliff,vec3(dot(cliff,vec3(.231,.674,.095)))*vec3(.971,.999,1.036),distance_mask*.419);
    // Snow survives in protected pockets. High, wind-scoured ribs
    // show through even where the material on the lee side stays pale.
    float lee=clamp(.513-.47*up.x-.294*up.z+.38*drainage-.61*(shelter.a-.5),.0,1.);
    float shards=clamp(.498+.846*ledge+.311*patches+.532*(earth_grain-.349),.0,1.);
    float winter=smoothstep(78.,133.,p.y+21.*(outwash-.482)+27.*(lee-.5)+17.*(cover_grain-.327));
    float drift=smoothstep(.614,.921,up.y+.369*(cover_grain-.418)+.17*(outwash-.48)+.21*clod+.081*lee-.236*shards);
    vec3 frost=vec3(.763,.811,.846)*(.626+.565*earth_grain+.173*sky_open);
    float fracture=smoothstep(.342,.679,.56*drainage+.26*shards+rock*.281+.179*(outwash-.46));
    cliff*=1.+highlands*(.316*(shards-.453)-.119*fracture-.015);
    vec3 turf=mix(path,lawn,wild);
    vec3 color=mix(mix(turf,beach_sand,sanded),cliff,rock);
    color*=1.-.312*horizon*drainage*(.744+.286*rainfall);
    color*=mix(1.,.764+.301*sky_open,horizon);
    float crest=smoothstep(.71,.893,shelter.a)*highlands;
    color=mix(color,frost,winter*drift*(.824+.166*fracture)+crest*.071);
    float silt=clamp((.092+.652*river+.185*fen)*(.146+.746*washline+.626*(1.-wild)+.337*sharp)*(.41+.681*exposed+.264*rainfall),0.,1.);
    silt*=1.-smoothstep(.079,.49,slope);
    silt*=1.-smoothstep(8.,55.,distance_to_eye);
    silt*=smoothstep(-.983,.179,p.y);
    float wetbank=.0;
    float water_film=.0;
    float aggregate=.0;
    vec3 mud_n=vec3(.0);
    if(silt>.014){
        vec2 grooves=vec2(w.x*.421+w.y*.131,.421*w.y-.131*w.x)+.012*clod;
        vec2 cobble=vec2(w.x*.337-w.y*.216,.337*w.y+.216*w.x)+.003*coarse;
        vec3 peat=texture(mud_diff,grooves).rgb;
        vec3 chip=texture(shingle_diff,cobble).rgb;
        float height=dot(chip,vec3(.381,.529,.09));
        float mud_height=dot(peat,vec3(.245,.642,.113));
        // The bed is laid down in patches. Pale edges of embedded rock
        // project above the fine mud and dry sooner than the channels.
        float broken=smoothstep(.275,.808,.418*sharp+.372*rush+.861*(height-.296)+.642*patches+.282*clod+.12);
        float hollows=clamp(.552+1.761*(.302-mud_height)-.521*clod-.427*coarse-.317*patches,.0,1.);
        aggregate=smoothstep(.21,.517,height+.033*clod)*broken;
        wetbank=clamp((.383+.428*washline+.371*rainfall)*silt,.0,1.);
        water_film=wetbank*smoothstep(.292,.796,hollows+.219*washline+.181*rainfall-.579*aggregate);
        vec3 exposed_peat=vec3(.374,.327,.266)+1.197*(peat-vec3(.325,.288,.231));
        vec3 mineral=vec3(.369,.348,.317)+.817*(chip-vec3(.319,.275,.210));
        mineral=mix(mineral,vec3(.91,.952,1.049)*dot(mineral,vec3(.291,.576,.133)),.526*aggregate);
        vec3 loam=max(vec3(.098,.083,.078),mix(exposed_peat,mineral,broken));
        loam*=1.-.153*wetbank-.203*water_film+.182*aggregate;
        color=mix(color,loam,silt);
        if(detailed){
            vec2 peat_n=texture(mud_normal,grooves).rg-vec2(.479,.483);
            vec2 chip_n=texture(shingle_normal,cobble).rg-vec2(.469,.469);
            mud_n=mix(bw_tilt(peat_n,vec2(.955,.297)),bw_tilt(chip_n,vec2(.842,-.539)),broken);
            mud_n*=1.176-.489*water_film;
            vec2 earth=mix(texture(mud_arm,grooves).rg,texture(shingle_arm,cobble).rg,broken);
            arm=mix(arm,earth,silt);
        }
    }
    float grainy=noise2(56.*w+4.671*clod)-.5;
    float striation=noise2(w*vec2(9.,23.)+.473*coarse)-.5;
    color*=.973+.194*clod+.107*coarse+.263*patches+.073*grainy+.064*striation+.037*grit;
    // Water collects along the surveyed runoff paths and darkens
    // recessed faces. Fresh rain wets the exposed shelves as well.
    float stream=clamp(.589*drainage+.206*valley+.612*rainfall+.372*patches-.517*ledge,.0,1.);
    float seep=rock*(1.-winter*drift)*stream*(1.-.781*horizon);
    float puddle=smoothstep(.073,.289,-patches-.096*coarse)*rainfall*(1.-rock);
    color*=1.-.176*beach-.149*puddle-.153*seep;
    float shade=.0;
    vec2 rel=w-center.xz;
    if(length(rel)<4.4){
        shade+=.464*exp(-dot(rel,rel)*.856)*clamp(1.188-center.y+p.y,0.,1.);
        for(int i=0;i<6;i++){
            vec3 q=prints[i];
            vec2 at=(q.xz-w)*4.88;
            shade+=.873*exp(-dot(at,at))*clamp(1.31-3.46*(q.y-p.y),0.,1.);
        }
    }
    vec3 fine_relief=mix(mix(grit_n,flakes,sanded),rock_n,rock);
    fine_relief=mix(fine_relief,mud_n,silt);
    fine_relief-=dot(fine_relief,ground)*ground;
    vec2 bumps=vec2(dFdx(grainy+.471*striation),dFdy(grainy+.471*striation));
    // Take the gradient after blending so the ledges fade smoothly.
    float chip=clamp(rock+.387*broken_ground,.0,1.);
    float erosion=horizon*(ledge*chip+.053*cover_grain+.083*earth_grain+.031*tussock);
    vec3 hewn=bw_chisel(ground,p,erosion);
    float face_strength=detailed?.859:.669;
    vec3 tangent_relief=detail*fine_relief*1.674-face_strength*hewn;
    NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*tangent_relief+detail*vec3(-bumps.x,bumps.y,.0)*.151);
    vec2 crossing_delta=w-crossing_trace.xy;
    if(crossing_trace.z>.0 && dot(crossing_delta,crossing_delta)<5.84){
        vec4 cast=cast_in_silt(w,grainy,coarse);
        vec2 wear=vec2(dFdx(cast.x),dFdy(cast.x));
        vec3 u=dFdx(VERTEX);
        vec3 v=dFdy(VERTEX);
        vec3 a=cross(v,NORMAL);
        vec3 b=cross(NORMAL,u);
        vec3 slope_hint=wear.x*a+wear.y*b;
        float det=dot(u,a);
        NORMAL=normalize(NORMAL-.736*slope_hint*sign(det)*inversesqrt(det*det+dot(slope_hint,slope_hint)+1.e-16));
        float depth=clamp(cast.y+.31*cast.w,.0,1.);
        color*=1.-.56*depth+.194*cast.z;
        wetbank=max(wetbank,.93*depth);
        shade+=.162*depth;
    }
    float cloud=bw_shade(grain,p);
    shade=min(shade,.729);
    ALBEDO=pow(max(color,vec3(.012)),vec3(2.126))*(1.-shade);
    ALBEDO=bw_fill(ALBEDO,cloud);
    ALBEDO*=bw_root_shadow(grain,p,center.xz,tile.a);
    // A thin slick across a stone has broader highlights than a puddle.
    float gloss=clamp(.73*beach*(1.-silt)+.673*wetbank+.22*water_film,.0,1.);
    float rough=.343+arm.g*.631-.358*seep;
    float mud=.542-.274*water_film+.123*aggregate+.127*coarse+.083*grainy;
    ROUGHNESS=clamp(mix(rough,mix(.33,mud,silt),gloss)-.146*puddle,.197,.985);
    SPECULAR=.223+.124*beach*(1.-silt)+.079*wetbank+.137*water_film+.084*seep;
    AO=clamp((.941-.127*wild*detail)*(.37+.63*arm.r),.26,1.)*(1.-.365*cloud)*(1.-.318*(1.-sky_open)*horizon);
    AO_LIGHT_AFFECT=.186+.724*cloud;
    // Sunlit ground lights the foot of a steep face. The constant ambient
    // term has no such bounce and left shaded cliffs almost black.
    float wall=rock*smoothstep(.16,.58,slope)*smoothstep(-.4,1.2,p.y);
    vec3 daylight=mix(vec3(.62,.56,.47),vec3(.56,.41,.34),bw_climate.y);
    EMISSION=ALBEDO*daylight*wall*AO*(1.-.93*bw_climate.x)*(1.-.34*bw_climate.z);
}
