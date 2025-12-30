export const TAU = Math.PI * 2
export const clamp = (n:number, a=0,b=1) => Math.min(b,Math.max(a,n))
export const lerp = (a:number,b:number,t:number) => a+(b-a)*t
export function smooth(a:number,b:number,t:number){
  const x=clamp((t-a)/(b-a))
  return x*x*(3-2*x)
}
export const wrap = (a:number) => Math.atan2(Math.sin(a),Math.cos(a))
export const damp = (rate:number, dt:number) => 1-Math.exp(-rate*dt)
export interface Point {x:number;z:number}
export const dist =(a:Point,b:Point)=>Math.hypot(a.x-b.x,a.z-b.z)
export const bearing=(a:Point,b:Point)=>Math.atan2(b.x-a.x,b.z-a.z)
export function advance(p:Point,angle:number,n:number) {
  return {x:p.x+Math.sin(angle)*n, z:p.z+Math.cos(angle)*n}
}
export function seeded(seed:number){
  let state = seed | 0
  return (a=0,b=1)=>{
    state = state+0x6d2b79f5 | 0
    let r=Math.imul(state^state>>>15,1|state)
    r= r+Math.imul(r^r>>>7,r|61)^r
    return lerp(a,b,((r^r>>>14)>>>0)/4294967296)
  }
}
export type Random = ReturnType<typeof seeded>
const rng=seeded(99514)
const values = new Float32Array(256*256)
for(let i=0;i<values.length;i++) values[i]=rng()
export function noise(x:number,z:number) {
  let u=Math.floor(x),v=Math.floor(z)
  x=smooth(0,1,x-u)
  z=smooth(0,1,z-v)
  const u0=u&255, u1=(u+1)&255,v0=(v&255)<<8,v1=((v+1)&255)<<8
  return lerp(lerp(values[v0+u0],values[v0+u1],x),lerp(values[v1+u0],values[v1+u1],x),z)
}
