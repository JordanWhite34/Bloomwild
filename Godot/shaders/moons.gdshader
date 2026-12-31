shader_type sky;

uniform sampler2D bank : repeat_enable,filter_linear_mipmap;
uniform sampler2D clearing : repeat_enable,filter_linear_mipmap;
uniform float cover=.83;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform vec3 sunlight=vec3(.76,.594,-.57);
uniform float dusk=0.;
uniform float night=0.;
uniform float clock=0.;
uniform float overcast=.0;
uniform vec2 flow;
uniform float flash=.0;
uniform float azimuth=.0;
uniform vec3 sea_air=vec3(.4,.45,.5);
uniform vec3 sun_air;
uniform vec3 fill_air;
uniform vec3 fill_axis=vec3(.0,1.,.0);

float noise2(vec2 p){
    vec2 a=fract(p);
    return textureLod(grain,(floor(p)+a*a*(3.-2.*a)+.5)/256.,0.).g;
}
float mass(vec2 p){
    vec2 q=p*.543;
    mat2 shift=mat2(vec2(.84,-.54),vec2(.54,.84));
    float amp=.45;
    float value=.0;
    for(int i=0;i<6;i++){
        value+=amp*noise2(q);
        q=2.166*shift*q+vec2(3.,-1.);
        amp*=.566;
    }
    return value;
}

