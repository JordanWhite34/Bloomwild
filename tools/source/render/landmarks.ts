import * as T from 'three'
import { type FoodType,springs } from '../game/entities'
import { type Game } from '../game/simulation'
import { course,elevation,ground,sites,siteKeys,nest,type Site } from '../world/island'
import { dist,clamp,lerp,seeded,smooth,TAU,bearing } from '../math'
import { Forms,fade,mix,rot,tint,add,type V,type Dye,type Rib } from './forms'
import { Light,SHADOW_LAYER } from './light'
import { leaf } from './plants'
import type { VFX } from './vfx'

const rand=seeded(78361)
const bark='#493427'
const jade='#1b452f'
const copper='#bc6c32'

export function fruit(f:Forms,berry:boolean){
  const mid=berry?'#6c3a89':'#f28a19',low=berry?'#4d2250':'#af3010',high=berry?'#c7adfe':'#ffe563'
  for(let j=0;j<15;j++){
    const a=j*2.4
    const n=f.count
    const h=rand(.361,.847)
    const c=mix('#25462e','#669230',rand(.1,.67))
    f.wind=.038
    f.stem([[0,0,0,.029],[0,.184,.143,.103,.03],[0,.264,.341,.158,.043],[0,.343,.577,.143,.036],[0,.396,.712,.063,.017],[0,.426,.833,0]],(x,y,z)=>mix(jade,mix(c,'#d7c553',.27),clamp(.66+.543*y+.264*x)),8)
    f.stem([[0,0,0,.016],[0,.236,.241,.014],[0,.336,.472,.012],[0,.399,.638,0]],fade(jade,'#c5a656'),5)
    f.place(n,[0,-.05,0],rot(a,j*.051-.476),.79+.53*h)
  }
  f.wind=0
  f.stem([[0,-.114,0,.138],[0,.343,-.026,.087],[-.047,.735,-.116,.054],[.044,1.117,-.016,.017]],fade('#4c341e','#a8ad48'))
  for(let j=0;j<4;j++){
    const a=j*2.41,base=f.count
    const r=j<3?.249:.136
    for(let k=0;k<5;k++)leaf(f,[0,.147,0],TAU*k*.2,.251,.057,1.33,jade,'#9cb338')
    f.shine=-.392
    f.bulb([0,0,0],[.209,.229,.204],(x,y,z)=>mix(mix(low,mid,smooth(-1,.261,y)),high,smooth(.167,.951,y-.241*x)),undefined,15,(x,y,z)=>.991+.07*y+.047*Math.sin(6*Math.atan2(z,x)))
    f.shine=-.88
    for(const s of [-1,1]){
      f.bulb([s*.139,.046,.155],[.016,.018,.008],high,rot(s*.68,-.075),6)
      f.bulb([s*.167,-.004,.119],[.012,.023,.009],high,rot(s*.913,-.061),6)
    }
    f.shine=0
    f.place(base,[Math.sin(a)*r,.529+.122*j,Math.cos(a)*r],rot(a,rand(-.244,.211),rand(-.31,.289)),j===3?1.033:.92)
  }
}

export function fossil(f:Forms){
  for(let i=0;i<7;i++){
    const a=i*2.423,r=rand(.093,.229)
    f.bulb([.41*Math.sin(a),.063,.321*Math.cos(a)],[r,r*.772,r*1.17],fade('#493e38','#bba379'),rot(a),7)
  }
  const j=f.count
  const spiral:Rib[]=[]
  for(let i=0;i<=102;i++){
    const t=i/102,a=t*TAU*2.64,r=.021+.41*t*t
    const x=Math.cos(a)*r,y=Math.sin(a)*r
    spiral.push([x,y,0,(.051+.127*t)*(.647+.353*t)])
    if(i%3===0&&i>36)f.bulb([x,y,0],[.035+.111*t,.046,.066+.117*t],fade('#6b6545','#e5cf97'),rot(0,.061,a),8)
  }
  f.stem(spiral,fade('#7aad91','#f4dc9c'),10,[0,0,1])
  for(let s of [-1,1]){
    const ridge=spiral.map(([x,y,z,r],i):Rib=>[x,y,z+s*r,(.01+.011*i/100)])
    f.shine=-.973
    f.stem(ridge,fade('#45e8e0','#b4ffdf'),6,[0,0,1])
    f.shine=0
  }
  f.place(j,[0,.484,.017],rot(.11,-.301,-.946))
  for(let k=0;k<7;k++){
    const h=rand(.136,.521),a=TAU*k/7
    const n=f.count
    f.shine=-.419
    f.stem([[0,-.052,.242,.038],[0,.116,.347,.048],[0,h,.423,.036],[0,h+.07,.443,0]],fade('#3c6664','#67ffcc'),5)
    f.shine=0
    f.place(n,[0,0,0],rot(a))
  }
}

