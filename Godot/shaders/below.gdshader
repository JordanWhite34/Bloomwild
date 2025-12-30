shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

// The opaque colour and reverse Z buffers include the actual swimming
// skeleton and every plant. All underwater light lives in metres.
uniform sampler2D color_buffer : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D z_buffer : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray caustics : filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_bank : filter_linear_mipmap, repeat_enable;
uniform sampler2D high_air : filter_linear_mipmap, repeat_enable;
uniform vec3 sun;
uniform vec3 beacon;
uniform vec3 caller;
uniform vec3 shelter;
uniform vec3 focus;
uniform float reply=.0;
uniform float nursery=.0;
uniform float front=49.;
uniform float night=.0;
uniform float cover=.0;
uniform float warm=.0;
uniform float clock=.0;
uniform float frame=.0;
uniform float liquid=1.;
uniform float transition=.0;
uniform float dim=.0;
uniform float activity=1.;
uniform bool high_detail=true;
uniform bool motion=true;

void vertex(){
    POSITION=vec4(VERTEX.xy,1.,1.);
}

float ocean(vec2 p){
    vec2 r=fract(p);
    return textureLod(grain,(floor(p)+r*r*(3.-2.*r)+.5)/256.,.0).b;
}

float folded(vec2 p,float f,float lod){
    float a=floor(f);
    float b=mod(a+1.,72.);
    float q=textureLod(caustics,vec3(p,a),lod).r;
    float r=textureLod(caustics,vec3(p,b),lod).r;
    float m=mix(q,r,fract(f));
    return 4.*m*m;
}

vec3 surface(vec3 ray,vec2 xz,float distance_ray,float sunward){
    float t=clock;
    float amp=mix(.35,1.,activity);
    vec2 tide=vec2(.61,.31)*t;
    vec2 small=(textureLod(grain,xz*.023-tide*.011,.0).bg-.5);
    vec2 slope=(textureLod(grain,xz*.0064+tide*.006,.0).ar-.5);
    vec2 slow=(textureLod(grain,xz*.0021-tide*.00176,.0).gr-.5);
    vec2 facing=vec2(.231,.973);
    vec2 focus_at=(xz+tide*.307)/9.6;
    float energy=folded(focus_at,frame,clamp(log2(max(.5,distance_ray*.142)),.0,3.8));
    float swell=cos(dot(xz,vec2(1.27,1.76))-.972*t+2.281*slow.x+.49*slope.y);
    float crest=dot(xz,vec2(-1.27,2.537))-.97*t+5.58*slow.x+2.83*slope.y+.647*small.x+1.136*swell;
    vec2 normal=small*.111+slope*.189+slow*.236+facing*.083*cos(crest);
    normal+=.069*sin(crest*2.79-.631*t)*facing.yx;
    vec3 plane=normalize(vec3(normal.x*amp,1.,normal.y*amp));
    float cos_theta=clamp(dot(ray,plane),.0,1.);
    float critical=.66144;
    float split=smoothstep(critical-.037,critical+.036,cos_theta);
    vec3 above=refract(ray,-plane,1.333);
    float high=clamp(above.y,.001,.9999);
    vec2 sky_uv=vec2(.5+.15915*atan(above.x+.000001,-above.z),.5-.31831*asin(high));
    vec3 clouds=textureLod(rain_bank,sky_uv,5.).rgb;
    vec3 blue=textureLod(high_air,sky_uv,4.).rgb;
    vec3 daylight=mix(blue*.86,clouds*.78+.081,cover);
    daylight*=mix(vec3(.862,1.,1.037),vec3(1.,.526,.392),warm);
    daylight=mix(daylight*vec3(.49,1.13,1.171),vec3(.01,.063,.114),night);
    float angle=max(.0,dot(above,sun));
    float streak=max(.0,dot(plane,normalize(ray+sun)));
    vec3 glint=mix(vec3(1.41,1.13,.81),vec3(.221,.353,.63),night);
    vec3 shine=glint*(pow(angle,384.)*7.13+pow(angle,28.)*.569)*(1.-cover*.681);
    vec3 internal=mix(vec3(.029,.139,.157),vec3(.004,.028,.058),night);
    float texture_ripple=.172*cos(crest)+.064*swell+1.07*normal.x+.21*energy;
    internal*=clamp(.644+texture_ripple,.18,1.536);
    internal+=glint*(.164*pow(streak,18.)+.58*pow(streak,129.))*(.4+sunward)*(.971-.58*cover);
    vec3 top=mix(internal,daylight+shine,split*.917);
    top*=1.183+.397*max(.0,texture_ripple);
    top+=glint*.174*(1.-abs(split*2.-1.))*(1.-night*.813);
    return top;
}

