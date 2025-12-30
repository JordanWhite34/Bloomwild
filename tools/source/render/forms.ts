import * as T from 'three'
import { TAU, lerp, clamp } from '../math'

export type V = [number,number,number]
export type Dye = string | V
export type Paint = Dye | ((x:number,y:number,z:number)=>Dye)
export type Rib = [number,number,number,number,number?]
const inks = new Map<string,V>()
export function rgb(color:Dye):V{
  if(typeof color!=='string') return color
  if(!inks.has(color)){
    const hex = parseInt(color.replace('#',''),16)
    inks.set(color,[(hex>>16)/255, ((hex>>8)&255)/255,(hex&255)/255])
  }
  return inks.get(color)!
}
export function mix(a:Dye,b:Dye,t:number):V{
  const p=rgb(a), q=rgb(b)
  return [lerp(p[0],q[0],t),lerp(p[1],q[1],t),lerp(p[2],q[2],t)]
}
export function tint(a:Dye,t:number):V{
  const p=rgb(a)
  return [p[0]*t,p[1]*t,p[2]*t]
}
export const fade=(a:Dye,b:Dye):Paint=>((_x,y)=>mix(a,b,0.5+0.5*y))
export const add=(a:V,b:V):V=>[a[0]+b[0],a[1]+b[1],a[2]+b[2]]
export function rot(yaw:number, pitch=0,roll=0){
  return new T.Matrix4().makeRotationFromEuler(new T.Euler(pitch,yaw,roll,'YXZ'))
}
const v3 = new T.Vector3()
export function transform(point:V,m?:T.Matrix4):V{
  if(!m) return point
  v3.set(...point).applyMatrix4(m)
  return [v3.x,v3.y,v3.z]
}

// Build a draw call from many organic solids. Pigments are authored in display space.
export class Forms{
  pos:number[]=[]
  col:number[]=[]
  data:number[]=[]
  ix:number[]=[]
  joint=0
  wind=0
  shine=0
  detail=1
  label=""
  labels:string[]=[]
  get count(){ return this.pos.length/3 }
  vertex(x:number,y:number,z:number,c:Dye){
    const color=rgb(c)
    this.labels.push(this.label)
    this.pos.push(x,y,z)
    this.col.push(color[0],color[1],color[2])
    this.data.push(this.joint,this.wind,this.shine)
  }
  rings(start:number,n:number,rows:number){
    for(let y=0;y<rows;y++)for(let j=0;j<n;j++){
      const a=start+y*n+j,b=start+y*n+(j+1)%n
      this.ix.push(a,b,a+n,a+n,b,b+n)
    }
  }
  bulb(center:V,r:V,paint:Paint,m?:T.Matrix4,steps=12,distort?:(x:number,y:number,z:number)=>number){
    const n=Math.max(this.detail<.5?4:5,Math.round(steps*this.detail)), rows=Math.max(this.detail<.5?3:4, Math.ceil(n*.65))
    const base=this.count
    for(let k=0;k<=rows;k++){
      const phi=Math.PI*k/rows
      const y=Math.cos(phi)
      const w=Math.max(0.0001,Math.sin(phi))
      for(let j=0;j<n;j++){
        const theta=j*TAU/n, x=Math.cos(theta)*w, z=Math.sin(theta)*w
        const t=distort?distort(x,y,z):1
        v3.set(x*r[0]*t,y*r[1]*t,z*r[2]*t)
        if(m)v3.applyMatrix4(m)
        this.vertex(v3.x+center[0],v3.y+center[1],v3.z+center[2],
          typeof paint==='function'?paint(x,y,z):paint)
      }
    }
    this.rings(base,n,rows)
  }
  ball(p:V,r:number,col:Paint,steps=10){
    this.bulb(p,[r,r,r],col,undefined,steps)
  }
  // Oriented rings with smoothly transported major and minor axes.
  stem(ribs:Rib[], paint:Paint, sides=9, axis:V=[1,0,0]){
    const n=Math.max(4,Math.round(sides*this.detail)),base=this.count
    const dir=new T.Vector3(),u=new T.Vector3(...axis),v=new T.Vector3()
    for(let i=0;i<ribs.length;i++){
      const a=ribs[i],b=ribs[Math.max(i-1,0)],c=ribs[Math.min(i+1,ribs.length-1)]
      dir.set(c[0]-b[0],c[1]-b[1],c[2]-b[2]).normalize()
      if(Math.abs(u.dot(dir))>.999)u.set(0,0,1)
      if(Math.abs(u.dot(dir))>.999)u.set(0,1,0)
      v.crossVectors(dir,u).normalize()
      u.crossVectors(v,dir).normalize()
      const rx=Math.max(.0001,a[3]),ry=Math.max(.0001,a[4]??a[3])
      for(let j=0;j<n;j++){
        const x=Math.cos(j*TAU/n),z=Math.sin(j*TAU/n)
        const w=rx*x,d=ry*z
        this.vertex(a[0]+u.x*w+v.x*d,a[1]+u.y*w+v.y*d,a[2]+u.z*w+v.z*d,
          typeof paint==='function'?paint(x,2*i/(ribs.length-1)-1,z):paint)
      }
    }
    this.rings(base,n,ribs.length-1)
  }
  // Wall of a curved blade or a surface strip, optionally creased at the middle.
  ribbon(rows:[V,V][],paint:Paint,doubleSided=true){
    const base=this.count
    rows.forEach(([a,b],i)=>{
      const y=2*i/(rows.length-1)-1
      this.vertex(...a,typeof paint==='function'?paint(-1,y,0):paint)
      this.vertex(...b,typeof paint==='function'?paint(1,y,0):paint)
    })
    for(let i=0;i<rows.length-1;i++){
      const a=base+i*2
      this.ix.push(a,a+1,a+2,a+2,a+1,a+3)
    }
    if(doubleSided){
      const start=this.count
      for(let i=base;i<start;i++){
        this.vertex(this.pos[i*3],this.pos[i*3+1],this.pos[i*3+2],[this.col[i*3],this.col[i*3+1],this.col[i*3+2]])
      }
      for(let i=0;i<rows.length-1;i++){
        const a=start+i*2
        this.ix.push(a,a+2,a+1,a+2,a+3,a+1)
      }
    }
  }
  // Transform only the just-built part, leaving earlier geometry in place.
  place(start:number,origin:V,m:T.Matrix4,scale=1) {
    for(let i=start*3;i<this.pos.length;i+=3){
      v3.fromArray(this.pos,i).multiplyScalar(scale).applyMatrix4(m)
      this.pos[i]=origin[0]+v3.x
      this.pos[i+1]=origin[1]+v3.y
      this.pos[i+2]=origin[2]+v3.z
    }
  }
  build() {
    const g=new T.BufferGeometry()
    g.setAttribute('position',new T.Float32BufferAttribute(this.pos,3))
    g.setAttribute('pigment',new T.Uint8BufferAttribute(this.col.map(v=>Math.round(255*clamp(v))),3,true))
    g.setAttribute('traits', new T.Float32BufferAttribute(this.data,3))
    g.setIndex(this.ix)
    g.computeVertexNormals()
    g.computeBoundingSphere()
    return g
  }
}
