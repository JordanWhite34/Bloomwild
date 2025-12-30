import * as T from 'three'
import { smooth } from '../math'
import {hide} from './hide'
import {speckle,waves} from './sky'

export const SHADOW_LAYER=1
export interface Surface {
  rig?:T.Matrix4[]
  terrain?:boolean
  grass?:boolean
  flat?:boolean
  wind?:boolean
  twoSided?:boolean
}
const vertex=/*glsl*/`
  attribute vec3 pigment;
  attribute vec3 traits;
  uniform float clockTime;
  uniform mat4 toSun;
  uniform vec3 eye;
  #ifdef RIG
    uniform mat4 pose[48];
    attribute float skinRegion;
    varying vec3 restNormal;
    varying float skinMask;
    varying vec3 restP;
    varying float surfaceDetail;
  #endif
  varying vec3 worldP;
  varying vec3 norm;
  varying vec3 sunP;
  varying vec3 base;
  varying float polish;
  void main(){
    vec4 p=vec4(position,1.);
    vec3 n=normal;
    base=pigment;
    polish=traits.z;
    #ifdef RIG
      skinMask=skinRegion;
      restNormal=normal;
      restP=position;
      surfaceDetail=(traits.x==2.||traits.x==3.)?0.:1.;
      mat4 joint=pose[int(traits.x)];
      if(traits.y>=1.){
        mat4 parent=pose[int(floor(traits.y))-1];
        float weight=fract(traits.y);
        joint=joint*(1.-weight)+parent*weight;
      }
      p=joint*p;
      n=mat3(joint)*n;
    #endif
    #ifdef USE_INSTANCING
      p=instanceMatrix*p;
      n=mat3(instanceMatrix)*n;
      #ifdef USE_INSTANCING_COLOR
        base*=instanceColor;
      #endif
    #endif
    vec3 w=(modelMatrix*p).xyz;
    #if defined(WIND) || defined(GRASS)
      float wave=sin(w.x*.78+w.z*.39+clockTime*1.68)+.44*sin(w.z*2.17+clockTime*2.9);
      w.xz+=traits.y*vec2(wave,.44*wave);
    #endif
    norm=normalize(mat3(modelMatrix)*n);
    #ifdef GRASS
      norm=vec3(0.,1.,0.);
    #endif
    worldP=w;
    sunP=(toSun*vec4(w,1.)).xyz*.5+.5;
    gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);
  }
`
const fragment=/*glsl*/`
  precision highp sampler2DShadow;
  varying vec3 worldP;
  varying vec3 norm;
  varying vec3 sunP;
  varying vec3 base;
  varying float polish;
  uniform vec3 eye;
  uniform vec3 sun;
  uniform float clockTime;
  uniform float night;
  uniform float dusk;
  uniform float storm;
  uniform vec3 haze;
  uniform float fogDensity;
  uniform vec3 flash;
  uniform float flashMix;
  uniform float opacity;
  uniform bool casting;
  uniform bool shadowsOn;
  uniform sampler2DShadow shadowMapTex;
  uniform float pixelSize;
  uniform bool studio;
  #ifdef RIG
    varying vec3 restP;
    varying float surfaceDetail;
    ${waves}
    ${hide}
  #endif
  float lightAt(vec3 projected, float nl){
    if (!shadowsOn || studio) return 1.;
    vec3 rel=abs(projected-.5);
    float p=max(max(rel.x,rel.y),rel.z);
    if(p>=.5)return 1.;
    float bias=.00028+.00052*(1.-nl);
    #ifdef GRASS
      bias+=.00165;
    #endif
    vec3 s=projected-vec3(0.,0.,bias);
    float sunlit=texture(shadowMapTex,s+vec3(-.62,-.34,0.)*pixelSize)
                +texture(shadowMapTex,s+vec3(.34,-.62,0.)*pixelSize)
                +texture(shadowMapTex,s+vec3(.62,.34,0.)*pixelSize)
                +texture(shadowMapTex,s+vec3(-.34,.62,0.)*pixelSize);
    return mix(.25*sunlit,1.,smoothstep(.39,.5,p));
  }
  void main(){
    if(casting){
      gl_FragColor=vec4(1.);
      return;
    }
    vec3 v=normalize(eye-worldP);
    vec3 n=normalize(norm);
    #ifdef DOUBLE_SIDED
      n=gl_FrontFacing?n:-n;
    #endif
    float nl=dot(n,sun);
    float nv=max(0.,dot(n,v));
    float lit=lightAt(sunP,max(0.,nl));
    float diff=smoothstep(-.27,.91,nl);
    float rim=pow(1.-nv,3.);
    float bounce=clamp(.56+.44*n.y,0.,1.);
    vec3 sunlight=mix(vec3(1.,.876,.683),vec3(1.,.62,.37),dusk);
    sunlight=mix(sunlight,vec3(.44,.63,.96),night);
    vec3 ambient=mix(vec3(.477,.445,.4),vec3(.711,.817,.949),bounce);
    ambient=mix(ambient,ambient*vec3(.93,.77,.87),dusk);
    ambient=mix(ambient,ambient*vec3(.45,.51,.68),night);
    float lightPatch=.5+.25*sin(worldP.x*.374+.56*worldP.z+clockTime*.14)+.25*cos(worldP.z*.218-.65*worldP.x+clockTime*.112);
    #ifndef RIG
      lit*=.724+.276*smoothstep(.18,.671,lightPatch);
    #endif
    vec3 key=(.497*diff+.058)*sunlight*lit*(1.-storm*.57);
    vec3 col=base*(ambient*.759+key)+vec3(.021,.021,.045)*(1.-diff*lit);
    col+=.034*vec3(1.,.62,.27)*max(0.,-n.y)*(1.-night);
    #ifdef RIG
      col+=base*(.083+.09*night);
      if(surfaceDetail>.45 && polish>=0.){
        col=pigmentation(restP,col,n,v,lit,sun);
      }
      vec3 specDir=normalize(v+sun);
      float spec=pow(max(0.,dot(n,specDir)), mix(16.,64.,max(0.,polish)));
      col+=sunlight*lit*spec*(.049+.32*max(polish,0.));
      col+=rim*mix(vec3(.25,.63,.75),sunlight,clamp(nl+.5,0.,1.))*(.15+.19*lit)*smoothstep(-.6,.15,n.y);
    #elif defined(TERRAIN)
      col*=1.012;
    #else
      col+=rim*sunlight*(.045+.11*max(0.,polish))*lit;
    #endif
    if(polish<0.) col=mix(col,base*(1.1+.23*night),min(1.,-polish));
    col=mix(col,flash,flashMix);
    #ifdef GRASS
      col=mix(col,base*(.68+.4*lit),.08);
    #endif
    float d=length(eye-worldP);
    float fog=1.-exp(-pow(max(0.,d-4.)*fogDensity,1.52));
    float glare=max(0.,dot(sun,-v));
    vec3 airTint=mix(haze,vec3(1.,.812,.548),pow(glare,2.7)*.661*(1.-night));
    col=mix(col,airTint,fog);
    gl_FragColor=vec4(col,opacity);
  }
`

