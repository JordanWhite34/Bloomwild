// Generate authoring cages for Blender and the deterministic island data for Godot.
import * as T from 'three'
import {mkdirSync,writeFileSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {Forms,rot} from './source/render/forms'
import {skullDetail,dorsal,legs,tailEnd,type Skeleton} from './source/render/animal'
import {frameFor,attach,surfaceFrame} from './source/render/anatomy'
import {blueprint,partNames,defaultParts,slots,patterns,features,pupils,earTypes,noses,parts,skillNames,skills,type Blueprint} from './source/game/genome'
import {limits,naturalPalettes,bodyPlans,applyPlan,coats,postureNames} from './source/game/design'
import {bestiary,species} from './source/game/bestiary'
import {chapters,levelNames,trials} from './source/game/journey'
import {springs,populate} from './source/game/entities'
import * as inspector from './source/game/workshop'
import {sites,nest,course,regions,biome,elevation,trail,regionKeys} from './source/world/island'
import {yard} from './source/world/geology'
import {dist,advance,type Point} from './source/math'
import {props,obstacles} from './source/world/flora'
import {template} from './source/render/plants'
import {Understory} from './source/render/understory'
import {fruit,remains,fossil,den,wildBloom,bud} from './source/render/landmarks'
import {soil,spires} from './source/render/terrain'
import {Light} from './source/render/light'
import {icon,drawings,custom} from './source/ui/icons'
import {clamp} from './source/math'
const project=fileURLToPath(new URL('../Godot/',import.meta.url))
const stage=process.env.BLOOM_STAGE||fileURLToPath(new URL('../work/',import.meta.url))
mkdirSync(stage,{recursive:true})
const assets=project+'assets/'
const rounding=(_:string,n:unknown)=>typeof n==='number'?Number(n.toFixed(6)):n
const json=(path:string,obj:unknown)=>writeFileSync(path,JSON.stringify(obj,rounding))
for(const name of Object.keys({...drawings,...custom})){
 const svg=icon(name,84).replace('<svg ','<svg xmlns="http://www.w3.org/2000/svg" ').replaceAll('currentColor','#ffffff')
 writeFileSync(assets+'icons/'+name+'.svg',svg)
}
const samples=bodyPlans.map((q,i)=>{let g=blueprint();applyPlan(g,i);return {...q,model:g}})
json(assets+'catalog/wilds.json',{base:blueprint(),plans:samples,parts,slots,partNames,defaultParts,skills,skillNames,patterns,features,pupils,earTypes,noses,limits,naturalPalettes,coats,postureNames,bestiary,species,chapters,levelNames,trials,springs,sites,nest,course,regions,...inspector})
const manifest:Record<string,any>={}
const data=(a:ArrayBufferView)=>Buffer.from(a.buffer,a.byteOffset,a.byteLength)
function exportMesh(name:string,geo:T.BufferGeometry,group='botany'){
 const arr=geo.attributes,k=arr.position.count,idx=geo.index!.array
 const attr=arr.traits
 const array=new Float32Array(k*13)
 for(let i=0;i<k;i++){
   const w=attr.getY(i)
   const pt=arr.position,c=arr.pigment
   array.set([pt.getX(i),pt.getY(i),pt.getZ(i),c.getX(i),c.getY(i),c.getZ(i),0,0,0,
       attr.getZ(i),group==='botany'?w:attr.getX(i),w>=1?Math.floor(w)-1:0,w>=1?w%1:0],i*13)
 }
 save(name,group,array,new Uint32Array(idx))
}
function save(name:string,group:string,vertices:Float32Array,index:Uint32Array){
 if(!vertices.length||!index.length)throw Error(name+' empty')
 manifest[name]={group,n:vertices.length/13,count:index.length}
 writeFileSync(stage+'/'+name+'.cage',Buffer.concat([data(vertices),data(index)]))
}
function library(name:string,make:(model:Blueprint)=>Forms,labels?:string[]|RegExp,center?:number[]){
 const create=(base:string,under:string,accent:string)=>{
   const g=blueprint()
   Object.assign(g.form,{coat:base,belly:under,accent})
   g.iris=accent
   return make(g)
 }
 const black='#000000',white='#ffffff'
 const a=create(black,black,black),x=create(white,black,black),y=create(black,white,black),z=create(black,black,white)
 const v:number[]=[],indices:number[]=[],remap=new Int32Array(a.count).fill(-1)
 const base=center||[0,0,0]
 if(a.count!==x.count||x.count!==y.count||z.count!==x.count)throw Error('Variable topology at '+name)
 for(let i=0;i<a.count;i++){
    const label=a.labels[i]
    if(labels&&!(labels instanceof RegExp?labels.test(label):labels.includes(label)))continue
    const j=i*3
    const gain=(f:Forms)=>((f.col[j]-a.col[j])+(f.col[j+1]-a.col[j+1])+(f.col[j+2]-a.col[j+2]))/3
    const pair=a.data[j+1]
    remap[i]=v.length/13
    v.push(a.pos[j]-base[0],a.pos[j+1]-base[1],a.pos[j+2]-base[2],a.col[j],a.col[j+1],a.col[j+2],
      gain(x),gain(y),gain(z),a.data[j+2],a.data[j],pair>1?Math.floor(pair)-1:0,pair>1?pair%1:0)
 }
 for(let i=0;i<a.ix.length;i+=3){
   const u=remap[a.ix[i]],q=remap[a.ix[i+1]],r=remap[a.ix[i+2]]
   if(u>=0&&q>=0&&r>=0)indices.push(u,q,r)
 }
 save(name,'anatomy',Float32Array.from(v),Uint32Array.from(indices))
}
function rig(g:Blueprint):Skeleton{
 return {...frameFor(g),g,head:[0,0,0],neck:[0,0,0],eyes:[0,0,0],jaw:[0,0,0],ears:[],legs:[],tail:[[0,0,0],[0,0,0],[0,0,0],[0,0,0]],wings:[],size:1}
}
const head=(extra:any={},part:any={})=>(g:Blueprint)=>{
 const f=new Forms()
 Object.assign(g,extra)
 Object.assign(g.form,part)
 skullDetail(f,g,rig(g),'hero')
 return f
}
for(const k of ['socket','irises','lids','brows','cheeks','nosebridge','jaw','lips','whiskers','nape']) library(k,head(),[k])
library('tusks',head({},{mouth:'tusks'}),['tusk'])
for(const k of ['snout','fangs']) library('teeth_'+k,head({},{mouth:k}),['teeth'])
for(const k of pupils)library('pupil_'+k,head({pupil:k}),['pupil'])
for(const k of noses)library('nose_'+k,head({nose:k}),['nose'])
library('beak',head({},{mouth:'beak'}),['nose'])
for(const k of partNames.crown)if(k!=='ears')library('crest_'+k,head({},{crown:k}),['crown'])
for(const k of earTypes)for(const height of ['tall','short'])library('ears_'+height+'_'+k,head({earType:k},{crown:height==='tall'?'ears':'frills'}),/^ear/)
for(const feet of ['paws','webbed','claws','springs']){
 const foot=(g:Blueprint)=>{
   const f=new Forms()
   g.form.feet=feet as any
   const r=rig(g)
   legs(f,g,r,'hero')
   const foot=r.legs[0].foot
   const point=new T.Vector3()
   for(let k=0;k<f.count;k++){
     point.fromArray(f.pos,k*3).sub(new T.Vector3(foot[0],0,foot[2])).applyAxisAngle(new T.Vector3(0,1,0),.061).divideScalar(.867).toArray(f.pos,k*3)
   }
   return f
 }
 library('paw_'+feet,foot,['paw0','pad0'])
 library('claw_'+feet,foot,['claw0'])
}
for(const tail of partNames.tail)library('tail_'+tail,(g)=>{
 const f=new Forms();g.form.tail=tail;tailEnd(f,g,rig(g),'hero');return f
})
for(const back of ['wings','fins'] as const)library('wing_'+back,(g)=>{
 const f=new Forms(),r=rig(g);g.form.back=back;dorsal(f,g,r,'hero')
 for(let i=0;i<f.count;i++){
   const p=r.wings[f.labels[i]==='wing0'?0:1]
   for(let k=0;k<3;k++)f.pos[i*3+k]-=p[k]
 }
 return f
},/^wing/)
for(const type of features)library('detail_'+type,(g)=>{
 const f=new Forms(),r=rig(g)
 const mark={type,zone:'body' as const,u:.5,angle:0,mirrored:false,tilt:0,twist:0,size:1,tone:'accent' as const}
 const {center,base}=surfaceFrame(g,r,mark)
 attach(f,g,r,mark)
 const p=new T.Vector3(),inv=base.invert()
 for(let i=0;i<f.count;i++)p.fromArray(f.pos,i*3).sub(new T.Vector3(...center)).applyMatrix4(inv).toArray(f.pos,i*3)
 return f
})
// The posed field guide is exported by Godot tests/gallery.gd from the native rig.
const vegetation=new T.Scene(),light=new Light(8)
const patches=new Understory(vegetation,light)
const herbs:any={}
for(const [name,row] of (patches as any).rows){
 exportMesh('flora_'+name,row.mesh.geometry)
 herbs[name]=row.items.map(({m,x,z}:any)=>{
   const v=m.elements
   return [x,v[13],z,Math.atan2(v[8],v[0]),v[5]]
 })
}
for(const key of new Set(props.map(p=>p.kind))){
 for(const low of [true,false])exportMesh(key+(low?'_far':''),template(key,low))
}
const horizon=new T.Scene()
spires(light,horizon)
exportMesh('horizon',(horizon.children[0] as T.Mesh).geometry)
for(const type of ['sunfruit','berry','fossil','meat']){
 const f=new Forms()
 if(type==='fossil')fossil(f)
 else if(type==='meat')remains(f)
 else fruit(f,type==='berry')
 exportMesh(type,f.build())
}
exportMesh('nest',den().build())
for(const id of Object.keys(sites) as (keyof typeof sites)[]){
 exportMesh('bloom_'+id,wildBloom(id).build())
 exportMesh('bud_'+id,bud(sites[id].hue).build())
}
const zoo=populate()
const actors=zoo.animals.map(a=>({id:a.id,x:a.x,z:a.z,kind:a.kind,yaw:a.yaw,size:a.size,seed:a.seed,timer:a.timer}))
actors[1].x=-.44;actors[1].z=-18.94
for(const a of actors) {
 if(['nautil','glint'].includes(a.kind)||elevation(a.x,a.z)>.32)continue
 for(let j=0;j<160;j++){
   const theta=2.399963*j,r=.789*Math.sqrt(j+1)
   const x=a.x+Math.sin(theta)*r,z=a.z+Math.cos(theta)*r
   if(elevation(x,z)<.38||obstacles.some(c=>(c.x-x)**2+(c.z-z)**2<(c.r+.68)**2))continue
   a.x=x;a.z=z
   break
 }
}
// Keep the 3.14 m chase around each clutch clear of trunks and boulders.
// Relocate conflicts after generating the ecosystem. This preserves the
// stable food IDs in saved lineages, creature ranges and procedural seeds.
function clearance(p:Point){return Math.min(dist(nest,p),yard(p.x,p.z))}
function meadowEdge(p:Point,limit:number,r:number,block?:Point){
  let best:Point|undefined,score=Infinity
  const h=elevation(p.x,p.z)
  for(let i=0;i<460;i++){
    const q=advance(p,2.39996323*i,.327*Math.sqrt(1+i))
    const d=clearance(q)
    if(d<limit || d>limit+2.45)continue
    const y=elevation(q.x,q.z)
    if(y<.245 || biome(p.x,p.z)!==biome(q.x,q.z))continue
    if(obstacles.some(a=>a!==block&&dist(a,q)<a.r+r+.36))continue
    if(zoo.food.some(a=>a!==p&&dist(a,q)<r+.91))continue
    if(actors.some(a=>dist(a,q)<r+.67))continue
    const cost=dist(q,p)+.51*Math.max(.0,d-limit-.43)+Math.abs(h-y)*1.71
    if(cost<score){best=q;score=cost}
  }
  if(!best)throw Error('No planting site available near '+p.x+', '+p.z)
  return best
}
for(const a of props){
  if(a.kind==='arch'||a.kind==='starTree')continue
  const limit=3.73+a.radius
  if(clearance(a)>=limit)continue
  const block=obstacles.find(v=>dist(v,a)<.0001)
  const q=meadowEdge(a,limit,Math.max(.51,a.radius),block)
  const top=block?block.top-a.y:0
  a.x=q.x;a.z=q.z;a.y=elevation(q.x,q.z)
  if(block){block.x=a.x;block.z=a.z;block.top=a.y+top}
}
for(const f of zoo.food){
  if(clearance(f)>=3.67||f.type==='fossil')continue
  const q=meadowEdge(f,4.04,.263)
  f.x=q.x;f.z=q.z
}
for(const plants of Object.values(herbs) as number[][][]){
  for(const row of plants){
    const y=clearance({x:row[0],z:row[2]})
    row[4]*=.12+.88*clamp((y-1.56)/2.06)
  }
}
json(assets+'catalog/island.json',{trees:props,obstacles,herbs,actors,food:zoo.food})
const N=801,grid=new Float32Array(N*N),atlas=new Uint8Array(N*N*4)
for(let j=0;j<N;j++)for(let i=0;i<N;i++){
 const x=.5*i-200,z=.5*j-224
 const y=elevation(x,z),k=i+j*N
 grid[k]=y
 const c=soil(x,z,y)
 for(let a=0;a<3;a++)atlas[k*4+a]=Math.round(255*clamp(c[a]))
 atlas[k*4+3]=Math.round(255*clamp(trail(x,z)/4))
}
const biomes=new Uint8Array(N*N)
for(let j=0;j<N;j++)for(let i=0;i<N;i++)biomes[j*N+i]=regionKeys.indexOf(biome(i*.5-200,j*.5-224))
writeFileSync(assets+'terrain/island.map',Buffer.concat([data(grid),data(atlas),data(biomes)]))
json(stage+'/cages.json',manifest)
console.log(Object.keys(manifest).length,'meshes,',props.length,'trees and crags,',actors.length,'animals.')

