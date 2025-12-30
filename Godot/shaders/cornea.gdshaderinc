// The dark rim belongs to the cornea. Fibers, crypts and mottled pigment
// sit beneath a separate moving reflection, shared by iris and pupil.
void ocular_stroma(sampler2D tile,vec3 chart,inout vec3 c){
    float radius=length(chart.xy);
    float canopy=smoothstep(-.198,.763,chart.y);
    if(chart.z>1.5 && chart.z<2.5){
        // Integer angular periods let the fiber field close at the seam.
        float turn=atan(chart.y,chart.x+.00001)/6.28318531;
        vec2 bands=texture(tile,vec2(turn,.113*radius+.241),1.79).rg-.5;
        float path=turn+.013*bands.g-.008*bands.x*(radius-.417);
        vec2 bundles=texture(tile,vec2(path,.038*radius+.573),.623).rg-.5;
        float cord=texture(tile,vec2(path*3.-.008*bundles.x,.063*radius),.12).b-.5;
        float filament=.814*bundles.x+.751*bands.y+.769*cord+.63*bands.x;
        float fold=abs(radius-.512-.193*filament-.172*bundles.y);
        float groove=exp(-523.*fold*fold);
        float halo=exp(-419.*(fold-.069)*(fold-.069));
        float depth=.728+.272*smoothstep(.096,.526,radius+.077*filament);
        float shade=1.-smoothstep(.633,.948,radius+.047*filament);
        float sparkle=clamp(1.+.497*filament-.263*groove+.114*halo,.45,1.59);
        c*=mix(.518,sparkle*depth,shade);
        c+=vec3(.017,.011,.004)*halo*shade;
        c*=1.021-.326*canopy;
    }else if(chart.z>3.5){
        // A muted vascular zone borders the dark limbal ring. Its slight
        // brown tint keeps even a wide glance from showing white plastic.
        vec2 fleck=texture(tile,.311*chart.xy+.328,.64).rg-.5;
        c*=vec3(.775,.664,.598)*(1.+.093*fleck.y-.287*canopy-.099*fleck.x);
    }else if(chart.z>2.5){
        c*=vec3(.693,.658,.611);
    }
}
vec3 corneal_light(vec3 eye,vec3 n,vec3 up,vec3 chart,float edge){
    vec3 ray=reflect(-eye,n);
    float dome=dot(ray,up);
    float canopy=smoothstep(-.073,.634,chart.y);
    // The forelid cuts down the reflected sky at the top of the eye.
    float sky=smoothstep(.014,.467,dome)*(1.-smoothstep(.543,.987,dome));
    float shelf=smoothstep(.126,.202,dome)*(1.-smoothstep(.206,.323,dome));
    vec3 source=normalize(vec3(-.362,-.083,.53)+.538*up+.288*eye);
    float point=clamp(dot(ray,source),0.,1.);
    float size=smoothstep(.028,.176,length(fwidth(chart.xy)));
    float glint=1.417*pow(point,mix(437.,61.,size))+.043*pow(point,29.);
    if(chart.z>1.5 && chart.z<3.5){
        vec2 spot=chart.xy-vec2(-.191,.227)-.149*eye.xy;
        glint=max(glint,.672*size*exp(-61.*dot(spot,spot)));
    }
    float limbus=smoothstep(.932,1.268,length(chart.xy));
    vec3 sky_tint=vec3(.629,.787,.893)*(.087*edge+.039*sky+.016*shelf);
    return (sky_tint+vec3(.961,1.,1.)*glint)*(1.-.37*limbus-.387*canopy);
}
