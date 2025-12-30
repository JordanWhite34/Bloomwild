import * as T from 'three'
import { clamp,lerp,TAU,smooth } from '../math'
import type {Blueprint,Ornament} from '../game/genome'
import {Forms,mix,fade,tint,rot,transform,add,type V,type Rib} from './forms'

export interface Frame{
  head:V
  core:V
  ry:number
  W:number
  Z:number
  biped:boolean
  hipLift:number
  pitch:number
}
export function frameFor(g:Blueprint):Frame{
  const {bulk:B,height:H,length:L}=g.form
  const biped=g.posture==='raptor'
  const slope=biped?.326:g.posture==='runner'?.111:g.posture==='brute'?-.051:.045
  const pitch=slope+(biped?.042:.496)*H*(g.frontLength-g.backLength)
  const hipLift=biped?.231:0
  const cy=.791*H*(biped?g.backLength:(g.frontLength+g.backLength)*.5)+.303*B+hipLift
  const W=.397*B*g.mass,ry=.457*B
  const core:V=[0,cy,0],Z=1.003*L
  const head:V=[0,cy+pitch+.433*g.neck+curve(g,1).lift+(g.posture==='runner'?.211:0),Z+.398+.124*g.neck+Math.max(-.03,.337*(g.form.head-1))]
  return {core,head,W,ry,Z,biped,hipLift,pitch}
}
export function curve(g:Blueprint,u:number) {
  const t=clamp(u)*4
  const a=Math.floor(t),v=t-a
  const p0=g.spine[clamp(a-1,0,4)],p1=g.spine[a],p2=g.spine[Math.min(4,a+1)],p3=g.spine[Math.min(4,a+2)]
  function c(a:number,b:number,d:number,e:number){
    return b+.5*v*(d-a+v*(2*a-5*b+4*d-e+v*(3*b-a-3*d+e)))
  }
  return {lift:c(p0.lift,p1.lift,p2.lift,p3.lift),width:c(p0.width,p1.width,p2.width,p3.width)}
}
export function section(g:Blueprint,b:Frame,u:number) {
  const z=2*u-1
  const {lift,width}=curve(g,u)
  const shoulder=Math.exp(-((u-.787)**2)*28)*g.shoulder
  const rump=Math.exp(-((u-.201)**2)*43)*g.haunch
  const middle=Math.exp(-((u-.532)**2)*38)
  const h=.647+.348*shoulder+.299*rump+.277*middle
  const w=.637+.377*shoulder+.336*rump+.27*middle
  const y=b.core[1]+lift+z*b.pitch+.041*rump+.077*shoulder+.028*Math.sin(u*5.174)
    +smooth(.783,1.126,u)*.169*(g.neck-.459)
  const hh=b.ry*h*width
  const bound=.157+hh
  const adjusted=y+Math.log1p(Math.exp(13*(bound-y)))/13
  return {y:adjusted,z:z*b.Z,rx:b.W*width*w,ry:hh}
}
// Skull and muzzle cross sections from the back of the cranium to the nose.
// Each tuple is longitudinal offset, vertical offset, half width and half depth.
export function faceWidth(g:Blueprint,z:number){
  const front=smooth(.119,.483,z)
  const cheek=1+(g.cheek-1)*Math.exp(-((z-.031)**2)*34)*.716
  return lerp(g.skullWidth*cheek,g.muzzleWidth,front)
}
export function skull(g:Blueprint,t:number){
  const profiles=[
    [-.36,-.086,.149,.192],[-.259,-.048,.279,.277],[-.109,-.011,.349,.335],
    [.03,.002,.348,.318],[.177,-.016,.308,.271],[.293,-.056,.245,.184],
    [.412,-.084,.213,.136],[.565,-.079,.187,.113],[.664,-.069,.151,.085],
    [.7,-.079,.074,.041],[.717,-.066,.002,.002]
  ]
  const s=g.form.head
  const ix=clamp(t)*10,i=Math.floor(ix),k=ix-i
  const row=(j:number)=>{
    const a=profiles[Math.max(0,i-1)][j],b=profiles[i][j],c=profiles[Math.min(10,i+1)][j],d=profiles[Math.min(10,i+2)][j]
    return b+.5*k*(c-a+k*(2*a-5*b+4*c-d+k*(3*b-a-3*c+d)))
  }
  const offset=row(0)
  return {z:(offset<=.139?offset:.139+(offset-.139)*g.snout)*s,y:row(1)*s,rx:row(2)*s*faceWidth(g,offset),ry:row(3)*s*g.jaw**.35}
}
export function pointOn(g:Blueprint,b:Frame,zone:'body'|'head',u:number,angle:number):V{
  const sn=Math.sin(angle),cn=Math.cos(angle)
  if(zone==='head'){
    const bone=skull(g,u*.798+.078)
    return add(b.head,[sn*bone.rx,bone.y+cn*bone.ry,bone.z])
  }
  const {y,z,rx,ry}=section(g,b,u)
  return [rx*sn,y+ry*cn,z]
}
export function surfaceFrame(g:Blueprint,b:Frame,mark:Ornament){
  const {u,angle,zone}=mark
  const center=pointOn(g,b,zone,u,angle)
  const v=new T.Vector3(...center)
  const right=new T.Vector3(...pointOn(g,b,zone,u,angle+.001)).sub(v).normalize()
  const tangent=new T.Vector3(...pointOn(g,b,zone,u+.001,angle)).sub(v).normalize()
  const normal=new T.Vector3().crossVectors(tangent,right).normalize()
  tangent.crossVectors(right,normal)
  return {center,normal,base:new T.Matrix4().makeBasis(right,normal,tangent)}
}

