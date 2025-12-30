import * as T from 'three'
import { clamp, lerp, noise, seeded, smooth, TAU, type Random } from '../math'
import { biome, elevation, nest, radial, trail, type Region } from '../world/island'
import { Forms, mix, fade, rot, tint, type V, type Dye, type Rib } from './forms'
import { Light,SHADOW_LAYER } from './light'
import { lawn } from './terrain'
import { leaf } from './plants'

const cos=Math.cos, sin=Math.sin
const grasses:Record<Region,[string,string,string]>={
  meadow:['#1b3825','#707c31','#d0ae51'],glade:['#1b302f','#486052','#9e909a'],
  coast:['#21483d','#557949','#c3ae6a'],ridge:['#4a3524','#a66732','#d9b256'],
  fen:['#1e3b3b','#557345','#b8a252'],basalt:['#282532','#71423a','#b78241'],
  summit:['#1e3938','#476d5f','#8dac82']
}
function tuft(f:Forms,rand:Random,x:number,y:number,z:number,base:Dye,upper:Dye,amount:number,lush:boolean){
  const count=lush?5:3
  const root=tint(base,.886)
  for(let j=0;j<count;j++){
    const a=j*2.41+rand(-.412,.41)
    const k=rand(.52,1.35), thin=rand(.441,.76),h=k*amount
    const sx=rand(-.144,.144),sz=rand(-.144,.144)
    const lean=rand(.037,.37)+.104*x%1*.071
    const w=Math.max(lush?.014:.039,amount*thin*(lush?.115:.231))
    const tip=tint(upper,rand(.891,1.146))
    const nx=cos(a),nz=sin(a)
    const dx=nx*w,dz=nz*w
    const b=f.count, px=x+sx,pz=z+sz
    f.wind=0
    f.vertex(px-dx,y-.094,pz-dz,root)
    f.vertex(px+dx,y-.094,pz+dz,root)
    const tx=px+nz*lean*h*1.337+.234*h,tz=pz-nx*lean*h*1.288
    if(lush){
      const q=.344
      const lx=lerp(px,tx,q),lz=lerp(pz,tz,q)
      const c=mix(base,tip,.41)
      f.wind=.041*k
      f.vertex(lx-dx*.571,y+h*.499,lz-dz*.571,c)
      f.vertex(lx+dx*.571,y+h*.499,lz+dz*.571,c)
      f.wind=.067*k
      f.vertex(tx,y+h,tz,tip)
      f.ix.push(b,b+1,b+2,b+1,b+3,b+2,b+2,b+3,b+4)
    }else{
      f.wind=.073*k
      f.vertex(tx,y+h,tz,tip)
      f.ix.push(b,b+1,b+2)
    }
  }
}

function makeField(x0:number,z0:number,size:number,close:boolean,mat:T.ShaderMaterial){
  const f=new Forms(),rand=seeded(x0*738671+4777*z0+1559)
  const detail=close?7.131:2.421
  for(let i=0;i<size*size*detail;i++){
    const x=x0+rand(0,size),z=z0+rand(0,size),t=trail(x,z)
    if(t<.68&&rand()<.971)continue
    const y=elevation(x,z)
    if(y<-.05||Math.hypot(x-nest.x,z-nest.z)<1.76)continue
    const n=noise(x*.358,z*.358),d=noise(4.81+x*.083,z*.089)
    const [low,hue,high]=grasses[biome(x,z)]
    const sun=n*.354+d*.319+noise(x*.979,z*.931)*.118+rand(-.083,.078)
    const edge=clamp(.092+smooth(.651,1.698,t))
    const base=mix(low,hue,.156+sun*.893),upper=mix(hue,high,smooth(.189,.652,sun))
    const h=edge*(.126+(.227+.238*n)*smooth(.214,.837,n))*rand(.771,1.213)
    if(h<.108&&rand()<.57)continue
    tuft(f,rand,x,y,z,base,upper,h,close)
  }
  const mesh=new T.Mesh(f.build(),mat)
  mesh.frustumCulled=false
  return mesh
}

