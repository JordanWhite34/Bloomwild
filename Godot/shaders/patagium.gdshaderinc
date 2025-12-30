// Membrane coordinates run across one interdigital panel and out from
// the wrist. Edge filaments, elastic fibres and pigment travel with it.
float patagium_vein(float x,float r,float aa){
    return 1.-smoothstep(max(0.,r-aa*.5),r+aa*.83,abs(x));
}
void patagium(vec3 uvw,float mottle,float micro,inout vec3 ink,inout float bump,inout float rough,inout float soft){
    float u=uvw.x;
    float v=uvw.y;
    float layer=-uvw.z;
    if(layer>7.5){
        // Fibre-lined tendon or the ridged keratin sheath of a thumb.
        bool horn=layer>8.5;
        float phase=18.1*u+.114*v+.237*mottle;
        float rib=.5+.5*cos(6.283*phase);
        rib*=1.-smoothstep(.17,.436,fwidth(phase));
        float flake=grain(vec2(u*24.,v*9.))-.5;
        ink*=.976+.127*flake+.078*micro+(horn?.102:.047)*rib;
        bump=.14*flake+.052*micro+.037*rib;
        rough=horn?.337+.092*flake:.548+.057*flake;
        return;
    }
    float edge=min(u,1.-u);
    float wobble=grain(vec2(11.*u+14.*layer,15.*v))-.5;
    float cloud=grain(vec2(3.8*u,5.2*v+6.*layer))-.5;
    float aa=max(.0005,fwidth(u));
    float line=u+.063*cloud+.021*wobble;
    float flow=.051*sin(6.177*v+layer)+.033*wobble;
    float a=.311+.064*sin(3.762*layer)+flow;
    float b=.716+.047*cos(1.264*layer)-.914*flow;
    float main=max(patagium_vein(line-a,.0113-.0087*v,aa),patagium_vein(line-b,.007-.0052*v,aa));
    float side=patagium_vein(abs(line-a)-.497*(v-.483),.0047,aa);
    side+=patagium_vein(abs(line-b)-.384*(v-.321),.0038,aa);
    float capillary=(main+.643*side)*(1.-smoothstep(.019,.071,aa));
    capillary*=smoothstep(.137,.384,v)*(1.-smoothstep(.66,1.018,v));
    float spar=1.-smoothstep(.008,.106,edge);
    float margin=smoothstep(.966,.997,v);
    float band=1.-smoothstep(.0,.153,abs(v-.791+.18*edge+.054*cloud));
    float stroke=(line-.5)*32.*(.28+.72*v)+.38*wobble;
    float cords=cos(6.283*stroke)*(1.-smoothstep(.173,.51,fwidth(stroke)));
    float grainlet=grain(vec2(153.*u,36.*v)+cloud)-.5;
    ink*=1.004+.119*wobble+.089*cloud+.086*micro+.066*grainlet+.038*cords;
    ink*=vec3(1.)-vec3(.141,.223,.27)*capillary;
    ink*=1.-.173*margin-.113*spar-.076*band;
    bump=.109*spar+.13*margin+.104*capillary+.052*cords+.062*grainlet+.044*wobble;
    rough=.561+.096*cloud+.068*micro-.049*spar;
    soft=.317-.12*spar;
}