// The same world-space projection illuminates all opaque surfaces.
// A moving depth slice is integrated along the view ray for light shafts.
float beams(vec3 cam,vec3 light,vec3 dir,float limit,float alignment,float grain_seed){
    if(!high_detail) return .0;
    vec3 p=cam;
    vec3 v=dir*min(limit,28.)*.125;
    p+=v*(.43+.61*grain_seed);
    float sum=.0;
    float wt=1.;
    vec2 drift=vec2(.157,-.027)*clock;
    vec2 raystep=v.xz-light.xz*(v.y/light.y);
    vec2 at=p.xz-light.xz*(p.y/light.y);
    for(int j=0;j<8;j++){
        float sample_sun=ocean((at+drift)*.72);
        float ray_spread=ocean((at-drift*.53)*2.03);
        float mask=smoothstep(.537,.855,.798*sample_sun+.202*ray_spread);
        sum+=wt*mask;
        wt*=.859;
        at+=raystep;
    }
    return sum*.177*smoothstep(.146,9.42,limit)*(.318+.682*alignment);
}

vec3 glow(vec3 ray,vec3 span,float limit,float radius,vec3 tone){
    float d=clamp(dot(span,ray),.0,limit);
    vec3 gap=span-ray*d;
    float q=dot(gap,gap)/(radius*radius);
    return tone*exp(-q-.047*d);
}

