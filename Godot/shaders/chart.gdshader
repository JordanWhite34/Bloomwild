shader_type canvas_item;
render_mode unshaded;
uniform vec2 center=vec2(.5);
uniform vec2 span=vec2(1.0);
uniform float meters_across=400.;
uniform sampler2D relief : filter_linear,repeat_disable;

float ruling(vec2 p){
    vec2 d=abs(fract(p+.5)-.5)/max(fwidth(p),vec2(.00001));
    return 1.-smoothstep(.0,.884,min(d.x,d.y));
}

float fleck(vec2 p){
    vec3 j=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    j+=dot(j,j.yzx+33.33);
    return fract((j.x+j.y)*j.z)-.5;
}

float ink_line(float v,float w,float px){
    float d=abs(fract(v+.5)-.5)/max(.00001,px);
    return (1.-smoothstep(w-.47,w+.47,d))*(1.-smoothstep(.142,.371,px));
}

// Five-metre index contours, metre contours, and local engraving all use
// the actual playable surface. The plate is cell-centred. Elevations are
// corner samples so both outer soundings sit on the map perimeter.
vec3 survey(vec3 base,vec2 uv,vec2 p,float px){
    vec2 count=vec2(textureSize(relief,0));
    vec2 slot=(uv*(count-1.)+.5)/count;
    vec2 unit=1./count;
    float h=textureLod(relief,slot,0.).r;
    float n=textureLod(relief,slot-vec2(0.,unit.y),0.).r;
    float e=textureLod(relief,slot+vec2(unit.x,0.),0.).r;
    float s=textureLod(relief,slot+vec2(0.,unit.y),0.).r;
    float w=textureLod(relief,slot-vec2(unit.x,0.),0.).r;
    float cell=meters_across/(count.x-1.);
    vec2 slope=.5*vec2(e-w,s-n)/cell;
    vec3 normal=normalize(vec3(-slope,1.));
    float light=dot(normal,vec3(-.473,-.544,.694));
    float ridge=clamp((h-.25*(n+e+s+w))/cell,-.7,.7);
    float grit=fleck(floor(p*15.731));
    float fiber=fleck(floor(p*vec2(4.1,9.31)+103.));
    float wash=sin(p.y*2.617+sin(p.x*1.731)+.653*sin(p.y*1.133));
    float grain=.063*grit+.031*fiber+.009*wash;
    float key=h+.009*wash+.011*fiber+.013*grit;
    float grad=max(.009,length(vec2(dFdx(h),dFdy(h))));
    float major=ink_line(.2*key,.864,.2*grad);
    float minor=ink_line(key,.522,grad)*smoothstep(.021,.114,length(slope));
    float crest=ink_line((key-grad*1.16)*.2,.537,.2*grad);
    float hatch=.847*p.x-.568*p.y+.417*h+.084*wash+.163*fiber;
    float pen=ink_line(hatch,.637,fwidth(hatch));
    float cross=ink_line(.782*p.x+.624*p.y+.137*wash,.561,px);
    vec3 lead=vec3(.104,.174,.156);
    vec3 paper=vec3(1.,.906,.729);
    vec3 land=base*(.779+.357*light+.26*ridge);
    land=mix(land,lead,.301*pen*(1.-smoothstep(.188,.623,light))+.22*cross*(1.-smoothstep(.094,.429,light)));
    land=mix(land,paper,.16*crest+.132*smoothstep(.847,1.,light));
    land=mix(land,lead,.336*major+.168*minor*(1.-major));
    // Add sounding lines and an etched shore without disturbing the blue
    // and green pigments of the overview sheet.
    float depth=max(.0,-h);
    vec3 azure=mix(vec3(.276,.584,.567),vec3(.068,.198,.224),smoothstep(.021,3.61,depth));
    vec3 sea=mix(base,azure,.744);
    float tide=ink_line(1.37*key,.657,1.37*grad);
    float wake=ink_line(p.y*1.42+.087*wash+.187*sin(.799*p.x),.628,px*1.42);
    sea=mix(sea,vec3(.738,.868,.757),.26*tide+.141*wake*smoothstep(.027,.454,grit));
    float coast=key/grad;
    vec3 c=mix(sea,land,smoothstep(-.79,.68,coast));
    c=mix(c,paper,.713*(1.-smoothstep(.131,2.13,abs(coast-1.73))));
    c=mix(c,lead,.811*(1.-smoothstep(.145,1.48,abs(coast))));
    return c+grain;
}

void fragment(){
    vec2 uv=center+(UV-.5)*span;
    vec2 trim=max(-uv,max(uv-1.,vec2(0.)));
    float dist=length(trim);
    // Reflect a narrow band of deep sea at the border, then tint deeper water.
    vec2 deep=abs(mod(uv,2.)-1.);
    vec2 extent=abs(round(uv)-uv);
    vec2 cut=mod(extent,vec2(.032));
    vec2 water=mix(.016-abs(cut-.016),.984+abs(cut-.016),step(.5,deep));
    vec2 at=mix(uv,water,step(.00001,trim));
    vec3 c=texture(TEXTURE,at).rgb;
    vec2 p=(uv-.5)*meters_across;
    float px=length(dFdy(p));
    float close=1.-smoothstep(.111,.343,px);
    if(close>.0001){
        vec3 source=textureLod(TEXTURE,at,.62).rgb;
        vec3 detail=survey(source,at,p,px);
        c=mix(c,detail,close*(1.-smoothstep(.0,.02,dist)));
    }
    c=mix(c,vec3(.033,.088,.108),.816*smoothstep(0.,.2,dist));
    float fine=1.-smoothstep(.062,.22,px);
    float medium=1.-smoothstep(.247,.88,px);
    float ink=max(ruling((uv-.5)*8.),max(.828*medium*ruling(p*.02),.619*fine*ruling(p*.1)));
    c=mix(c,vec3(.75,.87,.81),ink*.106);
    float edge=smoothstep(.351,.713,length(UV-.5));
    c*=1.-edge*.373;
    COLOR=vec4(c,1.);
}
