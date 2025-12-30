shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
// Instance data carries stroke phase, flight effort, tongue extension
// and the individual's scale tint. Tissue numbers follow pollinators.py.
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform bool comet;
uniform bool detailed;
uniform float clock;
uniform float night;
uniform float rain;
varying vec3 rest;
varying float variation;

vec2 turn(vec2 p,float a) {
    float c=cos(a);
    float s=sin(a);
    return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}

vec3 coil(float t,float open) {
    float k=mix(-10.81,-1.36,open);
    float a=-.148;
    float b=a+k*t;
    float r=.143/k*(1.-.281*t*(1.-open));
    return vec3(.0024*t*(1.-open),-.009+r*(cos(a)-cos(b)),.062+r*(sin(b)-sin(a)));
}

void vertex(){
    rest=VERTEX;
    float tissue=UV2.x;
    float t=INSTANCE_CUSTOM.r;
    float effort=INSTANCE_CUSTOM.g;
    float reach=INSTANCE_CUSTOM.b;
    variation=INSTANCE_CUSTOM.a;
    float seed=variation*43.;
    vec3 p=VERTEX;
    vec3 n=NORMAL;
    if(tissue>7.5 && tissue<11.5) {
        bool aft=tissue>10.5 || (tissue>8.5 && tissue<9.5);
        float side=sign(p.x);
        vec3 root=vec3(.010,.004,aft?.006:.023);
        p.x*=side;
        n.x*=side;
        p-=root;
        // Bring the hind fan under the forewing before closing the roof.
        float stretch=smoothstep(.02,.783,effort);
        float folded=min(aft?1.183:1.417,atan(max(.0001,p.x),-p.z)*.729);
        folded*=smoothstep(.004,.026,length(p.xz));
        float chord=1.-.918*smoothstep(.694,1.,UV.x);
        float phase=t-.416*UV.x-.187*UV.y*chord-(aft?.298:.0);
        float lag=sin(phase);
        float sweep=folded*(1.-stretch)+.097*cos(phase)*stretch*UV.x;
        p.xz=turn(p.xz,-sweep);
        n.xz=turn(n.xz,-sweep);
        // Wrist rotation leads the distal membrane at stroke reversal.
        float twist=(.428*cos(phase)-.099)*effort*UV.x;
        p.y+=sin(twist)*(.026-.071*UV.y)*chord;
        n.yz=turn(n.yz,twist);
        float beat=mix(-.346+.024*sin(clock*2.38+seed),.093+.986*lag,effort);
        p.xy=turn(p.xy,beat);
        n.xy=turn(n.xy,beat);
        p+=root;
        p.x*=side;
        n.x*=side;
    } else if(tissue>6.5 && tissue<7.5) {
        float u=UV.x;
        float angle=(1.-reach)*9.45*u;
        vec3 offset=p-coil(u,1.);
        offset.yz=turn(offset.yz,angle);
        n.yz=turn(n.yz,angle);
        p=coil(u,reach)+offset;
    } else if(tissue>5.5 && tissue<6.5) {
        float fold=UV2.y*effort;
        p.z-=.047*fold;
        p.y+=.016*fold;
    } else if(tissue>4.5 && tissue<5.5) {
        float amount=smoothstep(.054,.092,p.z);
        p.x+=.0037*amount*sin(clock*6.77+seed+sign(p.x));
        p.y+=.0048*amount*cos(clock*3.89+seed);
    } else if(tissue>11.5 || (tissue>1.5 && tissue<2.5)) {
        p.y+=.003*smoothstep(.0,.076,-p.z)*sin(clock*5.32+seed);
    }
    VERTEX=p;
    NORMAL=normalize(n);
}

float band(float d,float width,float fuzz) {
    return 1.-smoothstep(width,width+fuzz,abs(d));
}

