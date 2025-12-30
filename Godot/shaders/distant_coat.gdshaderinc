// Performance tier only. At herd distances a pixel covers multiple pores.
// Preserve the large rest-space patterns with two filtered atlas lookups
// per skin or plate fragment. Avoid triplanar microrelief and wet glints
// from grooves that have already shrunk below a pixel.
void distant_skin(vec3 p, float crease, float blotch, bool leg, bool lock,
        inout vec3 c, inout float rough, inout float gloss, inout float cavity,
        inout float height) {
    if(surface_type==2 || surface_type==3){
        bool fur=surface_type==2;
        // Project the locks along the withers. The feather vane on a
        // leg follows the shaft, while long guard hairs hang downwards.
        vec2 sweep=leg?vec2(-p.y+.32*p.z,p.z+.29*p.x):vec2(p.z,p.y+.23*p.x-.34*p.z);
        vec4 field=texture(relief,sweep*vec2(.814,2.021)+vec2(.042*blotch,.011*crease),-.33);
        float strand=(fur?field.b:field.a)-.5;
        float scatter=variegated(p*1.17,.135)-.5;
        float veil=1.012+.373*scatter+.173*blotch+.105*crease;
        c*=veil*(1.+(fur?.62:.46)*strand);
        if(fur){
            // The shorter distant locks leave more of the dark roots visible.
            c*=lock?1.043:.993;
        }
        rough+=.019-.135*strand;
        gloss+=.014-.152*strand;
        height=.471*strand+.411*scatter;
    }else{
        float depth=surface_type==1?1.:surface_type==0?.642:.446;
        // Keep the close material's oblique crease direction. Reuse the
        // four channels at the same mip level for pigment and the ridges.
        float collar=smoothstep(.28,1.07,p.z/anatomy.x);
        float y=p.y+.011*crease+.204*cos(2.51*p.z)+.322*p.x*p.x+.091*sin(.65*p.y-4.*p.z);
        vec2 roll=mat2(vec2(.947,.318),vec2(-.318,.947))*vec2(p.z+.021*blotch,y);
        roll.y+=.174*collar;
        roll.x+=.084*cos(4.02*p.y+1.33*p.z);
        vec2 q=roll*vec2(.422,.36);
        vec2 uv=vec2(q.y-.181*q.x,q.x)+.363;
        vec4 fold=texture(dermis,uv,-.371);
        float figure=variegated(.27*p.zyx+.013*fold.a,.075);
        float shadow=1.-smoothstep(.232,.671,figure+.176*(fold.a-.5)+.221*crease);
        float crust=smoothstep(.536,.716,figure+.162*blotch+.12*fold.b-.11);
        float roan=smoothstep(.549,.768,.5+.59*(fold.a-.5)+.187*crease);
        float light=smoothstep(.728,.946,fold.a+.196*blotch);
        float press=1.-smoothstep(.123,.569,.491+.643*(fold.r-.499)+.133*crease);
        float pits=.67*press+.27*(1.-smoothstep(.079,.433,fold.g));
        float ridge=.594*(fold.r-.51)+.242*(fold.g-.51)+.106*(fold.b-.5);
        float luma=dot(c,vec3(.253,.624,.123));
        float keep=depth*(1.-smoothstep(.087,.444,length(c-luma)));
        c*=mix(vec3(1.),vec3(.91,.972,1.037),keep*(.383+.311*shadow));
        vec3 russet=vec3(.75,.477,.229)*(.143+1.357*luma);
        c=mix(c,russet,(.199*roan+.085*crust)*keep);
        c*=1.+depth*(-.018+.101*crust-.144*shadow-.112*press-.133*pits+.127*roan+
                .316*ridge+.179*(fold.a-.508)+.091*crease+.105*light);
        rough+=.044*depth+.123*press-.154*ridge-.093*light;
        gloss+=.112*depth+.042*press-.094*ridge;
        cavity*=1.-.306*depth*pits;
        height=(.314+.307*depth)*(ridge+.24*(fold.a-.5));
    }
    if(skin.w>1.5 && !lock){
        float ankle=leg?smoothstep(.617,.886,coords.x):skin.w>8.5?0.:1.;
        float contact=skin.w>7.5 && !leg?1.-smoothstep(.024,.173,coords.z):.0;
        c=mix(c,vec3(.285,.215,.163)*(.979+.543*blotch),.446*contact);
        rough+=.091*ankle;
        gloss+=.079*ankle;
        cavity*=1.-ankle*(.055+.243*contact);
    }
}

void distant_shell(vec3 p, float crease, float blotch, float water,
        inout vec3 c, inout float rough, inout float cavity, inout float sheen,
        inout float height) {
    float region=-skin.w;
    if(region>6.5 && coords.z>2.75 && coords.z<3.25){
        // The same broad plate maps and worn margins, with a low-pass
        // estimate of the close layer's horn colour at each exposure.
        float path=coords.x;
        float width=abs(coords.y);
        float radius=path+.173*width*width+.033*blotch;
        vec2 keratin=vec2(.41*coords.y,.491*radius)+vec2(.016*crease,.044*blotch);
        vec4 plate=texture(dermis,keratin+.873*p.zx,-.436);
        float cloudy=variegated(p.yzx*vec3(.393,.414,.364)+vec3(.018*crease,.01,.14*blotch),.031);
        float split=1.-smoothstep(.08,.492,plate.b+.091*crease);
        float edge=1.-smoothstep(.0,.081,min(1.-path,1.-width));
        float exposed=smoothstep(.114,.546,path+.079*crease+.19*width);
        float polish=smoothstep(.681,.939,plate.a+.174*blotch+.047)*exposed;
        float stain=1.-smoothstep(.011,.244,path);
        float wear=.451*edge+.323*polish;
        float flake=.571*(plate.b-.5)+.242*(plate.r-.5)+.04;
        c*=.901+.321*exposed+.604*flake+.277*(plate.a-.5);
        c=patina(c,.62*split,.419*polish+.08*edge,.827*wear);
        float rust=smoothstep(.489,.694,.563*cloudy+.321*plate.a+.134+.129*blotch+.093*crease);
        float haze=1.-smoothstep(.256,.65,cloudy+.056*blotch+.13*crease);
        c*=mix(vec3(.882,.964,1.061),vec3(1.064,.989,.914),.631*rust);
        c*=(1.-.359*stain)*(.997-.08*haze+.052*rust+.022*water+.07*edge);
        rough=.736+.161*split-.127*wear-.131*flake-.059*exposed-.135*water;
        cavity*=1.-.522*stain-.086*split;
        sheen=.025+.096*wear;
        height=.906*(flake+.146*blotch);
    }else if(region>6.5){
        rough=.634+.093*crease-.193*sheen;
        c*=1.+.176*blotch+.163*crease;
    }else if(region>4.5){
        rough=.76+.072*crease;
        c*=.954+.183*blotch+.127*crease;
    }else if(region>2.5){
        c*=.722+.118*crease;
        rough=.621-.163*sheen;
    }else if(region>1.5){
        c*=.894+.14*blotch;
        rough=.643;
    }else{
        c*=.914+.22*blotch;
        rough=.442;
    }
}