vec3 atlas(vec3 ray,vec3 sun,vec3 c){
    vec3 body=normalize(vec3(.259,.382,-1.));
    if(dot(body,ray)<.92)return c;
    vec3 east=normalize(cross(body,vec3(0,1,0)));
    vec3 north=normalize(cross(east,body));
    vec2 xy=vec2(dot(ray,east),dot(ray,north))/ .092;
    xy=mat2(vec2(.925,-.38),vec2(.38,.925))*xy;
    float r=length(xy);
    float radius=length(xy*vec2(1.,5.93));
    float angle=atan(xy.x,xy.y);
    vec3 ice=mix(vec3(1.172,.991,.741),vec3(.458,.64,1.18),night);
    float gap=smoothstep(1.222,1.249,radius)*(1.-smoothstep(1.751,1.792,radius));
    float ring=gap*.41+smoothstep(1.811,1.842,radius)*(1.-smoothstep(2.04,2.067,radius))*.28;
    ring+=smoothstep(1.109,1.114,radius)*(1.-smoothstep(1.17,1.18,radius))*.149;
    ring+=smoothstep(2.11,2.12,radius)*(1.-smoothstep(2.17,2.181,radius))*.197;
    ring*=.674+.161*cos(97.*radius)+.267*noise2(vec2(248.*radius,53.));
    float mask=1.-smoothstep(.992,1.009,r);
    float z=sqrt(max(.0,1.-r*r));
    vec3 normal=normalize(vec3(xy,z));
    float bands=xy.y+.114*z+.016*noise2(vec2(xy.x*5.,xy.y*23.));
    float season=.492+.207*cos(bands*13.7)+.138*sin(bands*64.)+.053*cos(bands*139.)+.077*noise2(vec2(xy.x*4.,bands*197.));
    vec3 shade=vec3(.193,.195,.224);
    float exposed=clamp(dot(normal,normalize(vec3(.192,.968,.296))),0.,1.);
    vec3 gas=mix(vec3(.552,.29,.211),ice,season);
    vec3 light=mix(shade,gas,.37+.73*pow(exposed,.741));
    light+=ice*.331*pow(1.-z,2.)+.09*ice*smoothstep(.98,1.,r);
    light*=1.-.68*night;
    c=mix(c,ice,ring*step(0.,xy.y));
    c=mix(c,light,(.768+.159*night)*mask);
    c=mix(c,ice,ring*(1.-step(0.,xy.y)));
    return c+ice*pow(max(.0,1.-abs(1.-r)),16.)*.066;
}
void sky(){
    vec3 d=normalize(EYEDIR);
    float alt=max(.0,d.y);
    vec3 sun=normalize(sunlight);
    float lit=max(.0,dot(d,sun));
    // Two linear radiance panoramas. One slow advection for the high bank,
    // a curled displacement underneath, with the same drift as cloud shade.
    vec2 uv=d.xz/(.126+alt);
    float travel=flow.x*.039;
    vec2 jitter=(textureLod(grain,(d.xz*3.5+flow*.67)/256.,0.).rg-.5)*.0034;
    vec2 coord=vec2(.5+atan(d.x,-d.z)/6.283185-travel,.5-asin(clamp(d.y,-1.,1.))/3.141593);
    coord.y=clamp(coord.y,.0002,.494);
    vec3 squall=textureLod(bank,coord+jitter+vec2(-.073,0.),AT_CUBEMAP_PASS ? 2. : .0).rgb;
    vec3 blue=textureLod(clearing,coord+vec2(-.059,0.),AT_CUBEMAP_PASS ? 1. : .0).rgb;
    float value=dot(squall,vec3(.25,.63,.12));
    // Optical density increases overhead. Keep gaps in the cloud deck white.
    float tau=value/(.322+.301*alt);
    float tone=clamp(.284*pow(max(.0,tau),3.94),.046,2.1);
    vec3 high=mix(vec3(tone),squall*(tone/max(value,.001)),.544);
    high*=vec3(.911,.98,1.054)*(1.-.43*overcast);
    vec3 soft=blue*blue*vec3(.68,.846,.985);
    soft=mix(soft,soft*vec3(1.421,.531,.221)+vec3(.07,.032,.078),dusk);
    vec3 c=mix(soft,high*mix(vec3(1.),vec3(1.27,.8,.69),dusk),cover);
    float duskglow=pow(lit,12.)*dusk;
    c+=vec3(1.,.408,.171)*duskglow*(1.-.72*cover);
    // The low deck frays into wind-scoured streaks above the crest.
    float broken=mass(uv*vec2(3.211,2.257)+flow*.217+.21*mass(uv*2.117));
    float lift=smoothstep(.241,.783,broken);
    float horizon=1.-smoothstep(.016,.389,alt);
    c*=1.-.241*cover*lift;
    c+=horizon*cover*(1.-overcast*.533)*vec3(.356,.374,.432)*(.13+.87*(1.-lift));
    c+=vec3(.137,.147,.163)*horizon*(1.-dusk*.3);
    // Below the distant waterline only the scattered sky reaches us.
    vec3 low_haze=mix(vec3(.573,.673,.751),vec3(.407,.461,.53),overcast);
    low_haze*=mix(vec3(1.),vec3(1.133,.764,.586),dusk);
    c=mix(low_haze,c,smoothstep(-.097,.034,d.y));
    vec3 moon=c*vec3(.054,.094,.152)+vec3(.0014,.0023,.0089);
    c=mix(c,moon,night);
    if(night>.02 && !AT_CUBEMAP_PASS){
        vec2 stars=d.xy*2.137+d.z*.459;
        vec2 seed=textureLod(grain,stars,0.).rg;
        float twinkle=.76+.24*sin(1.31*clock+41.*seed.y);
        c+=night*smoothstep(.071,.293,alt)*smoothstep(.901,1.,seed.x)*twinkle*1.348;
        c+=vec3(.044,.031,.096)*smoothstep(.54,.876,mass(uv*2.19))*night;
        float veils=noise2(vec2(uv.x*4.633+clock*.026,uv.y*.25));
        float glow=exp(-2.4*abs(uv.y+.13*veils+.191-.15*uv.x));
        c+=vec3(.014,.071,.053)*glow*veils*night;
    }
    vec3 color=mix(vec3(1.,.789,.437),vec3(.678,.812,1.),night);
    float direct=1.-smoothstep(.34,.927,cover);
    c+=color*(pow(lit,17.)*.41+pow(lit,314.)*.73+pow(lit,2108.)*.611+10.81*smoothstep(.99942,.99977,lit))*(1.-night*.71)*direct;
    if(d.y>.001 && !AT_CUBEMAP_PASS){
        c=mix(c,atlas(d,sun,c),(.27+.594*night+.223*dusk)*direct);
        if(overcast>.641){
            float cloud=clamp(tone,.1,1.);
            float fog=horizon;
            float angle=atan(d.z,d.x)-azimuth;
            vec3 cell_center=normalize(vec3(cos(azimuth),.31,sin(azimuth)));
            float spot=pow(max(.0,dot(d,cell_center)),5.);
            c+=vec3(.511,.736,1.)*flash*spot*(.167+cloud*.78+.236*fog);
            if(flash>.179 && spot>.34){
                float t=d.y;
                float stroke=sin(angle)+.052*sin(13.*t)+.114*(noise2(vec2(t*38.,azimuth))-.5)+.026*(noise2(vec2(t*131.74,azimuth+.511))-.5);
                float core=1.-smoothstep(.0009,.0029,abs(stroke));
                float halo=exp(-abs(stroke)*83.);
                float shape=core+halo*.451;
                shape*=smoothstep(.046,.149,t)*(1.-smoothstep(.24,.437,t))*smoothstep(.197,.573,flash);
                c+=vec3(.62,.737,.979)*shape;
            }
        }
    }else if(AT_CUBEMAP_PASS){
        c*=.32+.68*exp(2.*d.y);
    }
    // From the treetops the sea ends several degrees below the horizon.
    // Match the fog on its rim and hide the clouds repeating down there.
    // The radiance pass keeps its own darker ground.
    if(!AT_CUBEMAP_PASS && d.y<.039){
        vec3 air=sea_air+sun_air*pow(lit,8.)+fill_air*pow(max(.0,dot(d,fill_axis)),8.);
        c=mix(air,c,smoothstep(-.031,.039,d.y));
    }
    COLOR=c;
}

