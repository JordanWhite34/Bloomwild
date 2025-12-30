// Reflected banks on the surveyed island. x stores a companded height,
// y tree cover, z upwind exposure, w the square root of distance to land.
uniform sampler2D shoreline : filter_linear_mipmap,repeat_disable;
uniform sampler2D wave_bands : filter_linear_mipmap_anisotropic,repeat_enable;
vec2 coast_uv(vec2 p) {
    return (p+vec2(1600.,1792.))/3200.;
}

vec2 wind_slope(vec2 p, float t, float fetch, float strength, float weather) {
    vec2 axis=vec2(.638,.77);
    mat2 wind=mat2(vec2(axis.y,-axis.x),axis);
    vec2 q=p*wind;
    vec2 drift=t*vec2(.251,2.797);
    vec2 swell=texture(wave_bands,(q-drift)/72.).xy-.5;
    vec2 rip=texture(wave_bands,(q-t*vec2(-.129,1.403))/72.).zw-.5;
    // Counter swell comes in obliquely at half wavelength, without
    // drawing out narrow reflections in the main wind direction.
    mat2 bend=mat2(vec2(.827,.562),vec2(-.562,.827));
    vec4 shear=texture(wave_bands,((q*bend)-t*vec2(.166,1.123))/31.7)-.5;
    float windage=.41+.59*fetch;
    vec2 v=swell*vec2(.091,.162)+rip*vec2(.109,.184);
    v+=bend*(shear.xy*vec2(.067,.094)+shear.zw*vec2(.112,.158));
    return wind*v*(.71+.39*strength+.37*weather)*windage;
}


// Look up the silhouettes of far-side trees, bluffs and headlands missed
// by a screen-space ray. Lookups widen gradually along the projected ray.
vec2 skyline(vec2 p, vec3 d, float reach, float roughness, float shore) {
    float along=length(d.xz);
    if (along<.24 || d.y>.824) return vec2(0.);
    float pitch=d.y/max(.01,along);
    vec2 dir=d.xz/max(.01,along);
    float a=max(2.1,reach-2.);
    float step_len=max(4.7, .073*a);
    float cover=.0;
    float wood=.0;
    for(int i=0;i<12;i++){
        vec2 uv=coast_uv(p+dir*a);
        if (any(lessThan(uv,vec2(.0))) || any(greaterThan(uv,vec2(1.))))break;
        float lod=clamp(log2(.008*a+.48)+roughness,.0,2.93);
        vec2 h=textureLod(shoreline,uv,lod).rg;
        float above=h.r*h.r*384./a-pitch;
        float crossing=smoothstep(-.045,.067,above)*smoothstep(.015,.148,h.r);
        crossing*=1.-smoothstep(73.,397.,a);
        wood+=h.g*crossing*(1.-cover);
        cover+=crossing*(1.-cover);
        if(cover>.977 || a>404.)break;
        a+=step_len;
        step_len*=1.322;
    }
    return vec2(cover,wood)*shore*(1.-smoothstep(.487,.792,d.y));
}

