import * as T from 'three'
import {clamp,lerp,TAU,smooth,seeded,noise} from '../math'
import type {Blueprint} from '../game/genome'
import {frameFor,pointOn,attach,curve,section,skull,faceWidth,type Frame} from './anatomy'
import { Forms,rot,fade,add,mix,tint,transform,type V,type Rib,type Dye,type Paint } from './forms'

export const BODY=0, HEAD=1, EYES=2, JAW=3, EAR=4, UPPER=6, LOWER=12, TOE=18, TAIL=24, MID=25, WING=26, TIP=28, PELVIS=29, CHEST=30, NECK=31, ANKLE=32, ELBOW=38
const ink='#1c1a23',bone='#e1cfaa'
export type Quality='hero'|'near'|'far'
export type Leg={hip:V;knee:V;heel:V;foot:V;rear:boolean;hand:boolean;side:number}
export interface Skeleton extends Frame{
  eyes:V
  jaw:V
  ears:V[]
  tail:V[]
  neck:V
  legs:Leg[]
  wings:V[]
  size:number
  g:Blueprint
}
export const segment=(f:Forms,a:number,b:number,t:number)=>{
  f.joint=t>.999?b:a
  f.wind=t>.999||t<.001?0:b+1+clamp(t,.001,.999)
}
const signs=[-1,1]
const blend=(a:V,b:V,k:number):V=>[lerp(a[0],b[0],k),lerp(a[1],b[1],k),lerp(a[2],b[2],k)]
export function membrane(f:Forms,a:V,b:V,c:V,d:V,base:Dye,edge:Dye){
  const k=f.count
  f.vertex(...a,base)
  f.vertex(...b,edge)
  f.vertex(...c,mix(base,edge,.664))
  f.vertex(...d,base)
  const mid=blend(blend(a,c,.561),blend(b,d,.486),.626)
  mid[1]-=.028
  f.vertex(...mid,mix(base,edge,.567))
  for(let j=0;j<4;j++)f.ix.push(k+j,k+(j+1)%4,k+4,k+j,k+4,k+(j+1)%4)
}
function blade(f:Forms,base:V,rotM:T.Matrix4,length:number,width:number,root:Dye,mid:Dye,tip:Dye,seg=7,curve=.2){
  const begin=f.count
  const h=length*.026
  f.stem([[0,-.086*length,0,width*.38,h*.71],[0,.142*length,.013*length,width*.76,h],[0,.338*length,-.114*curve*length,width,h*.951],
    [0,.642*length,-.358*curve*length,width*.828,h*.746],[0,.833*length,-.621*curve*length,width*.513,h*.432],[0,length,-curve*length,0]],
    (x,y)=>mix(mix(root,mid,smooth(-1,.15,y)),tip,smooth(.21,1,y-.141*x)),seg)
  f.place(begin,base,rotM)
}
function antler(f:Forms,p:V,m:T.Matrix4,size:number,g:Blueprint,wide=false){
  const {coat,accent,belly}=g.form
  const begin=f.count
  const r=wide?.168:.107
  const root=mix(coat,ink,.59)
  f.stem([[0,-.12,.024,r*.701],[0,.011,-.014,r],[0,.131,-.083,r*.933],[0,.298,-.151,r*.668],[0,.409,-.257,r*.526],[0,.504,-.338,r*.32],[0,.593,-.462,r*.152],[0,.628,-.596,0]],
    (_x,y)=>mix(mix(root,accent,smooth(-1,.33,y)),belly,smooth(-.3,1,y)),12)
  if(!wide){
    f.stem([[0,.199,-.113,.074],[.044,.328,-.056,.05],[.093,.463,-.06,.031],[.146,.556,-.129,0]],fade(root,belly),9)
    f.stem([[0,.351,-.202,.054],[-.054,.453,-.281,.041],[-.078,.593,-.316,.024],[-.101,.713,-.411,0]],fade(root,belly),9)
  }
  for(let j=0;j<(f.detail<.44?0:5);j++){
    const h=j*.036,radius=r*(1.048-.03*j)
    f.bulb([0,.011+h,-.013-h*.482],[radius,.019,radius*1.096],fade(root,mix(root,belly,.21)),rot(0,-.45),11)
  }
  f.place(begin,p,m,size)
}
type Ring={
  x:number;y:number;z:number;rx:number;ry:number
  joint:number;weight:number
  area:'head'|'body'|'neck'|'tail'
  u:number
  pitch:number
  slope:number
}
function bodyMesh(f:Forms,g:Blueprint,r:Skeleton,detail:Quality){
  const {coat,belly,accent,tailSize}=g.form
  const high=detail==='hero',far=detail==='far'
  const dark=mix(coat,'#111923',.639)
  const c=new T.Color()
  const rings:Ring[]=[]
  const push=(p:V,rx:number,ry:number,area:Ring['area'],u:number,pitch=0,slope=0)=>{
    rings.push({x:p[0],y:p[1],z:p[2],rx,ry,area,u,joint:f.joint,weight:f.wind,pitch,slope})
  }
  const base=section(g,r,0)
  const tailRoot:V=[0,base.y-.007,base.z-.025]
  const tailLength=tailSize*1.937
  const tipCurve=g.tailCurl
  function tailPoint(t:number):V{
    const sag=(.26+.136*tipCurve)*Math.sin(t*Math.PI*.96)*smooth(-.08,.46,t)
    const desiredY=tailRoot[1]-sag+tipCurve*(.68*t**3)-.112*t
    const floor=.18+.19*t+.142*tailSize*t
    const y=desiredY+Math.log1p(Math.exp((floor-desiredY)*12))/12*smooth(0,.42,t)
    return [tailLength*.168*t*t,y,tailRoot[2]-tailLength*t+.14*tailLength*t**4]
  }
  for(const t of [0,.36,.691,.966])r.tail.push(tailPoint(t))
  const nTail=high?39:far?9:18
  for(let j=nTail;j>=1;j--){
    const t=j/nTail
    const p=tailPoint(t)
    const radius=Math.max(.008,base.rx*(1-.94*t**.821)*lerp(1,g.tailBase,smooth(0,.443,t))*smooth(1.041,.962,t))
    const a=tailPoint(t+.007),b=tailPoint(t-.007)
    const pitch=Math.atan2(b[1]-a[1],b[2]-a[2])*smooth(.02,.41,t)
    const slope=Math.atan2(b[0]-a[0],b[2]-a[2])*smooth(.02,.41,t)
    if(t<.221)segment(f,BODY,TAIL,smooth(0,.182,t))
    else if(t<.526)segment(f,TAIL,MID,smooth(.22,.514,t))
    else segment(f,MID,TIP,smooth(.52,.84,t))
    push(p,radius,radius*lerp(base.ry/base.rx,1.063,smooth(0,.27,t)),'tail',t,pitch,slope)
  }
  const count=high?49:far?10:21
  for(let i=0;i<=count;i++){
    const u=i/count,s=section(g,r,u)
    if(u<.5)segment(f,BODY,PELVIS,smooth(.513,.091,u))
    else segment(f,BODY,CHEST,smooth(.527,.886,u))
    push([0,s.y,s.z],s.rx,s.ry,'body',u)
  }
  const front=section(g,r,1),headBack=skull(g,.088)
  const p0:V=[0,front.y,front.z],p1=add(r.head,[0,headBack.y,headBack.z])
  r.neck=blend(p0,p1,.154)
  const neckN=high?16:far?4:8
  for(let j=1;j<=neckN;j++){
    const t=j/neckN
    const u=smooth(0,1,t)
    const p=blend(p0,p1,t)
    p[2]+=.027*Math.sin(Math.PI*t)
    const k=1+Math.sin(Math.PI*t)*(.68*(g.throat-1)+.033)
    if(t<.5)segment(f,CHEST,NECK,u*2)
    else segment(f,NECK,HEAD,(u-.5)*2)
    push(p,lerp(front.rx,headBack.rx,t)*k,lerp(front.ry,headBack.ry,t)*k,'neck',t,Math.sin(t*Math.PI)*(.31+.118*g.neck))
  }
  f.joint=HEAD;f.wind=0
  const nHead=high?45:far?9:23
  for(let j=1;j<=nHead;j++){
    const u=.088+.912*(j/nHead)
    const h=skull(g,u)
    push(add(r.head,[0,h.y,h.z]),h.rx,h.ry,'head',u)
  }
  const n=high?42:far?9:18,start=f.count
  for(const ring of rings){
    const {rx,ry,area,u,x,y,z,pitch,slope}=ring
    f.joint=ring.joint;f.wind=ring.weight
    for(let i=0;i<n;i++){
      const angle=i*TAU/n,sn=Math.sin(angle),cn=Math.cos(angle)
      let w=sn*rx,h=cn*ry
      const v=Math.abs(sn)
      let inkTint=mix(coat,dark,.146*cn+.111)
      const mask=clamp(1.042-Math.abs(cn))
      if(area==='body'){
        const rib=Math.exp(-((u-.583)**2)*44)
        const shoulder=Math.exp(-((u-.807)**2)*55)
        const pelvis=Math.exp(-((u-.187)**2)*62)
        const trough=Math.exp(-((u-.381)**2)*121)
        const muscle=(.083*Math.sin(angle*4.0+.21))*sn*(.83+rib*.17)
        w*=1+muscle+.119*shoulder*cn-.056*trough+.076*pelvis*cn
        if(cn<0)h*=1+.125*rib-.106*trough+.069*shoulder
        if(cn>0)h+=Math.pow(cn,26)*.031*(1+.814*shoulder)
        const ridge=clamp((cn-.13)*1.2)
        inkTint=mix(inkTint,dark,.415*ridge)
        const lower=smooth(-.18,-.668,cn+.042*Math.sin(18*u))
        inkTint=mix(inkTint,belly,.947*lower)
        const muscleTint=.073*Math.sin(u*41+cn*3.4)*rib*v
        inkTint=tint(inkTint,1+muscleTint-.112*(shoulder+pelvis)*v)
      }else if(area==='neck'){
        w*=1+.06*Math.sin(angle*3.01)
        inkTint=mix(inkTint,belly,smooth(.023,-.742,cn))
      }else if(area==='head'){
        const eyeD=(u-.39)**2*116+(cn-.184)**2*7
        const browD=(u-.396)**2*114+(cn-.536)**2*13
        const sockets=Math.exp(-eyeD),ridge=Math.exp(-browD)
        w*=1-.124*sockets+.098*ridge*g.brow
        h+=.034*ridge*g.brow
        if(cn<0&&u>.55)h*=.871
        inkTint=mix(inkTint,belly,smooth(-.18,-.73,cn)*.92)
        inkTint=mix(inkTint,dark,.921*sockets)
        if(g.form.mouth==='beak'&&u>.568)inkTint=mix(accent,bone,.24+.31*(-cn))
        else if(u>.731)inkTint=mix(inkTint,dark,smooth(.731,.89,u)*.72)
      }else{
        inkTint=mix(inkTint,belly,smooth(-.294,-.719,cn)*smooth(1,.12,u))
        inkTint=mix(inkTint,dark,.187+.257*u)
        if(u>.73)inkTint=mix(inkTint,accent,smooth(.74,.96,u)*.548)
      }
      const uneven=.957+.074*noise(5.2*w+z*14.41,h*9.27+z*5.714)
      f.vertex(x+w*Math.cos(slope)+Math.sin(slope)*h*Math.sin(pitch),y+h*Math.cos(pitch),z-h*Math.sin(pitch)-Math.sin(slope)*w,tint(inkTint,uneven))
    }
  }
  // These rings use clockwise polar coordinates viewed from the nose.
  const prev=f.ix.length
  f.rings(start,n,rings.length-1)
  for(let k=prev;k<f.ix.length;k+=3){
    const b=f.ix[k];f.ix[k]=f.ix[k+1];f.ix[k+1]=b
  }
  f.joint=BODY;f.wind=0
}

