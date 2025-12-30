// Coordinates are in the rest pose. The eye mask uses the canthus of
// this skull, not the edge of the creature's AABB. Tail and ventral
// color follow the curved longitudinal chart, including curled tails.
uniform vec4 mark_detail=vec4(1.,1.,.32,0.);
uniform vec4 mark_zones=vec4(0.);
uniform float mark_flecks=1.;
uniform vec3 eye_station=vec3(0.,0.,1.);

vec3 coat_tint(vec3 base,vec3 burnt,vec3 pale,float t) {
    return mix(base,t<0.?burnt:pale,clamp(abs(t),0.,1.));
}

vec3 coat_regions(vec3 base,vec3 burnt,vec3 p,vec4 chart,float layer,
        bool limb,float micro,float crease,float blotch){
    float irregular=.054*crease+.078*blotch+.023*micro;
    // Lighter regions retain the hue of the animal's underside. Keep
    // a little of the base showing through to preserve relief.
    vec3 pale=max(under_color*.951,base*vec3(1.127,1.105,1.069));
    vec3 deep=burnt*vec3(.794,.791,.879);
    if(layer<1.5){
        float along=chart.x;
        float up=chart.z/max(1.,length(chart.yz));
        float side=abs(chart.y)/max(1.,length(chart.yz));
        float ruff=smoothstep(.589,.712,along+irregular*.312)
            *(1.-smoothstep(.81,.899,along+irregular*.267));
        float shield=1.-smoothstep(-.534,.035,up+irregular*1.62+.063*sin(along*66.));
        float point=1.-smoothstep(.013,.094,abs(along-.671)+.111*side+irregular*.31);
        float gular=shield*max(ruff,point);
        float tip=1.-smoothstep(.039,.095,along+irregular*.284+.009*up);
        float bar=smoothstep(.102,.111,along+irregular*.176)
            *(1.-smoothstep(.118,.137,along+irregular*.221));
        float weight=mark_zones.y*gular*.81+mark_zones.w*(tip*.906+bar*.519);
        if(along>.723){
            vec2 local=(p.zy-eye_station.xy)/max(.06,eye_station.z);
            float path=local.y-.161*local.x+.113*local.x*local.x+irregular;
            float stripe=1.-smoothstep(.049,.159,abs(path)+.043*abs(local.x));
            float liner=(1.-smoothstep(.214,.507,abs(local.x+.046)+irregular))
                *smoothstep(.141,.315,side);
            float brow=1.-smoothstep(.023,.083,abs(path-.134));
            float ink=mark_zones.x*liner*(.923*stripe-.426*brow);
            weight=mix(weight,ink,min(1.,(stripe+brow)*liner*abs(mark_zones.x)*4.));
        }
        base=coat_tint(base,deep,pale,weight);
    }else if(limb){
        float sock=smoothstep(.402,.681,chart.x+irregular+.031*chart.z);
        base=coat_tint(base,deep,pale,.846*mark_zones.z*sock);
    }
    return base;
}