export function attach(f:Forms,g:Blueprint,b:Frame,mark:Ornament){
  const {coat,accent,belly}=g.form
  const main=g.form[mark.tone],light=mix(main,belly,.76),shade=mix(main,'#281043',.419)
  const root=mix(coat,shade,.57)
  const warm=fade(root,main),bright=fade(main,light)
  const old=f.joint,oldWeight=f.wind
  f.joint=mark.zone==='body'?0:1
  f.wind=0
  if(mark.zone==='body'){
    // Use identical skin weights to the closest ring.
    const w=mark.u<.5?smooth(.513,.091,mark.u):smooth(.527,.886,mark.u)
    if(w>.001)f.wind=(mark.u<.5?30:31)+Math.min(w,.999)
  }
  for(const sign of mark.mirrored?[1,-1]:[1]){
    const {center,base}=surfaceFrame(g,b,{...mark,angle:mark.angle*sign})
    const start=f.count
    switch(mark.type){
      case 'horns':
        f.stem([[0,-.121,0,.149],[0,0,0,.164],[0,.088,-.044,.14],[0,.29,-.142,.098],[0,.496,-.186,.062],[0,.673,-.212,.026],[0,.762,-.206,0]],(x,y,z)=>mix(warm instanceof Function?warm(x,y,z):main,light,clamp(y*1.3)),14)
        for(let j=0;j<3;j++)f.bulb([0,.03+j*.087,-.008-.048*j],[.174-j*.017,.033,.177-.017*j],j===0?shade:main,rot(0,-.33),14)
        break
      case 'plumes':
        for(let i=-1;i<2;i++){
          const k=f.count
          f.stem([[0,-.08,0,.036],[0,.092,-.073,.118,.062],[0,.302,-.106,.148,.057],[0,.567,-.194,.099,.047],[0,.707,-.278,.06,.03],[0,.849,-.374,0]],(x,y)=>mix(mix(root,main,clamp(1.518+y*1.44)),light,clamp((x*.26+y)*1.1)),12)
          f.stem([[0,-.014,.015,.014],[0,.168,-.016,.017],[0,.377,-.074,.012],[0,.61,-.19,0]],bright,6)
          f.place(k,[0,0,0],rot(i*.219,i*.382,-i*.308),1-.183*Math.abs(i))
        }
        break
      case 'eyes':
        f.bulb([0,0,0],[.192,.146,.202],warm,undefined,16)
        f.ball([0,.067,0],.168,belly,18)
        f.shine=.46
        f.bulb([0,.187,.034],[.124,.079,.131],fade(g.iris,'#150c34'),undefined,18)
        f.bulb([0,.221,.041],[.087,.061,.082],'#11132b',undefined,14)
        f.shine=-1
        f.ball([-.046,.267,.069],.029,'#ffffff')
        f.shine=0
        break
      case 'sails':
        f.stem([[0,-.116,0,.091,.156],[0,-.01,0,.108,.262],[0,.213,-.117,.062,.251],[0,.431,-.25,.031,.168],[0,.568,-.293,0]],
          (x,y,z)=>mix(mix(root,main,clamp(1+y)),light,clamp(y+.4*x-.27*z)),14)
        break
      case 'feelers':
        f.stem([[0,-.07,0,.071],[0,.137,-.074,.049],[0,.362,-.114,.03],[0,.535,-.053,.029],[0,.572,.031,.037]],warm,9)
        f.shine=-.65
        f.ball([0,.576,.069],.103,bright,14)
        f.shine=0
        break
      case 'flowers':
        for(let i=0;i<8;i++){
          const a=i*TAU/8
          f.bulb([Math.sin(a)*.186,.064,Math.cos(a)*.186],[.107,.073,.174],bright,rot(a,-.28),10)
        }
        f.ball([0,.089,0],.12,'#ffdb65',13)
        break
      case 'gems':
        for(let j=-1;j<2;j++){
          const k=f.count
          f.shine=-.141
          f.stem([[0,-.154,0,.09],[0,0,0,.118],[0,.327,0,.137],[0,.376,0,.116],[0,.495,0,0]],
            (x,y,z)=>mix(mix(shade,main,clamp(y+.66)),light,clamp(y*.788+z*.181)),6)
          f.place(k,[0,0,j*.129],rot(0,j*.458,-.136),1-.321*Math.abs(j))
        }
        f.shine=0
        break
      case 'flippers':
        f.stem([[0,-.087,0,.082,.138],[0,.019,-.062,.134,.099],[0,.22,-.101,.163,.081],[0,.516,-.16,.194,.052],[0,.708,-.248,.239,.031],[0,.786,-.286,.196,.024],[0,.809,-.297,0]],warm,13)
        for(let j=-1;j<2;j++)f.bulb([j*.142,.747,-.271],[.107,.149,.049],bright,rot(0,-.17,-j*.249),10)
        break
      case 'fins':{
        for(let j=0;j<4;j++){
          const k=f.count
          f.stem([[0,-.148,0,.04,.076],[0,.213,0,.06,.136],[0,.471,0,.047,.098],[0,.591,-.061,0]],j===0?bright:warm,8)
          f.place(k,[0,0,.124-j*.107],rot(0,-.21-.33*j,0))
        }
        break
      }
      case 'tufts':
        for(let j=0;j<6;j++){
          const k=f.count
          f.stem([[0,-.081,0,.112],[0,.066,0,.136],[0,.189,-.046,.111],[0,.316,-.18,0]],bright,11)
          f.place(k,[.061*Math.sin(j*2.4),0,.091*Math.cos(j*2.4)],rot(j*2.4,.144,-.193))
        }
        break
      case 'plates':
        for(let j=-1;j<2;j++){
          f.bulb([0,.019,.217*j],[.243-.041*Math.abs(j),.106,.206],warm,rot(0,.214),14)
          f.bulb([0,.051,.217*j],[.199-.041*Math.abs(j),.094,.167],bright,rot(0,.227),12)
        }
        break
      case 'spikes':
        for(let j=-1;j<2;j++){
          const k=f.count
          f.stem([[0,-.127,0,.089],[0,.069,-.063,.137],[0,.189,-.127,.086],[0,.476,-.199,0]],bright,10)
          f.place(k,[0,0,.195*j],rot(0,.307*j,.081),1-.27*Math.abs(j))
        }
    }
    f.place(start,center,base.multiply(rot(mark.twist*sign,mark.tilt,0)),mark.size)
  }
  f.joint=old;f.wind=oldWeight
}
