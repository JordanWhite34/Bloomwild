// Larger keratin plates protect the leading face of a bird's leg.
// Broad proximal growth bands overlap the next row at a shallow angle.
// On the side each row breaks into smaller reticulate scales.
void tarsal_shields(float u,float fore,float side,float spot,float crease,float grain,
        inout vec3 tint,inout vec2 slope,inout float rough,inout float occlusion){
    float shell=smoothstep(.542,.694,u)*(1.-smoothstep(.85,.914,u));
    float bend=side*side+.146*side;
    float middle=smoothstep(.081,.327,fore-.076*spot-.028*crease+.023*sin(33.27*u));
    float t=(u-.687)*36.673+.694*sin(21.172*u);
    t+=.047*crease+.067*spot;
    float row=t+.372*bend+.063*sin(11.817*u+3.61*side);
    float small=t*1.439+.169*fore+.043*sin(37.061*fore+4.973*u);
    small+=.097*spot+.277*sin(12.185*fore+2.854*side);
    float file=(fore+.17)*3.136+.281*spot+.133*crease+.193*sin(small*2.87);
    vec3 v=vec3(row,small,file);
    vec3 width=fwidth(v);
    vec3 mask=1.-smoothstep(vec3(.154),vec3(.693),width);
    vec3 wall=fract(v+.5)-.5;
    vec3 crease_width=vec3(.097,.103,.092)+.027*spot+.011*grain;
    vec3 gap=1.-smoothstep(vec3(.017),crease_width+.043,abs(wall));
    vec3 lips=1.-smoothstep(vec3(.021),crease_width+.077,abs(wall+.153));
    vec3 face=(.671-gap+.439*lips)*mask;
    float hollow=mix(mix(gap.y,gap.z,.475),gap.x,middle);
    float rim=mix(.522*lips.y+.318*lips.z,lips.x,middle);
    float group=4.73*(fore-.125-.032*spot-.012*crease+.036*sin(34.589*u));
    float border=1.-smoothstep(.027,.376,abs(group));
    float spine=1.-smoothstep(.021,.456,abs(group-.416));
    float detail=mix(.531*face.y+.432*face.z,face.x,middle);
    float scale=shell*smoothstep(-.942,-.423,fore);
    float value=.079*spine-.178*border+.331*(detail-.639*mask.x);
    tint*=1.+scale*value;
    rough+=scale*(.073*hollow-.089*rim-.067*middle)*mask.x;
    occlusion*=1.-scale*(.236*hollow*mask.x+.117*border);
    float relief=scale*(.574*detail+.112*spine-.214*border);
    slope+=vec2(dFdx(relief),dFdy(relief))*.00562;
}

// Each fin ray bifurcates as it travels away from the caudal muscle.
// Keep the primary comb in register with the raised rods of Caudal.ray.
// Distal branchlets and the scalloped margin live in the thinner web.
void caudal_rays(float t,float h,float spot,float crease,float micro,
        inout vec3 tint,inout vec2 slope,inout float rough,inout float occlusion){
    float u=abs(h);
    float x=t-.181*u-.032*h+.013*h*h;
    float fan=14.72*x+.117*sin(26.163*x)+.859*(t-.637)*h*h;
    float muscle=smoothstep(.223,.623,t)*(1.-smoothstep(.936,1.,t));
    float dome=1.-smoothstep(.32,.593,u-.027*spot);
    float inner=smoothstep(.162,.342,u+.013*spot);
    float web=muscle*inner;
    float rim=smoothstep(.893,.986,u-.007*micro-.008*crease);
    float phase=fan+.022*crease+.019*spot;
    float fork=.025+.177*smoothstep(.531,.938,u+.029*sin(4.718*fan));
    float finger=abs(fract(phase+.5)-.5);
    float stem=abs(finger-fork);
    float companion=abs(finger-.487+.012*crease);
    float clear=1.-smoothstep(.082,.342,fwidth(phase));
    float narrow=1.-smoothstep(.043,.239,fwidth(phase));
    float ridge=1.-smoothstep(.002,.094,stem);
    float sister=1.-smoothstep(.001,.039,companion);
    float trench=1.-smoothstep(.019,.084,abs(stem-.105));
    float bands=cos(phase*43.982297+.85*sin(6.227*phase+2.483*h)+.947*spot);
    float folds=cos(phase*18.849556+1.116*h+.928*spot+.226*crease);
    float weave=narrow*(.117*bands+.193*folds+.244*sister);
    float border=1.-smoothstep(.006,.031,abs(u-.962+.007*crease));
    float root=1.-smoothstep(.017,.077,abs(u-.247+.02*spot));
    float strength=web*(1.-.48*rim);
    float light=.214*ridge-.162*trench+.439*weave+.082*micro;
    vec3 membrane=tint*vec3(.962,1.014,1.043);
    membrane+=vec3(.089,.069,.041)*(.372+.281*crease+.19*spot+.217*weave);
    tint=mix(tint,membrane,(1.-dome)*strength);
    tint*=1.+strength*clear*light+muscle*(.241*root-.268*rim+.253*border);
    float ribs=web*(.476*ridge-.241*trench+.427*weave)*clear;
    float bump=ribs+muscle*(.197*root+.261*border-.126*rim);
    slope+=vec2(dFdx(bump),dFdy(bump))*.00321;
    occlusion*=1.-strength*(.196*trench+.064*rim)*clear;
    rough+=strength*(.069-.123*ridge+.053*trench-.032*micro)*clear;
}