void fragment(){
    vec2 uv=SCREEN_UV;
    float z=textureLod(z_buffer,uv,.0).r;
    vec3 coord=vec3(uv*2.-1.,z);
    #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    coord.z=2.*z-1.;
    #endif
    vec4 local=INV_PROJECTION_MATRIX*vec4(coord,1.);
    vec3 eye=local.xyz/max(.000001,local.w);
    float meters=length(eye);
    vec3 camera=CAMERA_POSITION_WORLD;
    vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*eye);
    vec3 p=camera+ray*min(meters,80.);
    float rise=ray.y;
    float down=max(.0,-camera.y);
    float top=rise>.001?down/rise:189.;
    float fog_range=min(min(meters,top),64.);
    float height=down-.5*rise*fog_range;
    float behind=max(.0,-p.y);
    float key=clamp(1.-.906*night-.54*cover,.052,1.);
    vec3 spot=normalize(vec3(sun.x*.752,1.,sun.z*.752));
    float forward=max(.0,dot(ray,spot));
    float alignment=pow(forward,5.);
    float lightness=clamp(.494+.531*rise+.27*alignment,.0,1.);
    float wobble=(motion?.0017:.0)+.0044*transition;
    vec2 warp=textureLod(grain,uv*vec2(.027,.018)+vec2(.0017*clock,.00271*clock),.0).rg-.5;
    vec3 scene=textureLod(color_buffer,uv+warp*wobble,.0).rgb;
    float noise=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
    if(top+.024<meters){
        scene=surface(ray,(camera+ray*top).xz,top,forward);
    }else if(meters<41.){
        float lod=clamp(log2(max(.513,meters*.119)),.0,3.1);
        vec2 sun_uv=(p.xz+spot.xz*(behind/spot.y))/9.6;
        float pattern=folded(sun_uv,frame,lod);
        if(high_detail){
            vec2 inner=sun_uv.yx*1.516+vec2(.021,.117)+vec2(-.009,.011)*clock;
            pattern=pattern*.763+folded(inner,mod(frame+23.71,72.),lod+.311)*.237;
        }
        float amount=(.22+.57*key)*smoothstep(.15,2.3,behind)*(1.-smoothstep(14.,29.,meters))*(.66+.34*activity);
        scene*=clamp(1.+amount*(pattern-.947),.492,2.379);
        float ring=abs(length(p-caller)-front);
        float alive=(1.-smoothstep(28.,46.,front))*smoothstep(.17,1.21,front);
        scene+=vec3(.029,.141,.138)*exp(-ring*ring*5.)*alive;
        float bond=length((p-shelter)*vec3(1.,.48,1.));
        // Confine the pool of radiance to the surrounding bed. A
        // passing swimmer catches reflected light on the underside.
        float floor_lit=1.-smoothstep(-1.37,-.149,p.y-shelter.y);
        scene+=vec3(.127,.093,.016)*nursery*exp(-.153*bond*bond)*floor_lit;
    }
    vec3 shaft=mix(vec3(.098,.28,.314),vec3(.014,.078,.125),night);
    float shafts=beams(camera,spot,ray,fog_range,alignment,noise)*(.79-.42*cover);
    vec3 depth_color=mix(vec3(.014,.061,.062),vec3(.059,.253,.284),lightness);
    depth_color=mix(depth_color,vec3(.004,.013,.032)+vec3(.004,.028,.051)*lightness,night);
    depth_color*=mix(vec3(1.),vec3(1.17,.821,.694),warm);
    depth_color*=mix(1.03,.45,smoothstep(.61,7.918,height));
    float along=1.-smoothstep(6.31,22.7,fog_range);
    vec3 tint=vec3(.12,.066,.062)*(.983+.183*dim)*mix(1.,.553,along);
    vec3 transmittance=exp(-tint*fog_range);
    vec3 filtered=scene*exp(-max(.0,height)*vec3(.089,.031,.017));
    filtered*=mix(vec3(.981,1.04,1.13),vec3(.851,1.36,1.394),night);
    vec3 exposed=mix(depth_color,filtered,transmittance);
    vec3 pool=mix(exposed,depth_color,smoothstep(27.,48.,fog_range));
    float localglow=1.-smoothstep(1.,6.7,length(p-focus));
    pool*=1.+localglow*(.012+.27*night);
    // The wash at the surface is quite bright. Recover a little of
    // the warm detail in the body and the Suncup on the near side.
    vec3 shore=pool*vec3(1.08,1.,.968);
    shore=pow(max(shore,vec3(.0)),vec3(1.114));
    pool=mix(pool,shore,(1.-night)*along);
    pool+=shaft*shafts;
    pool+=glow(ray,beacon-camera,fog_range,1.42,vec3(.057,.221,.195))*reply;
    float edge=min(smoothstep(2.56,6.46,length(shelter-focus)),smoothstep(1.61,4.83,fog_range));
    pool+=glow(ray,shelter-camera,fog_range,2.13,vec3(.134,.082,.009))*nursery*edge;
    pool+=glow(ray,focus-camera,fog_range,2.26,vec3(.003,.011,.013))*(.12+.43*night);
    vec2 radial=(uv-.5)*vec2(1.219,1.);
    float vignette=smoothstep(.183,.733,length(radial));
    pool*=1.-.213*vignette;
    pool+=transition*vec3(.058,.153,.158)*(.27+max(.0,warp.x))*(1.-.7*night);
    pool+=vec3(noise-.5)*.00147;
    ALBEDO=max(vec3(.0001),pool);
    ALPHA=liquid;
}
