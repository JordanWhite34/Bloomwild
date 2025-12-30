shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/canopy.gdshaderinc"
uniform sampler2D scene : hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform float clock=0.;
uniform float night=0.;
uniform float dusk=0.;
uniform float rain=0.;
uniform float overcast=0.;
uniform float reach=79.;
uniform vec3 sun;
uniform vec3 creature;
uniform float pace=.0;
uniform bool detail=true;
uniform bool reflection=false;
uniform int phase_id=0;
uniform float breeze=1.;
uniform float lightning=.0;
uniform vec4 steps[6];
uniform bool tracks=false;
varying vec3 point;
varying vec3 up;
varying vec4 bed;
varying vec2 speed_uv;
varying vec2 river;
varying float channel;

float motion_noise(vec2 t){
    vec2 k=fract(t);
    return texture(grain,(floor(t)+k*k*(3.-2.*k)+.5)/256.,-.38).b;
}

void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    up=MODEL_NORMAL_MATRIX*NORMAL;
    bed=COLOR;
    river=UV2;
    channel=UV.x;
    speed_uv=vec2(UV2.x,UV.y);
    if(phase_id==0 || phase_id==3){
        float t=UV.y-clock;
        float v=UV2.x;
        float turbulence=bw_noise(grain,vec2(6.4*v,11.74*t));
        float height=.019*sin(19.6*t+v*3.764)+.011*cos(26.23*t+.97*v+5.83*turbulence);
        height*=.51+(.72*COLOR.b+.691*COLOR.g+.6*rain);
        if(phase_id==3)height*=.44+.36*COLOR.b;
        float margin=1.-smoothstep(.833,.998,abs(UV.x));
        float y=(height+.024*rain)*margin;
        VERTEX+=NORMAL*y;
        point+=up*y;
    }else if(phase_id==1){
        VERTEX.y+=.014*sin(32.*(UV.y-clock)+COLOR.r*17.);
    }
}

float screen_z(vec2 coord,mat4 proj){
    float raw=textureLod(scene_depth,clamp(coord,vec2(.001),vec2(.999)),.0).r;
    return -proj[3][2]/(raw+proj[2][2]);
}

vec4 reflect_bank(vec3 origin,vec3 direction,mat4 projection){
    float stride=.074+length(origin)*.018;
    float s=stride;
    float last=.0;
    for(int i=0;i<14;i++){
        vec3 p=origin+direction*s;
        if(p.z>-.133)break;
        vec4 c=projection*vec4(p,1.);
        vec2 uv=c.xy/c.w*.5+.5;
        vec2 pad=min(uv,1.-uv);
        if(min(pad.x,pad.y)<.0)break;
        float delta=screen_z(uv,projection)-p.z;
        if(delta>.0 && delta<.098+stride*1.14){
            float trust=smoothstep(.007,.11,min(pad.x,pad.y))*(1.-smoothstep(4.6,12.,s));
            if(trust>.01){
                float end=s;
                for(int j=0;j<3;j++){
                    float mid=(end+last)*.5;
                    vec3 q=origin+direction*mid;
                    vec4 u=projection*vec4(q,1.);
                    vec2 uvd=u.xy/u.w*.5+.5;
                    if(screen_z(uvd,projection)>q.z){uv=uvd;end=mid;}
                    else{last=mid;}
                }
                return vec4(textureLod(scene,uv,.0).rgb,trust);
            }
        }
        last=s;
        stride*=1.148;
        s+=stride;
    }
    return vec4(.0);
}

#include "res://shaders/riverlight.gdshaderinc"
#include "res://shaders/wetsurface.gdshaderinc"

