shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Opaque geometry is sampled through the Opal Sea's refraction pass.
// INSTANCE_CUSTOM carries stroke phase, speed, signed turn and pigmentation.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
#include "res://shaders/relief.gdshaderinc"
uniform bool ray=false;
uniform float school=.0;
uniform float juvenile=.0;
uniform bool nearby=true;
uniform float clock=0.;
uniform float night=0.;
uniform float sight=24.;
varying vec3 rest;
varying vec3 location;
varying float variety;
varying float channel;

void vertex(){
    rest=VERTEX;
    float phase=INSTANCE_CUSTOM.r;
    float speed=INSTANCE_CUSTOM.g;
    float turn=INSTANCE_CUSTOM.b;
    variety=INSTANCE_CUSTOM.a;
    float kind=UV2.x;
    float weight=UV2.y;
    float side=sign(rest.x);
    vec3 p=VERTEX;
    vec3 n=NORMAL;
    if(ray){
        // A wave sweeps backwards across each cambered wing. The two
        // derivatives rotate the surface normal with the flexible membrane.
        float span=clamp(abs(p.x)*1.071,.0,1.);
        float span_weight=max(.0,span-.154)*1.182;
        float pulse=phase+5.68*p.z-1.287*span;
        float stroke=.131+.058*smoothstep(.33,2.4,speed);
        float wave=stroke*span_weight*span_weight;
        float lift=wave*sin(pulse);
        float dx=side*(2.532*stroke*span_weight*sin(pulse)-1.378*wave*cos(pulse));
        float dz=5.68*wave*cos(pulse);
        p.y+=lift;
        p.x*=1.-.036*span_weight*sin(pulse)*sin(pulse);
        n-=vec3(dx,0.,dz)*n.y;
        float tail=max(.0,-p.z-.281);
        float tail_angle=phase+5.91*p.z;
        float bend=.151*sin(tail_angle)+turn*.341;
        p.x+=tail*tail*bend;
        p.y+=.042*tail*sin(tail_angle+.74);
        n.z+=n.x*(2.*tail*bend-.893*tail*tail*cos(tail_angle));
        if(kind>9.5 && kind<10.5 || kind>8.5 && rest.z>.638){
            float feeler=smoothstep(.398,.647,rest.z);
            p.y+=.027*sin(phase*2.-1.4*feeler)*feeler;
            p.x+=.021*side*cos(phase-1.2*feeler)*feeler;
        }
    }else{
        // The spine carries a travelling wave toward the forked tail.
        // Keep each cross-section square to its local tangent when curving.
        float t=clamp((.399-p.z)*.991,0.,1.);
        float wave=phase-6.74*t;
        float drive=.061+.057*smoothstep(.28,2.7,speed);
        float amplitude=drive*(.038+1.157*t*t);
        float curve=amplitude*sin(wave)+turn*(.132*t*t-.018);
        float slope=.991*(6.74*amplitude*cos(wave)-t*(2.314*drive*sin(wave)+.264*turn));
        vec2 transverse=normalize(vec2(1.,-slope));
        p.xz=vec2(curve,p.z)+transverse*rest.x;
        p.z+=.041*t*t*t*smoothstep(.04,.137,amplitude);
        n.xz=n.x*transverse+n.z*vec2(-transverse.y,transverse.x);
        if(kind>2.5 && kind<3.5){
            float beat=phase-1.98*weight;
            float braking=1.-smoothstep(.0,.79,speed);
            p.y+=weight*(.034*sin(beat)+.018*side*turn);
            p.x+=side*weight*(.041*braking+.016*cos(beat));
            p.z+=.049*braking*weight;
            n.y-=weight*.173*cos(beat);
        }else if(kind>1.5 && kind<2.5){
            p.x+=.031*weight*weight*sin(wave-1.248);
        }else if(kind>.5 && kind<1.5){
            p.x+=.013*weight*sin(wave-.782*weight);
        }else if(kind>9.5 && kind<10.5 || kind>8.5 && kind<9.5 && rest.y<-.048){
            float feeler=1.-smoothstep(.271,.375,rest.z);
            p.y+=.011*sin(phase*.72-1.4*feeler)*feeler;
            p.x+=.009*side*cos(phase*.72-1.2*feeler)*feeler;
        }
    }
    if(kind>3.5 && kind<4.5){
        p+=n*(.0023+.0021*sin(clock*5.4+variety*19.))*weight;
    }
    VERTEX=p;
    NORMAL=normalize(n);
    location=(MODEL_MATRIX*vec4(p,1.)).xyz;
    channel=smoothstep(.71,2.24,-bw_height(location.xz));
}

float band(float x,float radius,float feather){
    return 1.-smoothstep(radius,radius+feather,abs(x));
}