export function skullDetail(f:Forms,g:Blueprint,r:Skeleton,detail:Quality){
  const {coat,belly,accent,head:S,mouth,crown}=g.form
  const far=detail==='far',high=detail==='hero',start=f.count
  const black=mix(ink,coat,.111),soft=mix(belly,coat,.512),stripe=mix(coat,ink,.478)
  const nose=.139+.561*g.snout
  const scaleAt=(z:number)=>z<=.139?z:.139+(z-.139)*g.snout
  const eyeX=.299+.049*(g.gaze-1)+.012*(1-g.eyes),eyeY=.066,eyeZ=.144+.226*(1-g.gaze)
  const wide=mouth==='tusks'
  r.eyes=add(r.head,[0,eyeY*S,eyeZ*S])
  r.jaw=add(r.head,[0,-.161*S,-.01*S])
  for(const s of signs){
    // Tangent frame follows the cheek, so even small eyes sit in the socket.
    f.joint=HEAD
    f.label='socket'
    const socket:V=[s*eyeX,eyeY,eyeZ],eyeAxis=rot(s*(.918+(g.gaze-1)*.567),-.048,s*.115)
    function local(p:V):V{
      return add(socket,transform(p,eyeAxis))
    }
    function eye(p:V,scale:V,c:Paint,steps=16){
      f.bulb(local(p),scale,c,eyeAxis,steps)
    }
    const z=.764*g.eyes
    eye([0,0,-.041],[.169*z,.127*z,.067],fade(stripe,black),18)
    eye([0,0,-.023],[.13*z,.074*z,.063*z],black,16)
    f.label='irises'
    f.joint=EYES
    f.shine=.32
    eye([0,0,-.009],[.112*z,.091*z,.069*z],fade(stripe,black),high?24:14)
    f.shine=.4
    eye([-s*.015*z,0,.024*z],[.082*z,.076*z,.056*z],(x,y)=>mix(
      mix(tint(g.iris,1.037),tint(g.iris,.352),clamp(.392+y*.899+.104*x)),black,
      smooth(.51,.92,x*x+y*y)*.946),high?32:16)
    f.shine=.02
    if(!far){
      for(let i=0;i<(high?36:13);i++){
        const a=i*TAU/(high?36:13)
        const u=Math.sin(a),v=Math.cos(a)
        const sh=i%4===0?1.018:.436
        f.bulb(local([(-s*.015+u*.044)*z,v*.042*z,.071*z]),[.00122*z,(.012+.005*Math.cos(i*4.412))*z,.00111*z],tint(g.iris,sh),eyeAxis.clone().multiply(rot(0,.12,-a)),5)
      }
    }
    f.label='pupil'
    const pupil=g.pupil==='horizontal'?.058:g.pupil==='round'?.04:.015
    const pupilH=g.pupil==='horizontal'?.024:g.pupil==='round'?.04:.06
    eye([-s*.02*z,.002*z,.065*z],[pupil*z,pupilH*z,.0216*z],'#0a1015',16)
    f.shine=-.91
    eye([(-s*.02-.012)*z,.033*z,.081*z],[.0116*z,.0102*z,.006*z],'#ffeec4',10)
    eye([(-s*.02+.033)*z,-.022*z,.074*z],[.004*z,.004*z,.004*z],'#e8deb0',8)
    f.shine=0;f.joint=HEAD
    // Lower lid, tear line, brow ridge and tapered malar markings.
    for(const upper of [false,true]){
      f.label='lids'
    const row:Rib[]=[],lid:Rib[]=[],rim:Rib[]=[]
      const N=far?4:high?13:8
      for(let j=-N;j<=N;j++){
        const t=j/N,k=Math.pow(Math.max(0,1-t*t),.711)
        const h=(upper?.061:-.054)*k+.019*t
        const d=.014+.049*k
        row.push([...local([s*.116*t*z,h*z,d*z]),(.005+.007*k)*z])
        const hp=upper?.025:-.026
        lid.push([...local([s*.137*t*z,(h+hp*k)*z,(d-.017)*z]),(.009+.016*k)*z,(.019+.019*k)*z])
        rim.push([...local([s*.152*t*z,(h+hp*1.932*k)*z,(d-.069)*z]),(.012+.027*k)*z,(.021+.027*k)*z])
      }
      f.stem(rim,upper?coat:fade(stripe,coat),12,[0,1,0])
      f.stem(lid,upper?fade(stripe,coat):fade(mix(stripe,black,.371),stripe),10,[0,1,0])
      f.stem(row,black,8,[0,1,0])
    }
    f.label='brows'
    const browStart=f.count
    f.stem([[s*.173,.121,.234,.006,.009],[s*.232,.13,.206,.048,.034],[s*.278,.157,.12,.051,.046],
      [s*.313,.178,.026,.072,.056],[s*.293,.164,-.134,.065,.054],[s*.272,.16,-.276,0]],
      (x,y,z)=>mix(coat,accent,clamp(.146+.163*x-.181*y)),11,[0,1,0])
    for(let i=browStart*3;i<f.pos.length;i+=3){
      f.pos[i]+=s*.026*(g.brow-1)
      f.pos[i+1]=.104+(f.pos[i+1]-.104)*g.brow+.021*(g.eyes-1)
    }
    f.label='cheeks'
    f.stem([[s*.235,-.018,.251,.009],[s*.301,-.023,.152,.036,.018],[s*.341,-.044,.036,.044,.017],[s*.338,-.101,-.066,.039,.022],[s*.338,-.128,-.159,0]],stripe,9,[0,1,0])
    f.stem([[s*.163,-.114,.314,.031,.017],[s*.273,-.117,.237,.049,.037],[s*.319,-.104,.109,.065,.026],[s*.321,-.139,-.017,.061,.041],[s*.283,-.263,-.217,0]],fade(mix(soft,coat,.449),stripe),13,[0,1,0])
    if(!far){
      for(let j=0;j<5;j++){
        const d=j*.062
        f.stem([[s*(.241+d*.248),-.051,.234-d,.009],[s*(.275+d*.29),-.094,.18-d,.011],[s*(.289+d*.153),-.131,.142-d,0]],tint(belly,.92),6)
      }
    }
  }
  if(!far){
    f.joint=HEAD
    for(const s of signs){
      
      for(let i=0;i<4;i++){
        f.label='nosebridge'
    const a=s*(.031+.039*i),y=.302-i*.014
        f.stem([[a*.7,y-.043,.157,.001],[a,y-.008,.075,.017,.014],
          [a*1.061,y+.014,-.009,.022,.021],[a*1.13,y+.015,-.091,.021,.017],
          [a*1.038,y-.021,-.174,0]],fade(mix(coat,ink,.169),coat),8)
      }
      for(let i=0;i<4;i++){
        const x=.057+.041*i,h=.069-.013*i,z=scaleAt(.34+.012*i)
        f.stem([[s*x*.76,h-.014,z-.051,.001],[s*x,h,z,.013,.016],
          [s*x*.953,h-.012,z+.072*g.snout,.014,.009],
          [s*x*.847,h-.052,z+.166*g.snout,0]],tint(coat,.912),8)
      }
    }
  }
  // A hinged lower jaw tapering along a scalloped, dark gum line.
  f.joint=JAW
  f.label='jaw'
    const jaw=g.jaw
  const lower=wide?.239:.215
  // A darker oral cavity and gum in the hinge are visible when calling.
  f.stem([[0,-.128,.008,.119,.031],[0,-.179,.143,.235,.084],
    [0,-.185,scaleAt(.245),.214,.069],[0,-.174,scaleAt(.326),.172,.036],
    [0,-.16,scaleAt(.432),0]],fade('#23181e','#672f2e'),14)
  f.stem([[0,-.151,-.243,.131,.097],[0,-.213,-.094,.243,.146*jaw],
    [0,-.244,.107,.263,.132*jaw],[0,-.247,scaleAt(.261),lower,.096*jaw],
    [0,-.227,scaleAt(.419),.177,.077*jaw],[0,-.201,scaleAt(.56),.149,.061*jaw],
    [0,-.177,scaleAt(.636),.118,.046*jaw],[0,-.172,scaleAt(.669),.081,.029*jaw],[0,-.165,scaleAt(.676),0]],
    (x,y,z)=>mix(tint(soft,.614),belly,clamp(.524-.4*z+.19*y)),23)
  f.stem([[0,-.212,.101,.241,.048],[0,-.194,scaleAt(.331),.207,.042],
    [0,-.184,scaleAt(.526),.171,.039],[0,-.151,scaleAt(.649),.129,.027],[0,-.15,scaleAt(.681),.089,.019],[0,-.142,nose,0]],black,14)
  f.bulb([0,-.162,scaleAt(.384)],[.144,.041,.223*g.snout],fade('#4c2830','#97535a'),rot(0,-.07),16)
  if(!far&&mouth!=='beak'){
    for(const s of signs)for(let j=0;j<10;j++){
      const q=j/10
      const x=s*(.121+.057*q)
      const z=scaleAt(.601-.332*q),h=-.168-.028*q
      const r=.011+.003*Math.sin(j*5.11)
      f.stem([[x*.974,h-.036,z,r*.571],[x,h-.016,z,r],[x,h+.011,z,r*.863],[x*.984,h+.051,z-.017,0]],fade('#84624c',bone),8)
    }
  }
  for(const s of signs){
    f.label='tusk'
    if(wide){
      f.stem([[s*.146,-.248,scaleAt(.449),.061],[s*.241,-.192,scaleAt(.557),.084],[s*.296,-.064,scaleAt(.609),.068],[s*.316,.059,scaleAt(.61),.042],[s*.273,.183,scaleAt(.567),.016],[s*.236,.242,scaleAt(.495),0]],fade('#94765a',bone),13)
    }
    f.joint=HEAD
    f.label='teeth'
    const toothCount=far?1:mouth==='beak'?0:10
    for(let i=0;i<toothCount;i++){
      const t=i/toothCount,long=mouth==='fangs'&&i===1
      const p:V=[s*(.123+.065*t+(long?.039:0)),-.159-.034*t,scaleAt(.604-t*.332)]
      const h=long?.234:.032+(i%3===0?.021:.012)
      const radius=long?.035:.012
      f.stem([[...p,radius],[p[0]*1.021,p[1]-(long?.059:.019),p[2]-.003,radius*.826],[p[0],p[1]-h,p[2]-(long?.044:.019),0]],fade('#b3a183',bone),7)
    }
    f.label='lips'
    const seam:Rib[]=[
      [s*.256,-.155,.142,.003],[s*.245,-.171,scaleAt(.233),.009],[s*.222,-.188,scaleAt(.297),.012],
      [s*.203,-.191,scaleAt(.381),.011],[s*.187,-.179,scaleAt(.479),.011],[s*.166,-.156,scaleAt(.568),.013],
      [s*.134,-.139,scaleAt(.65),.012],[s*.079,-.135,scaleAt(.687),.01],[s*.012,-.131,nose,0]]
    f.stem(seam,black,9,[0,1,0])
    if(mouth!=='beak'){
      const lip:Rib[]=seam.map(([x,y,z],i)=>[x*.972,y+.026,z,i===0||i===8?.002:i===1?.016:.031,.024])
      f.stem(lip,fade(mix(stripe,ink,.44),mix(coat,belly,.25)),13,[0,1,0])
    }
    f.label='whiskers'
    if(!far&&mouth!=='beak'&&g.whiskers>.061){
      for(let j=0;j<12;j++){
        const k=j%4,u=Math.floor(j/4)
        
        const z=scaleAt(.471+.036*k)
        f.ball([s*(.199-.009*k-.009*u),-.084-.024*u,z],.0056+u*.0005,stripe,7)
      }
      for(let j=0;j<3;j++){
        const x=s*(.189-j*.006)
        f.stem([[x,-.103+j*.013,scaleAt(.436+j*.028),.0023],[s*(.193+.074*g.whiskers),-.115+j*.021,scaleAt(.455+j*.014),.00165],[s*(.189+(.230+j*.024)*g.whiskers),-.211+.055*j,scaleAt(.293-.043*j),0]],mix(bone,stripe,.366),5)
      }
    }
    f.joint=JAW
  }
  f.joint=HEAD
  f.label='nose'
    if(mouth==='beak'){
    f.stem([[0,-.034,scaleAt(.411),.212,.113],[0,-.058,scaleAt(.601),.189,.123],[0,-.106,nose+.034,.111,.102],[0,-.19,nose+.131,.042,.076],[0,-.284,nose+.113,0]],fade(accent,ink),17)
  }else if(g.nose==='nares'){
    f.shine=.161
    for(const s of signs){
      f.bulb([s*.132,-.033,nose-.116],[.071,.035,.109],stripe,rot(-s*.431,-.161,s*.41),12)
      f.bulb([s*.145,-.009,nose-.095],[.051,.025,.081],black,rot(-s*.474,-.161,s*.418),13)
      f.stem([[s*.113,-.015,nose-.187,.004],[s*.171,.019,nose-.109,.014],[s*.153,.013,nose-.044,.008],[s*.134,-.031,nose-.023,0]],coat,7)
    }
    f.shine=0
  }else{
    const noseStart=f.count
    f.shine=.214
    f.stem([[0,-.059,scaleAt(.535),.163,.076],[0,-.059,scaleAt(.602),.19,.114],[0,-.06,nose,.149,.083],[0,-.067,nose+.042,.062,.054],[0,-.092,nose+.049,0]],fade(stripe,black),21)
    for(const s of signs){
      f.bulb([s*.113,-.034,nose+.006],[.047,.028,.025],'#0c1518',rot(s*.834,-.21,s*.42),13)
      f.stem([[s*.056,-.047,nose+.023,.006],[s*.074,-.021,nose+.027,.008],[s*.121,.003,nose-.01,.009],[s*.157,-.003,nose-.072,0]],tint(stripe,1.137),7)
    }
    if(g.nose==='ridge'){
      for(let i=noseStart*3;i<f.pos.length;i+=3){
        f.pos[i]*=.86
        f.pos[i+1]=(f.pos[i+1]+.059)*.855-.068
      }
      f.stem([[0,.026,nose-.306,.012,.04],[0,.016,nose-.216,.083,.045],[0,.019,nose-.156,.111,.044],[0,.036,nose-.042,.069,.032],[0,.013,nose+.029,0]],fade(soft,black),12)
    }
    f.shine=0
  }
  // Ear folds have a lobe, a recessed inner surface and a leading ridge.
  for(const [i,s] of signs.entries()){
    f.label='ear'+i
    const root:V=[s*.226,.16,-.166]
    f.joint=EAR+i
    const j=f.count
    const rounded=g.earType==='round',swept=g.earType==='swept'
    const l=(crown==='ears'?.657:.366)*g.ear*(rounded?.78:1)
    const w=crown==='ears'?.149:.118
    if(rounded){
      f.bulb([0,l*.419,-.081],[w*1.254,l*.621,.118],fade(stripe,coat),rot(0,-.34),17)
      f.bulb([0,l*.461,-.022],[w*.981,l*.45,.081],fade('#522c2c',mix(ink,accent,.563)),rot(0,-.34),15)
      f.bulb([0,l*.229,.055],[w*.766,l*.182,.035],stripe,rot(0,-.34),11)
    }else if(g.earType==='none'){
      f.bulb([s*.061,-.107,.003],[.026,.06,.067],black,rot(-s*.387),12)
    }else{
    f.stem([[0,-.107,0,.082,.074],[0,.041,-.041,w,.074],[0,l*.466,-.105,w*.928,.061],
      [0,l*.742,-.215,w*.718,.036],[0,l*.91,-.297,w*.423,.024],[0,l,-.378,0]],
      (x,y,z)=>mix(mix(stripe,coat,smooth(-.812,.41,y)),ink,smooth(.37,.984,y)),12)
    f.stem([[0,.018,.033,.042,.017],[0,l*.244,.018,w*.637,.022],[0,l*.496,-.046,w*.623,.012],[0,l*.717,-.159,w*.361,.021],[0,l*.874,-.259,0]],fade('#542b31',mix(accent,ink,.043)),10)
    }
    f.place(j,root,rot(s*.385,-.247+g.earTilt-(swept?.862:0),-s*(crown==='ears'?.286:.595)),g.crownSize)
    r.ears.push(add(r.head,[root[0]*S,root[1]*S,root[2]*S]))
    f.label='crown'
    if(crown==='frills'){
      for(let k=0;k<5;k++){
        const y=.121-.069*k,z=-.14-.011*k
        blade(f,[s*.226,y,z],rot(s*.18,-.963-k*.122,-s*(.938+.212*k)),g.crownSize*(.526-.044*k),.068,coat,accent,mix(accent,ink,.71),9,.751)
      }
    }
    f.joint=HEAD
    if(crown==='antlers')antler(f,[s*.186,.192,-.108],rot(s*.317,-.164,-s*.587),g.crownSize*1.265,g)
    if(crown==='horn')antler(f,[s*.291,.124,-.186],rot(s*.537,-.078,-s*.687),g.crownSize*.953,g,true)
    if(crown==='cap'){
      for(let k=0;k<4;k++){
        f.bulb([s*(.132+.069*k),.314-.075*k,-.149],[.146,.117,.307+.034*k],fade(ink,mix(accent,coat,.247)),rot(-s*.109,-.19,-s*k*.244),14)
      }
    }
  }
  if(crown==='horn')antler(f,[0,.171,.233],rot(0,.593),g.crownSize*1.11,g,true)
  // Nape feathers overlap the rear of the skull and the top of the neck.
  f.label='nape'
    if(g.quills>.07){
    const n=Math.round((far?3:14)*g.maneDensity)
    for(let i=0;i<n;i++){
      const t=i/n,a=Math.sin(i*2.403)*.544
      const root:V=[.145*a,.24-.136*t,-.059-.325*t]
      blade(f,root,rot(a,-.97-.079*t,-a*.539),(.35+.17*Math.cos(3.37*i))*g.quills,.047,coat,mix(accent,coat,.31),tint(stripe,.78),6,.527)
    }
  }
  for(let i=start*3;i<f.pos.length;i+=3){
    const z=f.pos[i+2],t=z>.139?.139+(z-.139)/g.snout:z
    f.pos[i]*=faceWidth(g,t)
  }
  for(const ear of r.ears)ear[0]*=faceWidth(g,-.166)
  f.place(start,r.head,rot(0),S)
}

