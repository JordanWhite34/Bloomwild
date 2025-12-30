// Interpolate the projected solid angle of the major masses instead of
// relying exclusively on screen-space occlusion, which loses the nearer
// leg or snout at the edge of the screen. Both centres and vertex normals
// are in model space after skinning. No work on shadow passes or far LOD.
uniform vec4 occluder[18];
uniform int occluder_count=0;
varying float body_contact;
varying float muscle_tone;

float contact_angle(vec3 point,vec3 direction){
    float coverage=.0;
    for(int i=0;i<occluder_count;i++){
        vec3 ray=occluder[i].xyz-point;
        float radius=occluder[i].w;
        float r2=radius*radius;
        float inv=inversesqrt(dot(ray,ray)+.237*r2+.00001);
        float angle=max(.0,dot(direction,ray)+.357*radius)*inv;
        coverage+=angle*r2*inv*inv;
    }
    return min(.742,coverage/(.936+coverage));
}

// Broad planes follow the same joint crests as Myology.limb and .neck.
// Suppress the accent over the shared fascia where paint has two charts.
float muscle_planes(vec4 neutral,vec4 atlas,float border){
    float u=atlas.x;
    float outer=atlas.z;
    if(neutral.w<1.5){
        float throat=clamp((u-.705)/.09,.0,1.);
        float exposed=4.*throat*(1.-throat);
        float cord=outer-.436*throat+.194;
        float glint=hide_bell((cord+.119)*4.97);
        float groove=hide_bell((cord+.31)*8.11);
        float nape=(.082*glint-.109*groove+.072*hide_bell((cord+.47)*4.13));
        return exposed*nape;
    }
    float facing=atlas.y*(1.-2.*mod(neutral.w,2.));
    bool rear=neutral.w<3.5;
    float line=facing+(rear?.067-3.116*(u-.243):.151+2.93*(u-.26));
    float fan=hide_bell((u-.227)*9.31);
    float crest=hide_bell((line-.238)*2.27);
    float cleft=hide_bell((line+.237)*5.36);
    float lower=hide_bell((u-.492)*8.14);
    float tendon=facing+1.09*(u-.48);
    float edge=hide_bell((tendon-.326)*3.18);
    float notch=hide_bell((tendon+.051)*5.27);
    float volume=(.188*crest-.172*cleft)*fan*border +(.159*edge-.129*notch)*lower;
    float inside=hide_bell((u-.284)*5.92)*(1.-smoothstep(-.89,.016,outer));
    return volume*max(.0,outer)-inside*.109*border;
}
