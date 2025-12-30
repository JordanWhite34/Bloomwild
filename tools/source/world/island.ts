import { clamp, dist, lerp, noise, smooth, type Point } from '../math'

export const CENTER_Z=-24
import {geology,spoor,nestYards} from './geology'
export const EDGE=190
export const seaLevel=0
export const nest={x:-4.1,z:4.5}
export const meadow={x:0,z:0}

export const regions = {
  meadow:{name:'Sunpetal Vale',x:0,z:10,color:'#c2dc67',description:'A sheltered valley full of sunfruit and curious little grazers.'},
  glade:{name:'Mooncap Grove',x:-53,z:-41,color:'#c8a0ff',description:'Violet caps hide shy singers. A familiar tune can bring them close.'},
  coast:{name:'Opal Shallows',x:-52,z:22,color:'#60e6e2',description:'Sheltered lagoons and living reefs. Follow the wild tidal currents.'},
  ridge:{name:'Ember Heights',x:51,z:-33,color:'#ffac67',description:'Fire-red trees grow on the high ground. The hunters here defend their own.'},
  fen:{name:'Glassfen',x:13,z:83,color:'#e0a36d',description:'Tall russet reeds flank the channels of the great delta. Yearlings shelter in the shallows.'},
  basalt:{name:'The Black Sound',x:111,z:-31,color:'#df965c',description:'Volcanic rock rings an old sea vent. Now the herds drink from its sheltered coves.'},
  summit:{name:'The Starfall',x:0,z:-88,color:'#f9db90',description:'A luminous ancient bower above the clouds. Three wild songs sleep in its roots.'}
} as const
export type Region=keyof typeof regions
export const regionKeys=Object.keys(regions) as Region[]
export const sites = {
  grove:{x:-51,z:-41,name:'Echo Bloom',region:'glade',hue:'#d2a2ff'},
  tide:{x:-42,z:20,name:'Tide Run',region:'coast',hue:'#6cf9ff'},
  ember:{x:54,z:-30,name:'Ember Heart',region:'ridge',hue:'#ff915e'},
  star:{x:0,z:-89,name:'Starfall',region:'summit',hue:'#ffdf79'}
} as const
export type Site=keyof typeof sites
export const siteKeys=Object.keys(sites) as Site[]
export const course:Point[]=[
  {x:-45,z:13},{x:-53,z:11},{x:-61,z:13},{x:-68,z:21},{x:-66,z:30},
  {x:-60,z:37},{x:-51,z:37},{x:-43,z:32},{x:-42,z:23}
]
export function radial(x:number,z:number) {
  return Math.sqrt(x*x+(z-CENTER_Z)**2)
}
export function biome(x:number,z:number):Region{
  const m=noise(x*.083,z*.087)*8-4
  if(z>55+Math.min(36,Math.abs(x-5)*.364)+m)return 'fen'
  if(x>82+m+(z>8?(z-8)*.78:Math.max(-z-90,0)*.57))return 'basalt'
  if(z<-61-Math.abs(x)*.42+m)return 'summit'
  if(x>28+z*.092+m)return 'ridge'
  if(x< -20+m)return z< -9-x*.075+m?'glade':'coast'
  return 'meadow'
}
const lakes = [
  [-12.6,-14.7,12.3,9.1],[-23,-21,10.2,7.2],
  [-56,23,14.2,13.6],[-75,28,12,8.4],[-86,36,13,9.3],
  [19,27,13,8.1],[29,29,8,5.2],[12,-49,11,8.4],[-44,-63,9,6.9]
]
function rawHeight(x:number,z:number):number{
  const m=noise(x*.052+1.3,z*.052-4.1)
  const q=noise(x*.116-6.9,z*.116+.74)
  const e=noise(x*.021+6.1,z*.021+8.4)
  const w=smooth(3,25,Math.sqrt(x*x+z*z))
  const zone=smooth(16,66,x+q*6)
  const summit=smooth(-52,-84,z+Math.abs(x)*.45-5*m)
  const west=smooth(-16,-61,x)*smooth(0,-31,z)
  const rough=.62+w*2.55+zone*2.26+west*1.31+summit*2.93
  let y=1.175+(m-.45)*rough+(e-.37)*rough*1.46+(q-.5)*(.136+w*.56)
  y+=zone*(1.56+e*3)+summit*6.03+west*1.73
  y+=Math.exp(-((x-14)**2/119+(z+13)**2/79))*1.74
  y+=Math.exp(-((x+24)**2/110+(z+39)**2/118))*2.35
  y+=Math.exp(-((x-21)**2/180+(z+31)**2/74))*2.83
  // Shelves keep paths underfoot and leave a level arena around each bloom.
  y=lerp(y,1.181+.424*m,smooth(17,36,-x)*smooth(-9,9,z))
  y=lerp(y,1.35+.284*m,smooth(12,29,z)*smooth(-18,-4,x))
  for(const [cx,cz,rx,rz] of lakes){
    const dx=(x-cx)/rx,dz=(z-cz)/rz
    const sq=dx*dx+dz*dz
    if(sq>2.42)continue
    const radius=Math.sqrt(sq)+.249*(m-.5)+.247*(q-.5)+.122*(noise(x*.31,z*.34)-.5)
    const floor=lerp(-1.99,.79,smooth(.36,1.142,radius))
    y=lerp(floor,y,smooth(1,1.51,radius))
  }
  for(const [cx,cz,h] of [[54,-30,5.8],[-51,-41,3.2],[-42,20,1.32],[0,-89,8.44]]){
    const r=(x-cx)**2+(z-cz)**2
    y=lerp(h,y,smooth(12,267,r))
  }
  return geology(x,z,y)
}
// Erode knife edges and relax the fifty-centimetre ground lattice used by
// animals, the trail finder, vegetation and player. Keep the marked ground
// below a grade the animals can actually use, including the young.
const gridN=801
const surface=new Float32Array(gridN*gridN)
const tmp=new Float32Array(surface.length)
function soft(){
  const last=gridN-1
  for(let j=0;j<gridN;j++)for(let i=0;i<gridN;i++){
    const k=i+j*gridN
    tmp[k]=(surface[k]*2+surface[i===0?k:k-1]+surface[i===last?k:k+1])*.25
  }
  for(let j=0;j<gridN;j++)for(let i=0;i<gridN;i++){
    const k=i+j*gridN
    surface[k]=(tmp[k]*2+tmp[j===0?k:k-gridN]+tmp[j===last?k:k+gridN])*.25
  }
}
function erode(){
  const grade=new Float32Array(surface.length)
  for(let j=0;j<gridN;j++)for(let i=0;i<gridN;i++){
    const x=i*.5-200,z=j*.5-224,k=i+j*gridN
    const p=trail(x,z)
    const h=rawHeight(x,z)
    surface[k]=h
    const slope=lerp(.439,.754,smooth(.41,6,p))
    grade[k]=slope*(.934+.177*noise(x*.16,z*.16))
  }
  const original=surface.slice()
  for(let n=0;n<9;n++)soft()
  for(let j=0;j<gridN;j++)for(let i=0;i<gridN;i++){
    const k=i+j*gridN,x=i*.5-200,z=j*.5-224
    const retention=smooth(11,48,Math.hypot(x,z))*(.92-.18*smooth(1.67,14,surface[k]))
    surface[k]=lerp(original[k],surface[k],retention)
  }
  function cap(a:number,b:number){
    const slope=grade[a],gap=surface[b]-surface[a]
    if(Math.abs(gap)>slope){
      const delta=(gap-Math.sign(gap)*slope)
      surface[b]-=delta*.831
      surface[a]+=delta*.169
    }
  }
  for(let pass=0;pass<7;pass++){
    for(let k=gridN+1;k<surface.length;k++){
      cap(k-gridN,k)
      cap(k-1,k)
    }
    for(let k=surface.length-gridN-2;k>=0;k--){
      cap(k+gridN,k)
      cap(k+1,k)
    }
  }
  soft()
  // Protect the 2m resting pads from minor differences in den placement.
  for(const [x,z] of nestYards){
    const k=Math.round(x*2+400)+Math.round(z*2+448)*gridN
    const height=Math.max(.88,surface[k])
    for(let j=-17;j<=17;j++)for(let i=-17;i<=17;i++){
      const at=k+j*gridN+i
      const r=Math.sqrt(i*i+j*j)*.5
      surface[at]=lerp(height,surface[at],smooth(1.57,8.237,r))
    }
  }
}
export function elevation(x:number,z:number):number{
  const a=clamp(x*2+400,0,gridN-1.001),b=clamp(z*2+448,0,gridN-1.001)
  const k=Math.floor(a)+gridN*Math.floor(b),u=a%1,v=b%1
  return lerp(lerp(surface[k],surface[k+1],u),lerp(surface[k+gridN],surface[k+gridN+1],u),v)
}

