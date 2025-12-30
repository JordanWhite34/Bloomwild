import * as T from 'three'
import { clamp, lerp, noise, seeded, smooth, TAU } from '../math'
import { CENTER_Z, elevation, trail, biome, type Region } from '../world/island'
import { Forms, mix, type V } from './forms'
import { Light } from './light'
import { waves,speckle } from './sky'

const R=120, N=481, dx=2*R/(N-1)
const gradients:Record<Region,[string,string,string]>={
  meadow:['#365338','#899348','#c6b168'],
  glade:['#213e3d','#47706b','#9d7991'],
  ridge:['#713e2e','#a66439','#dca55b'],
  basalt:['#333233','#644336','#947051'],
  fen:['#1e3b3b','#5f8052','#d2a14d'],
  coast:['#315d53','#6c955b','#cdb56b'],
  summit:['#264346','#5b8677','#92a877']
}
export function lawn(x:number,z:number,region=biome(x,z)):V{
  const [shade,green,light]=gradients[region]
  const variation=noise(.24*x,.24*z)*.31+noise(x*.068+7,z*.068+11)*.54+noise(x*.75-5,z*.75+6)*.15
  return mix(mix(shade,green,smooth(.203,.59,variation)),light,smooth(.51,.88,variation))
}
export function soil(x:number,z:number,y:number):V{
  const grass=lawn(x,z)
  const n=noise(x*.247+4,z*.247)
  const d=trail(x,z)
  const dust=mix('#886442','#c49b6c',n)
  const path=clamp(smooth(1.718,.438,d)*.78+smooth(1,.41,d)*.115)
  let col=mix(grass,dust,path)
  const beach=mix('#b48b5a','#dbb989',n)
  col=mix(beach,col,smooth(.131,.791,y+.37*n-.17))
  if(y<0)col=mix(col,'#26716d',smooth(.02,-1,y))
  return col
}
const lookup=/*glsl*/`
  uniform sampler2D field;
  vec4 sampleBiomes(vec2 xz){
    return texture2D(field,(xz-vec2(0.,${CENTER_Z}.))/${2*R+dx}+.5);
  }
`
export function buildTerrain(light:Light,scene:T.Scene){
  const height=new Float32Array(N*N),data = new Uint8Array(N*N*4)
  for(let j=0;j<N;j++)for(let i=0;i<N;i++){
    const x=i*dx-R,z=j*dx-R+CENTER_Z
    const y=elevation(x,z)
    const c=soil(x,z,y)
    const k=i+N*j
    height[k]=y
    for(let v=0;v<3;v++)data[k*4+v]=Math.round(c[v]*255)
    data[k*4+3]=Math.round(255*clamp(.5+y*.2))
  }
  const field=new T.DataTexture(data,N,N,T.RGBAFormat,T.UnsignedByteType)
  field.magFilter=field.minFilter=T.LinearFilter
  field.needsUpdate=true
  const mat=light.surface({terrain:true})
  mat.uniforms.field={value:field}
  mat.uniforms.grain={value:speckle}
  mat.fragmentShader=waves+lookup+mat.fragmentShader.replace("col*=1.012;",/*glsl*/`
    vec2 uv=worldP.xz;
    float speck=cells(uv*6.)-.5;
    float blotch=cells(uv*1.63+.4*speck)-.5;
    vec3 soil=sampleBiomes(uv+blotch*.516+speck*.24).rgb;
    col=(.69*ambient+1.02*key)*soil*(1.+.211*blotch+.143*speck)+.014*vec3(.91,.96,1.);
    float flecks=cells(uv*23.4+blotch);
    float grit=texture2D(grain,uv*.661,-.321).r;
    col*=.869+.146*grit+.101*flecks;
    vec2 dirt=uv*12.;
    dirt.y+=.36*sin(dirt.x*.64+blotch);
    vec2 point=fract(dirt)-.5;
    vec2 cell=texture2D(grain,(floor(dirt)+.5)/256.).rg;
    point+=.37*(.5-cell);
    float stones=smoothstep(.582,.964,cell.x)*(1.-smoothstep(.114,.321,length(point*vec2(.891,1.17))));
    col+=stones*vec3(.131,.126,.115)*(.52+1.82*point.y)*lit;
    float darker=smoothstep(.45,.918,crest(uv*.39+.12*speck));
    col=mix(col,col*vec3(.75,.683,.62),darker*.72);

  `)
  const size=48
  const tiles:{mesh:T.Mesh;near:T.BufferGeometry;far:T.BufferGeometry;cx:number;cz:number}[]=[]
  function build(x:number,z:number,step:number){
    const f=new Forms(), count=size/step
    const startY=(xx:number,zz:number)=>height[clamp(xx,0,N-1)+clamp(zz,0,N-1)*N]
    const normals:number[]=[]
    for(let zz=z;zz<=z+size;zz+=step)for(let xx=x;xx<=x+size;xx+=step){
      f.vertex(xx*dx-R,startY(xx,zz),zz*dx-R+CENTER_Z,'#ffffff')
      const a=startY(xx-1,zz)-startY(xx+1,zz),b=startY(xx,zz-1)-startY(xx,zz+1)
      const norm=Math.sqrt(a*a+b*b+1)
      normals.push(a/norm,1/norm,b/norm)
    }
    for(let j=0;j<count;j++)for(let i=0;i<count;i++){
      const a=i+(count+1)*j,b=a+count+1
      f.ix.push(a,b,a+1,a+1,b,b+1)
    }
    if(step>1){
      const all:number[]=[]
      for(let i=0;i<count;i++)all.push(i)
      for(let i=0;i<count;i++)all.push(count+i*(count+1))
      for(let i=0;i<count;i++)all.push((count+1)**2-1-i)
      for(let i=0;i<count;i++)all.push((count-i)*(count+1))
      const start=f.count
      all.forEach((ii,i)=>{
        f.vertex(f.pos[ii*3],f.pos[ii*3+1]-.92,f.pos[ii*3+2],'#ffffff')
        normals.push(0,1,0)
        const j=(i+1)%all.length
        f.ix.push(ii,all[j],start+i,start+i,all[j],start+j)
      })
    }
    const geo=f.build()
    geo.setAttribute('normal',new T.Float32BufferAttribute(normals,3))
    return geo
  }
  for(let j=0;j<N-1;j+=size)for(let i=0;i<N-1;i+=size){
    const near=build(i,j,1),far=build(i,j,3)
    const mesh=new T.Mesh(far,mat)
    scene.add(mesh)
    tiles.push({mesh,near,far,cx:(i+.5*size)*dx-R,cz:(j+.5*size)*dx-R+CENTER_Z})
  }
  const waterMaterial=new T.ShaderMaterial({
    uniforms:{...light.uniforms,grain:{value:speckle},field:{value:field}},
    vertexShader:/*glsl*/`
      varying vec3 w;
      void main(){
        w=(modelMatrix*vec4(position,1.)).xyz;
        gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);
      }`,
    fragmentShader:waves+lookup+/*glsl*/`
      uniform float clockTime;
      uniform vec3 eye;
      uniform vec3 haze;
      uniform float fogDensity;
      uniform float night;
      uniform float dusk;
      varying vec3 w;
      void main(){
        vec2 uv=w.xz;
        float time=clockTime;
        vec3 view=normalize(eye-w);
        float tilt=1.-abs(view.y);
        vec2 drift=vec2(.026*time,.151*time);
        float wave=cells(uv*vec2(.75,1.62)+drift*1.38);
        float ripples=cells(uv*vec2(1.83,6.71)-drift*1.41+.7*wave);
        float depth=min((.5-sampleBiomes(uv).a)*5.,2.);
        vec3 water=mix(vec3(.372,.676,.585),vec3(.036,.311,.373),smoothstep(.05,1.61,depth));
        float wavelet=cells(uv*vec2(.4,1.1)+drift)*.28+wave*.23;
        water+=vec3(.293,.36,.36)*(wavelet-.21);
        float foamZone=.042+.028*sin(uv.x*2.+time*1.42)+.02*cos(uv.y*3.-time*.91)+.053*wave;
        float shore=1.-smoothstep(foamZone-.013,foamZone+.018,depth);
        float ripple=abs(depth-foamZone*2.7-.087*sin(time*1.43+wave));
        float sparkle=smoothstep(.75,.954,ripples+.269*wave-.055);
        water=mix(water,vec3(.921,.956,.86),.373*shore+.239*(1.-smoothstep(0.,.028,ripple))+.643*sparkle);
        water=mix(water,haze,tilt*tilt*.52);
        water*=mix(vec3(1.),vec3(.274,.434,.636),night);
        water+=vec3(.206,.052,.048)*dusk;
        float fog=1.-exp(-pow(max(0.,length(eye-w)-4.)*fogDensity,1.58));
        gl_FragColor=vec4(mix(water,haze,fog),1.);
      }`
  })
  const water=new T.Mesh(new T.PlaneGeometry(580,580).rotateX(-Math.PI/2),waterMaterial)
  scene.add(water)
  return (x:number,z:number,fast=false)=>{
    for(const tile of tiles){
      const d2=(x-tile.cx)**2+(z-tile.cz)**2
      tile.mesh.geometry=!fast&&d2<37*37?tile.near:tile.far
      tile.mesh.visible=d2<(fast?82:119)**2
    }
  }
}

// Irregular, leaning volcanic columns beyond the playable coast.
export function spires(light:Light,scene:T.Scene){
  const rand=seeded(157)
  const f=new Forms()
  for(let i=0;i<86;i++){
    const a=TAU*i/86+rand(-.053,.05)
    const offset=rand(204,248)
    const x=offset*Math.sin(a),z=CENTER_Z-offset*Math.cos(a)
    const r=rand(11,26), h=rand(8,35)*(Math.abs(Math.sin(a))<.44?.74:1)
    const dx=rand(-.36,.36)*h
    const colors=['#3d454a','#454959','#485d64','#6a6466']
    f.stem([[x,-6,z,r],[x,h*.333,z,r*.77],[x+dx*.44,h*.63,z,r*.51],[x+dx*.84,h*.91,z,r*.21],[x+dx,h,z,r*.089],[x+dx,h+.24,z,0]],
      (_x,y)=>mix('#316883',colors[i%4],.68+y*.26),7)
  }
  const mat=light.surface({})
  mat.uniforms.fogDensity={value:.0098}
  scene.add(new T.Mesh(f.build(),mat))
}
