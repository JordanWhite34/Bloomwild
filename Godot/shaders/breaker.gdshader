shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
// Gravity acts after the leading edge of the broadside passes each
// strip of skin. A slower hanging mist shares the seed of those drops.
uniform float age=0.;
uniform float daylight=1.;
uniform float wind=0.;
uniform bool entry=true;
uniform bool calm=false;
varying float strength;
varying float haze;
varying vec3 dye;
varying float turn;
varying float seed;
void vertex(){
    vec4 s=INSTANCE_CUSTOM;
    float flank=s.y>.5?1.:-1.;
    float span=s.x*2.-1.;
    float land=entry?1.:.622;
    float salt=sin(s.x*17.1733+flank*2.4)*.5+.5;
    float reach=pow(abs(s.y*2.-1.),.73);
    float delay=(entry?.31:.49)*(.5-.5*span)+s.z*s.z*(entry?.414:.296);
    float t=max(.0,age-delay);
    float profile=1.-.497*span*span;
    haze=step(.761,s.w);
    float vx=flank*(1.4+4.783*reach+1.517*salt);
    float vy=(5.41+6.27*(1.-reach)+2.31*salt+2.4*(s.z-.5))*land;
    float vz=1.17+3.18*span+.94*cos(s.z*25.);
    if(calm)vy*=.739;
    vec3 p=vec3(flank*(.45+1.658*profile*reach),.0,span*(entry?4.457:2.681));
    float mist=1.-exp(-t*1.64);
    float slide=mix(t,mist,haze);
    p.xz+=vec2(vx,vz)*land*slide;
    p.y=mix(t*(vy-5.88*t),mist*profile*(1.131+s.z*4.78)*land,haze);
    p.xz+=vec2(-1.11,.56)*wind*t*t;
    p.y*=profile;
    float opacity=smoothstep(.0,.087,t)*(1.-smoothstep(1.12,2.514,t))*smoothstep(.0,.521,p.y);
    p.y-=.08;
    vec4 eye=MODELVIEW_MATRIX*vec4(p,1.);
    vec2 speed=(MODELVIEW_MATRIX*vec4(vx,vy-11.76*t,vz,.0)).xy;
    vec2 dir=normalize(speed+vec2(.00001));
    float size=mix(.047+.149*pow(s.z,1.71),.793+1.937*mist,haze);
    size*=land*(.879+.454*salt);
    vec2 corner=VERTEX.xy;
    vec2 drop=vec2(-dir.y,dir.x)*corner.x*.651+dir*corner.y*(1.+.233*length(speed));
    eye.xy+=size*mix(drop,corner,haze);
    POSITION=PROJECTION_MATRIX*eye;
    strength=opacity*mix(.719,.148,haze)*smoothstep(2.117,5.08,-eye.z);
    dye=mix(vec3(.069,.097,.151),vec3(.729,.783,.812),daylight)*(.721+.44*s.y);
    seed=s.z*128.;
    turn=6.283*s.y;
}
void fragment(){
    vec2 pc=2.*UV-1.;
    float d=dot(pc,pc);
    float w=sin(pc.x*17.+seed)*sin(pc.y*15.+turn)+.5*cos(pc.x*31.-pc.y*43.+turn);
    float feather=clamp(1.-d+.105*w,.0,1.);
    ALBEDO=dye;
    ALPHA=strength*feather*mix(.852+.31*w,feather*feather,haze);
}