// Restrict any motion to the free tip of the feather. Use the rest
// position and the vane chart already stored on the living mesh. Wind
// follows broad strands while rain presses them closer to the skin.
void contour_wind(inout vec3 p,inout vec3 n,vec4 rest,vec4 atlas,
        float water,float time,float outside) {
    float tip=clamp((length(atlas.yz)-1.)*2.5,0.,1.);
    float reach=tip*tip;
    float phase=dot(rest.xyz,vec3(3.79,4.67,-3.83));
    float wind=sin(phase+3.93*time)+.363*sin(phase*1.92+6.801*time);
    float lift=.0041*outside*(1.-water)*wind-.0096*water;
    vec3 motion=n*lift+vec3(.002*outside*wind,-.0046*water,.0017*lift);
    p+=reach*motion;
    n=normalize(n+vec3(.006*outside*wind,3.13*lift,-1.2*lift)*tip);
}

// The vane inherits the contour feather's follicle coordinates. Follow
// its shaft with staggered barb ridges and a narrower plane at the lip.
void contour_vane(vec4 chart,float fleck,float crease,float micro,
        inout vec3 tint,inout vec2 slope,inout float rough,inout float occlusion){
    float t=clamp((length(chart.yz)-1.)*2.5,0.,1.);
    float side=(chart.w-.731)*6.25;
    float width=abs(side);
    // The shaft and alternating rows of short barbs disappear from
    // view before the larger vane. Integrate them over the pixel width,
    // including the foreshortened vanes on the outside of a bend.
    float pixel=fwidth(side);
    float resolve=1.-smoothstep(.193,.806,pixel);
    float tip_visibility=1.-smoothstep(.064,.232,fwidth(t));
    float fine=resolve*tip_visibility;
    float ridge=.101-.046*t;
    float fade=max(.057,.623*pixel);
    float shaft=1.-smoothstep(ridge-fade,ridge+fade,width);
    float edge=smoothstep(.773-.14*pixel,.976+.14*pixel,width+.082*crease);
    float bias=t-.173*width-.096*side*side;
    float comb=bias*14.71+.095*fleck+.246*sin(5.*bias+1.893*side);
    float cleft=bias*4.84+.049*fleck+.217*side;
    float rib=cos(6.283*comb)*(1.-smoothstep(.134,.461,fwidth(comb)));
    float barb=cos(6.283*cleft)*(1.-smoothstep(.159,.467,fwidth(cleft)));
    float groove=(rib+.387*barb)*smoothstep(.081,.589,width)*fine;
    float tip=smoothstep(.716,1.079,t+.139*width*width+.033*crease);
    float grain=.148*groove+.033*micro+.058*crease;
    float rise=.173*shaft+.101*groove-.149*edge;
    tint*=.983+.145*shaft*fine-.081*edge*resolve+.114*tip+grain;
    occlusion*=.938+.072*t-.037*edge*resolve;
    rough+=.056*edge-.094*shaft*fine-.042*groove;
    slope=slope*.443+vec2(dFdx(rise),dFdy(rise))*(.00131*fine);
}