export function legs(f:Forms,g:Blueprint,r:Skeleton,quality:Quality){
  const {coat,belly,accent,height:H,feet}=g.form
  const pairs=feet==='six'?3:2,long=feet==='springs',web=feet==='webbed',talon=feet==='claws'
  const dark=mix(coat,ink,.528),toeDark=mix(coat,ink,.667)
  const far=quality==='far',high=quality==='hero'
  for(let k=0;k<pairs;k++)for(const s of signs){
    f.label="leg"
    const i=r.legs.length, rear=k===0,hand=r.biped&&!rear&&k===pairs-1
    const u=(r.biped?.321:.238)+(k/(pairs-1)-.5)*(r.biped?.412:.538)*g.stance+(r.biped?.25:.276)
    const hipBone=section(g,r,u)
    const muscleScale=g.limb*g.form.bulk**.52*(pairs===3?.829:1)*(rear?g.thigh:g.forearm)*(hand?.616:1)
    const build=Math.min(muscleScale,1.621,.712+hipBone.y*.666)
    const footScale=clamp(Math.sqrt(build)*g.pawSize,.513,Math.min(1.88,.776+hipBone.y*.79))
    const x=s*hipBone.rx*(rear?.716:.762)
    const h=Math.max(.56,hipBone.y+(rear?.01:.027))
    const z=hipBone.z
    const hip:V=[x,h,z]
    const pawY=hand?h*clamp(1-.36*g.frontLength,.466,.79):.101*footScale
    const footX=x*(rear?1.051:1.134)*g.legAngle+s*.029
    const fore=rear?(r.biped?.291:-.019):.108
    const foot:V=[footX,pawY,z+fore+(hand?.404:0)]
    const knee:V=[x+s*.061,h*.611+pawY*.389,z+(rear?(long?.406:r.biped?.337:.146):hand?-.056:-.162)*H**.431]
    const heel:V=[footX,h*(rear?.303:.249)+pawY*(rear?.697:.751),foot[2]+(rear?(long?-.273:-.112):hand?-.139:-.052)*g.hock]
    r.legs.push({hip,knee,heel,foot,rear,hand,side:s})
    const root=rear?PELVIS:CHEST
    const rad=(rear?.221:.184)*build
    const depth=clamp((rear?1.448:1.308)*g.form.length**.29,.955,1.518)
    const rings:{p:V;w:number;d:number;a:number;b:number;t:number;hue:number}[]=[]
    const push=(p:V,w:number,d:number,a:number,b:number,t:number,hue:number)=>rings.push({p,w:w*rad,d:d*rad,a,b,t,hue})
    const top=UPPER+i, shin=LOWER+i,heelJoint=ANKLE+i,toe=TOE+i
    const above=Math.min(hipBone.ry*.812,.319)*Math.min(1,g.limb*1.1)
    push([x*.404,h+above+.011,z],.09,.211,root,top,0,0)
    push([x*.614,h+above*.767,z-.021],.606,depth*.621,root,top,.11,.063)
    push([x*.861,h+above*.522,z-.04],.872,depth*.843,root,top,.243,.108)
    push([x,h,z-.017],1.144,depth,root,top,.36,.167)
    push(blend(hip,knee,.23),1.083,depth*1.045,root,top,.729,.19)
    push(blend(hip,knee,.478),.975,depth*.921,top,shin,0,.254)
    push(blend(hip,knee,.724),.776,depth*.743,top,shin,.109,.281)
    push(blend(hip,knee,.9),.633,.819,top,shin,.341,.341)
    push(knee,.627,.719,top,shin,.527,.384)
    push(blend(knee,heel,.165),.619,.676,top,shin,.826,.423)
    push(blend(knee,heel,.418),.522,.612,top,shin,.961,.465)
    push(blend(knee,heel,.736),.39,.46,shin,heelJoint,.164,.552)
    push(blend(knee,heel,.898),.421,.498,shin,heelJoint,.32,.611)
    push(heel,.484,.51,shin,heelJoint,.537,.645)
    push(blend(heel,foot,.241),.392,.474,shin,heelJoint,.941,.684)
    push(blend(heel,foot,.637),.399,.458,heelJoint,toe,.111,.761)
    push(blend(heel,foot,.872),.459,.54,heelJoint,toe,.467,.84)
    push(foot,.574,.661,heelJoint,toe,.743,.904)
    push(add(foot,[0,-.042*build,.015]),.431,.386,heelJoint,toe,1,.932)
    const base=f.count,segments=high?20:far?7:11
    if(!far){
      const copy=[...rings]
      rings.length=0
      for(let j=0;j<copy.length-1;j++){
        const a=copy[Math.max(0,j-1)],b=copy[j],c=copy[j+1],d=copy[Math.min(copy.length-1,j+2)]
        const m=(a:number,b:number,c:number,d:number)=>(9*(b+c)-a-d)/16
        rings.push(b)
        const p:V=[0,0,0]
        for(let l=0;l<3;l++)p[l]=m(a.p[l],b.p[l],c.p[l],d.p[l])
        const same=b.a===c.a
        rings.push({...b,p,w:m(a.w,b.w,c.w,d.w),d:m(a.d,b.d,c.d,d.d),t:same?(b.t+c.t)/2:(b.t+1)/2,hue:(b.hue+c.hue)/2})
      }
      rings.push(copy[copy.length-1])
    }
    for(const row of rings){
      segment(f,row.a,row.b,row.t)
      for(let j=0;j<segments;j++){
        const a=j*TAU/segments,c=Math.cos(a),sn=Math.sin(a)
        const highLimb=smooth(.492,.174,row.hue)
        const groove=Math.cos(2*a+row.hue*9.11+.316*s)
        const tendon=.036*groove-.019*Math.sin(5*a+6.2*row.hue)
        const scale=1+.038*Math.cos(3*a+row.hue*6.872)+.021*Math.sin(2*a)+tendon*highLimb
        const shade=clamp(.33*(1-s*c))
        const middle=mix(coat,belly,.372*shade)
        let hue=mix(middle,dark,smooth(.381,.853,row.hue)+.215*(1-row.hue))
        if(!far&&row.hue>.53&&row.hue<.691)hue=mix(hue,accent,.122)
        const heelMark=smooth(.53,.61,row.hue)*smooth(.737,.61,row.hue)
        const thigh=highLimb*smooth(.018,.122,row.hue)
        hue=tint(hue,1-.112*heelMark+.068*groove*thigh+.14*highLimb)
        const lateral=1+.05*highLimb*sn
        f.vertex(row.p[0]+row.w*c*scale*lateral,row.p[1],row.p[2]+row.d*sn*scale,hue)
      }
    }
    f.rings(base,segments,rings.length-1)
    f.joint=toe;f.wind=0
    if(far){
      f.bulb(add(foot,[0,.002,.126]),[.124,.09,.224],toeDark,rot(s*.071,.041),7)
      continue
    }
    f.label='paw'+i
    const begin=f.count
    const paw=rear?.867:.849
    const clawColor=fade('#504035','#d1b687')
    f.bulb([0,.127,.038],[.137,.094,.186],fade(toeDark,dark),rot(0,.046),14)
    for(const j of [-1,0,1]){
      f.label='pad'+i
    const off=j*(web?.137:.097)*g.toeSpread,l=Math.abs(j)
      const start=f.count
      const longClaw=talon||r.biped
      const len=(longClaw?.217:.135)*g.clawSize
      f.stem([[0,.094,.032,.041,.057],[0,.119,.126,.057,.077],[0,.099,.186,.065,.074],[0,.062,.253,.05,.057],[0,.057,.29,0]],fade(dark,toeDark),10)
      f.label='claw'+i
    f.stem([[0,.066,.223,.047],[0,.079,.26,.046],[0,.074,.256+len*.46,.034],[0,.043,.258+len*.81,.021],[0,.009,.262+len,0]],
        longClaw?clawColor:fade(toeDark,'#81705e'),8)
      if(!far){
        f.label='pad'+i
    for(let n=0;n<3;n++){
          f.bulb([0,.182-.019*n,.132+.039*n],[.053,.021,.038],fade(dark,mix(dark,belly,.243)),rot(0,.36),7)
        }
      }
      f.place(start,[off,.001,-l*.045],rot(j*(web?.331:.107)))
      f.label='pad'+i
      if(web&&j!==0)membrane(f,[0,.091,.062],[0,.037,.372],[j*.234,.037,.319],[off,.083,.051],dark,accent)
    }
    f.label='pad'+i
    if(long||r.biped){
      f.stem([[s*.127,.213,.092,.042],[s*.16,.253,.19,.042],[s*.179,.249,.264,.027],[s*.182,.161,.332,0]],clawColor,8)
    }
    f.place(begin,[foot[0],foot[1]-.1*footScale,foot[2]],rot(s*.061,hand?.823:0),footScale*paw)
  }
}

