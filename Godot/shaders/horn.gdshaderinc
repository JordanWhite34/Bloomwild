// Keratin accumulates in curved bands. The exposed lip abrades to straw,
// sheltered seams gather dark wax, and pigment weathers between the layers.
// Coordinates are stable through bends and body-plan changes.
void horn_wear(vec3 p, vec3 axis, vec2 uv, vec4 ridge, vec4 flakes, float sap, float scratch,
        float noise, float edge, float exposure, float groove, float film,
        inout vec3 coat, inout float sheen, inout float cavity, inout vec2 gradient){
    vec3 q=p*vec3(.364,.393,.414)+vec3(.14*noise,.018*scratch,.019*sap);
    float cloudy=variegated(q.yzx,.031);
    float oxide=smoothstep(.37,.713,.563*cloudy+.321*ridge.a+.16*flakes.r+.10*sap);
    float rust=smoothstep(.551,.718,oxide+.213*noise+.123*scratch);
    float haze=1.-smoothstep(.256,.65,cloudy+.056*noise+.13*scratch);
    float chips=smoothstep(.492,.814,flakes.a+.16*noise);
    // Narrow scars burnish first. Dampen them when a pixel spans two or
    // more grooves so that the highlights don't break apart in motion.
    float grain=uv.x+.127*uv.y*uv.y+.026*noise+.019*ridge.b;
    float spacing=1.-smoothstep(.009,.042,fwidth(grain));
    float score=abs(fract(grain*18.91+.227*scratch)-.5);
    float crescents=(1.-smoothstep(.021,.159,score))*spacing;
    float scrape=smoothstep(.252,.684,
        .31*edge+.28*rust+.073*exposure+.48*chips+.21*crescents-.371*groove);
    float pits=1.-smoothstep(.017,.392,flakes.g+.217*(flakes.b-.5)+scratch*.134);
    float value=dot(coat,vec3(.262,.611,.127));
    float keep=1.-smoothstep(.072,.327,length(coat-value));
    vec3 base=coat*vec3(.921,.947,1.043);
    vec3 oxide_red=vec3(.739,.397,.163)*(.151+1.49*value);
    vec3 bone=vec3(.845,.701,.511)*(.193+1.187*value);
    coat=mix(coat,base,.42+.53*haze);
    float freckle=smoothstep(.563,.772,.334*ridge.b+.684*flakes.g+.138*noise);
    float chips_worn=smoothstep(.312,.643,chips*freckle+.233*scrape+.136*sap)*exposure;
    coat=mix(coat,oxide_red,(.039+.184*keep)*rust*(.53+.577*freckle+.31*edge));
    coat=mix(coat,oxide_red,keep*chips_worn*.361);
    coat=mix(coat,bone,(.026+.161*keep)*scrape*(.83+.23*film));
    coat*=clamp(1.+.073*edge+.093*scrape-.147*groove-.126*(1.-exposure),.716,1.192);
    float height=.173*(flakes.r-.48)+.432*(ridge.r-.52)-.29*pits+.214*scrape-.143*crescents;
    coat*=clamp(1.+height*.39-.081*haze+.051*rust+.022*film+.044*edge,.635,1.427);
    cavity*=1.-pits*.37;
    gradient+=vec2(dFdx(height),dFdy(height))*.00428;
    sheen=clamp(sheen+.054*groove-.085*exposure-.143*scrape+.037*noise-.086*film,.192,.92);
}
void flank_wear(vec3 p,vec4 fold,vec4 fleck,vec4 flesh,float intensity,
        float crease,float wash,float press,inout vec3 c,inout float spec){
    // Mottling gathers around folds at a wider scale than the pores.
    float figure=variegated(.27*p.zyx+.013*fold.a,.075);
    float shadow=1.-smoothstep(.232,.671,figure+.176*(fold.a-.5)+.221*crease);
    float crust=smoothstep(.536,.716,figure+.162*wash+.12*fold.b-.11);
    float roan=smoothstep(.549,.768,.32*fold.a+.48*fleck.a+.19*flesh.b+.187*crease);
    float luma=dot(c,vec3(.253,.624,.123));
    float preserve=(1.-smoothstep(.087,.444,length(c-luma)))*intensity;
    float cool=(.521+.413*shadow)*preserve;
    c*=mix(vec3(1.),vec3(.909,.973,1.034),cool);
    vec3 russet=vec3(.75,.477,.229)*(.143+1.357*luma);
    c=mix(c,russet,(.211*roan+.112*crust)*preserve);
    c*=1.+(.11*crust-.162*shadow-.141*press+.124*roan)*intensity;
    spec-=.045*intensity*(.89+roan+shadow);
}

