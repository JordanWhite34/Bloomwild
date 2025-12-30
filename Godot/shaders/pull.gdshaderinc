// Immediate local feedback while pulling the skin. The rig is regenerated
// from ordinary measurements when a drag finishes. Nothing in this pass
// is part of the stored design or applied when the animal is in the wild.
uniform int pulling=0;
uniform vec3 pull_at;
uniform vec3 pull_radius;
uniform vec3 pull_stretch;
uniform vec3 pull_shift;
uniform float pull_side;
void fitting_preview(inout vec3 point,inout vec3 normal,vec3 rest){
    vec3 q=rest-pull_at;
    float direction=1.;
    if(pull_side!=0.){
        q.x=abs(rest.x)-abs(pull_at.x);
        direction=sign(rest.x);
    }
    vec3 d=q/max(pull_radius,vec3(.027));
    float falloff=dot(d,d);
    float c=exp(-1.43*falloff);
    if(pulling==2)c=1.-smoothstep(.247,1.619,falloff);
    if(pulling==3)c=1.-smoothstep(.1,1.175,falloff);
    if(pulling==4)c=smoothstep(-pull_radius.z,-.091,q.z);
    if(pulling==5)c=1.-smoothstep(.0,pull_radius.z,q.z);
    vec3 size=clamp(pull_stretch,vec3(-.728),vec3(1.338));
    vec3 shift=pull_shift+size*q;
    shift.x*=direction;
    point+=c*shift;
    normal=normalize(normal/max(vec3(.24),1.+size*c));
}
