shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/stampede.gdshaderinc"

varying float strength;
varying float flight;
varying float breakup;
varying vec3 white;
varying vec2 lace;
varying float fine;

void vertex(){
    vec3 center=MODEL_MATRIX[3].xyz;
    mat3 axes=mat3(MODEL_MATRIX);
    float age=INSTANCE_CUSTOM.x;
    float force=INSTANCE_CUSTOM.y;
    float seed=INSTANCE_CUSTOM.w;
    fine=COLOR.a;
    // Width tapers and fragments as the ejected curtain loses contact
    // with the water. Free-flying threads stretch over each fan.
    float delay=COLOR.b;
    float age_s=max(.0,age-delay);
    float x=UV.x;
    float y=UV.y;
    float spread=UV2.x;
    float side=abs(x);
    float ray=strike_fan(VERTEX.x,seed);
    float vigor=strike_lift(ray,seed,force);
    float height=VERTEX.y*vigor;
    float shove=VERTEX.z*vigor;
    float sn=.173*sin(ray*15.+seed*4.);
    float sheet=mix(.0,.127+sn,1.-fine);
    float start=.873+sheet+.167*COLOR.r;
    float fray=sin(ray*74.+COLOR.r*31.+x*5.47)*.088+cos(x*7.13+ray*55.)*.116;
    float ripple=bw_noise(grain,vec2(2.41*x+COLOR.r*131.+seed,4.74*y+ray*4.))-.5;
    float lift=(.876+.217*y-.116*side*side+(fray*.874+ripple*.61)*(1.-fine));
    float velocity=height*lift;
    float duration=.368+.12*COLOR.g+fine*.079;
    float time=max(.0,age_s-duration*(1.-y));
    float envelope=max(.0,1.-age_s/(duration*.96));
    time=mix(time,age_s*y,envelope);
    float lengthwise=shove*(.779+.314*y+fray*.297+ripple*.25);
    float rise=velocity*time-4.905*time*time;
    float turn=ray+spread*x*(1.-y*(.182+.217*COLOR.g))+.052*time+.047*sin(time*14.18+seed*17.+ray*6.82);
    vec2 offset=strike_rim(axes,turn)*start;
    offset+=strike_dir(axes,turn)*lengthwise*time;
    offset+=vec2(.321,.113)*breeze*time*time;
    float h=rise+min(.13,dot(axes[1].xz,offset))-.02+ripple*.153;
    vec3 p=vec3(offset.x,h,offset.y);
    vec3 eye=CAMERA_POSITION_WORLD-(center+p);
    float range=length(eye);
    float glint=pow(max(.0,dot(normalize(eye),sun)),15.);
    float gate=smoothstep(.0,.083,age_s)*(1.-smoothstep(.181+.021*fine,.753+.093*fine,age_s));
    gate*=smoothstep(.0,.18,rise)*(1.-smoothstep(detail?71.:34.,detail?137.:79.,range));
    gate*=smoothstep(.32,1.22,range)*(.777+.49*COLOR.r);
    if(!detail && fine>.5 && COLOR.r<.531)gate=.0;
    flight=time;
    strength=gate*min(1.,force*1.31);
    breakup=age_s*.748+y*.317+fray*.417+fine*.091;
    white=wash_color(glint);
    lace=vec2(COLOR.r*47.+seed*32.+x*max(1.,4.87*spread*4.),COLOR.g*27.+y*3.783-time*4.13);
    VERTEX=event_local(axes,p);
    if(age_s>.963+fine*.11)VERTEX=vec3(.0);
}

void fragment(){
    float w=bw_noise(grain,lace);
    vec2 n=lace+vec2(w*.636,-flight);
    float lace_band=bw_noise(grain,vec2(n.x*1.416,n.y*5.733)+vec2(w,-flight*3.57));
    float fine_grain=bw_noise(grain,n*3.217);
    float cell=bw_noise(grain,n*6.371+fine_grain*.627);
    float fizz=.493*w+.307*fine_grain+.2*cell;
    float edge=abs(UV.x)+.596*(fizz-.5);
    float margin=(1.-smoothstep(.46,.986,edge))*smoothstep(.0,.15,UV.y);
    margin*=1.-smoothstep(.773,.964,.865*UV.y+.213*UV.y*w);
    float stretch=smoothstep(.274,.527,fizz+.193-.539*breakup+.018*fine+.296*(lace_band-.5));
    float lip=1.-smoothstep(.0,.114,abs(fizz+.138-breakup*.683-.318));
    float strands=bw_noise(grain,n*vec2(18.71,11.73));
    float glint=smoothstep(.513,.751,strands*.5+.29*cell+.21*lace_band);
    // Thin torn membranes carry a dark transmitted centre and bright
    // capillary edges. Break up streaks along, as well as across, a jet.
    float beads=smoothstep(.31,.753,lace_band*.46+cell*.266+strands*.274);
    float glitter=glint*(.306+beads*.88);
    float bias=.139+.243*cell+.319*fine_grain+.074*fine;
    ALBEDO=white*(bias+glitter*1.377+.471*lip+.197*beads);
    ALPHA=clamp(strength*margin*(.204+.087*fine+.227*beads+.39*glitter)*stretch,.0,.884);
}