export class Light {
  readonly shadowCam=new T.OrthographicCamera(-21,21,21,-21,.4,95)
  readonly uniforms={
    eye:{value:new T.Vector3()},
    sun:{value:new T.Vector3(-.89,.97,.281).normalize()},
    toSun:{value:new T.Matrix4()},
    clockTime:{value:0},night:{value:0},dusk:{value:0},storm:{value:0},
    haze:{value:new T.Vector3(.76,.89,1)},
    fogDensity:{value:.0155},
    studio:{value:false},casting:{value:false},shadowsOn:{value:true},
    shadowMapTex:{value:null as T.DepthTexture|null},
    pixelSize:{value:1/1536}
  }
  private empty = new T.DepthTexture(1,1,T.UnsignedIntType)
  private buffer!:T.WebGLRenderTarget
  constructor(resolution=1536){
    this.empty.compareFunction=T.LessEqualCompare
    this.empty.needsUpdate=true
    this.uniforms.shadowMapTex.value=this.empty
    this.shadowCam.layers.set(SHADOW_LAYER)
    this.resizeShadows(resolution)
  }
  resizeShadows(res:number){
    this.buffer?.dispose()
    const depthTexture = new T.DepthTexture(res,res,T.UnsignedIntType)
    depthTexture.compareFunction=T.LessEqualCompare
    depthTexture.minFilter=depthTexture.magFilter=T.LinearFilter
    this.buffer=new T.WebGLRenderTarget(res,res,{depthTexture})
    this.uniforms.pixelSize.value=1/res
  }
  surface(opts:Surface={}){
    const defines:Record<string,1>={}
    if(opts.rig)defines.RIG=1
    if(opts.terrain)defines.TERRAIN=1
    if(opts.grass)defines.GRASS=1
    if(opts.wind)defines.WIND=1
    return new T.ShaderMaterial({
      uniforms:{...this.uniforms, grain:{value:speckle}, pose:{value:opts.rig},flash:{value:new T.Vector3(1,1,1)},flashMix:{value:0},opacity:{value:1}},
      vertexShader:vertex,fragmentShader:fragment,defines,
      side:opts.twoSided?T.DoubleSide:T.FrontSide
    })
  }
  time(t:number,day:number,storm=0) {
    const u=this.uniforms
    u.clockTime.value=t
    const elev=Math.sin((day-.24)*Math.PI*2)
    const dark = u.night.value=1-smooth(-.32,.17,elev)
    const warm = u.dusk.value=smooth(-.34,.08,elev)*(1-smooth(.08,.53,elev))
    u.storm.value=storm
    u.fogDensity.value=(.01543+.003*dark+.006*storm)
    u.haze.value.set(.626,.72,.729)
      .lerp(new T.Vector3(1,.727,.644),warm)
      .lerp(new T.Vector3(.135,.222,.41),dark)
      .lerp(new T.Vector3(.45,.62,.72),storm*.6)
  }
  shadowPass(renderer:T.WebGLRenderer,scene:T.Scene,x:number,y:number,z:number){
    const cam=this.shadowCam, u=this.uniforms
    if(!u.shadowsOn.value)return
    const target=new T.Vector3(x,y,z)
    cam.position.copy(target).addScaledVector(u.sun.value,45)
    cam.lookAt(target)
    cam.updateMatrixWorld()
    // Anchor the sun's projection to texels to avoid shimmering as the camera follows.
    const scale=21*u.pixelSize.value*2
    const e=cam.matrixWorldInverse.elements
    e[12]=Math.round(e[12]/scale)*scale
    e[13]=Math.round(e[13]/scale)*scale
    cam.matrixWorld.copy(cam.matrixWorldInverse).invert()
    cam.matrixWorldAutoUpdate=false
    u.toSun.value.multiplyMatrices(cam.projectionMatrix,cam.matrixWorldInverse)
    u.shadowMapTex.value=this.empty
    u.casting.value=true
    renderer.setRenderTarget(this.buffer)
    renderer.render(scene,cam)
    renderer.setRenderTarget(null)
    u.casting.value=false
    u.shadowMapTex.value=this.buffer.depthTexture
    cam.matrixWorldAutoUpdate=true
  }
  dispose(){this.buffer.dispose();this.empty.dispose()}
  studio(yes:boolean){
    const u=this.uniforms
    u.studio.value=yes
    if(yes){ this.time(0,.46);u.fogDensity.value=0 }
  }
}