void fragment(){
    vec3 n=FRONT_FACING?NORMAL:-NORMAL;
    float vdot=max(.0,dot(n,VIEW));
    float sheen=(1.-vdot)*(1.-vdot);
    float tissue=UV2.x;
    vec3 ink=vec3(.008,.004,.014);
    vec3 milk=comet?vec3(.692,1.,.874):vec3(1.,.789,.504);
    vec3 foil=comet?vec3(.039,.739,.662):vec3(.931,.248,.029);
    vec3 c=pow(COLOR.rgb,vec3(2.13));
    float radiance=.043;
    float polish=.48;
    float metal=.0;
    float u=UV.x;
    float v=UV.y;
    float grainy=.5;
    if(detailed)grainy=texture(grain,vec2(abs(rest.x),rest.z)*5.63+vec2(variation,rest.y*4.12)).g;
    if(tissue>7.5 && tissue<9.5){
        bool aft=tissue>8.5;
        float stripe=u+.053*sin(v*4.1+.214)+.021*sin(v*14.2+.42)+.012*(grainy-.5);
        float lace=.5+.5*sin(v*49.41+stripe*31.17);
        float margin=smoothstep(.764,.824,stripe+.037*lace);
        float window=band(stripe-.51,.072,.131);
        vec3 velvet=comet?vec3(.022,.018,.096):vec3(.104,.023,.019);
        c=mix(c,velvet,.48*margin);
        c=mix(c,foil,window*(aft?.58:.33));
        float sash=band(stripe-.672,.016,.018)+.447*band(stripe-.279,.011,.012);
        c=mix(c,milk,min(1.,sash)*.91);
        c=mix(c,ink,.714*band(stripe-.713,.017,.013));
        c=mix(c,milk,.786*margin*band(stripe-.918,.013,.027)*smoothstep(.135,.841,lace));
        // A round spot crosses the discal veins. The bright crescent is
        // offset towards the proximal margin, like an enamel inlay.
        vec2 q=(vec2(u,v)-(aft?vec2(.585,.588):vec2(.748,.405)))*(aft?vec2(7.3,8.7):vec2(9.56,5.93));
        float radius=length(q);
        float mark=1.-smoothstep(1.073,1.177,radius);
        vec3 iris=mix(ink,milk,band(radius-.938,.041,.105));
        iris=mix(iris,comet?vec3(.248,.851,.914):vec3(1.,.48,.065),band(radius-.658,.09,.064));
        iris=mix(iris,comet?vec3(.684,.946,.979):vec3(.226,.649,.871),band(length(q+vec2(.206,.081))-.31,.038,.122));
        c=mix(c,iris,mark);
        if(comet && aft) c=mix(c,vec3(.351,.223,.847),smoothstep(.68,.97,v)*(.52+.36*lace));
        c=mix(c,ink,.614*(1.-smoothstep(.0,.051,v)));
        if(detailed){
            float scallop=sin(31.*v-3.1*u);
            float edging=band(stripe+.019*scallop-.834,.007,.014);
            float scales=.5+.5*sin(511.*u+v*16.+grainy*4.+scallop);
            c=mix(c,foil,edging*(.146+.427*grainy)*(1.-mark));
            c=mix(c,ink,.463*band(v-.981,.007,.012));
            c*=.753+.318*grainy+.222*scales;
        }
        c*=mix(vec3(1.21,.977,.812),vec3(.813,1.08,1.06),variation);
        c+=sheen*(comet?vec3(.011,.179,.276):vec3(.127,.043,.011));
        if(!FRONT_FACING)c*=.812;
        metal=comet?.238:.089;
        polish=.382;
        radiance+=comet?(.129+night*(.434+.437*window+.474*mark)):.061;
        if(!detailed)radiance+=comet?.27:.311;
    } else if(tissue>9.5 && tissue<11.5) {
        c*=.806+.269*grainy;
        polish=.347;
        radiance+=comet?.141+night*.311:.053;
    } else if(tissue>2.5 && tissue<3.5){
        c+=vec3(.019,.041,.058)*sheen;
        c+=.012*step(.73,sin(rest.x*2811.)*sin(rest.z*2554.));
        polish=.151;
        metal=.204;
    } else if(tissue>3.5 && tissue<4.5){
        radiance=.884;
        polish=.11;
    } else {
        if(tissue<2.5 || tissue>11.5){
            float fibres=.5+.5*cos(7312.*rest.x+1926.*rest.z+grainy*5.);
            c*=.744+.284*grainy+.243*fibres;
            c+=sheen*milk*.088;
        }
        radiance+=comet?night*.393:.056;
    }
    NORMAL=n;
    ALBEDO=c;
    METALLIC=metal;
    ROUGHNESS=polish-.118*rain;
    SPECULAR=.431;
    EMISSION=c*radiance;
}
