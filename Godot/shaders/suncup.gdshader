shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float clock=.0;
uniform float current=.0;
uniform float fruit=.0;
uniform float answer=.0;
uniform float returning=.0;
uniform float night=.0;
uniform float strain=.0;
uniform vec3 flank;
varying vec3 fixed;
varying float tag;
varying float back_light;
varying float thin;
varying float lamp;

void vertex(){
    fixed=VERTEX;
    tag=UV2.x;
    float seed=UV2.y;
    float growth=UV.y;
    float t=clock;
    vec3 gap=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-flank;
    // The outer rays recoil in the wake of a passing animal.
    float recoil=1.-smoothstep(.317,1.704,length(gap));
    float flex=COLOR.a;
    float bloom=clamp(1.-.687*fruit-.31*returning-.49*answer,.0,1.);
    float stagger=seed*1.16+growth*1.871;
    float wave=sin(.748*t+stagger+VERTEX.x*2.195);
    float travel=sin(1.473*t+VERTEX.z*3.15+.419*wave+3.19*growth);
    float rock=cos(t*1.914+stagger+.691*wave);
    float shrink=clamp(.61*recoil+.21*bloom,.0,.765);
    vec2 by=normalize(VERTEX.xz+vec2(.0,.0001));
    vec2 bend=vec2(.167*travel+.078*wave+.079,.094*rock-.137*wave)*current;
    vec2 sway=bend-by*shrink*(.41+.46*returning);
    float extension=flex*(.069*wave*current-.49*shrink+.094*answer);
    VERTEX.xz+=flex*sway;
    VERTEX.y+=extension;
    // Approximate the inverse transpose of the bend along the ray.
    NORMAL.y-=dot(sway,NORMAL.xz)*1.34*growth*flex;
    NORMAL=normalize(NORMAL);
    float tablet=.5+.5*sin(2.17*t+seed*.364-13.4*growth);
    float flush=.27*tablet+.73*answer;
    thin=flex;
    lamp=.049+.187*fruit+.25*returning+.55*night+flush*.58;
    back_light=.021+(.063+.264*growth)*tablet;
}

float stripes(float phase){
    return cos(phase)*(1.-smoothstep(.733,3.1,fwidth(phase)));
}

void fragment(){
    vec3 day=COLOR.rgb;
    vec2 uv=UV;
    vec2 spot=vec2(uv.x*3.97+UV2.y*.173,uv.y*8.38);
    vec4 skin=texture(grain,spot*.077);
    float speckle=texture(grain,spot*.317).r;
    vec2 tissue=vec2(uv.x*8.,uv.y*39.)+UV2.y*vec2(2.173,3.415);
    float pin=texture(grain,tissue*.0731).r;
    float fiber=stripes(69.117*uv.x+5.54*skin.r+3.23*uv.y);
    float neck=stripes(194.78*uv.y+6.35*speckle+3.17*skin.r);
    float filaments=stripes(113.1*uv.x+skin.b*3.4);
    float collar=stripes(61.*uv.y+skin.r*4.731);
    float pore=smoothstep(.57,.881,speckle*.38+skin.g*.62);
    vec3 coat=day;
    float wet=.38;
    float bulb=.0;
    float glow=.0;
    if(tag<.5){
        coat*=.78+.16*filaments+.09*collar;
        coat+=vec3(.267,.112,.071)*pore;
        wet=.57;
    }else if(tag<1.5){
        float ray=.5+.5*stripes(213.62*uv.x+4.04*uv.y);
        float iris=1.-smoothstep(.819,.994,uv.y);
        coat*=iris*(.688+.437*ray);
        coat+=vec3(.311,.211,.08)*pore;
        glow=iris*.298;
    }else{
        float ridge=.5+.5*stripes(18.85*uv.x+uv.y*3.146+skin.r);
        coat*=.768+.21*ridge+.081*collar+.061*filaments;
        coat+=vec3(.241,.191,.076)*smoothstep(.13,.837,uv.y)*pore;
        bulb=smoothstep(.861,.947,uv.y);
        float flow=uv.y+.028*(skin.r-.51);
        float ring=1.-smoothstep(.006,.019,abs(flow-.682));
        float collarbone=1.-smoothstep(.006,.041,abs(flow-.792));
        float star=1.-smoothstep(.071,.253,length(fract(tissue+skin.rb*.52)-.5));
        float fade=1.-smoothstep(.34,1.181,length(fwidth(tissue)));
        star*=fade*smoothstep(.574,.842,uv.y);
        coat*=vec3(1.09,.893,.857)*(.94+.067*neck+.074*fiber+.197*(pin-.49));
        coat*=1.-collarbone*vec3(.314,.732,.783);
        coat+=vec3(.26,.32,.16)*(ring+.81*star);
        glow=.036+bulb*.643+ring*.419+.083*thin+.51*back_light+star*.49;
        wet=.277+.129*pin-.096*bulb;
    }
    // Pigments range from ochre through wine to violet at different
    // nurseries. All bear the same pattern of warm phosphorescent tips.
    float value=clamp(.63*strain+skin.a*.18,.0,.91);
    coat.gb=mix(coat.gb,coat.bg*vec2(.891,.73),value*(1.-bulb));
    coat.rg*=mix(vec2(1.),vec2(.791,1.078),strain);
    coat.b+=strain*strain*.267*(.241+.71*thin);
    coat*=.84+.29*skin.r+.176*speckle;
    vec3 pigment=pow(max(coat,vec3(.01)),vec3(2.19));
    vec3 color=mix(pigment,vec3(.965,.361,.059),bulb*.492);
    float shadow=.431+.569*smoothstep(.074,1.21,fixed.y);
    ALBEDO=color*shadow*(.51+.51*smoothstep(.211,1.089,thin));
    AO=.61+.381*shadow;
    ROUGHNESS=wet+.169*skin.g;
    SPECULAR=.421;
    float shine=glow*lamp*shadow;
    EMISSION=mix(pigment,vec3(1.,.279,.022),.36+.391*bulb)*shine*(.761+.583*night);
    RIM=.137*thin;
    RIM_TINT=.419;
    if(!FRONT_FACING) NORMAL=-NORMAL;
}