type Herb='buttercup'|'daisy'|'anemone'|'aster'|'coral'|'pepper'|'iris'|'sunwheel'|'fern'|'mushrooms'|'moonbell'|'rock'|'scatter'|'lotus'|'reeds'|'broadleaf'|'curls'
const flowers:Partial<Record<Herb,[string,string,number]>>={
  buttercup:['#9b5522','#d5992d',6],
  daisy:['#be7831','#eee2bb',7],
  iris:['#47325a','#8f77a1',5],
  aster:['#752943','#b96271',7],
  anemone:['#a52c22','#ce4e31',6],
  sunwheel:['#c34d24','#e3ad37',11]
}
function wildflowers(f:Forms,rand:Random,kind:Herb){
  const sun=kind==='sunwheel'
  const [middle,rim,petals]=flowers[kind]!
  for(let i=0;i<(sun?2:4);i++){
    const t=f.count
    const h=(sun?.874:.37)*rand(.66,1.152),r=(sun?.232:.108)*rand(.741,1.144)
    const x=rand(-.126,.116)
    f.wind=.031
    f.stem([[0,-.083,0,.023],[x*.811,h*.677,-.038,.012],[x,h,0,.013]],fade('#28714b','#95cc24'),4)
    f.wind=.062
    if(sun)leaf(f,[0,.04,0],i*2,.61,.127,.988,'#35854b','#c8e148')
    const k=f.count
    for(let j=0;j<petals;j++){
      const ang=j*TAU/petals,dx=sin(ang),dz=cos(ang),w=r*(sun?.183:.27)
      const l=f.count
      f.vertex(0,0,0,middle)
      f.vertex(dx*r*.65-dz*w,r*.137,dz*r*.65+dx*w,rim)
      f.vertex(dx*r*.65+dz*w,r*.137,dz*r*.65-dx*w,rim)
      f.vertex(dx*r,r*.36,dz*r,rim)
      f.ix.push(l,l+1,l+2,l+1,l+3,l+2,l,l+2,l+1,l+1,l+2,l+3)
    }
    f.shine=-.12
    f.bulb([0,.031,0],[r*.357,r*.267,r*.357],sun?'#ca5c24':'#ffbd20',undefined,5)
    f.shine=0
    f.place(k,[x,h,0],rot(rand(0,TAU),rand(.394,1.244),rand(-.297,.374)))
    const angle=i*2.36
    f.place(t,[.231*sin(angle),0,.231*cos(angle)],rot(angle))
  }
}
function trumpet(f:Forms,rand:Random,blue:boolean){
  const body=blue?'#254a44':'#943a26',rim=blue?'#9abf7b':'#c57935',center=blue?'#ffe0a8':'#fac65d'
  for(let j=0;j<5;j++){
    const t=f.count
    f.wind=.045
    const h=rand(.69,1.167)
    f.stem([[0,0,0,.098],[0,.223,.109,.079],[0,.56,.233,.122],[0,.796,.336,.176],[0,.887,.464,.292],[0,.931,.502,.33],[0,.968,.528,.302],[0,.88,.466,.245],[0,.779,.391,.133],[0,.594,.273,0]],
      (x,y)=>y<.134?mix('#284136',body,1+y):mix(rim,body,smooth(.46,.784,y)),13)
    f.stem([[0,.761,.392,.026],[0,.989,.589,.016],[0,1.168,.714,.017]],fade(rim,center),5)
    f.shine=-.69
    f.ball([0,1.168,.714],.093,center,9)
    f.shine=0
    f.place(t,[0,0,0],rot(j*2.4,j*.132),h*(1.4-j*.141))
  }
  for(let k=0;k<9;k++)leaf(f,[0,-.018,0],k*2.36,rand(.62,1.12),.169,rand(1.2,1.889),'#21425a','#76d89a')
}
function mushrooms(f:Forms,rand:Random,bright:boolean){
  const top=bright?'#a54c25':'#794572'
  for(let i=0;i<6;i++){
    const t=f.count
    f.wind=.02
    f.stem([[0,-.18,0,.189],[.042,.121,.068,.139],[.087,.389,.094,.082],[.123,.547,.036,.067],[.151,.666,0,.16]],
      fade('#614938','#cdb78b'),8)
    f.bulb([.136,.637,0],[.431,.079,.419],fade('#b76446','#ddc194'),rot(0,0,-.116),11)
    f.bulb([.135,.734,0],[.44,.289,.43],fade(bright?'#58261d':'#372446',top),rot(0,0,-.116),14,(_x,y)=>1-.35*y)
    f.shine=-.431
    for(let j=0;j<6;j++){
      const a=2.431*j,r=rand(.096,.311)
      f.bulb([.136+r*sin(a),1.014-r*r*1.36-r*.132*sin(a),r*cos(a)],[.055,.026,.067],bright?'#d2ba85':'#849c94',rot(a,-.521),6)
    }
    f.shine=0
    f.place(t,[.61*sin(i*2.403),0,.61*cos(i*2.403)],rot(i*.321),i===0?1.131:rand(.312,.926))
  }
}

