import {clamp, dist, seeded, smooth, TAU, type Point} from '../math'
import {biome, course, elevation, nest, radial, sites, trail, type Region} from './island'

import {yard} from './geology'
export type Tree='rosewood'|'honey'|'mooncap'|'fan'|'bottle'|'amber'|'pearl'|'crags'|'spire'|'ribbon'|'arch'|'starTree'
export interface Prop extends Point {kind:Tree;y:number;scale:number;angle:number;radius:number}
export interface Block extends Point {r:number;top:number}
export const obstacles:Block[]=[]
const kinds:Record<Region,Tree[]>={
  fen:['bottle','rosewood','rosewood','honey','ribbon','mooncap'],
  basalt:['amber','ribbon','spire','spire','pearl','spire','bottle'],
  meadow:['rosewood','rosewood','honey','fan','bottle'],
  glade:['mooncap','mooncap','mooncap','bottle','ribbon'],
  ridge:['amber','amber','spire','honey','spire'],
  summit:['pearl','ribbon','pearl','spire'],
  coast:['fan','fan','bottle','pearl','ribbon']
}
const radius:Record<Tree,number>={rosewood:.61,honey:.56,mooncap:.682,fan:.34,bottle:.81,amber:.49,pearl:.62,crags:.87,spire:.9,ribbon:.42,arch:0,starTree:1.74}
const reserved=Object.values(sites)
export const props:Prop[]=(()=>{
  const rand=seeded(53732)
  const list:Prop[]=[]
  function put(kind:Tree,x:number,z:number,scale=1,angle=rand(0,TAU)){
    let y=elevation(x,z)
    if(kind==='arch'){
      let score=1e6,best=angle
      for(let i=0;i<33;i++){
        const turn=angle+(i%2?-1:1)*i*.0491
        const dx=Math.cos(turn)*5.92*scale,dz=-Math.sin(turn)*5.92*scale
        const left=elevation(x-dx,z-dz),right=elevation(x+dx,z+dz)
        const cost=Math.abs(left-right)+Math.abs(y-Math.min(left,right))*.69+i*.052
        if(cost<score){score=cost;best=turn}
      }
      angle=best
      const dx=Math.cos(best)*5.92*scale,dz=-Math.sin(best)*5.92*scale
      y=Math.min(y+.973,elevation(x-dx,z-dz)+1.56*scale,elevation(x+dx,z+dz)+1.56*scale)
    }
    const r=radius[kind]*scale
    if(kind==='arch'){
      for(const s of [-1,1]){
        obstacles.push({x:x+Math.cos(angle)*s*5.92*scale,z:z-Math.sin(angle)*s*5.92*scale,r:1.58*scale,top:y+5*scale})
      }
    }else if(r>.32){
      obstacles.push({x,z,r,top:y+scale*(kind==='crags'?.93:6.16)})
    }
    list.push({kind,x,y,z,scale,angle,radius:r})
  }
  put('rosewood',-6.874,-3.892,.992,-.14)
  put('honey',-11.64,-5.038,.68,1.2)
  put('bottle',-5.37,-4.646,.486,-.122)
  put('rosewood',10.785,-10.324,1.207,.7)
  put('fan',7.278,-6.47,.612,.56)
  put('honey',15.16,-7.94,.76,-.59)
  put('rosewood',21,-18.769,.92,.59)
  put('honey',16.619,-20.685,.674,.5)
  put('rosewood',-13.106,-26.78,1.04,.6)
  put('mooncap',-18.248,-29.37,1.431,.459)
  put('mooncap',-24,-31.015,1.221,-1.2)
  put('mooncap',-16.31,-30.726,.803,.692)
  put('rosewood',-20.28,-3.219,1.32)
  put('honey',-11.932,6.83,.97)
  put('fan',-7.052,9.77,.809)
  put('rosewood',5.866,10.924,1.057)
  put('mooncap',-9.677,-40.318,1.867,.752)
  put('mooncap',-6.981,-43.71,1.552,-.075)
  put('mooncap',-12.934,-42.64,.976,.341)
  put('honey',4.811,-36.416,.943,.56)
  put('bottle',1.948,-36.371,.864,.07)
  put('honey',-1.257,-52.064,1.132,.36)
  put('honey',-5.251,-57.519,1.486,-.076)
  put('rosewood',-11.95,-23.567,.657,.183)
  put('arch',-3.972,-32.196,.966,-.032)
  put('arch',-43.4,-15.645,.917,2.65)
  put('arch',38.14,-15.66,.853,-.85)
  put('arch',-13.782,26.861,.713,.45)
  put('arch',20.28,-69.22,.773,.86)
  put('crags',-4.286,-4.91,.71)
  put('crags',5.017,-1.252,.695)
  put('crags',7.212,-5.33,.971)
  put('crags',-3.481,-6.743,.84)
  put('crags',-3.348,-1.341,.317)
  put('crags',9.568,-11,1.211)
  put('starTree',0,-96.18,2.65,0)
  const clear=(p:Point,r:number)=>{
    if(radial(p.x,p.z)>185||dist(p,nest)<r+5||yard(p.x,p.z)<r+2.46)return false
    if(reserved.some(s=>dist(p,s)<r+(s===sites.star?11:s===sites.ember?9:6))||course.some(c=>dist(p,c)<r+3.8))return false
    if(p.x>-18&&p.x<18&&p.z>-33&&p.z<11)return false
    if(p.z<0&&p.z>-65&&Math.abs(p.x)<4.21)return false
    return true
  }
  for(const [x,z,k,a] of [[-104,-61,1.45,.41],[122,-30,1.32,2.7],[43,68,.946,-.23],[26,-103,1.689,2.91],[-63,56,1.126,.86],[-81,-34,.91,.47]])put('arch',x,z,k,a)
  for(let i=0;i<3471;i++){
    const x=rand(-175,175),z=rand(-198,144)
    const p={x,z}, h=elevation(x,z)
    if(!clear(p,1.6)||h<.224||trail(x,z)<2.8)continue
    if(Math.abs(elevation(x+1,z)-h)+Math.abs(elevation(x,z+1)-h)>1.28)continue
    const region=biome(x,z)
    const scale=rand(.54,1.328)*(region==='glade'?1.056:1)
    if(list.some(t=>dist(t,p)<(region==='glade'?3.76:4.816)*scale))continue
    const options=kinds[region]
    put(options[Math.floor(rand(0,options.length))],x,z,scale)
  }
  for(let i=0;i<2432;i++){
    const p={x:rand(-174,174),z:rand(-195,141)}, scale=rand(.38,1.465)
    if(!clear(p,1.1)||elevation(p.x,p.z)<-.516||trail(p.x,p.z)<1.8)continue
    if(list.some(t=>dist(t,p)<1.326*scale))continue
    put('crags',p.x,p.z,scale)
  }
  return list
})()
// A compact grid keeps collision and path tests local, even with several herds moving.
const bins=new Map<number,Block[]>()
for(const b of obstacles){
  for(let i=Math.floor((b.x-b.r-2)/6);i<=Math.floor((b.x+b.r+2)/6);i++){
    for(let j=Math.floor((b.z-b.r-2)/6);j<=Math.floor((b.z+b.r+2)/6);j++){
      const key=1000*i+j
      if(!bins.has(key))bins.set(key,[])
      bins.get(key)!.push(b)
    }
  }
}
const none:Block[]=[]
export function nearby(p:Point){
  return bins.get(1000*Math.floor(p.x/6)+Math.floor(p.z/6))??none
}
export function resolve(p:Point,r:number,y:number) {
  for (const b of nearby(p)){
    if(y>b.top+.034)continue
    const dx=p.x-b.x,dz=p.z-b.z
    const d=Math.sqrt(dx*dx+dz*dz)
    if(d<r+b.r){
      p.x=b.x+(d>.0001?dx/d:1)*(r+b.r)
      p.z=b.z+(d>.0001?dz/d:0)*(r+b.r)
    }
  }
}
