// A flash starts where the water shears. A blade sweeping forward
// leaves a narrow afterglow, widening and breaking apart downstream.
// Wake emitters are interpolated with the visible swimming animation.
// Signed width distinguishes a ray from a small tail-beating fish.
uniform int plankton_count=0;
uniform vec4 plankton_bounds;
uniform vec4 plankton_trace[9];
uniform vec4 plankton_bend[9];

float fin_light(vec2 p,float windrow){
    if(plankton_count<1 || p.x<plankton_bounds.x || p.y<plankton_bounds.y ||
            p.x>plankton_bounds.z || p.y>plankton_bounds.w)return 0.;
    float light=.0;
    for(int i=0;i<plankton_count;i++){
        vec4 trace=plankton_trace[i];
        vec2 v=p-trace.xy;
        float d=dot(v,v);
        if(d>12.96)continue;
        vec4 bend=plankton_bend[i];
        float size=abs(bend.x);
        float along=-dot(v,trace.zw)/size;
        if(along<-.93 || along>3.64)continue;
        float aft=max(.0,along);
        float side=dot(v,vec2(-trace.w,trace.z))/size;
        side+=bend.y*aft*aft*.158;
        side+=(windrow-.5)*(.294+aft*.251);
        float reach=.122+aft*.131;
        float band;
        if(bend.x>.0){
            float flap=bend.z*(1.-smoothstep(.42,1.947,aft));
            float rim=abs(side)-(.712+.163*along+.107*flap);
            band=1.-smoothstep(.021,reach+.128,abs(rim));
            band+=.167*(1.-smoothstep(.0,.927,abs(side)));
        }else{
            float trace_width=reach+.061;
            band=1.-smoothstep(.0,trace_width,abs(side+.12*bend.z));
        }
        float aft_fade=1.-smoothstep(.367,3.49,along);
        light+=band*smoothstep(-.699,.17,along)*aft_fade*bend.w;
    }
    return min(1.39,light);
}

vec3 sea_fire(vec2 p, float dist, float depth, vec2 flow, float lace, float crest,
              float wake, float pressure, float churn, float axial, float froth){
    if(night<.19 || dist>28. || depth<.017)return vec3(0.);
    float fin=fin_light(p,lace);
    float shear=.691*min(1.,pressure)+.373*wake+.224*abs(churn)*(1.-smoothstep(.13,1.742,abs(axial)))*(.53+froth);
    float energy=(fin+shear)*smoothstep(.033,.19,depth);
    if(energy<.004)return vec3(0.);
    // Small patches of dinoflagellates drift in the local current.
    // Sample in metres so their grain shrinks to a haze at a distance.
    vec2 tide=p+vec2(.043*crest,-.037*lace)+.093*flow;
    float ribbon=noise2(tide*vec2(4.741,6.292)+flow*.17);
    float bloom=smoothstep(.198,.829,.557*ribbon+.321*crest+.294*lace);
    float stars=noise2(tide*36.7);
    float ember=smoothstep(.653,.881,stars)*(1.-smoothstep(6.43,16.,dist));
    float grain_front=.166+ember*1.788+.278*smoothstep(.47,.696,stars);
    float flash=grain_front*(.287+.856*bloom)*energy;
    vec3 glow=mix(vec3(.021,.396,.678),vec3(.179,1.14,.917),.292+.584*ember);
    return glow*flash*smoothstep(.206,.972,night)*(1.-smoothstep(14.,28.,dist));
}