function fern(f:Forms,rand:Random,curly:boolean){
  const light=curly?'#709584':'#91a238',base=curly?'#203432':'#163e27'
  for(let i=0;i<7;i++){
    const t=f.count,steps=curly?26:18
    let x=0,y=0,z=0
    const ribs:Rib[]=[[0,0,0,.026]]
    f.wind=.041
    for(let j=0;j<steps;j++){
      const u=j/steps
      const a=curly?u*u*7.71:.124+u*1.86
      const len=curly?.113-u*.087:.064
      z+=sin(a)*len;y+=cos(a)*len
      ribs.push([x,y,z,.026-u*.02])
      if(j<1||(curly&&j>12))continue
      for(const s of [-1,1]){
        const n=f.count,r=(.067+.123*Math.sin((u+.031)*Math.PI*1.006))*(1-u*.32)
        const c=mix(base,light,u*.631)
        f.vertex(0,0,0,c)
        f.vertex(s*r*.441,-.026,.016,tint(c,1.078))
        f.vertex(s*r*.547,.003,.136,mix(c,light,.657))
        f.vertex(s*r,.051,.138,mix(c,light,.938))
        f.ix.push(n,n+1,n+2,n+1,n+2,n+3,n,n+2,n+1,n+1,n+3,n+2)
        f.place(n,[x,y,z],rot(0,a-Math.PI*.5))
      }
    }
    f.stem(ribs,fade(base,light),4)
    f.place(t,[0,-.043,0],rot(i*2.421,rand(.01,.396)),rand(.73,1.162))
  }
}
function broadleaf(f:Forms,rand:Random){
  f.wind=.06
  for(let i=0;i<13;i++){
    const h=rand(.835,1.119)
    const t=f.count
    const a=i*2.38, mid=mix('#1f3f36','#377346',i/13)
    f.stem([[0,0,0,.041,.026],[0,.24,.04,.13,.056],[0,.48,.079,.216,.069],[0,.687,.201,.236,.071],[0,.805,.287,.193,.046],[0,.893,.417,.106,.028],[0,.916,.587,0]],
      (x,y)=>mix('#172d24',mix(mid,'#85a32d',.46+.38*x),smooth(-1,1,y)),7)
    f.stem([[0,.031,0,.021],[0,.304,.013,.017],[0,.471,.023,.012],[0,.62,.103,.013],[0,.778,.203,0]],fade(mid,'#9ba04d'),4)
    f.place(t,[0,-.079,0],rot(a,.031+i*.105),h)
  }
}
function reed(f:Forms,rand:Random){
  for(let j=0;j<16;j++){
    const a=j*2.43,r=rand(.02,.561)
    const p:V=[sin(a)*r,-.119,cos(a)*r]
    f.wind=.04
    const h=rand(.63,1.642)
    if(j%3===0){
      const t=f.count
      f.stem([[0,0,0,.011],[0,h*.68,.14,.013],[0,h,.183,.007]],fade('#20644d','#b2cf43'),4)
      f.bulb([0,h,.178],[.039,.16,.043],fade('#843945','#ffad3d'),rot(0,.073),7)
      f.place(t,p,rot(a))
    }else leaf(f,p,a,h,.051,rand(.16,.83),'#157865','#ccb750')
  }
}
function lotus(f:Forms){
  f.bulb([0,0,0],[.624,.029,.564],'#50b490',undefined,12)
  for(let j=0;j<12;j++){
    const a=j*2.375
    f.bulb([sin(a)*.161,.165,cos(a)*.161],[.092,.185,.078],fade('#fff2b9','#ff75a9'),rot(a,.471+j*.061),7)
  }
  f.shine=-.64
  f.ball([0,.21,0],.113,'#ffca32',9)
}
function scatter(f:Forms,rand:Random,stone:boolean){
  for(let i=0;i<7;i++){
    const r=rand(.021,.093)
    const hue=stone?mix('#534941','#c3a377',rand()):mix('#cc8939','#af4826',rand())
    f.bulb([rand(-.54,.53),.027,rand(-.53,.49)],[r,stone?r*.411:.012,r*1.41],fade(tint(hue,.72),hue),rot(rand(0,TAU),rand(-.11,.12)),5)
  }
}
export function create(kind:Herb){
  const f=new Forms(),rand=seeded(9078+kind.charCodeAt(0)*41)
  f.detail=.669
  if(kind in flowers)wildflowers(f,rand,kind)
  else switch(kind){
    case 'coral':case 'moonbell':trumpet(f,rand,kind==='moonbell');break
    case 'mushrooms':case 'pepper':mushrooms(f,rand,kind==='pepper');break
    case 'curls':case 'fern':fern(f,rand,kind==='curls');break
    case 'reeds':reed(f,rand);break
    case 'broadleaf':broadleaf(f,rand);break
    case 'lotus':lotus(f);break
    case 'rock':scatter(f,rand,true);break
    case 'scatter':scatter(f,rand,false);break
  }
  return f.build()
}
type HerbPatch={m:T.Matrix4;x:number;z:number}
type GrassTile={near:T.Mesh;far:T.Mesh}
// Stream deterministic flower and grass patches around the player. Inactive tiles
// are kept briefly so turning the camera never reshuffles the meadow.
export class Understory {
  private grass=new Map<number,GrassTile>()
  private fieldMat:T.ShaderMaterial
  private rows=new Map<Herb,{items:HerbPatch[];mesh:T.InstancedMesh}>()
  private lastX=999
  private lastZ=999
  private lastY=999
  private wasFast=false
  private sphere=new T.Sphere()
  constructor(private scene:T.Scene,light:Light){
    this.fieldMat=light.surface({grass:true,twoSided:true})
    this.fieldMat.fragmentShader=this.fieldMat.fragmentShader.replace('n=gl_FrontFacing?n:-n;','')
    const patches=new Map<Herb,HerbPatch[]>(),rand=seeded(248981)
    const plant=(kind:Herb,x:number,z:number,scale:number,a=rand(0,TAU))=>{
      if(!patches.has(kind))patches.set(kind,[])
      const y=kind==='lotus'?.024:elevation(x,z)
      const m=rot(a).scale(new T.Vector3().setScalar(scale)).setPosition(x,y,z)
      patches.get(kind)!.push({m,x,z})
    }
    const field:Record<Region,Herb[]>={
      meadow:['daisy','daisy','daisy','buttercup','buttercup','sunwheel','iris','iris','aster','anemone'],
      coast:['daisy','aster','iris','anemone','buttercup'],ridge:['aster','sunwheel','buttercup','anemone'],
      fen:['aster','daisy','sunwheel','sunwheel','iris'],basalt:['iris','sunwheel','anemone'],
      glade:['aster','iris','iris','daisy'],summit:['daisy','sunwheel','iris']
    }
    const taller:Herb[]=['broadleaf','broadleaf','fern','coral','pepper','curls','moonbell']
    for(let i=0;i<17561;i++){
      const cx=rand(-175,175),cz=rand(-195,145)
      if(radial(cx,cz)>181)continue
      const region=biome(cx,cz)
      const flower=rand()<.73
      const options=flower?field[region]:taller
      const choice=options[Math.floor(rand(0,options.length))]
      const type:Herb=!flower&&region==='glade'&&rand()<.66?'mushrooms':choice
      const count=flower?Math.floor(rand(3,10)):Math.floor(rand(1,4))
      for(let j=0;j<count;j++){
        const x=cx+rand(-2.18,2.18),z=cz+rand(-1.728,1.728)
        if(z>-5&&z<6&&Math.abs(x)<4.98)continue
        const t=trail(x,z)
        const y=elevation(x,z)
        if(y<0){
          if(y>-.925&&rand()<.093)plant('lotus',x,z,rand(.48,1.179))
        }else if(y<(region==='fen'?.649:.295)&&rand()<.64)plant('reeds',x,z,rand(.682,1.23))
        else if(t<1.246){
          if(rand()<.27)plant(rand()<.842?'rock':'scatter',x,z,rand(.39,1.253))
        }else if(y>.133)plant(type,x,z,rand(.461,flower?1.181:1.02))
      }
    }
    // Wild bouquets and bracket ferns around the opening glade.
    for(const [name,x,z,k] of [
      ['fern',-3.91,.866,1.47],['pepper',-3.629,.131,.687],['broadleaf',-3.883,1.617,1.269],
      ['fern',-4.208,.662,1.076],['daisy',-2.851,1.356,1.021],['iris',-2.939,.639,.957],
      ['fern',3.579,2.068,1.636],['broadleaf',4.062,2.262,.93],['buttercup',2.701,1.635,1.114],['anemone',2.194,2.787,.836],
      ['iris',3.197,1.191,.894],['daisy',2.245,1.05,.684],['iris',2.731,2.473,.993],
      ['curls',4.53,.071,1.167],['moonbell',4.782,-.816,.577],['pepper',5.21,-2.215,.964],
      ['coral',6.076,-4.568,.729],['fern',4.285,-1.387,1.141],['broadleaf',5.624,-4.725,.994],
      ['broadleaf',-3.408,-1.206,.773],['fern',-4.16,-3.853,1.41],['iris',-2.561,-1.127,.61],
      ['moonbell',-5.034,-4.017,.804],['fern',-5.217,-1.104,.83],
      ['reeds',-4.141,-6.017,.791],['reeds',-2.239,-7.404,.764],['coral',-3.496,-5.847,.758],
      ['sunwheel',5.373,-3.13,.849],['fern',-2.97,2.851,1.04],['iris',-1.835,.971,.556],['buttercup',-1.874,1.321,.727],
      ['scatter',-1.68,.273,.657],['scatter',1.157,.111,.835],['rock',.168,1.806,.774],
      ['rock',-1.721,.982,1.364],['rock',.991,1.42,.941],['rock',-.811,-1.023,.775],['rock',-.867,-2.013,.885],['rock',1.214,-2.92,.874],['scatter',1.364,-2.148,.718]
    ] as [Herb,number,number,number][])plant(name,x,z,k)
    for(let i=0;i<132;i++){
      const x=rand(-6.6,8.4),z=rand(-7.704,1.471)
      if(Math.hypot(x,z)<2.551||trail(x,z)<1.377||elevation(x,z)<.25)continue
      plant(['buttercup','daisy','iris','aster'][i%4] as Herb,x,z,rand(.391,.876))
    }
    const mat=light.surface({wind:true})
    for(const [kind,items] of patches){
      const mesh=new T.InstancedMesh(create(kind),mat,items.length)
      mesh.frustumCulled=false
      mesh.layers.enable(SHADOW_LAYER)
      scene.add(mesh)
      this.rows.set(kind,{mesh,items})
    }
  }
  update(x:number,z:number,frustum:T.Frustum,low:boolean,fast=false){
    const size=7, reach=low?3:4
    const cx=Math.floor(x/size),cz=Math.floor(z/size)
    for(const tile of this.grass.values())tile.near.visible=tile.far.visible=false
    for(let j=-reach;j<=reach;j++)for(let i=-reach;i<=reach;i++){
      const k=(cx+i)*1000+cz+j
      const tx=(cx+i)*size,tz=(cz+j)*size
      const px=tx+.5*size,pz=tz+.5*size
      const d2=(x-px)**2+(z-pz)**2
      if(d2>(fast?11:low?18:25)**2||!frustum.intersectsSphere(this.sphere.set(this.sphere.center.set(px,elevation(px,pz),pz),6.01)))continue
      let tile=this.grass.get(k)
      if(!tile){
        tile={near:makeField(tx,tz,size,true,this.fieldMat),far:makeField(tx,tz,size,false,this.fieldMat)}
        this.grass.set(k,tile)
        this.scene.add(tile.near,tile.far)
      }
      const near=!fast&&d2<(low?8.4:12.6)**2
      tile.near.visible=near
      tile.far.visible=!near
    }
    if(this.grass.size>72){
      for(const [key,tile] of this.grass){
        const center=tile.near.geometry.boundingSphere?.center
        if(!center||Math.hypot(center.x-x,center.z-z)<30)continue
        for(const m of [tile.near,tile.far]){
          m.geometry.dispose()
          this.scene.remove(m)
        }
        this.grass.delete(key)
      }
    }
    const forward=frustum.planes[0].normal
    const stamp=forward.x+forward.z*3+forward.y*5
    if((this.lastX-x)**2+(this.lastZ-z)**2<.04&&Math.abs(stamp-this.lastY)<.034&&fast===this.wasFast)return
    this.wasFast=fast
    this.lastY=stamp;this.lastX=x;this.lastZ=z
    for(const [kind,{mesh,items}] of this.rows){
      let count=0
      const small=kind in flowers||kind==='scatter'||kind==='rock'
      const max=fast?(small?4.88:6.15):(small?15.15:21.7)*(low?.742:1)
      for(const p of items){
        const dx=x-p.x,dz=z-p.z,d2=dx*dx+dz*dz
        if(d2>max*max)continue
        const y=p.m.elements[13]
        if(!frustum.intersectsSphere(this.sphere.set(this.sphere.center.set(p.x,y+.55,p.z),2.16)))continue
        mesh.setMatrixAt(count++,p.m)
      }
      mesh.count=count
      mesh.visible=count>0
      mesh.instanceMatrix.needsUpdate=true
    }
  }
}
