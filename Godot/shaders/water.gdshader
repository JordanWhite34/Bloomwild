shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/canopy.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D scene : hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform float clock=0.;
uniform float night=0.;
uniform float dusk=0.;
uniform float rain=0.;
uniform vec3 sun;
uniform vec3 creature;
uniform vec4 whale=vec4(.0);
uniform vec4 breaker=vec4(.0);
uniform float swimming;
uniform vec2 bearing=vec2(1.,0.);
uniform float momentum=0.;
uniform bool reflect_environment=true;
uniform bool has_waves=true;
uniform float overcast=.0;
#include "res://shaders/riverlight.gdshaderinc"
#include "res://shaders/windwater.gdshaderinc"
#include "res://shaders/wetsurface.gdshaderinc"
varying vec3 point;
float noise2(vec2 t){
    vec2 a=fract(t);
    return texture(grain,(floor(t)+a*a*(3.-2.*a)+.5)/256.,-.553).b;
}
#include "res://shaders/sea_fire.gdshaderinc"
// Long crests carry smaller, oblique capillary waves. The differences are
// evaluated in world metres so their spacing persists across camera motion.
float swell(vec2 p,vec2 flow){
    float w=noise2(p*vec2(.834,1.927)+flow);
    float e=noise2(p*vec2(1.817,4.764)+w*.426-flow.yx*1.064);
    float f=noise2(p*vec2(6.118,11.93)+.531*e+flow*2.377);
    return w*.063+e*.0254+f*(.0091+rain*.0113);
}
float read_z(vec2 uv,mat4 projection){
    float raw=textureLod(scene_depth,clamp(uv,vec2(.001),vec2(.999)),0.0).r;
    return -projection[3][2]/(raw+projection[2][2]);
}
// Reflect actual land, foliage and passing wildlife wherever the projected
// secondary ray can reach them. Fade the ray to the sky at screen edges.
vec4 reflection(vec3 origin,vec3 direction,mat4 projection){
    float stride=.164+length(origin)*.018;
    float s=stride;
    float prev=.0;
    for(int i=0;i<18;i++){
        vec3 at=origin+direction*s;
        if(at.z>-.133)break;
        vec4 projected=projection*vec4(at,1.);
        vec2 uv=projected.xy/projected.w*.5+.5;
        if(uv.x<.0 || uv.y<.0 || uv.x>1. || uv.y>1.)break;
        float delta=read_z(uv,projection)-at.z;
        if(delta>.0 && delta<.131+stride*1.74){
            vec2 pad=min(uv,1.-uv);
            float trust=smoothstep(.007,.13,min(pad.x,pad.y))*(1.-smoothstep(12.,26.,s));
            if(trust>.002){
                float end=s;
                for(int j=0;j<3;j++){
                    float mid=(end+prev)*.5;
                    vec3 q=origin+direction*mid;
                    vec4 q0=projection*vec4(q,1.);
                    vec2 q1=q0.xy/q0.w*.5+.5;
                    float gap=read_z(q1,projection)-q.z;
                    if(gap>.0){uv=q1;end=mid;}else{prev=mid;}
                }
                return vec4(textureLod(scene,uv,.0).rgb,trust);
            }
        }
        prev=s;
        stride*=1.147;
        s+=stride;
    }
    return vec4(0.);
}

