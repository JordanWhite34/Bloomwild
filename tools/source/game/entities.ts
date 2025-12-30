import {advance,bearing,clamp,dist,seeded,TAU,type Point} from '../math'
import {biome,nest,sites,radial,elevation,type Site,type Region} from '../world/island'
import {nearby,props,resolve} from '../world/flora'
import {bestiary,type Species} from './bestiary'
import type {Blueprint,Part} from './genome'

export type Mood='idle'|'walk'|'run'|'sleep'|'follow'|'graze'|'alert'|'windup'|'lunge'|'rest'|'flee'|'dead'|'bond'|'roar'|'leap'
export interface Animal extends Point {
  id:string
  kind:Species
  home:Point
  yaw:number
  size:number
  mood:Mood
  timer:number
  target:Point
  stride:number
  pace:number
  health:number
  hit:number
  blink:number
  sing:number
  pain:number
  venom:number
  aggressive:number
  attackClock:number
  attacks:number
  aggro:string
  tame:number
  ally:boolean
  age:number
  airborne:number
  recoil:number
  spin:number
  alert:number
  boss:boolean
  seed:number
}
export type FoodType='sunfruit'|'fossil'|'meat'|'berry'
export interface Food extends Point{
  id:string
  type:FoodType
  cooldown:number
  angle:number
  size:number
}
export interface Player extends Point{
  yaw:number
  health:number
  food:number
  dna:number
  fruits:number
  stamina:number
  name:string
  model:Blueprint
  owned:Part[]
}
export interface Progress {
  seen: Species[]
  friendships: Species[]
  rivals: Species[]
  zones:Region[]
  fossils:string[]
  blooms:Site[]
  stage:number
  level:number
  met:number
  eaten:number
  defeated:number
  friends:number
  bestTime:number
  songBest:number
  earned:number
  mutations:number
  distance:number
  rescued:number
  history:string[]
  finished:boolean
}
export type Target={kind:'animal';data:Animal}|{kind:'food';data:Food}|{kind:'site';data:Site}|{kind:'nest'}|{kind:'spring';data:number}
export type SkillButton='bite'|'sing'|'dash'|'sense'
export type Action=SkillButton|'jump'|'use'|'offer'
export type Sfx='eat'|'dig'|'bite'|'chomp'|'hurt'|'dash'|'hop'|'splash'|'step'|'welcome'|'sense'|'death'|'lost'|'grow'|'adjust'|'tap'|'rest'|'win'|'trill'|'roar'|'duet'|'chime'|'ring'|'reveal'|'pulse'|'flap'|'whoosh'|'friendly'|'warn'
export interface Input{
  x:number
  z:number
  running:boolean
  jumpHeld:boolean
  view:number
}
export type Particle='heal'|'splash'|'crumb'|'hearts'|'dust'|'hit'|'spark'|'music'|'leaves'|'pollen'|'stars'
export type GameEvent=
  | {type:'sfx';sound:Sfx;rate:number;gain:number}
  | {type:'burst';at:Point;particle:Particle;count:number;h:number}
  | {type:'ring';at:Point;radius:number;color:string;duration:number}
  | {type:'text';at:Point;label:string;color:string;h:number}
  | {type:'toast';label:string;icon:string;tone:string}
  | {type:'banner';title:string;detail:string;icon:string}
  | {type:'note';pitch:number;from:'player'|'animal'}
  | {type:'shake';force:number}
  | {type:'save'}
  | {type:'finish'}
  | {type:'faint'}
  | {type:'trial';site:Site}
  | {type:'focus';at:Point;duration:number}
