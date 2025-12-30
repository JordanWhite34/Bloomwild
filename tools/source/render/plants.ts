import * as T from 'three'
import { TAU,clamp,lerp,noise,seeded,smooth,type Random } from '../math'
import { props,type Prop,type Tree } from '../world/flora'
import { waves,speckle } from './sky'
import { Forms,mix,fade,rot,tint,type Dye,type V,type Rib } from './forms'
import { Light,SHADOW_LAYER } from './light'

export function leaf(f:Forms,p:V,angle:number,h:number,w:number,bend:number,base:Dye,tip:Dye,skew=0){
  const j=f.count
  const mid=mix(base,tip,.62)
  const c=f.wind
  // Paired faces around a raised central vein.
  const rows=5
  for(let i=0;i<rows;i++){
    const t=i/(rows-1),r=Math.max(.004,Math.sin(t*Math.PI)**.71)*w
    const x=skew*t*t
    const y=t*h-(h*bend*.52)*t*t,z=t*t*bend*h*.654
    const col=mix(base,tip,t)
    f.wind=c*t
    f.vertex(x-r,y,z,col)
    f.vertex(x,y+r*.321,z-r*.174,mix(col,tip,.268))
    f.vertex(x+r,y,z,tint(col,.904))
    if(i>0){
      const a=f.count-6
      f.ix.push(a,a+1,a+3,a+3,a+1,a+4,a+1,a+2,a+4,a+4,a+2,a+5)
      f.ix.push(a,a+3,a+2,a+2,a+3,a+5)
    }
  }
  f.wind=c
  f.place(j,p,rot(angle))
}
const trunk=fade('#3a3029','#70533a')
const bark='#513c2c'
const moss='#2d5031'
const jade='#1b3627'
const citrine='#9fa740'