void vertex(){
    // The underwater relief ends in 64 m squares. Keep the entire
    // island covered, even looking back from the opposite side of
    // the chart. Fade only beyond the last surveyed seafloor tile.
    vec2 rim=max(vec2(0.),abs(VERTEX.xz)-244.);
    vec2 far_rim=max(vec2(.0),rim-56.);
    VERTEX.xz+=sign(VERTEX.xz)*(rim*rim*.21+far_rim*far_rim*.258);
    point=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;
    if(has_waves){
        float deep=smoothstep(.068,1.71,-bw_height(point.xz));
        float y=.052*sin(point.x*1.03+point.z*.65+clock*1.378)+.038*cos(point.z*2.167-clock*1.724);
        VERTEX.y+=deep*y;
        point.y+=deep*y;
    }
}
void fragment(){
    vec2 p=point.xz;
    float depth=clamp(point.y-bw_height(p),.0,4.);
    vec3 eye=normalize(CAMERA_POSITION_WORLD-point);
    float dist=length(point-CAMERA_POSITION_WORLD);
    float dispersion=1.-smoothstep(18.,68.,dist);
    vec2 flow=vec2(clock*.313,clock*.235);
    float level=swell(p,flow);
    float dx=level-swell(p+vec2(.055,0.),flow);
    float dz=level-swell(p+vec2(.0,.055),flow);
    vec2 offset=p-creature.xz;
    vec2 side=vec2(-bearing.y,bearing.x);
    float trail=-dot(offset,bearing);
    float axial=dot(offset,side);
    float wedge=abs(axial)-.316*trail;
    float crest=noise2(p*2.1+flow);
    // A displaced shoulder pushes a short bow wave. Shear off each side
    // in the current instead of marching parallel ripples down the wake.
    float lace=noise2(p*vec2(8.12,12.371)+flow);
    float swell_r=length(vec2(axial,trail*.771))+.119*crest+.049*lace;
    float wake=sin(13.7*swell_r-clock*5.36)*swimming*(1.-smoothstep(.16,2.61,swell_r))*.281;
    float churn=swimming*momentum*smoothstep(-1.29,-.26,trail)*(1.-smoothstep(1.34,5.51,trail));
    float wake_v=.0;
    float frothing=.0;
    if(churn>.001 && abs(axial)<4.42){
        float curl=noise2(p*vec2(2.64,4.27)-flow*.726+.71*crest);
        float churn_grain=noise2(p*vec2(35.1,31.1)+flow*1.735+1.53*lace);
        float lee=clamp(.46*curl+.43*crest+.53*lace-.206,.0,1.);
        float edge=wedge-.493+.671*(lee-.5)+.192*(churn_grain-.5);
        float frame=1.-smoothstep(.027,.463+.097*max(trail,.0),abs(edge));
        wake_v=frame*churn;
        float hollow=1.-smoothstep(.0,.267,abs(edge+.364));
        wake+=(.396*frame-.177*hollow)*(.64+.79*lee)*churn*sign(axial);
        float fleck=smoothstep(.472,.799,.649*churn_grain+.353*curl+.266*lace-.082);
        frothing=fleck*(.379+.476*lee);
    }
    vec2 drops=vec2(dx,dz)*dispersion*(.476+.326*rain);
    // Keep capillary waves at the paw and resolve progressively larger
    // slopes as the camera climbs, including at grazing view angles.
    vec4 survey=texture(shoreline,coast_uv(p));
    float reach=survey.a*survey.a*224.;
    float wind_strength=noise2(p*vec2(.024,.039)-flow*.072);
    if(has_waves){
        vec2 slope=wind_slope(p,clock,survey.b,wind_strength,rain);
        drops+=slope*.087*(.43+.57*(1.-dispersion))*(1.-.79*smoothstep(278.,867.,dist));
    }
    float near=1.-smoothstep(10.,28.,dist);
    if(near>.0 && has_waves){
        vec2 cap=ripple_wind(p,clock,near);
        drops+=cap*.054*(.719+.682*rain);
    }
    drops+=.017*wake*normalize(p-creature.xz+.0001);
    vec3 breaking=contact_wave(p,crest);
    drops+=breaking.xy*.068;
    float spindrift=.0;
    if(breaker.w>.0){
        float age=breaker.w;
        vec2 gap=p-breaker.xy;
        vec2 travel=vec2(sin(breaker.z),cos(breaker.z));
        float along=dot(gap,travel);
        float span=length(gap-travel*clamp(along,-3.7,2.3)*.91);
        float radial=span+.284*(crest+lace-.64);
        float chime=radial-.58-4.19*age;
        float head=exp(-.862*chime*chime);
        float weather=smoothstep(.0,.246,age)*(1.-smoothstep(1.23,3.913,age));
        float froth=1.-smoothstep(.24+age,2.91+2.29*age,radial);
        float noise=noise2(p*vec2(11.13,14.21)-flow*1.391);
        spindrift=weather*(head*.71+froth*.964)*smoothstep(.38,1.23,.42*crest+.776*noise+.893*lace);
        vec2 push=normalize(gap+.00012);
        drops+=weather*push*(head*sin(4.61*chime)*.112+froth*.143*(noise-.5));
    }
    vec3 n=normalize(vec3(drops.x,.087,drops.y));
    vec3 direction=reflect(-eye,n);
    float fresnel=.043+.81*pow(1.-clamp(dot(n,eye),0.,1.),3.736);
    float ridge=.086+.032*sin(clock*1.54+p.x*1.241)+.457*level;
    float foam=1.-smoothstep(ridge*.527,ridge+.052*lace,depth);
    foam*=.132+.586*smoothstep(.419,.828,lace);
    foam+=.123*(1.-smoothstep(.0,.032,abs(depth-2.327*ridge-.066*sin(clock*1.271+lace))));
    foam+=abs(wake)*.176;
    foam+=breaking.z*(.168+.632*smoothstep(.234,.613,lace));
    foam+=wake_v*(.057+.569*frothing);
    foam+=churn*(1.-smoothstep(.19,1.363,abs(axial)))*.371*frothing;
    vec3 shallow=mix(vec3(.058,.158,.137),vec3(.039,.076,.072),overcast);
    vec3 deep=mix(vec3(.011,.077,.087),vec3(.011,.031,.036),overcast);
    vec3 dye=mix(shallow,deep,smoothstep(.139,2.,depth))*(1.-.567*night)*(1.-.349*rain);
    vec3 sky=sky_reflection(direction,3.1+1.7*(1.-near)+1.11*rain);
    vec3 far_bank=vec3(.031,.047,.052)*(1.-.834*night);
    sky=mix(far_bank,sky,smoothstep(-.026,.182,direction.y));
    float glint=max(.0,dot(direction,sun));
    float shine=(pow(glint,639.)*3.461+pow(glint,131.)*.757+pow(glint,29.)*.158)*(1.-.956*overcast);
    vec3 spec=mix(vec3(1.,.856,.611),vec3(.54,.74,1.),night)*shine*(1.-night*.7)*(1.-.911*rain);
    vec3 refl=sky;
    float bank_visibility=(1.-smoothstep(101.,219.,reach))*(1.-smoothstep(247.,606.,dist));
    if (reflect_environment && bank_visibility>.012 && fresnel>.057){
        vec2 silhouette=skyline(p,direction,reach, .167+.26*rain,bank_visibility);
        vec3 bank_color=mix(vec3(.078,.093,.094),vec3(.042,.061,.049),silhouette.y);
        bank_color*=1.-.675*night-.171*overcast;
        refl=mix(sky,bank_color,.77*silhouette.x);
    }
    if(reflect_environment && fresnel>.073 && dist<58. && direction.y>.044){
        vec4 trace=reflection(VERTEX+vec3(0,.039,.0),(VIEW_MATRIX*vec4(direction,0.)).xyz,PROJECTION_MATRIX);
        refl=mix(refl,trace.rgb,.89*trace.a);
    }
    vec2 sample_uv=SCREEN_UV+drops*.422*smoothstep(.074,.801,depth);
    float z=read_z(sample_uv,PROJECTION_MATRIX);
    if(z>VERTEX.z)sample_uv=SCREEN_UV;
    float thickness=abs(read_z(sample_uv,PROJECTION_MATRIX)-VERTEX.z);
    vec3 bottom=textureLod(scene,sample_uv,0.).rgb;
    float caustic=1.-smoothstep(.0,.005,abs(level-.052+.004*lace));
    bottom*=mix(vec3(1.),mix(vec3(.214,.851,.869),vec3(.592,.762,.748),overcast),.646*smoothstep(.0,.266,depth));
    bottom*=1.+.257*caustic;
    vec3 body=mix(bottom,dye,1.-exp(-1.136*min(thickness,depth*3.3+.246)));
    // Inside the chart, every bay already has a surveyed riverbed.
    // Outside it the clamped height samples repeat the last row of land.
    // Fade to optical depth there so the chart never stains a coastline.
    vec2 border=abs(bw_map_uv(p)-vec2(.5))-.5;
    float offshore=smoothstep(.0,.012,max(border.x,border.y));
    if(offshore>.0){
        float shoal=1.-smoothstep(.09,2.63,thickness);
        vec3 shelf=mix(deep,shallow,shoal)*(1.-.567*night)*(1.-.349*rain);
        body=mix(body,shelf,offshore*(1.-.29*shoal));
        float fringe=(1.-smoothstep(.07,.49+.19*lace,thickness))*(.147+.249*lace);
        foam=mix(foam,fringe,offshore);
    }
    if(whale.w>.0){
        vec2 off=p-whale.xy;
        vec2 travel=vec2(sin(whale.z),cos(whale.z));
        float along=dot(off,travel);
        float outboard=abs(dot(off,vec2(travel.y,-travel.x)));
        float reach_bow=length(vec2(.34*along,outboard));
        float bow=1.-smoothstep(.0,.61,abs(reach_bow-1.641+.38*lace));
        float slip=1.-smoothstep(.08,1.177,abs(outboard-1.46+along*.361+.387*lace));
        slip*=smoothstep(-13.,-3.,along)*(1.-smoothstep(-2.,1.,along));
        foam+=whale.w*(.11+.49*frothing)*(.867*bow+.96*slip);
    }
    foam+=spindrift;
    float cloud=bw_shade(grain,point);
    vec3 color=mix(bw_fill(body,cloud)*(1.-.217*cloud),refl,fresnel)+spec*(1.-.841*cloud);
    color=mix(color,vec3(.732,.793,.79)*(1.-.782*night)*(1.-.317*cloud),min(.772,foam));
    color+=sea_fire(p,dist,depth,flow,lace,crest,wake_v+.316*abs(wake),breaking.z,churn,axial,frothing);
    // At long range the individual wavelets occupy less than a
    // pixel. Keep the lee of the island, the shallows and a wide sun
    // path. The terrain and the sea then pass through the same fog.
    float horizon_blend=smoothstep(457.,746.,dist);
    if(horizon_blend>.0){
        float coast=1.-smoothstep(.024,.357,survey.a);
        float shoals=coast*(1.-smoothstep(.61,3.83,depth));
        float silver=pow(max(.0,dot(reflect(-eye,vec3(.0,1.,.0)),sun)),51.);
        vec3 shelf_light=mix(deep,shallow,shoals*.694);
        vec3 ocean_sky=mix(vec3(.41,.487,.537),vec3(.232,.261,.287),overcast);
        ocean_sky=mix(ocean_sky,vec3(.532,.311,.208),.692*dusk);
        float grazing=1.-smoothstep(.0,.497,eye.y);
        vec3 distant=mix(shelf_light,ocean_sky,.066+.517*grazing);
        distant+=vec3(.537,.393,.261)*silver*(1.-overcast*.933)*(.73+.336*wind_strength);
        distant*=1.-.874*night;
        color=mix(color,distant*(1.-.176*cloud),horizon_blend);
    }
    ALBEDO=color;
    ALPHA=1.-smoothstep(3160.,3580.,dist);
}

