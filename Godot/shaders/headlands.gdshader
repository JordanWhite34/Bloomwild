shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform sampler2D stone : filter_linear_mipmap,repeat_enable;
uniform sampler2D lichen : filter_linear_mipmap,repeat_enable;
varying vec3 p;
varying vec3 up;
varying float height;

void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    up=MODEL_NORMAL_MATRIX*NORMAL;
    height=VERTEX.y;
}

// Match the mineral walls and growth masks in facies.gdshaderinc.
// Two noise taps and two triplanar colours retain the eight-sample
// budget without normal or packed material maps at this range.
vec3 strata(sampler2D source,vec2 yz,vec2 xz,vec2 xy,vec3 w){
    return texture(source,yz).rgb*w.x+texture(source,xz).rgb*w.y+texture(source,xy).rgb*w.z;
}

void fragment(){
    vec3 n=normalize(up);
    vec3 plane=cross(dFdx(p),dFdy(p));
    plane*=inversesqrt(max(1.e-24,dot(plane,plane)));
    n=normalize(n+plane*(dot(n,plane)<.0?-.319:.319));
    vec3 w=n*n;
    w*=w;
    w/=w.x+w.y+w.z;

    float warp=texture(grain,(p.xz*.893+p.y*vec2(.391,-.823)+.5)/256.,-.25).r-.5;
    float stain=texture(grain,(p.xz*4.024+p.y*vec2(2.317,5.169)+warp+.5)/256.,-.25).r-.5;
    vec3 grid=p*vec3(.427,.516,.427)+vec3(.041,-.022,.017)*warp;
    grid.y+=p.x*.061-p.z*.083;
    vec2 a=vec2(grid.z,-grid.y)+.173;
    vec2 b=grid.xz;
    vec2 c=vec2(grid.x,-grid.y)-.347;
    vec3 slab=strata(stone,a,b,c,w);
    vec3 skin=strata(lichen,a*1.317+.467,b*1.317+.196,c*1.317+.142,w);
    float coarse=dot(slab,vec3(.302,.603,.095))-.29;
    float body=dot(skin,vec3(.273,.627,.1));
    float green=UV2.x;
    float wet=clamp(-1.-UV2.y,.0,1.);
    float bank=1.-smoothstep(.027,.279,p.y+.142*stain);
    float habitat=.67*green+.436*stain+.468*warp+.381*n.y-.126*wet;
    habitat+=.68*(skin.g-skin.b)+.26*(body-.394);
    float moss=smoothstep(.553,.941,habitat)*(.571+.429*green)*(1.-.87*bank);
    float crust=smoothstep(.329,.477,body+.058*stain)*smoothstep(.282,.581,habitat);
    float cover=clamp(.371*crust+.79*moss,.0,.951);
    vec3 face=COLOR.rgb*clamp(1.+2.517*coarse+.243*warp,.51,1.53);
    face+=.31*(slab-vec3(.332,.28,.222));
    vec3 growth=skin*mix(vec3(.92,.977,1.024),vec3(.711,.793,.603),moss)*(.78+.31*body);
    face=mix(face,growth,cover);
    float water=max(bank,smoothstep(.167,.951,wet+.14*stain));
    face*=.947-.213*water+.058*moss;
    face*=.843+.157*smoothstep(-.079,.651,height);
    // A small slope in screen space restores edge light on the
    // subpixel quartz seams and the lips of the lichen colonies.
    float relief=mix(coarse,body-.397,cover);
    vec2 ripple=vec2(-dFdx(relief),dFdy(relief));
    NORMAL=normalize(mat3(VIEW_MATRIX)*n+vec3(ripple,.0)*1.247);
    ALBEDO=pow(clamp(face,vec3(.041),vec3(.929)),vec3(2.16));
    ROUGHNESS=.94;
}