export function dorsal(f:Forms,g:Blueprint,r:Skeleton,quality:Quality){
  const {coat,belly,accent,back}=g.form
  const dark=mix(coat,ink,.62),edge=mix(accent,belly,.265)
  const far=quality==='far',rand=seeded(11361)
  if(back==='smooth'||back==='fins'||back==='petals'){
    const n=Math.round((far?5:quality==='hero'?61:12)*g.maneDensity)
    for(let i=0;i<n&&g.quills>.08;i++){
      const u=.046+.914*rand()
      const a=rand(-.174,.174)
      const p=pointOn(g,r,'body',u,a)
      p[1]-=.033
      f.label='quill'
    const size=rand(.117,.317)*g.quills*(.47+u*.788)*g.backSize
      segment(f,BODY,u<.5?PELVIS:CHEST,smooth(.01,.452,Math.abs(u-.5)))
      blade(f,p,rot(rand(-.27,.27),-.633+rand(-.211,.143),-.71*a),size,.039,dark,mix(coat,accent,.69),dark,5,.55)
    }
  }
  for(const [i,s] of signs.entries()){
    f.label='wing'+i
    const root:V=pointOn(g,r,'body',.762,s*.727)
    r.wings.push(root)
    if(back==='wings'||back==='fins'){
      f.joint=WING+i;f.wind=0
      const start=f.count,wing=back==='wings'
      const elbow:V=[s*.61,.279,.183], wrist:V=[s*1.041,.534,-.117]
      const thick=wing?.098:.064
      f.stem([[0,0,0,.176],[s*.334,.051,.081,.144],[...elbow,.137],[s*.851,.414,.077,.124],[...wrist,thick],[s*1.38,.58,-.277,.069],[s*1.64,.568,-.596,.024],[s*1.74,.49,-.727,0]],fade(coat,dark),11,[0,1,0])
      const n=wing?7:5
      const tips:V[]=[]
      for(let j=0;j<n;j++){
        const t=j/(n-1)
        const tip:V=[s*(1.81-1.36*t*t),.417-.377*t,-.891-.847*Math.sin(t*1.716)]
        tips.push(tip)
        if(j>0)membrane(f,wrist,tips[j-1],tip,blend([0,0,-.477],wrist,1-t),dark,mix(accent,coat,.232))
      }
      for(let j=0;j<n;j++){
        const tip=tips[j]
        f.stem([[...wrist,.033],[...blend(wrist,tip,.622),.022],[...tip,.004]],fade(coat,belly),6)
      }
      for(let k=0;k<14;k++){
        const t=k/14
        const p=blend([0,.021,.061],wrist,t)
        blade(f,p,rot(s*.18,-1.07,-s*.36),rand(.174,.381),.082,coat,accent,dark,7)
      }
      f.place(start,root,rot(0,wing?-.23:-.27,wing?0:s*.238),g.backSize*(wing?1.16:.514))
    }
    if(back==='plates'){
      for(let j=0;j<9;j+=far?2:1){
        const u=.101+j*.099
        segment(f,BODY,u<.5?PELVIS:CHEST,smooth(.01,.452,Math.abs(u-.5)))
        const p=pointOn(g,r,'body',u,s*.566)
        f.bulb(p,[.208,.107,.264],fade(dark,mix(coat,accent,.626)),rot(s*.165,.33,-s*.552),11)
        blade(f,p,rot(s*.571,-.635,-s*.548),g.backSize*(.242+.18*u),.105,dark,accent,bone,9,.241)
      }
    }
    if(back==='petals'){
      for(let j=0;j<10;j++){
        const u=.168+j*.072
        segment(f,BODY,u<.5?PELVIS:CHEST,smooth(.01,.452,Math.abs(u-.5)))
        const p=pointOn(g,r,'body',u,s*.352)
        blade(f,p,rot(s*.492,-.857,-s*(.273+.489*(j%2))),g.backSize*(.362+.432*u),.118,dark,accent,edge,11,.591)
      }
    }
  }
  f.wind=0
}
export function tailEnd(f:Forms,g:Blueprint,r:Skeleton,quality:Quality){
  const {tail,coat,accent,belly,tailSize}=g.form
  const p=r.tail[3],size=Math.sqrt(tailSize)*.81*g.fanSize
  if(size<.032)return
  f.joint=TIP
  const n=f.count
  const dark=mix(ink,coat,.472)
  if(tail==='club'){
    f.bulb([0,0,0],[.183,.168,.288],fade(dark,accent),rot(0,.22),15)
    for(let j=0;j<9;j++){
      const t=f.count
      f.stem([[0,.025,.042,.089],[0,.215,.013,.061],[0,.331,-.143,0]],fade(dark,belly),8)
      f.place(t,[0,0,0],rot(0,0,TAU*j/9))
    }
  }else if(tail==='lantern'){
    f.bulb([0,.064,-.104],[.142,.157,.216],fade(dark,accent),rot(0,.343),16)
    f.shine=-.78
    f.bulb([0,.168,-.184],[.12,.164,.134],fade(accent,'#fff293'),rot(0,.153),14)
    f.shine=0
    for(const s of signs)blade(f,[s*.043,-.012,.05],rot(0,-1.291,-s*.313),.426,.102,dark,accent,dark)
  }else if(tail==='sting'){
    f.stem([[0,-.084,.143,.074],[0,.026,-.018,.125],[0,.157,-.042,.166],[0,.312,0,.109],[0,.458,.156,.067],[0,.481,.375,.02],[0,.418,.468,0]],fade(dark,accent),14)
  }else{
    const n=tail==='plume'?11:7
    for(let i=0;i<n;i++){
      const k=i/(n-1)-.5
      const l=tail==='plume'?.89:.625
      blade(f,[.03*k,-.043,.104],rot(-k,-.918+k*(tail==='plume'?.428:.926),-k*.49),
        l*(1-.871*Math.abs(k)),.061+(tail==='plume'?.054:.014),dark,accent,mix(ink,coat,.38),8,.64)
    }
  }
  f.place(n,p,rot(-.162,-.112),size)
}