export function trail(x:number,z:number):number {
  const main=Math.abs(x+2.4*Math.sin(z*.23)+.25*Math.sin(z*.56))
  let d=main+Math.max(z-14,0)*.3+Math.max(-z-43,0)*.4
  // Two migrating paths meet at the natural arch.
  d=Math.min(d,Math.abs(z+32-Math.sin(x*.17)*2.83-.035*x)+Math.max(0,Math.abs(x)-55)*.6,
    Math.abs(z+3+.51*x-2*Math.cos(x*.153))+Math.max(0,x,-x-42)*.51)
  const high=Math.abs(x+3*Math.sin(z*.16)-6*Math.sin(z*.047))
  d=Math.min(d,high+Math.max(0,z+35,-z-91)*.4)
  const ax=x*.083,az=z*.077
  const winding=spoor(x+1.713*(noise(ax,az)-.5),z+1.754*(noise(az,ax)-.5))+.22
  if(radial(x,z)>38)d=Math.min(d,winding*1.219)
  return d+(noise(x*.56,z*.56)-.5)*.68+(noise(x*1.3,z*1.3)-.5)*.19
}

export function ground(x:number,z:number) {
  return Math.max(-.39,elevation(x,z))
}
export const wet=(p:Point)=>elevation(p.x,p.z)<-.18
export function atNest(p:Point){return dist(nest,p)<3.3}
export function clampToIsland(p:Point,r=EDGE){
  const d=radial(p.x,p.z)
  if(d>r){p.x*=r/d;p.z=CENTER_Z+(p.z-CENTER_Z)*r/d}
}
erode()
export const metric=(p:Point,q:Point)=>Math.round(dist(p,q))
