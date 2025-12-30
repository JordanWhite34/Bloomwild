/** Starfall field chart. One map unit is eight metres. Overprinted rock,
 * tree and waterway symbols are rendered at the current zoom in Godot. */
import { createCanvas } from '@napi-rs/canvas'
import { writeFileSync, readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { zstdDecompressSync } from 'node:zlib'
import { seeded, clamp, smooth, lerp, noise, TAU } from './source/math'

const base=fileURLToPath(new URL('../Godot/assets/',import.meta.url))
const book=JSON.parse(readFileSync(base+'catalog/wilds.json','utf8'))
const survey=base+'../art/highlands/'
const unpack=(key:string)=>zstdDecompressSync(readFileSync(survey+key+'.dat'))
const sizes=JSON.parse(readFileSync(survey+'canopy.json','utf8'))
const n=3201,M=n*n
const height=unpack('relief'),field=unpack('field'),canopy=unpack('canopy')
if (height.length!==M*4 || field.length!==M*5 || sizes.trees*32+sizes.obstacles*16!==canopy.length)
  throw new Error("Regenerate the island survey before drawing the atlas.")
const level=new Float32Array(height.buffer,height.byteOffset,M)
for(let i=0;i<M;i++){
  const h=level[i]
  level[i]=h>=0?h*.127+Math.min(1.,h)*.133:h*.456
}
const paints=new Uint8Array(field.buffer,field.byteOffset,4*M)
const biomes=new Uint8Array(field.buffer,field.byteOffset+M*4,M)
const stems=new Float32Array(canopy.buffer,canopy.byteOffset,sizes.trees*8)
const side=Number(process.env.ATLAS_RES||4096)
const chart=createCanvas(side,side)
const ctx=chart.getContext('2d')
const surface=ctx.createImageData(side,side)
const rgba=surface.data
const pixel=400/side
const run=seeded(963234)
type V=[number,number,number]
function hex(s:string):V {
  const v=parseInt(s,16)
  return [(v>>16)&255,(v>>8)&255,v&255]
}
function mix(a:V,b:V,k:number):V {
  k=clamp(k)
  return [lerp(a[0],b[0],k),lerp(a[1],b[1],k),lerp(a[2],b[2],k)]
}
function tint(a:V,k:number):V{return [a[0]*k,a[1]*k,a[2]*k]}
function sample(a:Float32Array,x:number,z:number){
  const u=clamp(x*8,0,n-1.001),v=clamp(z*8,0,n-1.001)
  let i=Math.floor(u)+n*Math.floor(v)
  const k=u%1
  return lerp(lerp(a[i],a[i+1],k),lerp(a[i+n],a[i+n+1],k),v%1)
}
function blur(a:Float32Array,r:number,passes=1) {
  const b=new Float32Array(a),c=new Float32Array(M)
  const scale=1/(r*2+1)
  for(let t=0;t<passes;t++){
    for(let j=0;j<n;j++){
      let sum=0
      for(let i=-r;i<=r;i++)sum+=b[Math.max(0,i)+n*j]
      for(let i=0;i<n;i++){
        c[i+n*j]=sum*scale
        sum+=b[Math.min(n-1,i+r+1)+n*j]-b[Math.max(0,i-r)+n*j]
      }
    }
    for(let i=0;i<n;i++){
      let sum=0
      for(let j=-r;j<=r;j++)sum+=c[i+n*Math.max(0,j)]
      for(let j=0;j<n;j++){
        b[i+n*j]=sum*scale
        sum+=c[i+n*Math.min(n-1,j+r+1)]-c[i+n*Math.max(0,j-r)]
      }
    }
  }
  return b
}
function distance(){
  const f=new Float32Array(M)
  for(let k=0;k<M;k++)f[k]=level[k]>0?0:1e5
  for(let j=1;j<n;j++)for(let i=1;i<n-1;i++){
    const k=j*n+i
    f[k]=Math.min(f[k],f[k-1]+.125,f[k-n]+.125,f[k-n-1]+.17678,f[k-n+1]+.17678)
  }
  for(let j=n-2;j>=0;j--)for(let i=n-2;i>0;i--){
    const k=j*n+i
    f[k]=Math.min(f[k],f[k+1]+.125,f[k+n]+.125,f[k+n+1]+.17678,f[k+n-1]+.17678)
  }
  for(let j=0;j<n;j++){f[j*n]=f[j*n+1];f[j*n+n-1]=f[j*n+n-2]}
  return blur(f,1,2)
}
const dist=distance(),low=blur(level,6,2),hill=blur(level,19,2)
const path=blur(Float32Array.from(level,(_,i)=>paints[i*4+3]/255),1)
const ink=hex('182e2e'),lead=hex('3a4540'),cream=hex('ffeaa8'),shell=hex('f8d299')
const waters=['0f2630','16414b','266067','489996','9ecfbd','f2e4b5'].map(hex)
const marks=new Float32Array(M)
const forest=new Float32Array(M)
for(let j=0;j<stems.length;j+=8){
  const kind=sizes.kinds[stems[j]]
  const x=stems[j+1]+1600,y=stems[j+3]+1792
  const stone=['crags','spire','arch'].includes(kind)
  const r=Math.max(1.7,Math.min(31,(stone?3.9:6.88)*stems[j+4]+stems[j+6]*.549))
  const data=stone?marks:forest
  for(let v=Math.floor(y-r);v<y+r;v++)for(let i=Math.floor(x-r);i<x+r;i++){
    const t=1-((x-i)**2+(y-v)**2)/(r*r)
    if(t>0)data[i+n*v]+=t*t
  }
}
const groves=blur(forest,6,2)
const shelves=blur(marks,4,2)
const palette:Record<string,string[]>={
  meadow:['3a6147','97a855','c8bf77','a1bb77'],
  ridge:['774431','b46f3d','dcac5e','9b895a'],
  coast:['345f59','68935b','c7ba76','7aa977'],
  glade:['264945','49766c','999d76','9b7277'],
  basalt:['424148','70625a','ba8358','a9603c'],
  fen:['375550','64825a','c7ae60','a38748'],
  summit:['5c6660','788675','c3bc97','d3cdad']
}
const patches=Object.keys(book.regions).map(key=>palette[key].map(hex))
let inks=Array.from({length:3},()=>new Float32Array(M))
const shadings=new Float32Array(M)
for(let k=0;k<M;k++){
  const i=k%n,j=(k-i)/n
  const x=.125*i,y=.125*j
  const [dark,mid,light,interest]=patches[biomes[k]]
  const p=noise(x*.079,y*.091),q=noise(y*.033+5.1,x*.027)
  const prop=clamp(.436*p+.724*q+paints[k*4+1]*.00118-Math.min(1.,groves[k])*.421)
  let pigment=mix(mix(dark,mid,smooth(.162,.739,prop)),light,smooth(.64,1.08,prop))
  pigment=mix(pigment,interest,smooth(.38,.754,noise(x*.024+13,y*.039+6))* .651)
  inks.forEach((a,c)=>a[k]=pigment[c])
  const z=Math.max(0,level[k])
  if(level[k]<-.11)continue
  let shadow=0,occlusion=0
  for(let d=3;d<146;d+=d<41?4:11){
    const h=level[Math.max(j-d,0)*n+Math.max(i-Math.round(.89*d),0)]
    const t=6.13*(h-z)/(d*1.32)
    shadow=Math.max(shadow,smooth(.48,.97,t)*(1-d/219))
  }
  for(let a=0;a<8;a++){
    const sa=Math.sin(a*TAU/8),ca=Math.cos(a*TAU/8)
    let slope=0
    for(let len=3;len<=49;len*=2){
      const h=level[clamp(j+Math.round(len*sa),0,n-1)*n+clamp(i+Math.round(len*ca),0,n-1)]
      slope=Math.max(slope,(h-z)*4.77/len)
    }
    occlusion+=Math.atan(slope)
  }
  shadings[k]=(.416*shadow+.027*occlusion)
}
inks=inks.map(a=>blur(a,12,3))
const pen=(h:number,t:number,w=.08)=>{const val=Math.abs(h/t-Math.round(h/t));return 1-smooth(.0,w,val)}
function water(x:number,z:number,h:number,texture:number,grain:number):V{
  const depth=sample(dist,x,z)+.061*texture
  const gust=noise(x*.18,z*.351)
  const offshore=noise(.034*x+7.17,.05*z)
  const d=depth*(1-.29*(gust-.5))+.33*(offshore-.5)+texture*.24
  let col=mix(waters[0],waters[1],.52*smooth(34,6,d)+.27*offshore)
  col=mix(col,waters[2],smooth(16,3,d)*.74)
  col=mix(col,waters[3],smooth(6.51,.32,d)*.82)
  col=mix(col,waters[4],smooth(1.51,.18,d)*.79)
  col=mix(col,waters[5],smooth(-.174,.0,h)*.97)
  const w=depth+.136*texture+.222*(noise(x*.47,z*.55)-.5)
  const bands=(pen(w-.84,2.09,.125)*smooth(7.78,3.44,w)*.38+pen(w-8.16,3.91,.045)*smooth(16,7,w)*.16)*smooth(.11,1,w)
  const hatch=noise(.38*x,.979*z+1.53*gust)
  const line=pen(z+.26*texture+.82*noise(x*.077,z*.038),.88,.188)*smooth(.6,.95,hatch)
  col=mix(col,waters[4],bands*(.3+.84*grain)+line*.233)
  const v=1+.29*(texture-.5)+.061*(hatch-.5)+.09*(offshore-.5)
  return tint(col,v)
}
function land(x:number,z:number,h:number,t:number,grain:number):V{
  let a=x+.377*(noise(x*.89,z*.83)-.5),b=z+.385*(noise(z*.74,x*.81)-.5)
  const dx=sample(level,a+.47,b)-sample(level,a-.47,b)
  const dz=sample(level,a,b+.47)-sample(level,a,b-.47)
  const vx=(sample(low,a+1.,b)-sample(low,a-1.,b))*.5,vz=(sample(low,a,b+1.)-sample(low,a,b-1.))*.5
  const slope=Math.sqrt(dx*dx+dz*dz)
  const high=h-sample(low,a,b),mid=h-sample(hill,x,z)
  const detail=noise(.532*x+13,.44*z+12.52)*.55+noise(1.67*x+32,2.176*z+3.58)*.45
  const stony=clamp(sample(shelves,a,b)*.381+slope*.51+.21*detail+.56*smooth(8,29,h))
  const rise=clamp((.792*dx+.661*dz+.837*vx+1.018*vz)/Math.sqrt(1.+1.48*slope*slope),-1.1,1.)
  const slab=smooth(.388,1.,stony+t*.26)
  const g=clamp(sample(groves,a,b)*.799+sample(forest,a,b)*.731)
  const l=1.+.244*rise-.313*sample(shadings,a,b)+.096*clamp(mid,-1.,1.)+.095*clamp(high,-1.3,.8)-.14*g
  const h2=sample(level,x,z)+.084*(t-.5)+.027*(grain-.5)
  const band=1-smooth(.018,.124,Math.abs(h2-2.21*Math.round(h2/2.21))/Math.max(.16,slope))
  const count=pen(h2,.743,.087)*smooth(.33,1.,slope)
  let col:V=[sample(inks[0],a,b),sample(inks[1],a,b),sample(inks[2],a,b)]
  const cast=mix(hex('7d725f'),hex('bc9e78'),.741*detail+t*.46)
  col=mix(col,cast,.64*slab)
  col=mix(col,hex('efe2bd'),smooth(15,24,h+(detail-.5)*5)*.94)
  const stripe=(h*.11+1.08*(a+.3*noise(a*.28,b*.31))-.61*b+.193*detail)
  const engraving=pen(stripe,1.07,.172)*(.43+.57*slab)*smooth(1.,.371,l)
  const stipple=pen(2.31*a+3.18*b+.173*t,1.26,.172)*smooth(.63,.91,grain)
  const lightness=clamp(l+.291*(t-.5)+.207*(detail-.5)-.076*band-.055*count-.15*engraving-.082*stipple,.498,1.29)
  col=mix(tint(col,lightness),ink,smooth(.904,.511,lightness)*.226)
  col=mix(col,cream,(smooth(1.131,1.371,lightness)+smooth(.366,1.51,high))*.243)
  col=mix(col,shell,smooth(.94,.118,h2+detail*.31)*.8)
  const coast=smooth(.019,.154,h2/(.789+.78*slope))
  col=mix(ink,col,coast*.83+.17)
  const d=sample(path,x,z)
  const dust=smooth(.3,.046,d)
  const fade=smooth(.04,.689,h2)*(1.-smooth(8,16,h2))
  col=mix(col,lead,(1-smooth(.113,.312,d))*.546*fade)
  col=mix(col,cream,fade*dust*(.697+.183*grain))
  return col
}
for(let j=0;j<side;j++)for(let i=0;i<side;i++){
  let k=(i+j*side)*4
  const x=(i+.5)*pixel,z=(j+.5)*pixel
  const grain=run(0,1)
  const t=.37*noise(x*.105,z*.148)+.257*noise(x*.47+.61,z*.66)+.161*noise(x*1.49,z*1.47)+.196*grain
  const h=sample(level,x,z)+.061*(t-.473)
  const c=h<0?water(x,z,h,t,grain):land(x,z,h,t,grain)
  const fleck=(grain-.5)*(h<0?11:23)+run(-3,3)
  for(let u=0;u<3;u++)rgba[k+u]=c[u]+fleck
  rgba[k+3]=255
}
ctx.putImageData(surface,0,0)
writeFileSync(process.env.ATLAS_FILE||base+'plates/starfall.webp',chart.toBuffer('image/webp',94))
console.log('Relief chart',side,'×',side,'from',n*n,'soundings,',sizes.trees,'mapped growths')
