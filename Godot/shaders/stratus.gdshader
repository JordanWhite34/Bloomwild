shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;

uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler3D vapor : filter_linear,repeat_enable;
uniform sampler2D catchment : filter_linear,repeat_disable;
uniform float night;
uniform float dusk;
uniform float cloaking;
uniform float daylight;
uniform float front;
uniform float storm;
uniform vec3 light_axis;
uniform float drift;
uniform float burst;
uniform bool intricate=false;
// x controls the thickness of cold air in hollows. y lowers the lifting
// condensation level as the weather front reaches the mountain.
uniform vec2 pressure;

void vertex(){
    POSITION=vec4(VERTEX.xy,1.,1.);
}
float dither(vec2 p){
    return fract(52.982*fract(dot(p,vec2(.06711,.005837))));
}

// Cold air collects along the drainage network while a second layer
// forms where the prevailing cloud deck rises above an escarpment.
// The atlas stays fixed to the survey. Only the air advects.
vec2 bank(vec3 pos,vec2 travel,float footprint){
    // 201 samples at 16 m, from (-1600, -1792) through (1600, 1408).
    vec4 land=textureLod(catchment,(pos.xz+vec2(1608.,1800.))/3216.,0.);
    vec2 height=pos.y-land.rg*255.+vec2(0.,pressure.y);
    // Taper the last few metres before skipping both volume samples.
    // This keeps the residual continuous when a wisp lifts off a slope.
    vec2 margin=vec2(13.+12.*pressure.x,23.+14.*storm)-abs(height);
    float edge=max(margin.x,margin.y)+footprint;
    if(edge<=0.){return vec2(0.);}
    vec3 coord=vec3(pos.xz+travel,pos.y);
    vec2 base=textureLod(vapor,coord*vec3(.00173,.00189,.00352),0.).rg;
    vec2 core=textureLod(vapor,(coord+vec3(8.7*base.g,-11.2*base.r,base.g*3.7))*
            vec3(.00351,.00341,.00683)+vec3(.00084*travel,.223),0.).rg;
    // Keep the cold banks thin. Ragged edges break first in the lee of
    // a spur. Windward faces can still hold a veil when the valley clears.
    vec2 offset=height-vec2(8.*base.g+6.*core.r-7.,21.*base.r+11.*core.g-16.);
    vec2 width=vec2(3.1+2.3*core.g+5.*pressure.x,3.1+4.9*core.g+5.5*storm);
    // Integrate thin banks across steep rays. Preserve optical depth
    // as the screen-space step grows with distance from the viewer.
    vec2 inv=inversesqrt(width*width+footprint*footprint);
    vec2 fall=offset*inv;
    vec2 lobes=exp2(-fall*fall)*(width*inv);
    float humidity=.53*core.g+.32*base.r+.15*base.g;
    float lift=.414*base.g+.533*core.r+.053*core.g;
    vec2 cloud=smoothstep(vec2(.40,.411)-vec2(.063*pressure.x,.056*storm),
                         vec2(.667,.618)-.061*front,vec2(humidity,lift));
    vec2 mass=lobes*cloud*land.ba*vec2(.79+.486*pressure.x,1.31);
    float total=(mass.x+mass.y)*min(1.,.34*edge);
    if(intricate && total>.014){
        float lace=textureLod(vapor,coord*vec3(.0097,.0083,.0167)+vec3(.0031*travel,base.g*.126),0.).r;
        total*=.466+1.02*lace;
    }
    float top=.514+.70*smoothstep(-7.,9.,offset.y)+.121*base.r;
    float low=.624+.361*smoothstep(-5.,6.,offset.x);
    float lit=mix(low,top,mass.y/max(.0001,mass.x+mass.y));
    return vec2(total,lit);
}

void fragment(){
    // The underwater lens has a separate volume pass in pelagic.gd.
    vec3 origin=CAMERA_POSITION_WORLD;
    if(origin.y<-.018 || cloaking<.005){discard;}
    float raw=textureLod(scene_depth,SCREEN_UV,0.).r;
    vec4 hit=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,max(.000001,raw),1.);
    vec3 endpoint=hit.xyz/hit.w;
    float range_to=length(endpoint);
    if(range_to<=80.){discard;}
    vec3 ray=mat3(INV_VIEW_MATRIX)*(endpoint/range_to);
    if(origin.y+ray.y*80.>199. && ray.y>=0.){discard;}
    float far_limit=min(827.,range_to);
    float dx=intricate?11.27:18.9;
    // Use a narrow, stable per-pixel offset. Clip the final segment to
    // the actual rock face so its contribution varies continuously.
    float offset=.365+.27*dither(FRAGCOORD.xy);
    vec2 travel=vec2(.841,-.382)*drift;
    float span=.087+.261*abs(ray.y);
    float opacity=0.;
    float luminous=.0;
    // Start at 80 m in the faint part of the entrance ramp. Combine the
    // first partial intervals, then return to each tier's normal spacing.
    float start=80.;
    float width=intricate?17.81:21.8;
    float mu=dot(ray,light_axis);
    float lift=pow(max(0.,mu),6.)*(.437-.215*storm);
    for(int i=0;i<47;i++){
        if(start>=far_limit || opacity>.91){break;}
        // Resolve narrow wisps at the first cliffs. Beyond them, grow
        // each interval gradually under a 47-interval ceiling.
        float step_length=min(width+max(.0,start-365.)*.056,far_limit-start);
        width=dx;
        float dist=start+offset*step_length;
        vec3 loc=origin+dist*ray;
        if((loc.y>199. && ray.y>=0.) || (loc.y<-5. && ray.y<0.)){break;}
        if(loc.y<199. && loc.y>-5.){
            vec2 m=bank(loc,travel,step_length*span);
            float soft=smoothstep(65.,166.,dist)*(1.-smoothstep(546.,861.,dist));
            float thickness=soft*m.x*cloaking*.01034*step_length;
            float a=(1.-exp(-thickness))*(1.-opacity);
            luminous+=a*(m.y+lift);
            opacity+=a;
        }
        start+=step_length;
    }
    vec3 light=mix(vec3(.561,.615,.691),vec3(.927,.657,.471),dusk*.886);
    light=mix(light,vec3(.051,.094,.179),night);
    ALBEDO=light*(.861+.211*daylight-.388*storm+burst*.811)*(luminous/max(.0001,opacity));
    ALPHA=clamp(opacity,.0,.954);
}