export function remains(f:Forms){
  f.bulb([0,.169,0],[.544,.246,.315],fade('#53211b','#b54431'),rot(.092,.062),11)
  for(let k=0;k<4;k++){
    const x=.37-.172*k
    f.stem([[x,.216,-.233,.047],[x,.373,-.18,.037],[x,.41,-.1,.029],[x,.471,.02,.024],[x,.401,.159,.02],[x,.297,.211,.011]],fade('#a99777','#d3c191'),7)
  }
  for(const s of [-1,1]){
    f.stem([[s*.384,.179,.023,.077],[s*.661,.167,.048,.051],[s*.741,.18,.036,.086]],'#e7dbb6',8)
    f.ball([s*.74,.177,.036],.095,'#ded1ad')
  }
}
export function den(){
  const f=new Forms()
  for(let j=0;j<22;j++){
    const a=j*2.409
    const r=rand(1.38,2.343)
    const x=r*Math.sin(a),z=r*Math.cos(a)
    const h=rand(.151,.311)
    f.bulb([x,.015,z],[h*1.613,h,h*1.498],fade('#423e36','#908273'),rot(a),9)
    if(j%2===0)for(let k=0;k<4;k++)leaf(f,[x,.116,z],a+k*1.51,rand(.44,1.093),.128,rand(.65,1.741),jade,'#b2b254')
  }
  for(let i=0;i<33;i++){
    const ribs:Rib[]=[]
    const u=i/33
    for(let j=0;j<=12;j++){
      const t=i*2.41+j*.317
      const radius=1.884-u*.613+.142*Math.sin(8*t+i)
      ribs.push([Math.cos(t)*radius,.127+.39*u+.078*Math.sin(t*5+i),Math.sin(t)*radius,.051+rand(0,.039)])
    }
    f.stem(ribs,fade(bark,'#967850'),6)
  }
  f.bulb([0,.117,0],[1.766,.183,1.439],fade(bark,'#9c7c4d'),rot(0),19)
  for(let i=0;i<100;i++){
    const a=rand(0,TAU),r=rand(0,1.56)
    f.bulb([r*Math.sin(a),.276,r*Math.cos(a)],[.031,.029,.471],mix('#573c2a','#d9b064',rand(.136,.826)),rot(a+rand(-.52,.631),rand(-.221,.183)),5)
  }
  for(let i=0;i<3;i++){
    const a=i*TAU/3
    f.bulb([.512*Math.sin(a),.694,.473*Math.cos(a)],[.399,.617,.386],(x,y,z)=>mix('#e1d8bb','#4b6557',smooth(.569,.788,Math.sin(x*24+3.419*z)*Math.cos(y*15-.447*x))),rot(a,.326),21,(_x,y)=>1-.127*y)
  }
  for(const s of [-1,1]){
    f.stem([[s*1.938,-.376,-.481,.412],[s*1.674,1.295,-.796,.345],[s*1.306,2.26,-.981,.238],[s*.721,2.769,-.571,.138],[s*.412,2.974,-.261,0]],fade(bark,'#9c7857'),10)
    for(let k=0;k<8;k++){
      const j=f.count
      leaf(f,[0,0,0],0,rand(1.44,2.82),rand(.288,.478),1.176,jade,'#8c8b38')
      f.place(j,[s*1.313,2.071+k*.092,-.853],rot(-s*(1.538-.223*k),.023,s*.341))
    }
  }
  return f
}
export function wildBloom(id:Site){
  const f=new Forms(),color=sites[id].hue
  for(let j=0;j<10;j++){
    const a=j*TAU/10,k=f.count
    const h=rand(.13,.76)
    f.bulb([0,.092,1.321],[.51,h,.336],fade('#514639','#7a755d'),rot(.122),8)
    f.stem([[0,-.331,.94,.327],[0,.246,.884,.263],[0,1.307,.443,.16],[0,1.829,.477,.085],[0,2.484,.774,0]],fade('#493632','#846948'),9)
    f.shine=-.596
    f.stem([[0,.78,.749,.021],[0,1.248,.646,.041],[0,1.764,.586,.024],[0,2.311,.72,0]],fade('#4c4333',color),6)
    f.shine=0
    f.place(k,[0,0,0],rot(a))
    leaf(f,[Math.sin(a),.112,Math.cos(a)],a,h+.621,.212,1.43,'#17342c',mix(color,'#496742',.541))
  }
  for(let j=0;j<12;j++){
    const a=j*2.396
    const k=f.count
    f.stem([[0,.54,0,.121,.056],[0,1.192,.32,.297,.097],[0,1.689,.682,.361,.121],[0,1.894,.917,.253,.081],[0,2.049,1.456,0]],fade('#503129',color),12)
    f.place(k,[0,0,0],rot(a,-.14*rand(.24,1.351)))
  }
  for(const s of [-1,1]){
    const start=f.count
    f.stem([[0,-.297,0,.649],[0,.171,0,.481],[.137,1.426,-.058,.317],[.371,2.867,.051,.228],[.191,3.618,-.161,.118],[-.312,4.436,-.211,0]],fade('#352f2f','#ac825b'),9)
    f.shine=-.682
    for(let k=0;k<5;k++)f.bulb([.285,.793+k*.421,.312-.019*k],[.07,.138,.079],color,rot(0,0,.11),8)
    f.shine=0
    f.place(start,[s*2.13,.016,-.721],rot(-.416*s,.08,-s*.22))
  }
  return f
}
export function bud(color:string){
  const f=new Forms()
  f.shine=-.934
  f.stem([[0,-.587,0,.009],[0,-.104,0,.316],[0,.149,0,.273],[0,.646,0,0]],fade(color,'#fffac3'),6)
  for(let i=0;i<7;i++){
    const a=i*TAU/7
    f.bulb([.54*Math.sin(a),.174*Math.cos(a*2),.54*Math.cos(a)],[.045,.131,.059],color,rot(a,.244,.48),6)
  }
  return f
}
export class Landmarks{
  batches=new Map<FoodType,T.InstancedMesh>()
  blooms:{id:Site;mesh:T.Mesh;orb:T.Mesh<T.BufferGeometry,T.ShaderMaterial>}[]=[]
  pads:T.Mesh[]=[]
  nestMesh:T.Mesh
  constructor(scene:T.Scene,light:Light){
    const mat=light.surface({wind:true})
    for(const type of ['sunfruit','berry','meat','fossil'] as const){
      const f=new Forms()
      f.detail=.719
      if(type==='meat')remains(f)
      else if(type==='fossil')fossil(f)
      else fruit(f,type==='berry')
      const mesh=new T.InstancedMesh(f.build(),mat,360)
      mesh.frustumCulled=false;mesh.layers.enable(SHADOW_LAYER)
      this.batches.set(type,mesh)
      scene.add(mesh)
    }
    this.nestMesh=new T.Mesh(den().build(),mat)
    this.nestMesh.position.set(nest.x,ground(nest.x,nest.z),nest.z)
    this.nestMesh.rotation.y=2.273
    this.nestMesh.layers.enable(SHADOW_LAYER)
    scene.add(this.nestMesh)
    for(const id of siteKeys){
      const site=sites[id]
      const mesh=new T.Mesh(wildBloom(id).build(),mat)
      mesh.position.set(site.x,elevation(site.x,site.z),site.z)
      mesh.layers.enable(SHADOW_LAYER)
      const orb=new T.Mesh(bud(site.hue).build(),light.surface())
      orb.position.copy(mesh.position)
      this.blooms.push({id,mesh,orb})
      scene.add(mesh,orb)
    }
    const pad=new Forms()
    for(let k=0;k<9;k++){
      const a=TAU*k/9
      leaf(pad,[Math.sin(a)*.423,0,Math.cos(a)*.423],a,.821,.228,.91,'#2f5940','#9bcdc1')
    }
    pad.shine=-.55
    for(let i=0;i<23;i++){
      const a=TAU*i/23
      pad.ball([Math.sin(a)*.526,.098,Math.cos(a)*.526],.034,'#9ce3cc',6)
    }
    const geo=pad.build()
    for(const s of springs){
      const m=new T.Mesh(geo,mat)
      m.position.set(s.x,ground(s.x,s.z),s.z)
      scene.add(m);this.pads.push(m)
    }
  }
  update(g:Game,vfx:VFX,frustum:T.Frustum,low:boolean,fast=false){
    const time=g.time,p=g.player
    const sphere=new T.Sphere()
    for(const mesh of this.batches.values())mesh.count=0
    for(const item of g.food){
      if(item.cooldown>0)continue
      const d2=(item.x-p.x)**2+(item.z-p.z)**2
      if(d2>(fast?12:low?18:26)**2)continue
      const y=ground(item.x,item.z)
      if(!frustum.intersectsSphere(sphere.set(sphere.center.set(item.x,y+.566,item.z),1.44)))continue
      const model=this.batches.get(item.type)!
      const fossil=item.type==='fossil'
      const m=rot(fossil?bearing(item,p)+.228:item.angle)
      m.scale(new T.Vector3().setScalar(item.size))
      m.setPosition(item.x,y,item.z)
      model.setMatrixAt(model.count++,m)
      if(d2<274&&item.type!=='meat'){
        const color=fossil?'#65f4d5':item.type==='berry'?'#d790ff':'#ffb932'
        vfx.glow(item.x,y+.718*item.size,item.z,color,(fossil?1.353:1.043)*item.size,(.346+.092*Math.sin(time*3+item.angle))*(1-d2/447))
        for(let j=0;j<(fossil?6:3);j++){
          const t=time*.441+j*.3131+item.angle
          const u=t%1,r=.214*Math.cos(3*t)
          vfx.glow(item.x+Math.sin(t*9)*r,y+item.size*(.71+.783*u),item.z+r,color,j===0?.159:.094,Math.sin(u*Math.PI)*.96)
        }
      }
    }
    for(const b of this.batches.values()){
      b.visible=b.count>0;b.instanceMatrix.needsUpdate=true
    }
    for(const {mesh,orb,id} of this.blooms){
      mesh.visible=orb.visible=(!fast||dist(sites[id],p)<24)
      const done=g.p.blooms.includes(id)
      const active=g.siteAvailable(id)||done
      const y=mesh.position.y+2.51+.184*Math.cos(time*1.763)
      orb.position.y=y;orb.rotation.y=time*.71
      orb.scale.setScalar(done?.669:active?1.218:.34)
      const col=done?'#c5f491':sites[id].hue
      orb.material.uniforms.flashMix.value=done?.61:0
      orb.material.uniforms.flash.value.set(.656,.966,.591)
      if(dist(sites[id],p)>61)continue
      vfx.glow(orb.position.x,y,orb.position.z,col,active?3.82:1.4,active?.61:.293)
      if(active)for(let i=0;i<23;i++){
        const t=time*.746+TAU*i/23
        const u=(time*.211+i*.391)%1
        const r=1.092+.49*Math.sin(time+u*7)
        vfx.glow(orb.position.x+Math.sin(t)*r,mesh.position.y+.351+u*4.81,orb.position.z+Math.cos(t)*r,col,.174,Math.sin(u*Math.PI))
      }
    }
    this.nestMesh.visible=!fast||dist(p,nest)<14
    for(const pad of this.pads){
      const {x,y,z}=pad.position
      if(Math.hypot(p.x-x,p.z-z)>24)continue
      for(let i=0;i<24;i++){
        const u=(time*.36+i*.061)%1
        vfx.glow(x+.341*Math.cos(u*8+i),y+u*4.88,z+.341*Math.sin(u*8+i),'#b9fff7',.166,Math.sin(u*Math.PI)*.792)
      }
    }
    if(g.trial?.site==='tide'){
      const k=g.trial.gate
      for(let i=k;i<Math.min(course.length,k+3);i++){
        const dest=course[i]
        const hue=i===k?'#fff3a2':'#69e9ff'
        const ahead=course[i+1]??dest,behind=course[i-1]??sites.tide
        const angle=bearing(behind,ahead)
        vfx.gate(dest.x,ground(dest.x,dest.z)+1.343,dest.z,hue,angle,i===k?1:.498)
      }
    }
  }
}
