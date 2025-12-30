// Mineral bed, thin lichen and water film shared by the free-standing
// blocks and the stream ledges. All chart coordinates are in world metres.
// The wetness and shelter masks describe the world before the rain begins.
vec3 bw_facet_map(sampler2D data,vec2 yz,vec2 xz,vec2 xy,vec3 w){
    return texture(data,yz).rgb*w.x+texture(data,xz).rgb*w.y+texture(data,xy).rgb*w.z;
}
vec3 bw_facet_normal(sampler2D data,vec2 yz,vec2 xz,vec2 xy,vec3 w,vec2 midpoint){
    // Rotate the three normal samples from tangent to object space *before*
    // blending. Positive normal Y points up each photograph (decreasing V).
    vec2 a=(texture(data,yz).rg-midpoint)*w.x;
    vec2 b=(texture(data,xz).rg-midpoint)*w.y;
    vec2 c=(texture(data,xy).rg-midpoint)*w.z;
    return vec3(c.x+b.x,c.y+a.y,a.x-b.y);
}
float bw_vein(sampler2D data,vec2 uv){
    return texture(data,(uv+.5)/256.,-.25).r-.5;
}
void bw_rock(vec3 coordinate,vec3 n,vec3 mineral_rgb,float damp,float green,float tooth,float seed,
             bool rich,float close,float rain_amount,out vec3 base,out vec3 normal,
             out float rough,out float spec,out float contact){
    vec3 face=cross(dFdx(coordinate),dFdy(coordinate));
    face*=inversesqrt(max(1.e-24,dot(face,face)));
    face*=dot(n,face)<.0?-1.:1.;
    n=normalize(mix(n,face,.10+.204*tooth));
    vec3 w=pow(abs(n),vec3(4.));
    w/=max(.0001,w.x+w.y+w.z);

    float whirl=bw_vein(grain,coordinate.xz*.893+coordinate.y*vec2(.391,-.823));
    float beds=bw_vein(grain,vec2(1.81*coordinate.x-1.44*coordinate.z,coordinate.x+.76*coordinate.z+coordinate.y*7.81)+.84*whirl);
    float stain=bw_vein(grain,coordinate.xz*4.024+coordinate.y*vec2(2.317,5.169)+whirl);
    float pores=bw_vein(grain,coordinate.xz*54.74+coordinate.y*vec2(-51.38,29.79));
    float beach=1.-smoothstep(.027,.279,coordinate.y+.142*stain);
    // One domain warp per cliff, not per triangle. Faults run through
    // groups of individual blocks. Pollen and lichen run across the faults.
    vec3 grain_uv=coordinate*vec3(.427,.516,.427)+vec3(.041,-.022,.017)*whirl;
    grain_uv.y+=coordinate.x*.061-coordinate.z*.083;
    vec2 a=vec2(grain_uv.z,-grain_uv.y)+.173;
    vec2 b=grain_uv.xz;
    vec2 c=vec2(grain_uv.x,-grain_uv.y)-.347;
    vec2 d=a*1.317+.467;
    vec2 e=b*1.317+.196;
    vec2 f=c*1.317+.142;
    vec3 stone=bw_facet_map(strata_diff,a,b,c,w);
    vec3 skin=bw_facet_map(lichen_diff,d,e,f,w);
    float coarse=dot(stone,vec3(.302,.603,.095))-.29;
    float furrow=1.-smoothstep(-.128,-.036,coarse);
    // A thin warm mica seam is visible through the darker wet stone.
    float split=abs(whirl+stain*.288+beds*.118-.147);
    float mica=(1.-smoothstep(.004,.017,split))*smoothstep(-.07,.141,coarse+.36*pores)*close;
    vec3 mass=mineral_rgb*clamp(1.+2.517*coarse+.187*beds+.243*whirl+.116*pores,.51,1.53);
    mass+=.31*(stone-vec3(.332,.280,.222))+.016*vec3(1.1,.873,.68)*beds;
    mass+=vec3(.087,.079,.067)*(mica+.48*smoothstep(.073,.317,coarse));
    // Silvery crusts on the windward surface and ochre lichen colonies
    // among the protected cushions, especially around the water line.
    float body=dot(skin,vec3(.273,.627,.1));
    float patch=.67*green+.436*stain+.468*whirl+.381*n.y-.126*damp+.22*pores;
    patch+=.68*(skin.g-skin.b)+.26*(body-.394);
    float moss=smoothstep(.553,.941,patch)*(.571+.429*green)*(1.-.87*beach);
    float plate=smoothstep(.329,.477,body+.114*pores+.058*stain)*smoothstep(.282,.581,patch);
    float crust=clamp(.371*plate+.79*moss,.0,.951);
    vec3 patina=skin*mix(vec3(.92,.977,1.024),vec3(.711,.793,.603),moss);
    patina*=.78+.31*body+.281*pores+.127*seed;
    mass=mix(mass,patina,crust);
    // Darken the retained water, then restore the specular response of
    // smooth wet stone. Crusts are more porous and scatter the highlight.
    float water=smoothstep(.167,.951,damp+.483*rain_amount+.14*stain+.11*pores+.114*furrow);
    water=max(water,beach);
    float slick=water*(1.-.818*crust);
    mass*=.93-.237*water+.052*moss;
    vec3 micro=vec3(.0);
    vec2 arm=vec2(.917,.92);
    if(rich && close>.005){
        vec3 stone_normal=bw_facet_normal(strata_normal,a,b,c,w,vec2(.505,.503));
        vec3 skin_normal=bw_facet_normal(lichen_normal,d,e,f,w,vec2(.522,.52));
        micro=mix(stone_normal,skin_normal,crust);
        micro-=n*dot(micro,n);
        vec2 rock_arm=bw_facet_map(strata_arm,a,b,c,w).rg;
        vec2 moss_arm=bw_facet_map(lichen_arm,d,e,f,w).rg;
        arm=mix(rock_arm,moss_arm,crust);
    }
    normal=normalize(n+micro*close*(1.627-.411*water+.281*crust));
    base=clamp(mass,vec3(.041),vec3(.929));
    rough=clamp(.31+.504*arm.g-.416*slick-.076*rain_amount+.104*moss+.068*furrow,
                rich?.216:.359,.94);
    spec=(.181+.256*slick+.029*rain_amount)*(rich?.976:.827);
    contact=clamp((.367+.646*arm.r)*(1.-.224*furrow-.073*stain),.38,1.);
}
