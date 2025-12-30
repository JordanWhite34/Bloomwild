// The large creases belong to specific joints. Measure skin position before
// animation so the valleys bunch with the muscles and follow custom paint.
// Both sides of the painted seam share the same tangent field.
float hide_bell(float t){
    return exp2(-1.443*t*t);
}

// Return height, hollow and two slope components. Differentiating the
// finished corrugated height sampled the same edge across a two-pixel
// block. Differentiate the underlying coordinate and take the analytic
// derivative of the rounded profile at the actual fragment instead.
vec4 hide_ridge(float d,float bend,float corrugation){
    vec2 gradient=vec2(dFdx(d),dFdy(d));
    float px=abs(gradient.x)+abs(gradient.y);
    float angle=fract(d+.5)-.5;
    float broad=mix(.087,.148,bend);
    float width=sqrt(broad*broad+.363*px*px);
    // Wrap each term around its own centre. Cutting the lip at the
    // seam of the trough would leave a step in the height gradient.
    float lip=(fract(d+.319)-.5)/.198;
    float roll=(fract(d+.768)-.5)/.271;
    float a=hide_bell(lip);
    float b=hide_bell(roll)*.29;
    float crest=a+b;
    float gutter=hide_bell(angle/width)*(broad/width);
    float coverage=1.-smoothstep(.09,.384,px);
    float turn=angle*6.28318531-1.048;
    float ridge=crest*.544-gutter*.937+.137*cos(turn);
    float tangent=-1.088*(a*lip/.198+b*roll/.271)+1.874*gutter*angle/(width*width);
    tangent-=.861*sin(turn);
    return vec4(ridge,gutter,tangent*gradient)*coverage*corrugation;
}

// Surface area travels with the skin, including the user's sculpt and
// relief brush. Compare the two tangent planes in the same scale. Keep
// the sign of a bend out of the calculation so a limb turning toward the
// lens has the same response as one facing away. The clamped estimate
// also handles subpixel folds and isolated, nearly degenerate triangles.
float hide_compression(vec3 rest,vec3 posed){
    vec3 a=cross(dFdx(rest),dFdy(rest));
    vec3 b=cross(dFdx(posed),dFdy(posed));
    float ra=dot(a,a),rb=dot(b,b);
    float strain=(ra-rb)/max(ra+rb,1.e-15);
    return smoothstep(-.123,.489,strain)-.106;
}

// Large sheets slide over one another where muscle pushes through the
// joint. Break them along the existing pores, then let the finer skin
// fold over a broader, slightly offset lip. No new texture samples.
vec4 hide_pleat(float wave,float gap,float slip,float wear){
    float x=fract(wave+.5)-.5;
    vec2 gradient=vec2(dFdx(wave),dFdy(wave));
    float px=abs(gradient.x)+abs(gradient.y);
    float trough=sqrt(gap*gap+.377*px*px);
    float line=hide_bell(x/trough)*gap/trough;
    float y=(fract(wave+.5-gap*1.76)-.5)/.164;
    float z=(fract(wave+.734+slip*.12)-.5)/.266;
    float lip=hide_bell(y);
    float roll=hide_bell(z);
    float fade=1.-smoothstep(.081,.304,px);
    float tangent=-1.082*lip*y/.164-.622*roll*z/.266+2.156*line*x/(trough*trough);
    return vec4(.541*lip+.311*roll-1.078*line,line,tangent*gradient)*fade*wear;
}

