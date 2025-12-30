// Wrinkles adhere to the sculpt's neutral coordinates. Project in three
// planes using a normal estimated before skeletal deformation. Its use is
// restricted to material blending so an animated leg never slides through
// the texture. The atlas stores folds, pores, keratin and pigment.
global uniform vec4 bw_climate;
uniform sampler2D dermis : filter_linear_mipmap_anisotropic,repeat_enable;
vec4 grain_on_skin(vec3 p,vec3 axis,float bias){
    vec3 weight=axis*axis;
    weight=weight*weight+.003;
    weight/=weight.x+weight.y+weight.z;
    vec4 neck=texture(dermis,vec2(p.y-.181*p.z,p.z)+.363,bias);
    vec4 cheek=texture(dermis,vec2(p.y+.117*p.x,p.x),bias);
    vec4 brow=texture(dermis,vec2(p.x+.316*p.z,p.z)-.126,bias);
    return neck*weight.x+cheek*weight.z+brow*weight.y;
}
vec3 furrow_axis(vec3 p){
    vec3 guide=cross(dFdx(p),dFdy(p));
    return guide*inversesqrt(dot(guide,guide)+1.e-24);
}
float variegated(vec3 p,float bias){
    return texture(dermis,vec2(.931*p.x+.354*p.z,p.y-.453*p.z),bias).a;
}
vec3 patina(vec3 c,float shadow,float copper,float fleck){
    vec3 warm=vec3(.593,.426,.299);
    // Local pigment follows the underlying coat, including hand-painted
    // black and white patches. Neutral colours accept more of the ochre.
    float luma=dot(c,vec3(.255,.643,.102));
    float mute=1.-smoothstep(.076,.411,length(c-luma));
    c*=1.-.334*shadow;
    c=mix(c,warm*(.584+1.021*luma),copper*(.31+.4*mute));
    return mix(c,vec3(.827,.743,.607)*(.533+.991*luma),fleck*(.163+.49*mute));
}
