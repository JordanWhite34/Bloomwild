// The bank keeps the cast of a four-toed forepad. Work in surveyed
// metres. A stain inside the cast and the ridge outside it share a field.
uniform vec3 crossing_trace=vec3(0.);
vec4 cast_in_silt(vec2 pos,float noise,float coarse){
    vec2 d=pos-crossing_trace.xy;
    vec2 q=vec2(.774*d.x-.633*d.y,.633*d.x+.774*d.y);
    vec2 pad=(q+vec2(.018,.277))*vec2(.859,1.076);
    float pad_area=length(pad)-.605+.081*cos(5.16*pad.x)*cos(3.673*pad.y);
    float dent=pad_area;
    float toe=.0;
    for(int i=0;i<4;i++){
        float lateral=float(i)-1.5;
        vec2 at=vec2(lateral*.396,.712-.119*lateral*lateral);
        vec2 v=q-at;
        float tilt=.24*lateral;
        v=mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*v;
        float cavity=length(vec2(v.x,v.y*.493))-.155;
        float scrape=length(vec2((v.x+.019)*2.83,(v.y-.345)*.553))-.132;
        toe+=1.-smoothstep(.0,.082,scrape);
        dent=min(dent,min(cavity,scrape));
    }
    dent+=.019*noise+.034*coarse;
    float pool=(1.-smoothstep(-.047,.021,dent))*(.763+.237*smoothstep(-.733,-.122,dent));
    float rim=exp(-197.*(dent-.068)*(dent-.068))*(.723+.214*coarse+.33*noise);
    float height=.071*rim-.046*pool-.028*toe;
    return vec4(height,pool,rim,toe);
}
