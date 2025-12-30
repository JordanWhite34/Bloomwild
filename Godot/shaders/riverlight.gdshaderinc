uniform sampler2D bank : filter_linear_mipmap,repeat_enable;
uniform sampler2D clearing : filter_linear_mipmap,repeat_enable;
// Sample the same radiance and wind as the world sky. The average slope of
// short wavelets softens the reflection more than the air itself.
vec3 sky_reflection(vec3 d,float blur){
    float height=clamp(d.y,.002,.9999);
    vec2 uv=vec2(.5+atan(d.x,-d.z)/6.283185-bw_clouds.x*.039,.5-asin(height)/3.141593);
    vec3 rainband=textureLod(bank,uv-vec2(.073,0.),blur).rgb;
    vec3 clear=textureLod(clearing,uv-vec2(.059,0.),blur-1.).rgb;
    float value=dot(rainband,vec3(.25,.63,.12));
    float tau=value/(.356+.27*height);
    float tone=clamp(.284*pow(max(.0,tau),3.94),.046,1.946);
    vec3 veil=mix(vec3(tone),rainband*(tone/max(.001,value)),.544);
    veil*=vec3(.911,.98,1.054)*(1.-.43*bw_clouds.z);
    vec3 mist=clear*clear*vec3(.68,.846,.985);
    mist=mix(mist,mist*vec3(1.421,.531,.221)+vec3(.07,.032,.078),dusk);
    vec3 sky=mix(mist,veil*mix(vec3(1.),vec3(1.27,.8,.69),dusk),overcast);
    sky+=vec3(.137,.147,.163)*(1.-smoothstep(.0,.17,height))*(1.-.3*dusk);
    return mix(sky,sky*vec3(.054,.094,.152)+vec3(.0014,.0023,.0089),night);
}


vec2 ripple_field(vec2 t){
    vec2 k=fract(t);
    return texture(grain,(floor(t)+k*k*(3.-2.*k)+.5)/256.,-.312).ra;
}


// Long shallow wind waves carry groups of shorter capillary ripples. Each
// slope comes from a separate angular frequency and dispersion relation.
// The slope field loses its shortest waves first with distance.
vec2 ripple_wind(vec2 p,float time,float near){
    vec2 axis=vec2(.586,.81);
    vec2 span=vec2(axis.y,-axis.x);
    vec2 q=vec2(dot(span,p),dot(axis,p));
    vec2 k=ripple_field(vec2(.743,1.824)*q-vec2(.134,.736)*time)-.5;
    vec2 gust=ripple_field(vec2(.298,.546)*q-vec2(.077,.312)*time)-.5;
    float crest=dot(q,vec2(1.78,17.31))-5.92*time+3.647*k.x;
    float swell=cos(crest)+.193*cos(2.*crest);
    float wave=dot(q,vec2(-5.376,33.67))-8.467*time+5.47*k.y;
    float thin=dot(q,vec2(7.443,58.15))-12.461*time+5.728*k.x+1.144*swell;
    vec2 slope=vec2(.121,1.)*(.051*swell+.024*cos(thin));
    slope+=vec2(-.213,1.)*.037*cos(wave);
    slope+=vec2(.887,.461)*.047*cos(dot(q,vec2(21.77,12.33))-7.193*time+4.75*k.y);
    vec2 cap=ripple_field(q*vec2(4.418,23.716)+vec2(.534,-3.861)*time+1.74*k)-.5;
    vec2 grainlet=ripple_field(q*vec2(13.67,53.214)+vec2(.534,-7.68)*time+1.1*cap)-.5;
    slope+=cap*vec2(.041,.108)+grainlet*vec2(.043,.083);
    slope*=.623+.531*gust.x+.436*gust.y;
    return (span*slope.x+axis*slope.y)*near;
}

// Broken rings from the latest shower. Adjacent cells carry independent
// timings. Expire before a ring reaches the border of its cell.
vec2 rain_marks(vec2 p,float time){
    float beat=time*1.742;
    vec2 cell=floor(p);
    vec2 pos=fract(p);
    vec4 rnd=textureLod(grain,(cell+.5)/256.,.0);
    vec2 q=pos-.381-rnd.xy*.238;
    float dist=length(q);
    float age=fract(beat+rnd.z);
    float limit=.372*age;
    float r=dist-limit;
    float phase=(.5+.5*cos(13.591*rnd.w+floor(beat+rnd.z)*5.321));
    float ring=smoothstep(.0,.184,age)*(1.-smoothstep(.271,.998,age));
    ring*=1.-smoothstep(.0,.063,abs(r));
    return .146*ring*cos(117.*r)*phase*q/max(dist,.003);
}