export const springs:Point[]=[{x:-7.7,z:-31.42},{x:17.5,z:-59.3},{x:16.78,z:12.33},{x:-48.6,z:-51},{x:-16.38,z:-77.5},{x:44.6,z:-23.7},{x:3.39,z:-65.1}]
export const wildSpots:[Species,number,number,number][]=[
  ['puffle',-3.136,-5.261,1],['puffle',-2.647,-12.89,1],
  ['mippit',4.986,-7.824,1],['mippit',10.691,-14.007,1],
  ['brist',1.212,-21.343,1],
  ['puffle',-9.12,8.8,3],['mippit',17.73,6.35,3],['brist',-7.864,21.67,2],
  ['puffle',-9.447,-24.58,2],['brist',15.669,-22.532,3],['puffle',2.67,-36.81,2],
  ['nautil',-26.81,8.2,3],['nautil',-54.79,30.833,3],['nautil',-47.26,43.62,2],
  ['glint',-38.34,26.7,2],['glint',-72.55,15.84,2],['glint',-47.63,-.65,2],
  ['pipkin',-31.21,-18.854,3],['pipkin',-42.156,-38.166,3],['pipkin',-66.43,-52.28,2],
  ['vesper',-26.5,-50.4,2],['vesper',-56.85,-22.447,2],['vesper',-38.08,-61.85,1],
  ['cinder',37.433,-26.72,2],['cinder',62.108,-47.21,2],['cinder',36.53,12.91,1],
  ['grazer',31.265,-7.122,3],['grazer',52.093,-48.25,2],['grazer',25.26,-49.995,2],
  ['zephyr',-9.118,-68.64,2],['zephyr',13.524,-78.346,2],['zephyr',-22.76,-85.08,2],
  ['cinder',36.22,-72.751,1],['brist',-19.268,48.624,2],['glint',-31.68,56.21,2],
  ['grazer',62.166,17.636,2],['puffle',12.038,53.77,3],['vesper',-81.747,-8.843,2],
  ['pipkin',-85.88,-33.541,2],['nautil',-43.77,53.01,2],['cinder',77.47,-5.262,2],
  ['grazer',-5.8,69.84,4],['nautil',21,81,5],['mippit',33,93,3],['cinder',104,-36,3],['mippit',37,102,5],
  ['vesper',-98,-81,3],['cinder',82,-80,3],['pipkin',-92,-77,4],['glint',-100,80,3],['zephyr',-6,-125,4],
  ['puffle',-128,18,3],['grazer',-46,-91,3],['brist',72,1,3],['glint',104,-48,4],['nautil',-53,111,3]
]
export function makeCreature(kind:Species,at:Point,id:string,seed:number,boss=false):Animal{
  const info=bestiary[kind]
  return {
    ...at,id,kind,home:{...at},yaw:seed*TAU,size:info.size*(boss?1:.873+.214*seed),seed,
    mood:'idle',timer:1.374+seed*4,target:{...at},stride:seed*6,pace:0,health:info.health,
    hit:0,blink:0,sing:0,pain:0,venom:0,aggressive:0,attackClock:0,attacks:0,aggro:'',tame:0,
    ally:false,age:0,airborne:0,recoil:0,spin:0,alert:0,boss
  }
}
export function populate(){
  const rand=seeded(8158)
  const animals:Animal[]=[],food:Food[]=[]
  for(const [k,x,z,n] of wildSpots)for(let j=0;j<n;j++){
    const p=advance({x,z},rand(0,TAU),j===0?0:rand(1.821,5.162))
    resolve(p,.77,elevation(p.x,p.z))
    const a=makeCreature(k,p,'a'+animals.length,rand())
    if(animals.length<4){
      a.yaw=(x<0?.652:-.798)+rand(-.261,.23)
      a.timer=5.63+rand(0,6.05)
      a.size*=1.139
    }
    animals.push(a)
  }
  function add(type:FoodType,x:number,z:number,size=rand(.71,1.15)){
    const p={x,z}
    resolve(p,.576,elevation(x,z))
    food.push({...p,id:'f'+food.length,type,cooldown:0,angle:rand(0,TAU),size})
  }
  add('sunfruit',3.239,-1.719,.923)
  add('sunfruit',.522,-6.62,.854)
  add('sunfruit',-3.413,-1.997,.821)
  add('sunfruit',6.944,-14.526,.864)
  add('sunfruit',-3.747,7.874,1.061)
  add('sunfruit',5.924,3.718,.914)
  add('fossil',2.856,-12.112,.887)
  add('fossil',-5.651,8.041,1.121)
  add('fossil',-1.771,-23.781,1.128)
  add('fossil',14.85,1.73,1.128)
  add('fossil',-13.881,-.243,1.073)
  const valid=(p:Point)=>{
    if(radial(p.x,p.z)>177||elevation(p.x,p.z)<.126)return false
    if(dist(p,nest)<3.33||dist(p,{x:0,z:0})<11.68)return false
    if(Object.values(sites).some(site=>dist(site,p)<5.3))return false
    return !nearby(p).some(o=>dist(o,p)<o.r+.68)
  }
  for(let j=0;j<2295;j++){
    const p={x:rand(-172,172),z:rand(-185,140)}
    if(!valid(p)||food.some(o=>dist(o,p)<4.381))continue
    const kind=rand()
    add(kind<.144?'fossil':kind<.359?'berry':'sunfruit',p.x,p.z)
  }
  return {animals,food}
}
export const freshInput=():Input=>({x:0,z:0,running:false,jumpHeld:false,view:Math.PI})
export const freshProgress=():Progress=>({seen:[],friendships:[],rivals:[],zones:['meadow'],fossils:[],blooms:[],
  stage:0,level:1,met:0,eaten:0,defeated:0,friends:0,bestTime:0,songBest:0,earned:0,mutations:0,distance:0,rescued:0,history:[],finished:false})
