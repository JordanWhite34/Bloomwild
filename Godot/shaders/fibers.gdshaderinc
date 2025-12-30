// Winter-grown locks. The root stays pinned to the skinned surface. Length
// along the lock is radial, so the paint atlas can use the original angle.
void groom_motion(inout vec3 p, inout vec3 n, vec4 rest, vec4 atlas,
                  vec2 lock, float water, float time, float exposed) {
    float t=clamp(length(atlas.yz)-1.,0.,1.);
    float tip=t*t;
    float spread=(atlas.w-.4)*9.6153846;
    float guard=smoothstep(.046,.245,lock.x);
    float patch=dot(rest.xyz,vec3(3.28,3.83,-2.14))+1.61*atlas.x;
    float wind=sin(patch+2.79*time)*.091+sin(1.72*patch+5.38*time)*.026;
    float sway=(.21+.79*exposed)*(.21+.79*guard)*wind;
    float ripple=sin(patch*4.17+6.2*time+2.6*lock.y);
    vec3 lateral=normalize(vec3(1.,.024,.005)+vec3(0.,.735*abs(n.x),-.163*n.x));
    vec3 flutter=lateral*sway+vec3(0.,.011*ripple,.516*sway);
    vec3 weighted=-.167*n-vec3(0.,.151,.01)+vec3(-.003*spread,.0,.014*ripple);
    // Guard hairs droop and gather together when saturated.
    float soak=water*(.729+.261*lock.y);
    p+=tip*lock.x*mix(flutter,weighted,soak);
    n=normalize(n+t*mix(flutter*.81,vec3(.0,.134,.0),soak));
}

// Two scales of pigment along a guard hair. Fade them independently
// under minification to avoid temporal grain in distant silhouettes.
vec3 groom_strands(vec4 atlas, vec2 lock, float water) {
    float t=clamp(length(atlas.yz)-1.,0.,1.);
    float phase=(atlas.w-.4)*116.+6.27*lock.y;
    float curl=.91*sin(2.63*t+1.678*lock.y);
    float bundle=phase*.529+curl+.981*t;
    float strand=phase*1.819+curl+.78*t+.32*sin(bundle);
    float rise=cos(bundle)*(1.-smoothstep(1.,4.21,fwidth(bundle)));
    float fiber=cos(strand)*(1.-smoothstep(.93,4.12,fwidth(strand)));
    float flake=.139*rise+.201*fiber;
    float pigment=.946+.092*t+.113*lock.y+flake*(1.+water*.37);
    float glint=smoothstep(.758,1.,fiber*.756+rise*.271)*(.73+.27*t);
    return vec3(pigment,flake*.568,glint);
}

// A dark cape and a sloping flank band. The guard hairs and undercoat
// use the same rest coordinates. Place the gradient before hand paint.
vec3 sable_cape(vec3 coat, vec3 accent, vec3 underside, float along,
                float side, float up, float layer, float elevation,
                float grain, float blotch, float micro) {
    float streak=.036*blotch+.016*grain+.014*micro;
    float torso=1.-step(1.5,layer);
    float stripe=up-.067-.224*sin(3.42*along-.437)-.174*along+streak;
    float edge=abs(stripe+.041*side*side);
    float chest=1.-smoothstep(.981,1.368,along);
    float locus=(1.-smoothstep(.061,.31,edge))*
               smoothstep(.218,.698,side)*smoothstep(-1.49,-.803,along)*chest*torso;
    float beard=(1.-smoothstep(-.881,-.341,up))*smoothstep(.731,1.145,along)*torso;
    float eyebrow=(1.-smoothstep(.127,.423,abs(up-.416+streak)))*
                  smoothstep(1.087,1.316,along)*smoothstep(.293,.776,side)*torso;
    float mask=(.57+.191*smoothstep(.143,.516,up))*(.813+.234*abs(grain));
    if(layer>1.5) mask*=1.-.48*smoothstep(-.56,.01,elevation);
    vec3 tipped=coat*vec3(.588,.558,.603)+vec3(.012,.011,.009);
    vec3 pale=mix(accent,underside,.277);
    vec3 c=mix(coat,tipped,clamp(mask,0.,1.));
    c=mix(c,pale*.814,.786*locus);
    c=mix(c,underside,.471*beard+.489*eyebrow);
    return c*(1.026+.177*grain+.148*blotch+.089*micro);
}
