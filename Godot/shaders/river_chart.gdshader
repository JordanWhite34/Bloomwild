shader_type canvas_item;
render_mode unshaded;
uniform vec2 extent;
uniform bool cataract=false;

// The paper map uses a pale etched shoreline, turquoise wash, and hatches.
void fragment(){
    vec2 flow=texture(TEXTURE,UV).rg;
    float d=1.43-flow.r*(255./42.);
    vec2 p=UV*extent;
    float pixel=length(dFdy(p));
    float close=1.-smoothstep(.1,.61,pixel);
    float ragged=.061*sin(4.67*p.x+1.321*p.y)+.048*sin(6.381*p.y-3.91*p.x);
    d+=close*ragged;
    float aa=clamp(pixel*.714,.033,.893);
    float trim=.083+.137*min(.96,pixel);
    float band=1.-smoothstep(trim*1.71-aa,trim*1.71+aa,d);
    float shell=1.-smoothstep(.18*trim-aa,.18*trim+aa,d);
    float liquid=1.-smoothstep(-1.18*trim-aa,-1.18*trim+aa,d);
    vec3 outline=vec3(.096,.18,.18);
    vec3 shore=vec3(.947,.868,.681);
    vec3 water=mix(vec3(.153,.386,.412),vec3(.318,.603,.592),
        1.-smoothstep(.147,1.76,-d));
    float grit=fract(sin(dot(floor(p*7.),vec2(32.538,71.19)))*721.93)-.5;
    float marks=sin(p.y*8.38+1.36*sin(p.x*2.75)+ragged);
    float hatching=smoothstep(.3,.71,sin(p.x*3.67+p.y*4.19));
    float ripple=1.-smoothstep(.034,.118,abs(d+1.247+.21*ragged));
    water+=close*(.044*grit+.077*ripple+.116*hatching*smoothstep(.81,.98,marks));
    if(cataract){
        // Interrupted threads and short ledge marks in pale glacial ink.
        float cascade=.41*marks+.32*sin(7.35*d+3.64*p.x)+.227*cos(p.y*2.76+p.x*.72);
        float spout=smoothstep(-.591,.874,cascade+.18*grit);
        water=mix(water,vec3(.891,.977,.948),.137+.408*spout*close);
    }
    vec3 face=mix(outline,shore,shell*.896);
    vec3 c=mix(face,water,liquid);
    float fade=smoothstep(.007,.14,flow.r)*(1.-smoothstep(.021,.976,flow.g));
    COLOR=vec4(c,band*fade*(1.-smoothstep(1.63,3.71,pixel))*.962);
}