function roots(f:Forms,n:number,w:number,col:Dye,rand:Random){
  for(let i=0;i<n;i++){
    const base=f.count,r=rand(.83,1.47)
    f.stem([[0,1.841,-.128,.051],[0,1.009,.287,.262],[0,.405,.558,.373],[.066,.197,.794*r,.231],[.233,.074,1.114*r,.139],[.149,-.344,1.757*r,.013]],fade(col,mix(col,'#594261',.71)),7)
    f.place(base,[0,0,0],rot(TAU*i/n+.13),w)
  }
}
function clusters(f:Forms,rand:Random,origin:V,s:number,dark:Dye,mid:Dye,light:Dye,low:boolean) {
  const start=f.count
  const n=low?6:10
  for(let i=0;i<n;i++){
    const ang=i*2.44
    const width=i===0?0:i<4?.745:1.227
    const y=i===0?.59:i<4?.344:rand(-.053,.119)
    const r=i===0?1.51:i<4?1.253:rand(.65,.945)
    const a=rand(.45,.96)
    const shadow=mix(dark,mid,.052+a*.19)
    const sunshine=mix(mid,light,clamp(a-.18*y))
    f.wind=low?0:.052
    f.bulb([width*Math.sin(ang),y,width*Math.cos(ang)],[r,.585*r,.958*r],(x,y,z)=>{
      const fleck=.35*noise(x*6+i,z*7-y*3.5)-.128
      return mix(shadow,sunshine,smooth(-.8,.8,y+fleck))
    },rot(ang,.098),low?7:16,(x,y,z)=>1+Math.cos(x*9+y*5)*Math.sin(z*6.6+i)*.049)
  }
  if(!low){
    // Concave, pointed leaf clusters soften the silhouette of the canopy.
    for(let k=0;k<283;k++){
      const a=k*2.39996,v=rand(-.364,1.0)
      const r=1.92*Math.sqrt(1-v*v)*rand(.872,1.121)
      const x=Math.sin(a)*r,z=Math.cos(a)*r
      const y=.241+1.153*v+.196*Math.cos(4*a)+rand(-.173,.083)
      f.wind=.066
      f.shine=.65
      const color=mix(mid,light,clamp(.328+v*.415+rand(-.107,.115)))
      const shade=mix(dark,mid,clamp(v*.35+.47+rand(-.116,.076)))
      const start=f.count
      const w=rand(.051,.146),h=rand(.178,.367)
      f.vertex(-w,y*0,.114,color)
      f.vertex(0,h*.39,.221,mix(light,color,.772))
      f.vertex(w*.85,0,.162,color)
      f.vertex(0,h*.761,-.083,shade)
      f.vertex(0,-h*.723,.352,mix(color,light,.29))
      f.ix.push(start,start+1,start+3,start+1,start+2,start+3,start,start+4,start+1,start+1,start+4,start+2)
      f.place(start,[x,y,z],rot(a+rand(-.811,.811),v*.64+rand(-.33,.33),rand(-1.18,1.18)))
    }
    f.wind=0
    f.shine=0
  }
  f.place(start,origin,rot(rand(0,TAU)),s)
}
function strands(f:Forms,p:V,rand:Random,col:Dye,n:number,spread:number){
  for(let i=0;i<n;i++){
    const a=rand(0,TAU),x=p[0]+spread*Math.sin(a),z=p[2]+spread*Math.cos(a)
    const length=rand(.791,2.413), y=p[1]
    f.wind=.038
    f.stem([[x,y,z,.051],[x-.134,y-length*.3,z+.066,.042],[x+.052,y-length*.812,z,.028],[x+.05,y-length,z-.055,.018]],fade('#693c66',col),5)
    for(let j=0;j<3;j++){
      const h=(j+1)/3
      f.shine=-.546
      f.bulb([x-.081+.122*h,y-length*h,z+.083-.129*h],[.068,.141,.071],fade(col,'#ffeb9b'),rot(0,.102,rand(-.516,.583)),7)
    }
    f.shine=0
    f.wind=0
  }
}
function umbrella(f:Forms,rand:Random,kind:Tree,low:boolean){
  const [dark,mid,light,fruit]={
    rosewood:['#4c291f','#a44323','#e6a549','#ffce40'],
    honey:['#1d3b27','#687a31','#bab653','#ff8254'],
    amber:['#782f1c','#be5229','#d89338','#ffeb67'],
    pearl:['#1d3d3b','#4b7761','#b1bb8c','#7cfdff'],
    starTree:['#2e4c47','#b05231','#eebd73','#fff975']
  }[kind as 'rosewood'|'honey'|'amber'|'pearl'|'starTree']
  f.shine=.14
  const k=kind==='honey'?-1.02:kind==='amber'?1.58:1.19
  const treeBark=kind==='pearl'?fade('#33526f','#88c0bc'):trunk
  f.stem([[0,-.511,0,.938],[0,.118,0,.774],[-.18*k,1.113,.02,.526],[-.268*k,2.072,.049,.401],[-.034*k,3.137,.174,.362],
    [.421*k,4.12,.246,.323],[.258*k,5.221,.169,.244],[-.149*k,5.977,.116,.081]],treeBark,low?6:13)
  if(!low){
    roots(f,10,1.195,bark,rand)
    const barkInk=mix(bark,'#110d0d',.226)
    for(let k=0;k<15;k++){
      const a=k*TAU/15,dx=Math.sin(a),dz=Math.cos(a)
      const h=rand(.061,.155),t=rand(.42,1.23)
      f.stem([[dx*1.28,-.116,dz*1.281,.129],[.723*dx,.186,.772*dz,h],[.514*dx-.173,.94,.499*dz+h,.113*t],
        [.388*dx-.247,1.942,.37*dz+.093,.093*t],[.338*dx-.03,3.161,.336*dz+.21,.054*t],[.284*dx+.374,4.1,.286*dz+.284,0]],
        fade(barkInk,bark),6)
    }
  }
  for(let j=0;j<4;j++){
    const a=j*2.417+.514
    const y=j===3?5.891:3.852+j*.418
    const r=j===3?.214:2.016-j*.138
    const x=r*Math.sin(a),z=r*Math.cos(a)
    if(j<3)f.stem([[-.218,k>0?2.08:2.221,.151,.291],[-.171+x*.369,y-1.136,.17+z*.36,.276],
      [x*.811,y-.863,z*.83,.207],[x,y-.322,z,.165],[x,y,z,.129]],treeBark,low?5:9)
    f.shine=.48
    clusters(f,rand,[x,y,z],j===3?1.292:rand(.78,1.139),dark,mid,light,low)
    if(!low&&kind==='starTree')strands(f,[x,y,z],rand,fruit,j===3?4:3,1.221)
    f.shine=.14
  }
  f.shine=0
  if(!low){
    for(let i=0;i<3;i++){
      const x=1.63*Math.cos(i*1.975), z=1.43*Math.sin(i*1.975)
      const h=3.49+i*.604
      for(let j=0;j<6;j++){
        const a=i*2.2+j*.29
        const l=rand(.92,1.819)
        const dx=.17*Math.sin(i+j)
        const dz=.06*Math.sin(i-j)
        const start=f.count
        f.stem([[0,0,0,.029],[dx*.3,-l*.4,.038,.022],[dx*.5,-l*.721,-.018,.014],[dx,-l,dz,0]],fade(jade,mid),5)
        for(let k=1;k<10;k++){
          const v=k*.091
          f.bulb([.71*v*dx+(k%2?.072:-.073),-v*l,v*dz],[.093,.146,.033],fade(dark,mid),rot(a+i*.51,0,k%2?.7:-.71),6)
        }
        f.place(start,[x+.7*Math.cos(a),h,z+.7*Math.sin(a)],rot(0))
      }
    }
    for(let k=0;k<23;k++){
    const a=k*2.41
    leaf(f,[Math.sin(a)*.623,.023,Math.cos(a)*.61],a,rand(.581,1.561),rand(.153,.317),rand(.64,1.652),jade,citrine)
    }
  }
}
function mushroom(f:Forms,rand:Random,low:boolean){
  const stem=fade('#3e3545','#b69277')
  f.stem([[0,-.43,0,1.082],[0,.38,0,.793],[-.283,1.629,.174,.534],[-.489,3.186,.293,.412],[-.328,4.137,.202,.626],[.04,4.706,.075,.891],[0,4.926,0,1.534]],stem,14)
  f.bulb([.144,4.592,.025],[2.877,.422,2.564],fade('#724834','#e6ba83'),rot(0,.07,.106),low?10:26)
  f.bulb([.05,5.146,0],[2.861,1.404,2.647],(_x,y,z)=>mix('#432d45','#a05a67',clamp(y*.69+.422+.141*z)),
    rot(0,.057,.111),low?12:27,(_x,y)=>1-y*.372)
  if(!low){
    roots(f,6,.959,'#715c95',rand)
    for(let i=0;i<48;i++){
      const angle=i*2.4, x=Math.sin(angle),z=Math.cos(angle)
      const w=rand(.87,2.392),r=rand(.079,.329)
      f.shine=-.429
      f.bulb([x*w,6.545-w*w*.163+.123*x*w-.057*z*w,z*w],[r,.054,r*1.171],fade('#a66864','#dcb26e'),rot(angle,-.724*w/2.35),8)
    }
    f.shine=0
    strands(f,[0,4.652,0],rand,'#8dfcff',13,2.42)
  }
}
function alienTree(f:Forms,rand:Random,kind:Tree,low:boolean){
  const bottle=kind==='bottle', ribbon=kind==='ribbon'
  const h=ribbon?6.216:bottle?2.169:3.862
  if(bottle){
    f.stem([[0,-.431,0,.574],[0,.421,0,.922],[.074,1.106,-.058,.879],[0,1.513,-.026,.593],[0,2,0,.221],[0,2.22,0,.136]],fade('#315469','#698057'),14)
    for(let j=0;j<(low?0:16);j++){
      const a=TAU*j/16
      f.bulb([.09+Math.sin(a)*.847,1.094+.13*Math.sin(a*4),-.06+Math.cos(a)*.847],[.059,.16,.064],'#b3f684',rot(a,-.2),7)
    }
  }else{
    f.stem([[0,-.43,0,.638],[0,.482,0,.431],[.119,h*.36,.139,.223],[-.266,h*.697,-.126,.159],[0,h*.928,0,.226],[0,h,0,.284]],fade(ribbon?'#40447b':'#44566d',ribbon?'#6d6cdd':'#429373'),10)
    if(!low)roots(f,4,.6,jade,rand)
  }
  const hue=ribbon?'#ff86df':bottle?'#ce7128':'#92f582'
  const n=low?8:18
  const size=bottle?.751:ribbon?.916:1.26
  for(let i=0;i<n;i++){
    const angle=i*TAU*.38
    const c=mix(hue,'#ffe882',(i+1)/n)
    const j=f.count
    f.wind=.106
    leaf(f,[0,0,0],angle,size*rand(1.07,1.67),size*.371,.442+1.59*i/n,ribbon?'#7550be':bottle?'#762d22':'#078285',c)
    f.place(j,[0,h-.226,0],rot(0))
    f.wind=0
  }
  if(!low){
    strands(f,[0,h+.016,0],rand,hue,4,.443)
    f.shine=-.415
    f.bulb([0,h+.306,0],[.287,.613,.286],fade(hue,'#ffecb5'),rot(.43,.134,.074),12)
    f.shine=0
  }
}
function rock(f:Forms,p:V,r:V,rand:Random,a:Dye,b:Dye,low=false){
  const j=f.count
  const sided=low?6:10
  const h=rand(.433,.857)
  f.stem([[0,-.637,0,.765],[0,-.148,0,1.027],[0,h*.683,0,.926],[-.051,h,.054,.701],[-.113,h+.119,.071,.27],[0,h+.146,0,0]],(x,y,z)=>mix(a,b,clamp(.429+.832*y+.084*x+.04*z)),sided)
  for(let k=j*3;k<f.pos.length;k++){
    f.pos[k]*=r[k%3]*rand(.91,1.091)
  }
  f.place(j,p,rot(rand(0,TAU),rand(-.227,.221),rand(-.176,.149)))
}
function crags(f:Forms,rand:Random,spire:boolean,low:boolean){
  for(let i=0;i<(low?2:5);i++){
    const a=i*2.38,w=i===0?0:rand(.72,1.053)
    const r=i===0?1:rand(.24,.651)
    rock(f,[Math.sin(a)*w,.066,Math.cos(a)*w],[r,spire?r*8.89:r,r*.872],rand,spire?'#5d3830':'#383d3c',spire?'#a26d50':'#97877a',low)
    if(!low&&!spire){
      leaf(f,[.69*Math.sin(a),.02,.69*Math.cos(a)],a,.83,.143,1.34,jade,citrine)
    }
  }
}
function arch(f:Forms,rand:Random,low:boolean){
  const archV=fade('#343739','#6f6351')
  for(const s of [-1,1]){
    f.stem([[s*5.98,-2.5,0,2.411,2.548],[s*5.89,.298,0,1.872,2.136],[s*5.642,2.151,0,1.381,1.618],[s*5.23,4.182,0,1.184,1.386],
      [s*4.539,5.732,0,1.153,1.221],[s*3.71,6.78,0,.917,1.104],[s*2.011,7.91,0,1.016],[s*.8,8.311,0,.961],[-s*.131,8.411,0,.817]],archV,low?7:11,[0,0,1])
    for(let i=0;i<8;i++){
      const t=1.532*i/8,y=8.596*Math.cos(t),x=s*5.599*Math.sin(t)
      if(!low)rock(f,[x,y,.21],[1.183,1.864,1.434],rand,'#343738','#746652')
      if(i<5){
        f.bulb([x,y+.818,.033],[1.482,.631,1.496],fade(moss,'#6a7332'),rot(0,0,-s*t),low?7:11)
        if(!low)strands(f,[x,y+.532,.23],rand,i%2?'#75e594':'#efaf5d',3,1.21)
      }
    }
    if(!low)for(let k=0;k<44;k++){
      const a=rand(.16,1.547)
      const y=9.594*Math.cos(a)+rand(-.45,.151),x=s*(6.26*Math.sin(a))
      const ra=rand(.194,.821),z=rand(-.881,1.368)
      f.bulb([x,y,z],[ra*1.36,ra*.89,ra*1.18],fade('#125a60','#787832'),rot(0,0,-s*a),8)
      if(k%4===0){
        const len=rand(.836,3.041)
        const x0=x-s*.625,y0=y-.366
        f.stem([[x0,y0,z+.394,.052],[x0-s*.297,y0-len*.542,z+.353,.028],[x0-s*.232,y0-len,z+.27,0]],fade(jade,'#4fb376'),5)
        for(let j=0;j<9;j++){
          const t=(j+1)/10
          f.bulb([x0-s*.29*t+(j%2?.123:-.139),y0-t*len,z+.398],[.102,.19,.046],fade('#256c56','#8cc845'),rot(0,.243,j%2?.687:-.687),6)
        }
      }
    }
    if(!low)for(let i=0;i<6;i++){
      rock(f,[s*(5.878+rand(-1.319,1.72)),.089,rand(-1.477,1.513)],[1.129,rand(1.241,2.76),1.384],rand,'#373b33','#8a8370')
    }
  }
}
export function template(kind:Tree,low:boolean){
  const f=new Forms(),rand=seeded(kind.charCodeAt(0)+kind.length*715)
  f.detail=low?.688:kind==='arch'?.821:.814
  switch(kind){
    case 'rosewood':case 'honey':case 'amber':case 'pearl':case 'starTree':umbrella(f,rand,kind,low);break
    case 'mooncap':mushroom(f,rand,low);break
    case 'fan':case 'bottle':case 'ribbon':alienTree(f,rand,kind,low);break
    case 'crags':case 'spire':crags(f,rand,kind==='spire',low);break
    case 'arch':arch(f,rand,low);break
  }
  const geo=f.build()
  if(kind==='crags'||kind==='arch'||kind==='spire'){
    const attr=geo.getAttribute('normal')
    for(let i=0;i<attr.count;i++){
      const f=.125
      attr.setXYZ(i,Math.round(attr.getX(i)/f)*f,Math.round(attr.getY(i)/f)*f,Math.round(attr.getZ(i)/f)*f)
    }
  }
  return geo
}
interface PGroup {
  near:T.InstancedMesh
  far:T.InstancedMesh
  items:{p:Prop;m:T.Matrix4}[]
}
export class Garden {
  groups=new Map<Tree,PGroup>()
  private sphere = new T.Sphere()
  constructor(scene:T.Scene,light:Light){
    const mat=light.surface({wind:true})
    mat.uniforms.grain={value:speckle}
    mat.fragmentShader=waves+mat.fragmentShader.replace('if(polish<0.)', /*glsl*/`
      vec2 p=worldP.xz*.654+worldP.xy*vec2(.741,1.)+worldP.zy*vec2(.128,.061);
      float curl=cells(.99*p);
      float roughness=cells(p*7.+.32*curl);
      vec3 moss=vec3(.37,.426,.193)*(.71*ambient+key);
      if(polish>.086&&polish<.21){
        float bark=crest(vec2(13.,2.11)*p+curl);
        col+=vec3(.156,.121,.089)*(smoothstep(.35,.68,bark)-.551);
      }else if(polish>.315){
        vec3 leafColor=base*(.68*ambient+key*.621);
        float leaves=smoothstep(.31,.67,roughness);
        col=mix(col,leafColor,.15)+(.048+.051*bounce)*leaves*vec3(1.,.61,.32);
        col+=vec3(.091,.032,.016)*max(0.,.8-n.y);
      }else if(base.g<.551 && base.r<.611){
        float m=smoothstep(.19,.81,n.y)*smoothstep(.388,.653,curl+.14*roughness);
        col=mix(col,moss,.92*m);
      }
      float grit=cells(p*33.);
      col*=.821+.222*curl+.113*roughness+.137*(grit-.5);
      if(polish<.05)col*=.94+.18*smoothstep(.35,.68,crest(p*3.7));
      if(polish<0.)
    `)
    for(const kind of new Set(props.map(p=>p.kind))){
      const items=props.filter(p=>p.kind===kind).map(p=>({
        p, m:rot(p.angle).scale(new T.Vector3().setScalar(p.scale)).setPosition(p.x,p.y,p.z)
      }))
      const near=new T.InstancedMesh(template(kind,false),mat,items.length)
      const far=new T.InstancedMesh(template(kind,true),mat,items.length)
      near.frustumCulled=far.frustumCulled=false
      near.layers.enable(SHADOW_LAYER)
      scene.add(near,far)
      this.groups.set(kind,{near,far,items})
    }
  }
  update(x:number,y:number,z:number,camera:T.Camera,frustum:T.Frustum,low:boolean,fast=false){
    const dx=camera.position.x-x,dz=camera.position.z-z
    const lenSq=dx*dx+dz*dz
    for(const [kind,{near,far,items}] of this.groups){
      let n=0,m=0
      const tiny=kind==='crags',large=kind==='arch'||kind==='starTree'
      const height=tiny?.719:large?9:6.788,radius=tiny?2.11:large?10.41:4.844
      const farDist=(fast?(tiny?18:47):tiny?43:low?66:92)**2
      const closeDist=(tiny?12:low?12:18)**2
      for(const {p,m:matrix} of items){
        const u=p.x-x,v=p.z-z
        const d2=u*u+v*v
        if(d2>farDist)continue
        if(d2>9*9&&!frustum.intersectsSphere(this.sphere.set(
          this.sphere.center.set(p.x,p.y+p.scale*height*.53,p.z),radius*p.scale)))continue
        if(!tiny&&!large&&d2<lenSq*1.65){
          const q=clamp((u*dx+v*dz)/(lenSq+.00001))
          const sy=lerp(y+.88,camera.position.y,q)
          const wide=(sy>p.y+2.936*p.scale?2.957:1.082)*p.scale
          if(q>.1&&sy<p.y+height*p.scale+1&&((u-dx*q)**2+(v-dz*q)**2)<wide*wide)continue
        }
        if(!fast&&(d2<closeDist||(kind==="arch"&&d2<40*40)||(!low&&kind==='mooncap'&&d2<35**2)))near.setMatrixAt(n++,matrix)
        else far.setMatrixAt(m++,matrix)
      }
      near.count=n;far.count=m
      near.visible=n>0;far.visible=m>0
      near.instanceMatrix.needsUpdate=true;far.instanceMatrix.needsUpdate=true
    }
  }
}