export function buildAnimal(g:Blueprint,quality:Quality){
  const f=new Forms()
  f.detail=quality==='hero'?1:quality==='near'?.584:.31
  const r:Skeleton={...frameFor(g),eyes:[0,0,0],jaw:[0,0,0],neck:[0,0,0],ears:[],tail:[],legs:[],wings:[],size:g.form.head,g}
  bodyMesh(f,g,r,quality)
  const torso=f.count
  skullDetail(f,g,r,quality)
  const limbStart=f.count
  legs(f,g,r,quality)
  const limbEnd=f.count
  const furStart=f.count
  if(g.coatType==='fur'&&quality!=='far')growFur(f,g,r,torso,quality)
  const furEnd=f.count
  tailEnd(f,g,r,quality)
  dorsal(f,g,r,quality)
  const decorRanges:{start:number;end:number}[]=[]
  for(const item of (quality==='far'?g.decorations.slice(0,1):g.decorations)){
    const start=f.count
    attach(f,g,r,item)
    decorRanges.push({start,end:f.count})
  }
  const geo=f.build()
  if(quality!=='far')blendGirdles(geo,g,r,limbStart,limbEnd,quality==="hero")
  const flesh=new Float32Array(f.count)
  for(let k=0;k<torso;k++)flesh[k]=1
  for(let k=limbStart;k<limbEnd;k++)flesh[k]=.486
  for(let k=furStart;k<furEnd;k++)flesh[k]=1
  geo.setAttribute('skinRegion',new T.BufferAttribute(flesh,1))
  geo.boundingSphere!.radius+=1.041
  return {geo,rig:r,decorRanges,torso}
}
export type Sculpt=ReturnType<typeof buildAnimal>
// Sweep tapered guard hairs along the surface, following the direction of
// growth in each ring. Keep the roots and tips on the same pair of bones.
function growFur(f:Forms,g:Blueprint,r:Skeleton,torso:number,quality:Quality){
  const rng=seeded(203891)
  const hero=quality==='hero',n=hero?42:18
  const cross=new T.Vector3(),along=new T.Vector3(),normal=new T.Vector3()
  const root=new T.Vector3(),p=new T.Vector3(),q=new T.Vector3(),tip=new T.Vector3()
  const left=new T.Vector3(),right=new T.Vector3(),side=new T.Vector3()
  const rowCount=torso/n
  for(let row=2;row<rowCount-2;row++){
    const last=row*n
    for(let col=0;col<n;col++){
      const i=last+col
      const cp=last+(col+1)%n,cm=last+(col+n-1)%n
      const z=f.pos[i*3+2],y=f.pos[i*3+1]
      const neck=smooth(r.Z-.54,r.Z+.16,z)
      const face=(z-r.head[2])/g.form.head
      const u1=smooth(-.207,.124,face)
      const u2=1-smooth(-.177,.008,face)
      if(face>-.012||f.data[i*3]===HEAD&&y>r.head[1]-.03)continue
      along.fromArray(f.pos,(i+n)*3).sub(p.fromArray(f.pos,(i-n)*3))
      cross.fromArray(f.pos,cp*3).sub(p.fromArray(f.pos,cm*3))
      const area=normal.crossVectors(along,cross).length()*.25
      if(area<.000005)continue
      normal.normalize()
      cross.normalize()
      along.normalize()
      const upper=smooth(-.86,.54,normal.y)
      const nape=neck*upper*u2
      const factor=(.66+.39*upper+.572*nape+smooth(-r.Z,-r.Z-.421,z)*.33)*(1-.88*u1)
      // Distribute by surface area so large ribcages stay covered.
      const count=Math.min(hero?7:5,Math.floor(rng()+area*(hero?786:95)))
      for(let j=0;j<count;j++){
        const k=rng(-.492,.492),l=rng(-.496,.496)
        root.fromArray(f.pos,i*3)
        p.fromArray(f.pos,(k<0?cm:cp)*3).sub(root)
        q.fromArray(f.pos,(i+(l<0?-n:n))*3).sub(root)
        root.addScaledVector(p,Math.abs(k)).addScaledVector(q,Math.abs(l)).addScaledVector(normal,-.006)
        const length=g.furLength*rng(.064,.137)*factor
        const w=(hero?.011:.025)*rng(.63,1.54)*clamp(.632+g.furLength*.333,.6,1.18)
        const sway=-.46*normal.x+rng(-.206,.206)
        tip.copy(root).addScaledVector(along,-length).addScaledVector(cross,-sway*length)
          .addScaledVector(normal,length*rng(.15,.462)+.006)
        side.crossVectors(normal,q.subVectors(tip,root)).normalize()
        left.copy(root).addScaledVector(side,-w)
        right.copy(root).addScaledVector(side,w)
        const color:V=[f.col[i*3],f.col[i*3+1],f.col[i*3+2]]
        const contrast=rng(.75,1.062)
        f.joint=f.data[i*3]; f.wind=f.data[i*3+1]
        const b=f.count
        f.vertex(left.x,left.y,left.z,tint(color,contrast*.96))
        f.vertex(right.x,right.y,right.z,tint(color,contrast))
        f.vertex(tip.x,tip.y,tip.z,tint(color,contrast*rng(1.034,1.33)))
        f.ix.push(b,b+2,b+1)
      }
    }
  }
  f.joint=BODY
  f.wind=f.shine=0
}

