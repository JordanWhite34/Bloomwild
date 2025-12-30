// Pigment and relief are evaluated at bind-space positions. Markings therefore
// move with the skin and don't slide as the leg, jaw and tail bones move.
export const hide=/*glsl*/`
uniform float hideType;
uniform float pattern;
uniform float patternSize;
uniform vec3 saddle;
uniform vec3 belly;
uniform float torsoY;
uniform vec4 anatomy;
uniform float coatLength;
varying float skinMask;
varying vec3 restNormal;

vec3 pigmentation(vec3 p,vec3 color,vec3 n,vec3 v,float lit,vec3 sunDir){
  float s=1./max(.1,patternSize);
  float longitudinal=p.z/anatomy.x;
  float side=abs(p.x);
  float y=(p.y-torsoY-anatomy.y*clamp(longitudinal,-1.,1.))/anatomy.z;
  float taper=1.-smoothstep(-.381,.007,p.z-anatomy.w);
  float torso=step(.815,skinMask);
  float limb=step(.23,skinMask)*(1.-torso);
  float spine=smoothstep(-.16,.25,y);
  float body=torso*smoothstep(-.407,-.146,y)*taper;
  limb*=smoothstep(-.711,-.247,y)*taper;
  float mask=max(body,limb);
  vec2 uv=vec2(longitudinal+side*.171,y+.77*side);
  float micro=cells(uv*96.)-.5;
  float fold=cells(uv*24.)-.5;
  float mottle=cells(uv*8.2+.167*fold)-.5;
  float spotField=cells(uv*4.2+fold*.16);
  vec3 coal=mix(color*vec3(.38,.439,.502),vec3(.072,.059,.072),.462);
  vec3 pigment=saddle*clamp(.69+lit*.21+.121*dot(n,sunDir),.46,1.12);
  float zebra=0.;
  float fleck=0.;
  if(pattern==1.){
    vec2 coatSpot=uv*6.61*s+vec2(.651*fold+1.1*mottle,.361*mottle);
    float k=cells(coatSpot);
    float a=smoothstep(.476,.624,k);
    float b=smoothstep(.668,.792,k);
    zebra=a*.837;
    fleck=b;
  }else if(pattern==2.){
    float phase=(longitudinal*25.65*s+1.4*sin(5.153*y-1.567*longitudinal)+side*8.915+1.124*mottle+.176*micro);
    float mottling=clamp(.116+.866*spine+.681*spotField-.273*abs(y),0.,1.);
    float curve=sin(phase)+.25*sin(phase*1.936+2.4*y);
    float bar=smoothstep(.237-mottling*.598,.442-mottling*.49,curve);
    float line=smoothstep(.842,.982,curve);
    zebra=bar*mottling;
    fleck=line*smoothstep(.482,.799,spotField+spine*.292);
  }else if(pattern==3.){
    float stripe=side*s+.054*fold+.11*mottle+.081*cos(longitudinal*4.37);
    zebra=1.-smoothstep(.238,.289,stripe);
    fleck=1.-smoothstep(.103,.134,stripe);
  }
  color=mix(color,coal,min(1.,zebra*mask*.93));
  color=mix(color,pigment,fleck*mask*.833);
  float gold=smoothstep(.725,.88,cells(uv*14.1*s+vec2(.21,mottle))+.241*micro);
  color=mix(color,mix(pigment,belly,.271),mask*.75*gold);
  if(pattern>0.){
    float facePlate=smoothstep(-.441,.003,p.z-anatomy.w)*torso;
    float jawLine=smoothstep(.293,.337,side+.042*sin(p.z*26.)+mottle*.042);
    color=mix(color,coal,facePlate*jawLine*.831);
    color=mix(color,pigment,facePlate*jawLine*smoothstep(.49,.91,spotField+fold*.3)*.674);
  }

  // Choose the local grain direction by body region, then stagger rows.
  vec2 local=vec2(p.z+.39*side,p.y+.83*side);
  vec2 q=local*vec2(23.,28.)+vec2(mottle,.371*fold);
  q.x+=mod(floor(q.y),2.)*.5;
  vec2 d=fract(q)-.5;
  d.y+=.104*d.x*d.x;
  float edge=length(vec2(d.x,d.y*1.043));
  float scaleRidge=smoothstep(.324,.462,edge)*(1.-smoothstep(.464,.544,edge));
  float contrast=1.-smoothstep(.33,1.48,length(fwidth(local))*22.);
  float relief=0.;
  float specular=.163;
  if(hideType==0.){
    relief=(.104*d.y-.086*scaleRidge+.033*(.7-edge)+.125*micro)*contrast;
    specular=.236;
  }else if(hideType==1.){
    float grain=cells(local*vec2(76.,43.)+vec2(1.7*fold,1.4*mottle));
    relief=.097*(grain-.5)-.073*abs(fold);
  }else if(hideType==2.){
    float streaks=cells(local*vec2(23.,158.)+vec2(.51*fold,6.*mottle));
    float facets=cos((local.y+.312*local.x)*254.+8.*mottle);
    relief=.174*(streaks-.376)+.075*facets*contrast;
    specular=.109;
  }else if(hideType==4.){
    // Flow changes at the shoulders, haunches and nape.
    float angle=.263*side+.13*sin(4.2*p.z+side*4.)+.35*y;
    vec2 grain=vec2(p.z+.21*y, y+.61*side+.214*cos(p.z*2.53+angle)+.115*angle);
    grain.y+=.025*fold+.046*mottle;
    float fiber=cells(grain*vec2(17./coatLength,216.));
    float tuft=cells(grain*vec2(9.,70.)+vec2(1.8*mottle,.48*fold));
    float fade=1.-smoothstep(.27,1.51,length(fwidth(grain))*87.);
    relief=.256*(fiber-.553)*fade+.177*(tuft-.54)*contrast-.041*abs(mottle);
    specular=.061;
    color+=vec3(.226,.202,.161)*pow(1.-max(0.,dot(n,v)),4.)*lit;
  }else{
    relief=.044*fold;
    specular=.48;
  }
  float roughness=smoothstep(.136,.714,spotField);
  float ndl=max(0.,dot(n,sunDir));
  vec3 halfV=normalize(v+sunDir);
  float shine=pow(max(0.,dot(n,halfV)),hideType==3.?36.:14.);
  float sheen=pow(1.-max(0.,dot(n,v)),3.5);
  float skin=step(.184,skinMask);
  color*=.962+.065*roughness+.141*mottle+.078*fold+.036*micro+relief*mix(.344,1.,skin);
  color+=vec3(.982,.862,.772)*(specular*mix(.394,1.,skin)*shine*lit*(.58+relief*2.8)+.05*sheen*(1.-ndl));
  return color;
}
`
