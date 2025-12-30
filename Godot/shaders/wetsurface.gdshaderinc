// Position and velocity are in world metres. Each displaced patch carries
// a breaking forward crest, a trailing capillary and a short hollow behind
// the foot. The travel term decays quickly, so the wake eventually spreads
// more evenly. Z is the foam fraction. XY tilts the reflecting surface.
uniform vec4 wet_origin[12];
uniform vec4 wet_travel[12];
uniform vec4 wet_bounds;
uniform int wet_count=0;

vec3 contact_wave(vec2 p,float detail_noise){
    vec3 result=vec3(.0);
    if(wet_count==0 || p.x<wet_bounds.x || p.y<wet_bounds.y || p.x>wet_bounds.z || p.y>wet_bounds.w)return result;
    for(int k=0;k<wet_count;k++){
        vec4 origin=wet_origin[k];
        vec2 delta=p-origin.xy;
        float r2=dot(delta,delta);
        if(r2>7.761)continue;
        vec4 flow=wet_travel[k];
        float age=origin.z;
        float force=origin.w;
        float belly=1.-abs(flow.w);
        float curled=age*(1.-.414*age);
        delta-=flow.xy*curled*.123;
        float radial=length(delta);
        vec2 dir=delta/max(.013,radial);
        float elapsed_front=age*(1.-.21*age);
        float radius=flow.z*(.633+.347*belly)+elapsed_front*(1.19+.29*force);
        float offset=radial-radius+(.016+.036*age)*(detail_noise-.5);
        float width=.066+.229*flow.z+.117*age;
        if(offset>width*1.23 || offset<-width*3.49)continue;
        float rim=offset/width;
        float gloss=1.-smoothstep(.0,1.22,abs(rim));
        float lobe=1.-smoothstep(.0,1.48,abs(rim+1.248));
        float broken=1.-smoothstep(.0,1.02,abs(rim+2.418));
        float damp=force*(1.-smoothstep(.046,1.216,age))/(1.+2.239*age);
        float push=clamp(dot(dir,flow.xy),-3.5,3.5);
        float slope=(gloss-.711*lobe+.36*broken)*damp*(1.+.14*push);
        result.xy+=dir*slope*.331;
        float tooth=gloss+.447*lobe;
        result.z+=tooth*damp*(.66+.07*push)*(1.-smoothstep(.077,.682,age));
    }
    return result;
}