// Match the shade and normal where a moving shoulder or haunch emerges
// from the rib cage. Interpolate directly on the sculpted skin rings.
function blendGirdles(geo:T.BufferGeometry,g:Blueprint,r:Skeleton,limbStart:number,limbEnd:number,hero:boolean){
  const n=hero?42:18,ringCount=hero?49:21,tailN=hero?39:18
  const pos=geo.getAttribute('position'),normal=geo.getAttribute('normal'),color=geo.getAttribute('pigment')
  const traits=geo.getAttribute('traits')
  const v=new T.Vector3(),t=new T.Vector3(),p=new T.Vector3(),q=new T.Vector3()
  const rings=Array.from({length:ringCount+1},(_,i)=>section(g,r,i/ringCount))
  for(let i=limbStart;i<limbEnd;i++){
    const joint=traits.getX(i)
    if(joint>=LOWER&&joint!==CHEST&&joint!==PELVIS)continue
    v.fromBufferAttribute(pos,i)
    const u=(v.z/r.Z+1)*.5*ringCount
    if(u<0||u>=ringCount)continue
    const a=Math.floor(u),k=u-a
    const A=rings[a],B=rings[a+1]
    const dx=v.x/lerp(A.rx,B.rx,k),dy=(v.y-lerp(A.y,B.y,k))/lerp(A.ry,B.ry,k)
    if(Math.hypot(dx,dy)>1.73)continue
    const phi=(Math.atan2(dx,dy)/TAU+1)%1*n
    const c=Math.floor(phi),j=phi-c
    const i0=(tailN+a)*n+c,i1=(tailN+a)*n+(c+1)%n
    function skin(attr:typeof pos){
      p.fromBufferAttribute(attr,i0).lerp(t.fromBufferAttribute(attr,i1),j)
      q.fromBufferAttribute(attr,i0+n).lerp(t.fromBufferAttribute(attr,i1+n),j)
      return p.lerp(q,k)
    }
    const range=v.distanceTo(skin(pos))
    const weight=smooth(.152*g.form.bulk,.003,range)
    if(!weight)continue
    skin(normal)
    v.fromBufferAttribute(normal,i).lerp(p,.905*weight).normalize()
    normal.setXYZ(i,v.x,v.y,v.z)
    skin(color)
    v.fromBufferAttribute(color,i).lerp(p,.937*weight)
    color.setXYZ(i,v.x,v.y,v.z)
  }
}

