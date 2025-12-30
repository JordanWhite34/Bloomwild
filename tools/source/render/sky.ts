import * as T from 'three'
import { seeded } from '../math'
import type { Light } from './light'

const rng=seeded(1204)
export const speckle=(()=>{
  const data=new Uint8Array(256*256*4)
  for(let i=0;i<data.length;i++)data[i]=Math.floor(rng(0,256))
  const tex=new T.DataTexture(data,256,256,T.RGBAFormat,T.UnsignedByteType)
  tex.wrapS=tex.wrapT=T.RepeatWrapping
  tex.magFilter=T.LinearFilter
  tex.minFilter=T.LinearMipmapLinearFilter
  tex.generateMipmaps=true
  tex.needsUpdate=true
  return tex
})()
export const waves=/*glsl*/`
  uniform sampler2D grain;
  float cells(vec2 p){
    vec2 i=floor(p);vec2 u=fract(p);u=u*u*(3.-2.*u);
    return texture2D(grain,(i+u+.5)/256.,-1.).x;
  }
  float crest(vec2 p){
    return .566*cells(p)+.28*cells(2.21*p+9.4)+.112*cells(4.28*p+4.2)+.042*cells(8.91*p+6.3);
  }
`
export function sky(light:Light) {
  const mesh=new T.Mesh(new T.SphereGeometry(198,36,22),new T.ShaderMaterial({
    side:T.BackSide,depthWrite:false,depthTest:false,
    uniforms:{...light.uniforms,grain:{value:speckle}},
    vertexShader:/*glsl*/`
      varying vec3 direction;
      void main(){
        direction=position;
        gl_Position=projectionMatrix*vec4(mat3(viewMatrix)*position,1.);
      }`,
    fragmentShader:/*glsl*/`
      uniform float night;
      uniform float dusk;
      uniform float storm;
      uniform vec3 sun;
      uniform vec3 haze;
      uniform float clockTime;
      varying vec3 direction;
      ${waves}
      void main(){
        vec3 d=normalize(direction);
        float alt=max(0.,d.y);
        vec3 horizon=mix(vec3(.971,.824,.61),vec3(1.,.609,.446),dusk);
        horizon=mix(horizon,vec3(.235,.312,.545),night);
        vec3 zenith=mix(vec3(.187,.368,.428),vec3(.399,.383,.737),dusk);
        zenith=mix(zenith,vec3(.031,.049,.159),night);
        vec3 sky=mix(horizon,zenith,pow(max(0.,1.-exp(-alt*5.7)),.65));
        vec2 uv=d.xz/(.09+alt);
        if(night>.08){
          vec2 star=texture2D(grain,d.xy*1.76+d.z*.493,-.62).rg;
          float twinkle=.65+.35*sin(clockTime*2.4+27.*star.y);
          sky+=night*twinkle*smoothstep(.92,1.,star.x)*smoothstep(.05,.32,alt);
          vec2 fogPos=uv*.7;
          sky+=vec3(.112,.053,.156)*smoothstep(.41,.83,crest(fogPos))*night;
        }
        float dp=max(0.,dot(d,sun));
        sky+=vec3(1.,.95,.59)*(pow(dp,14.)*.27+pow(dp,330.)*.4+smoothstep(.9993,.9995,dp))*(1.-night);

        // A tilted gas giant with an inner gap, separate thin rings and a lit limb.
        vec3 planet=normalize(vec3(.25,.124,-1.));
        vec3 right=normalize(cross(planet,vec3(0.,1.,0.)));
        vec3 up=normalize(cross(right,planet));
        vec2 uvp=vec2(dot(d,right),dot(d,up))/.083;
        uvp=mat2(.922,-.386,.386,.922)*uvp;
        float rp=length(uvp);
        float ringLen=length(uvp*vec2(1.,5.9));
        if(dot(d,planet)>.8 && rp<2.22){
          vec3 ice=mix(vec3(1.,.983,.9),vec3(.592,.747,1.),night);
          float bands=.31*sin(2.1*uvp.y)+.115*sin(21.*uvp.y)+.045*cos(53.*uvp.y);
          float sphere=clamp(.52-.31*uvp.x+.54*uvp.y+bands,.1,1.);
          float limb=smoothstep(.9,1.,rp);
          vec3 ball=mix(vec3(.805,.548,.372),ice,sphere);
          ball=mix(ball,vec3(.84,.757,1.),night*.28);
          float ring=(smoothstep(1.21,1.24,ringLen)*(1.-smoothstep(1.74,1.78,ringLen))*.52
             +smoothstep(1.84,1.86,ringLen)*(1.-smoothstep(1.93,1.95,ringLen))*.45);
          ring*=.81+.18*cos(ringLen*55.);
          if(uvp.y>0.) sky=mix(sky,ice,ring);
          sky=mix(sky,ball,(.428+.32*limb+.16*night)*(1.-smoothstep(.984,1.,rp)));
          if(uvp.y<=0.)sky=mix(sky,ice,ring);
          sky+=ice*pow(max(0.,1.-abs(1.-rp)),16.)*.08;
        }

        // Fractal cloud banks, with overhead wisps and a bright uplight.
        if(alt>.002){
          vec2 cloudP=d.xz/max(.025,.092+alt)*1.92+vec2(3.04+clockTime*.008,7.71);
          float detail=crest(cloudP*1.038);
          float puff=crest(cloudP*.48+.76*detail);
          float density=smoothstep(.49-storm*.22,.716-storm*.16,puff*.66+detail*.34);
          float edge=smoothstep(.02,.112,alt)*(1.-smoothstep(.42,.94,alt));
          vec3 clouds=mix(vec3(.542,.621,.631),vec3(.99,.892,.684),smoothstep(.49,.716,detail));
          clouds=mix(clouds,vec3(.992,.658,.562),dusk*.55);
          clouds=mix(clouds,vec3(.23,.253,.426),night);
          sky=mix(sky,clouds,edge*density*.91);
          sky=mix(sky,clouds,edge*.119*smoothstep(.32,.69,detail));
        }
        sky=mix(haze,sky,smoothstep(-.135,.081,alt));
        sky=mix(sky,vec3(.43,.578,.73),storm*.74);
        gl_FragColor=vec4(sky,1.);
      }`
  }))
  mesh.frustumCulled=false
  mesh.renderOrder=-1000
  return mesh
}