void dermal_folds(vec4 neutral,vec4 atlas,vec4 sections,vec3 posed,float depth,float seam,
    float grain,float breakage,vec4 relief_map,vec4 fine,
    inout vec3 tint,inout vec2 slope,inout float roughness,inout float occlusion){
    vec3 p=neutral.xyz;
    float u=atlas.x;
    float sine=atlas.y;
    float outer=atlas.z;
    float station,pull,zone,width,lead;
    float turn=.0;
    float crowd=.0;
    float sheet_end=1.;
    float cords=.0;
    float cord_phase=.0;
    float sheet=.0;
    float gait=.0;
    float fray=(relief_map.r-.533)*.261+.181*breakage+.036*grain+.083*(fine.a-.437);
    float weather=smoothstep(.143,.836,relief_map.a+grain*.27);
    float slope_noise=grain*.272+breakage*.951+(relief_map.a-.47)*.362;
    float modulate=sin(8.431*p.y-1.531*p.z+1.147*outer+1.13*slope_noise);
    float swirl=sin(p.y*3.872-p.z*5.173+.217*modulate);
    if(neutral.w<1.5){
        vec4 portion=clamp((u-vec4(.0,.299,.705,.795))/vec4(.299,.406,.09,.205),.0,1.);
        float arc=dot(sections,portion);
        float down=1.-smoothstep(-.676,.519,outer);
        float flank=smoothstep(.184,.881,abs(sine));
        float throat=hide_bell((u-.768)*19.2);
        float chin=hide_bell((u-.838)*22.);
        float face=hide_bell((u-.87)*19.);
        float tail=hide_bell((u-.267)*8.1);
        float waist=hide_bell((u-.543)*10.43);
        float collar=hide_bell((u-.678)*14.);
        float rib=hide_bell((u-.444)*8.64);
        float cheek=face*(.12+.72*flank+.16*down);
        float fold=throat*(.27+.62*down+.42*flank)+.487*chin*down;
        zone=clamp(.102+.312*tail+fold+.328*cheek+.26*waist*down+.486*collar*flank+.273*rib*flank,.0,1.084);
        zone*=1.-smoothstep(.897,.967,u);
        zone*=1.-.716*smoothstep(.813,.849,u)*smoothstep(-.432,.141,outer);
        width=clamp(.248+.392*down+.172*throat,.0,1.);
        // Cross the throat obliquely. Short fan folds converge on each
        // cheek, and broad ribs turn the other way under the shoulder.
        pull=outer*(.121+.141*collar+.049*tail)-.159*abs(sine)*waist;
        pull+=.126*flank*(.41*throat-.34*chin)+.11*outer*outer*collar;
        pull+=.083*sine*sine+.066*abs(p.x)*sin(arc*5.379+outer*2.54);
        // A slack fan under the chin breaks into shorter oblique
        // folds behind the jaw. Keep the crest and visible cords taut.
        float throat_side=hide_bell((u-.751)*18.823)*(1.-smoothstep(.794,.838,u));
        float keel=abs(sine)+.071*outer+.081*sin(4.731*arc);
        float drape=sin(11.493*arc+3.487*outer-1.84*keel+.216*breakage);
        float tuck=sin(15.357*arc-3.79*outer+3.419*keel+.861*drape);
        float hanging=(.429+.331*down)*throat_side;
        float loose=.497*drape-.77*tuck+.641*breakage+.391*grain;
        float rumple=smoothstep(-.584,.726,loose-.271*outer);
        pull+=throat_side*(.046*outer+.017*outer*outer+.021*drape+.014*tuck);
        pull-=hanging*.082*keel;
        zone*=1.-throat_side*(.908-.726*rumple-.119*down);
        station=arc+pull;
        turn=(.45*throat+.875*cheek)*outer*outer+3.*cheek*abs(sine);
        lead=.142*outer+.341*abs(sine);
        float scarp=smoothstep(.18,.31,u)*(1.-smoothstep(.669,.77,u));
        float flank_plane=abs(sine)*(.71+.32*down);
        float sweep_arm=smoothstep(.41,.61,u);
        float muscle=outer*(.141-.359*sweep_arm)+.074*outer*outer;
        sheet=arc+muscle+.063*abs(sine)+.143*sin(arc*2.167+outer*1.316);
        gait=scarp*(.127+.686*flank_plane)*(.403+.567*collar+.419*rib+.136*tail);
        gait+=hanging*(1.-rumple)*(.689+.356*down);
        sheet+=throat_side*(.179*keel-.087*outer+.093*outer*outer-.023*tuck);
    }else{
        float side=2.*mod(floor(neutral.w+.5),2.)-1.;
        float f=-sine*side;
        float rear=neutral.w<3.5?1.:-1.;
        // Stifle and hock bend in opposite directions. Gather the
        // skin on the inside of each joint and clear the tendon along
        // the opposing face. Tilt the rows into the outer hamstring.
        float arch=f*rear;
        float rise=u-.022*arch+.022*outer-.006*weather;
        float hinge=hide_bell((rise-.391)*14.137);
        float hock=hide_bell((u-.648+.017*arch)*14.534);
        float heel=hide_bell((u-.738)*13.24);
        float fetlock=hide_bell((u-.861+.013*f)*16.24);
        float shoulder=hide_bell((u-.226)*9.093);
        float shaft=hide_bell((u-.491)*9.508);
        float inside=1.-smoothstep(-.873,.332,arch+.132*breakage);
        float flex=hinge*inside+hock*(1.-inside);
        float edge=1.-.823*outer*outer;
        crowd=flex*(.46+.686*edge)+.183*heel+.359*fetlock;
        float tensile=hinge*(1.-inside)+hock*inside;
        zone=.127+.312*shoulder+.231*shaft+.147*tensile+.864*crowd+.361*flex;
        zone*=smoothstep(.072,.159,u);
        width=clamp(.166+.483*flex+.209*weather,.0,1.);
        // Measure in metres down the shaft. The broad planes of the
        // calf turn with the long axis of the Achilles, the short
        // folds above the pastern wrap around it from the other side.
        float arc=atlas.w>.005 && atlas.w<.26?(atlas.w-.01)*50.:u*1.56;
        float lengthwise=f+.47*outer*arch+.29*outer;
        float ribbon=.382*shoulder-.263*hinge+.413*shaft-.171*hock+.153*heel;
        float curl=sin(13.126*arc+3.41*f-.831*outer);
        float tendons=sin(4.737*lengthwise+3.279*outer+3.07*arc);
        pull=.032*f+.038*outer*outer+.154*arch*ribbon;
        pull+=.018*curl+.02*tendons+.029*outer*shaft;
        float pinch=.473*tendons+.527*curl+.61*breakage+.167*grain;
        float fork=sin(21.76*arc-2.89*lengthwise+.722*curl);
        float gathering=smoothstep(-.674,.681,pinch+.613*fork);
        zone*=.252+1.034*gathering;
        sheet_end=1.207-.847*gathering;
        station=arc+pull-.013*fork;
        turn=.243*arch+.611*outer*hinge+.332*lengthwise*shoulder;
        lead=.531*f-.393*outer;
        gait=.116+1.041*crowd+.304*flex+.423*shoulder+.172*shaft+.064*tensile;
        gait*=smoothstep(.093,.194,u);
        sheet=arc+arch*(.061+.137*ribbon)+.032*outer*outer+.035*lengthwise;
        sheet-=.017*curl+.026*tendons-.044*outer*rear*shaft;
        // The strands of the flexors diverge near the knee and gather
        // over the ankle. Fine creases there turn with the cords.
        float groove=.821*f+.714*outer+.364*arch*outer;
        float oblique=groove-.631*rear*(u-.426)+.184*ribbon;
        cords=(.093+.691*shaft+.371*heel+.227*tensile)*(.819-.413*gathering);
        cords*=smoothstep(.22,.38,u)*(1.-smoothstep(.809,.932,u));
        cord_phase=3.473*oblique+.427*lengthwise+.147*curl-.183*tendons;
        cord_phase+=.184*fork+.237*breakage+1.051*fray;
    }
    float wave=station*11.557+.291*sin(22.463*station+lead)+.25*turn+.587*swirl+.191*modulate+.234*slope_noise;
    float mask=clamp(.467+.569*weather+.35*breakage+.313*modulate,.04,1.18);
    vec4 major=hide_ridge(wave+fray,width,mask);
    float fine_wave=wave*2.417+.476*cos(6.84*station+.657*turn)+.48*lead+fray*1.456;
    float phase=neutral.w<1.5?fine_wave:cord_phase;
    vec4 minor=hide_ridge(phase,1.-width,clamp(1.61-1.232*weather+.261*grain,.27,1.14));
    vec4 valley=major+.413*minor*(1.-step(1.5,neutral.w));
    // The upper cuff and flank share the same phase. Follow the
    // insertion of the gluteals forward into the stifle. The scapula
    // slopes the other way into the elbow. Unequal shoulders of the
    // fold slide past one another and fade near each extensor.
    float lateral=abs(p.x);
    float fan=mix(.807,-.738,smoothstep(-.327,.364,p.z));
    float across=p.z*fan;
    float broadside=.873*p.y+across-.361*lateral;
    float shear=sin(4.527*p.z+6.338*p.y+2.773*lateral+.437*breakage);
    float swell=sin(5.323*p.y-3.147*p.z-3.551*lateral+.389*shear);
    float sweep=broadside+.029*shear+.051*swell+.043*sin(7.133*lateral-2.237*p.z);
    float split=.619*sin(9.27*p.z-5.644*p.y+4.069*lateral)+.736*breakage+.246*grain;
    float pleat=sweep*8.147;
    float spur=sin(2.116*pleat+3.427*swell+1.817*shear+1.89*across);
    float bind=smoothstep(-.409,.873,shear*.414-.373*swell+.814*split+.973*spur);
    vec4 joint=hide_ridge(pleat+.137*spur+.134*sin(13.414*sweep)+1.213*fray,.341,
            (.532+.451*weather+.154*grain)*(.054+1.016*bind));
    valley=mix(valley,joint,seam);
    zone=mix(zone,.633+.142*swell,seam);
    // Secondary runs cross the crest obliquely. Their thin ends
    // dwindle where a deeper crease has already picked up the slack.
    float runout=p.y+.226*fan+.507*across-.172*lateral-.062*shear;
    runout+=.046*cos(6.157*p.y+3.596*p.z)+.051*swell;
    float drift=fray*.713+.067*weather+.032*fine.g+.063*breakage;
    float broad=sheet*5.064+.146*sin(10.114*sheet+.78*lead)+.121*turn;
    float shoulder_phase=runout*4.9+.153*sin(11.849*runout-.517*shear);
    float tapered=sin(2.798*shoulder_phase+.673*shear-.783*split+1.317*swell);
    shoulder_phase+=.113*tapered;
    float disjoint=.243*weather+.489*grain+.487*breakage+.312*modulate;
    float local=clamp(.694+disjoint,.123,1.126);
    vec4 broad_ridge=hide_pleat(broad+drift,.081+.027*width,turn,local)*sheet_end;
    float gathered=.614*swell-.728*shear-.776*split+.883*tapered;
    float wear=clamp(.677+.321*weather+.351*breakage+.169*grain,.146,1.117);
    float remnant=smoothstep(-.689,.57,gathered);
    vec4 shoulder_ridge=hide_pleat(shoulder_phase+drift,.089,swell,wear);
    broad_ridge=mix(broad_ridge,shoulder_ridge,seam);
    gait=mix(gait,(.763+.149*shear)*(.046+.994*remnant),seam);
    // Measure strain once the shape is fixed. Moving the phase
    // would make the wrinkles crawl over the coat as an elbow bends.
    float strength=hide_compression(p,posed);
    float strain=1.+strength*(.353+.481*crowd*(1.-seam));
    vec4 lines=valley*zone+minor*(.368*cords*(1.-seam));
    float cut=clamp((lines.y+.759*broad_ridge.y*gait)*strain,.0,1.421)*depth;
    float profile=(lines.x+.924*broad_ridge.x*gait)*depth;
    tint*=clamp(1.+.152*profile*strain-.102*cut,.537,1.284);
    tint=mix(tint,tint*vec3(.903,.947,1.027),.473*cut);
    slope+=(lines.zw+.924*broad_ridge.zw*gait)*(.00442*depth*strain);
    occlusion*=1.-.334*cut;
    roughness+=cut*.117-.064*profile;
}