void fragment(){
    float dist=length(VERTEX);
    if(dist>sight*.844){
        float coverage=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
        if(coverage<smoothstep(sight*.844,sight,dist))discard;
    }
    float kind=UV2.x;
    float u=UV.x;
    float v=UV.y;
    vec3 ink=vec3(.007,.018,.032);
    vec3 ivory=vec3(.817,.823,.589);
    float variant=.5+.5*cos(TAU*variety);
    float bloom=.5+.5*sin(TAU*variety);
    vec3 sea=mix(vec3(.023,.143,.427),vec3(.012,.469,.336),variant);
    vec3 line=mix(vec3(.173,.762,.887),vec3(.836,.918,.388),bloom);
    vec3 amber=mix(vec3(.982,.097,.037),vec3(.993,.483,.048),variant);
    vec3 dark=mix(vec3(.021,.033,.098),vec3(.028,.046,.038),variant);
    float view_angle=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),.0,1.);
    float iridescence=pow(1.-view_angle,1.37);
    float shine=.316;
    float luminous=.0;
    vec3 c=sea;
    vec2 local=vec2(abs(rest.x),rest.z);
    vec2 coord=local+rest.y*vec2(.213,-.19);
    float fine=texture(grain,coord*.617).g;
    float whorl=texture(grain,coord*.173+vec2(variety,.137)).r-.5;
    if(kind<.5 && ray){
        float edge=abs(2.*u-1.);
        float fore=cos(TAU*v);
        float upper=sin(TAU*v);
        float across=.5-.5*fore;
        float sweep=local.y+.931*local.x*local.x-.096*sin(5.4*local.x)+.013*whorl;
        vec3 slate=mix(vec3(.039,.041,.143),vec3(.016,.113,.128),bloom);
        float ridge=.5+.5*sin(33.*sweep+2.37*sin(16.47*local.x)+.32*fine);
        c=mix(slate,sea,.241+.19*ridge+.32*edge);
        c*=.771+.341*pow(ridge,3.);
        float wash=band(sweep-.04*sin(local.x*16.),.008,.026);
        c=mix(c,line,.53*wash);
        // Copper-ringed ocelli and tapering bands on both shoulder blades.
        vec2 offset=(local-vec2(.416,.009))*vec2(.917,1.19);
        float arc=atan(offset.y,offset.x+.00001);
        float ocellus=length(offset)+.008*sin(3.*arc+variety)+.004*whorl;
        float rim=band(ocellus-.127,.003,.009);
        float rays=.5+.5*sin(39.*arc+131.*ocellus+whorl*4.);
        c=mix(c,ink,1.-smoothstep(.103,.127,ocellus));
        c=mix(c,amber,(.814+.164*rays)*rim);
        c=mix(c,line,(.795+.205*rays)*band(ocellus-.082,.006,.013));
        c=mix(c,sea,.416*rays*band(ocellus-.064,.006,.015));
        c=mix(c,ivory,1.-smoothstep(.007,.021,length(offset-vec2(.019,.029))));
        float fringe=smoothstep(.774,.974,abs(fore));
        float bars=.5+.5*cos(103.*edge+across*7.48+whorl);
        c=mix(c,mix(amber,ivory,.447*bars),fringe*.808);
        c=mix(c,ink,.768*band(abs(fore)-.741,.021,.042));
        c=mix(c,ivory,.76*smoothstep(.827,.993,edge));
        vec2 spot_uv=vec2(28.*local.x,26.*sweep);
        spot_uv.y+=mod(floor(spot_uv.x),2.)*.5;
        float seed=texture(grain,(floor(spot_uv)+vec2(19.5,6.5))/256.).b;
        float fleck=(1.-smoothstep(.046,.161,length(fract(spot_uv)-.5)))*smoothstep(.424,.711,seed);
        fleck*=smoothstep(.141,.19,ocellus)*(1.-fringe);
        c=mix(c,line,.673*fleck);
        c=mix(mix(sea,ivory,.814),c,smoothstep(-.52,-.008,upper));
        luminous=(.181*wash+.249*rim+.468*fleck)*smoothstep(-.01,.22,upper);
    }else if(kind<.5){
        float height=cos(TAU*v);
        float lateral=height-.087*sin(8.62*u)-.07;
        float belly=1.-smoothstep(-.911,-.336,height);
        float head=1.-smoothstep(.197,.291,u);
        c=mix(sea,dark,.83*smoothstep(.032,.99,height));
        c=mix(c,ivory,.88*belly);
        float striation=.5+.5*sin((45.1+7.91*bloom)*u+3.18*height+1.42*sin(15.*u)+.53*whorl);
        float mask=smoothstep(-.24,.132,height+.118*whorl)*smoothstep(.217,.394,u);
        c=mix(c,amber,.955*smoothstep(.327,.849,striation)*mask);
        c=mix(c,ivory,.349*pow(striation,9.)*mask);
        c=mix(c,sea,.314*head);
        float brow=height-.44-.136*sin(21.*u);
        c=mix(c,dark,.71*band(brow,.18,.17)*head);
        c=mix(c,amber,.78*band(brow-.273,.037,.099)*head);
        c=mix(c,ink,.71*band(lateral,.148,.116));
        float stripe=band(lateral,.049,.073)*smoothstep(.127,.251,u);
        c=mix(c,line,.921*stripe);
        float dorsal=band(abs(v-.5)-.473,.003,.011)*smoothstep(.131,.211,u);
        c=mix(c,line,.768*dorsal);
        float ocellus=length(vec2((u-.814)*1.43,(height-.351)*.093));
        c=mix(c,amber,band(ocellus-.047,.004,.009));
        c=mix(c,ink,1.-smoothstep(.034,.041,ocellus));
        c=mix(c,ivory,.618*band(ocellus-.019,.001,.005));
        if(nearby){
            // Overlapping rows follow the unwrapped trunk, even as it bends.
            vec2 scale_uv=UV*vec2(33.,28.);
            float aa=1.-smoothstep(.32,1.17,length(fwidth(scale_uv)));
            scale_uv.x+=mod(floor(scale_uv.y),2.)*.5;
            vec2 cell=fract(scale_uv)-.5;
            float tile=band(cell.x+.92*cell.y*cell.y-.227,.017,.08);
            float tip=band(length(cell-vec2(.249,.157)),.066,.091);
            float glint=.5+.5*sin(21.42*floor(scale_uv.x)+4.485*floor(scale_uv.y));
            c*=1.+(.296*cell.y-.373*tile+.204*glint*tip)*aa*(1.-head);
            c+=line*(.153*tile*iridescence+.242*tip*glint)*aa*(1.-head);
        }
        luminous=.36*stripe+.214*dorsal;
    }else if(kind<3.5){
        // Open a fan of radial struts with darker cuticles on the trailing
        // web. The shader stays opaque so the water can refract it.
        float strut=u*(kind>1.5?12.:14.);
        float ribs=pow(.5+.5*cos(strut*TAU),5.)*(1.-smoothstep(.28,.91,fwidth(strut)));
        float margin=max(smoothstep(.879,.991,v),1.-smoothstep(.0,.079,u));
        c=mix(sea,amber,smoothstep(.082,.791,v));
        c=mix(c,dark,.769*ribs);
        c=mix(c,ivory,.894*margin);
        c=mix(c,dark,.931*band(v-.759-.027*sin(11.*u),.017,.042));
        c=mix(c,line,.702*band(v-.653-.027*sin(11.*u),.011,.027));
        luminous=.099*margin;
        shine=.34;
    }else if(kind<4.5){
        float arc=sin(PI*u);
        c=mix(dark,sea,.592*arc);
        c=mix(c,ivory,.537*arc*band(v-.449,.124,.177));
        c=mix(c,amber,.831*arc*band(v-.621,.064,.173));
        c=mix(c,ink,smoothstep(.618,.878,v));
    }else if(kind<5.5){
        c=ink*.53;
    }else if(kind<6.5){
        c=mix(ink,sea,smoothstep(.194,.517,length(UV-.5))*.423);
        shine=.286;
    }else if(kind<7.5){
        vec2 delta=UV-.5;
        float eye=length(delta);
        float fibres=.5+.5*cos(atan(delta.y,delta.x+.00001)*31.+9.41*eye);
        c=mix(amber,ivory,.452*fibres+.244*band(eye-.323,.008,.039));
        c=mix(c,ink,.73*smoothstep(.412,.493,eye));
        shine=.148;
        luminous=.347;
    }else if(kind<8.5){
        c=ink*.22;
        shine=.093;
    }else if(kind<9.5){
        c=mix(line,ivory,.512);
        luminous=1.27;
        shine=.15;
    }else if(kind<10.5){
        c=mix(sea,amber,smoothstep(.169,.96,u));
        c=mix(c,line,smoothstep(.292,.468,abs(v-.5)));
        luminous=.162;
    }else if(kind<11.5){
        c=ivory*.79;
    }else if(kind<12.5){
        c=mix(ink,sea,.741);
        c=mix(c,amber,.937*smoothstep(.764,.82,sin(u*47.7)));
    }else{
        c=mix(dark,sea,.341+.437*length(UV-.5));
        c=mix(c,line,.398*band(length(UV-.5)-.429,.006,.028));
    }
    vec3 shimmer=mix(vec3(.059,.281,.367),vec3(.298,.171,.38),bloom);
    float flakes=1.+(fine-.5)*.348+.183*whorl;
    float caustic=texture(grain,location.xz*.019+clock*vec2(.0027,.0018)).r;
    float refraction=1.+.342*band(caustic-.51,.022,.061);
    float gloss=(kind<4.5?.419:.102)*iridescence;
    c=(c*flakes+shimmer*gloss)*refraction;
    ALBEDO=c*mix(.917,1.036,channel);
    METALLIC=kind<4.5?.23:.041;
    ROUGHNESS=shine+.077*fine;
    SPECULAR=.523;
    EMISSION=c*(.046+luminous*(.334+1.238*night));
    if(juvenile>.0){
        float thread=1.-smoothstep(.006,.022,abs(rest.y-.044-.031*sin(8.*rest.z+1.37*variety)));
        float tip=smoothstep(.267,.46,-rest.z);
        vec3 fire=mix(vec3(.054,.938,.797),vec3(1.,.478,.093),variety);
        vec3 glow=fire*(.043+thread*1.278+.493*tip+luminous*.318);
        EMISSION+=(glow+ALBEDO*.184)*school*(.921-.248*night);
        ALBEDO*=.79+.165*school;
    }
}