void fragment(){
    vec3 eye=normalize(CAMERA_POSITION_WORLD-point);
    float dist=length(VERTEX);
    float fade=1.-smoothstep(.735*reach,.976*reach,dist);
    fade*=smoothstep(.19,.556,dist);
    float cloud=bw_shade(grain,point);
    float sunlight=(1.-.823*cloud)*(1.-.834*overcast)*(1.-.74*night);
    float rim=max(.0,dot(sun,eye));
    vec3 froth=mix(vec3(.718,.799,.837),vec3(.946,.962,.947),sunlight);
    froth*=mix(vec3(1.),vec3(.088,.152,.251),night);
    froth*=1.-.247*overcast;
    froth*=1.-.126*cloud;
    froth+=vec3(.266,.372,.613)*lightning;
    if(phase_id==1){
        // Individual spill threads. Break the filaments in the air, where
        // there is no water body behind them to refract.
        float y=speed_uv.y-clock;
        float k=motion_noise(vec2(bed.r*181.,y*14.));
        float sparkle=motion_noise(vec2(bed.r*866.,y*51.)+k);
        float edge=abs(channel)+.29*(motion_noise(vec2(bed.r*553.,18.*y))-.5);
        float alpha=smoothstep(.16,.72,k)*(1.-smoothstep(.39,.961,edge));
        alpha*=bed.g*fade*(.64+.31*bed.b)*(.78+.22*rain);
        ALBEDO=froth*(.631+.423*k+.517*sparkle+.29*pow(rim,18.));
        ALPHA=clamp(alpha,.0,.938);
    }else if(phase_id==2){
        // The plunge spreads beyond the bank. Composite over the existing
        // sea pass only where the curved train of bubbles reaches a crest.
        vec2 k=UV;
        float depth=VERTEX.z-screen_z(SCREEN_UV,PROJECTION_MATRIX);
        float center=length(vec2(river.x*.527,river.y));
        float surge=motion_noise(river*vec2(6.13,4.07)-vec2(.28,1.746)*clock);
        float radii=sin(17.12*center-5.63*clock+3.1*surge);
        float swirl=motion_noise(river*vec2(11.37,15.21)+surge*1.87-vec2(.72,4.7)*clock);
        float band=1.-smoothstep(.04,.82,k.y+.15*(swirl-.5));
        float edges=1.-smoothstep(.39,1.11,abs(k.x)+.37*(surge-.5));
        float rush=(.77+.23*bed.g)*edges*band;
        float wave=smoothstep(.42,.98,radii)*(.37+.661*surge);
        float white=smoothstep(.278,.79,swirl+.54*surge+.071*wave-.229);
        float alpha=smoothstep(-.134,.144,k.y)*smoothstep(.007,.302,depth)*fade;
        alpha*=white*rush+wave*.47*edges*(1.-smoothstep(.66,1.,k.y));
        ALBEDO=mix(vec3(.127,.193,.209)*(1.-.617*night),froth,white);
        ALPHA=clamp(alpha,.0,.938);
    }else{
        float valley=phase_id==3?1.:.0;
        float force=bed.b;
        float fall=bed.r;
        float splash=bed.g;
        float travel=speed_uv.y-clock;
        float lateral=speed_uv.x;
        float sweep=(motion_noise(vec2(.884*lateral+.079*river.y,1.411*travel))-.5);
        lateral+=sweep*(.051+.052*valley);
        travel+=.147*sweep*valley;
        float edge=abs(channel);
        float fine=1.-smoothstep(12.,31.,dist);
        float depth=clamp(VERTEX.z-screen_z(SCREEN_UV,PROJECTION_MATRIX),.0,2.6);
        float wet=smoothstep(.009,.211,depth);
        // Material time is integrated along the streamline in Blender.
        // Width here is in metres, preventing repeated UV stripes on wide beds.
        float surges=motion_noise(vec2(3.37*lateral+4.61,3.867*travel));
        float ridge=motion_noise(vec2(11.1*lateral+.562*surges,8.11*travel));
        float influence=1.-smoothstep(.024,.193*wet+.071,depth);
        float glint=motion_noise(vec2(21.35*lateral+ridge*1.33,15.12*travel+surges*1.27));
        float grit=motion_noise(vec2(39.35*lateral+ridge+glint,42.34*travel+2.13*glint));
        float cascade=motion_noise(vec2(lateral*28.21+.872*ridge,1.73*travel+.19*surges));
        float streak=motion_noise(vec2(lateral*55.13+ridge+.43*glint,5.87*travel));
        float white=mix(.316*ridge+.327*glint+.357*surges,.481*cascade+.311*streak+.208*ridge,fall);
        float rough=.492*force+.41*splash+.12*fall+.142*rain+.182*influence;
        float player=length(point-creature);
        float wake=(1.-smoothstep(.17,1.81,player))*(.19+.81*pace);
        float pulse=sin(player*23.-clock*6.116+2.03*surges)*wake;
        float agitation=rough+.446*wake;
        vec3 breaking=contact_wave(point.xz,glint);
        vec2 toe=breaking.xy;
        agitation+=breaking.z*.322;
        if(tracks && player<4.61){
            for(int j=0;j<6;j++){
                vec4 hit=steps[j];
                float age=clock-hit.z;
                vec2 delta=point.xz-hit.xy;
                float radial=length(delta);
                float ring=radial-.079-age*1.266;
                float strength=(1.-smoothstep(.081,1.022,age))*hit.w;
                float band=1.-smoothstep(.0,.179+.083*age,abs(ring));
                toe+=delta/max(.028,radial)*band*strength*cos(51.*ring)*.169;
                agitation+=band*strength*.156*(1.-smoothstep(.18,.49,age));
            }
        }
        float eddy=.082*surges-.024*ridge+.142*glint+.137*white+.147*grit;
        float activity=white*.651+eddy+.026*pulse+agitation*.214;
        float stripe=1.-smoothstep(.014,.263,abs(streak-.46+.132*ridge));
        activity+=fall*(.082*stripe+.036*grit-.041);
        activity-=.158*valley*(1.-smoothstep(.04,.573,agitation));
        float foam=smoothstep(.724,.96,activity);
        foam+=smoothstep(.758,.962,grit)*smoothstep(.14,.83,agitation)*.31;
        foam=mix(foam,min(1.,foam+.268*splash),splash);
        foam+=.338*stripe*smoothstep(.24,.81,agitation)*smoothstep(.43,.75,glint);
        foam+=.13*smoothstep(.65,.842,grit)*smoothstep(.56,.82,white);
        float cell=1.-smoothstep(.021,.423,abs(glint-.59+.249*(ridge-.5)));
        float diffusion=motion_noise(vec2(46.14*lateral,23.65*travel)+vec2(ridge,2.*glint));
        float foamlets=smoothstep(.455,.931,diffusion)*cell;
        foam+=.349*foamlets*smoothstep(.239,.786,agitation);
        foam+=.083*smoothstep(.627,.864,diffusion)*smoothstep(.506,.84,white);
        foam*=.792+.208*ridge;
        foam+=breaking.z*(.247+.681*foamlets+.214*grit);
        float lace=smoothstep(.36,.941,agitation)*smoothstep(.341,.933,streak);
        foam=max(foam,lace*foamlets*2.1);
        // Sparse white rims above a dark, reflective water film.
        vec3 n=normalize(up);
        if(dot(n,eye)<.0)n=-n;
        vec3 axis=normalize(cross(n,vec3(.43,.542,.811)));
        vec3 lateral_dir=normalize(cross(axis,n));
        float u=(surges-.5)*.88+(glint-.5)*.497+(streak-.5)*.682;
        float v=(ridge-.5)*.723+(white-.5)*.751+(grit-.5)*.42;
        vec3 ripple=axis*u+lateral_dir*(v+.273*pulse);
        vec2 capillary=vec2(.0);
        if(detail && fine>.008 && fall<.83){
            capillary=ripple_wind(point.xz,clock,fine)*(.717+.51*breeze);
            if(rain>.04)capillary+=rain*rain_marks(point.xz*2.37,clock)*fine;
        }
        capillary+=toe;
        float drag=.151+.216*agitation-.113*valley;
        n=normalize(n+ripple*drag*(.21+.79*fine)+vec3(capillary.x,.0,capillary.y)*(.89+.671*rain));
        vec3 shine=reflect(-eye,n);
        float f=.038+.879*pow(1.-clamp(dot(n,eye),.0,1.),3.67);
        vec3 sky=sky_reflection(shine,2.691+agitation*2.261+1.42*(1.-fine));
        sky+=vec3(.219,.311,.469)*lightning;
        vec3 bank_tint=vec3(.027,.038,.039)*(1.-.798*night)*(1.-.237*cloud);
        vec3 reflected=mix(bank_tint,sky,smoothstep(-.031,.247,shine.y));
        if(reflection && f>.061 && dist<25. && fall<.75){
            vec4 trace=reflect_bank(VERTEX+vec3(.0,.016,.0),(VIEW_MATRIX*vec4(shine,.0)).xyz,PROJECTION_MATRIX);
            reflected=mix(reflected,trace.rgb,.92*trace.a);
        }
        float spot=max(.0,dot(shine,normalize(sun)));
        vec3 spec=mix(vec3(1.,.884,.681),vec3(.558,.771,1.),night);
        spec*=sunlight*(2.613*pow(spot,656.)+.693*pow(spot,127.)+.061*pow(spot,18.));
        float highlights=dot(reflected,vec3(.31,.57,.12));
        spec+=reflected*smoothstep(.547,1.41,highlights)*.182;
        vec2 distortion=(mat3(VIEW_MATRIX)*(ripple*(1.-.44*valley)+vec3(capillary.x,.0,capillary.y))).xy;
        vec2 sample_uv=SCREEN_UV+distortion*(.006+.014*agitation)*wet;
        if(screen_z(sample_uv,PROJECTION_MATRIX)>VERTEX.z)sample_uv=SCREEN_UV;
        vec3 bedrock=textureLod(scene,sample_uv,.0).rgb;
        vec3 deep=mix(vec3(.017,.046,.051),vec3(.026,.059,.059),fine);
        deep*=1.-.71*night;
        deep*=1.-.425*cloud-.267*overcast;
        vec3 body=mix(bedrock*vec3(.796,.864,.851),deep,1.-exp(-.836*depth));
        float caustic=1.-smoothstep(.0,.073,abs(glint-.5+.319*(ridge-.5)));
        body*=1.+caustic*.267*sunlight;
        float scatter=clamp(fall*.171+force*.137+agitation*.081,.0,.529);
        float transmission=1.-smoothstep(.027,.174,depth);
        vec3 water=mix(body,reflected,clamp(f+.036+.14*agitation,.0,.961))+spec;
        water*=1.-.312*transmission;
        water=mix(water,froth*(.349+.447*white),scatter*(1.-.427*valley));
        float crest=smoothstep(.351,.776,white);
        if(fall>.012){
            // Broad dark gaps within a sheet are separate from the bright
            // individual threads. The thread length increases in free fall.
            float veil=motion_noise(vec2(lateral*5.41+ridge*.17,travel*.787));
            float crystal=motion_noise(vec2(lateral*76.8+glint*.41,travel*12.41));
            float pearl=pow(max(.0,crystal),4.)*sweep;
            float wet_drop=smoothstep(.443,.917,veil+.136*(ridge-.5));
            water*=1.-fall*(.19*wet_drop+.191*(1.-cascade));
            water+=froth*fall*(.173*crystal*stripe+.667*pearl*pearl);
            foam=clamp(foam*(1.-.317*wet_drop*fall)+.076*fall*smoothstep(.531,.91,crystal),.0,1.);
        }
        if(phase_id==3 && depth<.89 && fine>.0){
            // Grazing rays travel much further in a thin layer. Anchor a
            // meniscus to the contact depth, including submerged gravel.
            // Foam gathers in drifting pockets on the inward face of it.
            float skin=depth*max(.221,abs(dot(eye,up)));
            float twinkle=.014*(surges-.5)+.009*(glint-.5);
            float line=1.-smoothstep(.004,.028,abs(skin-.019+twinkle));
            float bedline=1.-smoothstep(.008,.088,abs(skin-.068+.027*sweep));
            vec2 curl=point.xz*3.83+vec2(.053*sin(clock*1.483),.28*clock);
            float pool=motion_noise(curl+vec2(.142*ridge,.134*sweep));
            float lacework=motion_noise(curl*3.54+pool*.67+vec2(.0,.347*clock));
            float catchment=smoothstep(.406,.843,.56*pool+.26*lacework+.18*surges);
            float pearl=smoothstep(.464,.783,.41*diffusion+.389*grit+.201*lacework);
            float rim=(.25+.67*catchment+.261*pearl)*line;
            float raft=catchment*bedline*(.247+.773*pearl+.132*ridge);
            float cling=fine*(.67+.18*rain+.14*splash);
            float seam=clamp(cling*(rim*.597+raft*.784),.0,.78);
            foam=max(foam,seam);
            water*=1.-.241*bedline*fine*(1.-seam);
            water+=froth*cling*line*(.052+.23*pearl);
        }
        water=mix(water,froth*(.77+.17*crest+.231*grit)*(.901+.321*diffusion),clamp(foam,.0,1.));
        float edge_fade=1.-smoothstep(.784,1.,edge+.061*(surges-.5)+.043*(ridge-.5));
        edge_fade*=1.-smoothstep(.0,.81,fall)*smoothstep(.48,1.,edge)*(.531+.47*ridge);
        float join=phase_id==3?smoothstep(.0,.048,point.y+.003):smoothstep(-.048,.116,point.y);
        float alpha=fade*edge_fade*join*smoothstep(.0,.043,depth);
        alpha*=1.-fall*.164*smoothstep(.59,.93,streak);
        ALBEDO=max(vec3(.0),water);
        ALPHA=clamp(alpha,.0,1.);
    }
}

