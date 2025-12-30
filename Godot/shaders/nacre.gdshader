shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;

#include "res://shaders/canopy.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform vec3 ground_color;
uniform vec3 chalk;
uniform vec3 band;
uniform float iridescence=.0;
uniform float awake=.0;
uniform float pulse=.0;
uniform float clock=.0;
uniform float reveal=.0;
uniform float wetness=.0;
varying vec3 rest;
varying vec3 world_point;

void vertex(){
    rest=VERTEX;
    // The organ is protected between the two halves of the shell. Its
    // plume fans out when the smooth interiors become exposed.
    if(UV2.x>2.5 && UV2.x<3.5){
        float amount=UV2.y*UV2.y;
        float radial=atan(VERTEX.z+.00001,VERTEX.x+.012)+1.49*VERTEX.y;
        VERTEX.z+=amount*(.028+.053*pulse)*sin(clock*2.632+radial+11.65*VERTEX.x);
        VERTEX.x+=amount*.048*sin(clock*1.75+radial+7.1*VERTEX.z);
        VERTEX.y*=.689+.248*awake+.125*pulse;
        VERTEX.x*=.795+.112*awake+.128*pulse;
    }
    world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
    vec3 n=FRONT_FACING ? NORMAL:-NORMAL;
    vec2 q=vec2(UV.x*2.24+UV.y*.144,UV.y);
    float chalk_vein=texture(grain,q*vec2(.52,.241)).r;
    float fleck=texture(grain,(rest.xy+rest.z*.768)*1.184).g;
    float bloom=texture(grain,(rest.zy+.981*rest.xy)*.17).r;
    float surface=UV2.x;
    bool polished=surface>.5 && surface<1.5;
    bool plumage=surface>2.5 && surface<3.5;
    float raised=UV2.y;
    float facing=clamp(dot(n,VIEW),.0,1.);
    float angular=(1.-facing)*(1.-facing);
    float scatter=0.;
    float rough=.684;
    float ridge=.0;
    vec3 ink=COLOR.rgb;
    // Anisotropic growth bands are stable in valve space during the beat.
    float stripe=q.y*344.+.78*raised+2.163*chalk_vein+.713*bloom;
    float age=.5+.5*sin(stripe);
    float growth=mix(age,.5,smoothstep(.377,3.11,fwidth(stripe)));
    if(surface<1.5){
        vec3 root=mix(ground_color,band,.224+.557*raised);
        if(polished){
            float phase=19.45*facing-1.131*raised+2.261*q.y+2.31*bloom;
            vec3 rainbow=vec3(.472,.612,.648)+vec3(.332,.201,.264)*cos(phase+vec3(1.542,3.723,6.208));
            ink=mix(ink,mix(chalk,rainbow,.372+.222*angular),.573+.252*raised);
            ink*=.88+.17*growth+.111*chalk_vein;
            ink=mix(ink,root,.721*(1.-smoothstep(.0,.637,q.y)));
            scatter=(.552+.432*facing)*smoothstep(.0,.32,q.y);
            rough=.261+.087*fleck-.061*angular;
        }else{
            float highlights=smoothstep(.67,.87,bloom*.522+.417*raised+.136*chalk_vein);
            ink=mix(ink,root,.619);
            float crust=smoothstep(.85,1.,UV.y+.092*bloom);
            ink=mix(ink,chalk,.328*highlights+.231*crust+.113*growth);
            ink*=.577+.312*raised+.19*growth+.113*fleck;
            rough=.562+.142*chalk_vein-.122*highlights;
            scatter=.139*highlights;
        }
        ridge=.149*growth+.380*raised+.071*fleck;
    }else if(plumage){
        ink=mix(ground_color,mix(band,chalk,raised*raised*.923),.28+.697*raised);
        rough=.361+.14*fleck;
        scatter=.776*smoothstep(.27,.891,raised);
        ridge=.097*fleck;
    }else{
        ink=mix(ink,ground_color,.186);
        ink*=.527+.78*bloom+.236*fleck;
        rough=.758;
        ridge=.21*bloom+.13*chalk_vein+.056*fleck;
    }
    float distance_fade=1.-smoothstep(6.48,21.91,length(VERTEX));
    vec3 u=dFdx(VERTEX);
    vec3 v=dFdy(VERTEX);
    vec3 x=cross(v,n);
    vec3 y=cross(n,u);
    float det=dot(u,x);
    vec3 slope=dFdx(ridge)*x+dFdy(ridge)*y;
    float scale=polished?.0032:.0065;
    NORMAL=normalize(n-slope*sign(det)*scale*distance_fade*inversesqrt(det*det+.000153*dot(slope,slope)+1.e-17));
    float contact=smoothstep(-.097,.243,rest.y);
    float cloud=bw_shade(grain,world_point);
    ink=mix(ink,ink*vec3(.773,.863,.914),.297*wetness);
    ALBEDO=bw_fill(pow(clamp(ink,vec3(.024),vec3(1.)),vec3(2.18)),cloud)*(.338+.662*contact);
    ROUGHNESS=clamp(rough-.142*wetness,.134,.89);
    SPECULAR=polished?.619:.327;
    AO=.541+.448*contact;
    EMISSION=(mix(chalk,vec3(.453,.812,.732),.398)*scatter*(.031*awake+.093*reveal+.139*pulse+.222*iridescence)
             +ground_color*raised*.041*reveal)*contact;
}
