// Tissue in the growth chart follows each blade through its own deformation.
// STARFALL REEF  |  CUSTOM0 is sRGB ink, CUSTOM1 is u / tissue / flex / v,
// CUSTOM2.x is the intensity of the animal's light or the rock growth mask.
uniform sampler2D tissue : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 lens;
uniform vec3 sunlight=vec3(.6,.71,.32);
uniform float phase=.0;
uniform float night=.0;
uniform float motion=1.;
uniform vec2 reach=vec2(.941,1.);
instance uniform vec4 tier=vec4(12.,44.,1.,.0);
varying vec4 bed_ink;
varying vec4 field;
varying vec3 marine;
varying vec2 chart;
varying vec3 at;
varying vec3 surface;

// The near and far models share a stable root and a short transition.
// Reserve the centre of the lens when crossing a curtain of plants.
void vertex(){
    vec3 root=MODEL_MATRIX[3].xyz;
    vec3 position=VERTEX;
    vec3 p=position;
    float scale=length(MODEL_MATRIX[1].xyz);
    vec3 n=NORMAL;
    vec3 ink=CUSTOM0.rgb;
    vec4 data=CUSTOM1;
    float glow=CUSTOM2.x;
    float d=length(root.xz-lens.xz);
    float start=tier.x*reach.x;
    float end=tier.y*reach.y;
    float width=min(1.19,start*.073);
    float turn=smoothstep(start-width,start+width,d);
    float wash=smoothstep(end*.814,end,d);
    field=vec4(turn,wash,tier.z,data.y);
    float seed=sin(13.528*root.x+3.612*root.z);
    float heat=cos(.087*root.x-.143*root.z+1.735*seed);
    bed_ink=vec4(ink*vec3(1.+.131*heat+.083*seed,1.+.052*seed-.044*heat,
                         1.-.137*heat+.083*seed),glow);
    float inv=p.y-root.y;
    float floor_shade=smoothstep(-.011,.311,inv/max(.01,scale));
    marine=vec3(.587+.413*floor_shade,seed,heat);
    // The stipes move with the surge below the breaking swell. Shorter
    // waves travel along their ribs. The holdfast remains stationary.
    if(data.z>.00001){
        float displacement=data.z*scale*motion;
        float a=sin(39.*phase+dot(p.xz,vec2(.274,.118))-.713*p.y);
        float b=cos(24.*phase-dot(p.xz,vec2(.173,-.323))-.633*p.y);
        float c=sin(85.*phase+dot(position,vec3(3.41,-2.26,3.817))-.767*seed);
        vec2 stream=vec2(.285+.564*a+.176*b,.071+.577*b-.169*a);
        p.xz+=displacement*(stream+vec2(.066,-.127)*c);
        p.y-=displacement*(.093*dot(stream,stream)+.022*c);
    }
    // A plant that would fill the entire view bows beneath the lens.
    // Use its common holdfast instead of the distance of each fragment.
    // The resulting silhouettes stay intact in photos and shadow passes.
    if(tier.w>.5){
        vec3 offset=p-lens;
        float near=1.-smoothstep(.143,1.453,dot(offset,offset));
        float bend=near*smoothstep(.0,.631,inv);
        p.xz+=normalize(offset.xz+vec2(.003,.001))*bend*.273;
        p.y-=.142*bend;
        float compress=wash;
        if(tier.w>1.5){
            float zone=min(2.49,1.657+.63*scale);
            float flatten=1.-smoothstep(.917,zone,d);
            float contact=1.-smoothstep(.593,1.944,length(offset));
            compress=max(compress,max(flatten,.512*contact));
            p.xz=mix(p.xz,root.xz,.416*flatten);
        }
        p.y-=compress*max(.0,p.y-root.y+.251);
    }
    at=p;
    VERTEX=p;
    surface=n;
    float slot=data.y>11.5?4.:min(data.y,7.);
    vec2 index=vec2(mod(slot,4.),floor(slot*.25));
    chart=index*vec2(.25,.5)+(vec2(8.)+vec2(data.x,data.w)*vec2(240.,496.))/1024.;
}

bool missing(vec2 fragment){
    if(field.y>=.999)return true;
    float fade=field.x;
    // Neither model uses a transparent pass. Complementary screens on
    // both forms keep the join short and avoid a bright doubled edge.
    if((field.z>.5 && fade<=.0) || (field.z<.5 && fade>=1.))return true;
    if((fade>.0 && fade<1.) || field.y>.0){
        float dither=fract(52.982*fract(dot(fragment,vec2(.06711,.005837))));
        if((field.z>.5 && dither>=fade) || (field.z<.5 && dither<fade))return true;
        if(tier.w<.5 && field.y>dither)return true;
    }
    return false;
}

vec3 shelf_detail(float relief,vec3 n,vec3 p,float physical){
    vec3 u=dFdx(p);
    vec3 v=dFdy(p);
    vec3 a=cross(v,n);
    vec3 b=cross(n,u);
    float det=dot(u,a);
    vec3 gradient=dFdx(relief)*a+dFdy(relief)*b;
    return normalize(n-sign(det)*gradient*physical*inversesqrt(det*det+.000234*dot(gradient,gradient)+1.e-18));
}

void reef_tissue(vec3 n,vec3 eye,vec4 scan,vec3 sun,vec3 point,out vec3 pigment,
                 out vec3 normal,out vec3 light,out float rough,out float occlusion){
    float near=1.-smoothstep(4.14,17.11,length(point));
    float id=field.w>11.5?4.:field.w;
    bool leaf=id<.5 || (id>1.5 && id<3.5);
    bool stone_shell=id>6.5;
    float soft=leaf?.48:.19;
    float hue=scan.b-.373;
    float rib=scan.r-.481;
    float spots=scan.g-.511;
    vec3 colour=bed_ink.rgb*(1.+1.093*spots+.33*rib);
    if(leaf){
        // Brown diatom films collect on the intercostal surface.
        float deposit=smoothstep(.127,.596,hue);
        colour=mix(colour,vec3(.389,.239,.131),deposit*.61);
        colour+=vec3(.084,.071,.039)*max(.0,2.31*rib);
        rough=.548+.132*hue-.069*spots;
    }else{
        float pores=smoothstep(.07,.337,-spots);
        colour*=1.-.326*pores;
        colour+=vec3(.093,.078,.046)*max(.0,1.63*hue);
        rough=(stone_shell?.384:.624)+.117*pores-.083*spots;
    }
    float slip=clamp(dot(n,eye),.0,1.);
    float rim=(1.-slip)*(1.-slip);
    float trans=max(.0,dot(-n,sun));
    float opacity=leaf?1.-.537*scan.r:.524;
    float glow=bed_ink.a;
    float breath=.821+.178*sin(57.*phase+marine.y*7.+.537*at.y)*motion;
    vec3 gleam=mix(vec3(.967,.719,.443),vec3(.366,.932,.837),smoothstep(-.043,.161,colour.b-colour.r));
    pigment=pow(clamp(colour,vec3(.027),vec3(.985)),vec3(2.17))*marine.x;
    normal=shelf_detail(.677*scan.r+.233*scan.g,n,point,near*(leaf?.0039:.0073));
    occlusion=clamp(marine.x*(.921+.134*spots+.142*rib),.34,1.);
    light=pigment*(soft*(trans*opacity+.097*rim)*(.852-.617*night));
    light+=gleam*glow*breath*(.164+.717*night)*(.719+.34*scan.r);
}
