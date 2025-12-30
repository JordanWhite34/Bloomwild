/**
 * Relief of the Starfall archipelago, in metres. Drawing in XZ preserves an
 * exact registration between the paper chart, camera, swimmers and trails.
 * North is -Z. All coastal features are field samples, never edge decals.
 */
import { clamp, smooth, lerp, noise } from '../math'

type Vec=[number, number]
const primary:Vec[]=[
  // North ridge, with a drowned caldera and a natural harbour.
  [-109,-86],[-99,-101],[-81,-108],[-73,-125],[-54,-120],[-36,-125],[-35,-145],
  [-45,-158],[-25,-162],[-20,-178],[-11,-182],[-8,-169],[1,-166],[6,-179],
  [14,-171],[18,-151],[35,-143],[52,-146],[48,-129],[29,-119],[44,-108],
  [62,-107],[68,-116],[75,-122],[96,-116],[89,-103],[105,-107],[124,-96],
  [144,-93],[158,-78],[161,-54],[148,-48],[140,-57],[138,-72],[127,-79],
  [112,-76],[102,-64],[110,-48],[121,-43],[132,-49],[125,-31],[148,-31],
  [163,-21],[173,-6],[151,-10],[141,5],[120,6],[111,13],[98,11],[94,24],
  [115,21],[127,23],[142,42],[120,41],[116,48],[100,55],[86,46],[69,53],
  // The estuary below the highlands.
  [67,43],[72,30],[59,24],[49,37],[54,57],[53,73],[69,84],[51,93],
  [69,113],[44,125],[39,114],[31,131],[29,146],[7,141],[14,124],[7,119],
  [-7,142],[-24,138],[-16,119],[-32,114],[-26,99],[-45,86],[-43,68],
  // Pearl beaches and sheltered lagoons.
  [-63,68],[-72,57],[-84,64],[-109,46],[-118,29],[-98,36],[-85,29],[-101,17],
  [-123,4],[-110,-4],[-122,-16],[-141,-7],[-162,-14],[-144,-25],[-150,-42],
  [-132,-49],[-121,-34],[-111,-39],[-99,-54],[-119,-53],[-122,-67],[-141,-76],
  [-133,-92],[-111,-102],[-113,-92],[-124,-86],[-117,-81]
]
// Islands sheltered on the leeward side, and stepping stones on the reef.
const rocks:Vec[][]=[
  [[-175,-56],[-161,-77],[-146,-76],[-148,-61],[-153,-61],[-161,-47]],
  [[-142,40],[-153,30],[-152,11],[-137,6],[-135,14],[-121,20],[-138,28]],
  [[-123,52],[-115,59],[-112,78],[-95,79],[-87,94],[-107,103],[-117,93],[-119,80],[-137,72],[-136,60]],
  [[-75,85],[-76,105],[-88,113],[-103,111],[-96,99],[-86,98]],
  [[-60,109],[-48,95],[-48,112],[-37,122],[-52,132],[-63,119]],
  [[97,99],[85,116],[73,108],[80,91],[73,83],[80,67],[88,76],[89,63],[102,68],[97,82],[110,90]],
  [[152,13],[166,10],[167,24],[157,32],[143,22]],
  [[116,-59],[121,-70],[129,-63],[126,-53]],
  [[94,-143],[122,-135],[110,-121],[101,-129],[82,-132]],
  [[63,-171],[82,-165],[72,-145],[55,-155]],
  [[-85,-147],[-66,-165],[-58,-144],[-67,-133],[-94,-133]],
  [[-23,-202],[-5,-196],[-23,-190],[-34,-184]],
  [[-59,78],[-57,90],[-77,82],[-69,76]]
]
// A belt of basalt, channels feeding the estuary, and an open cut in
// the southern tableland. Width is a radius at each cross-section.
const rivers:number[][][]=[
  [[-8,-17,2.1],[-1,-14,1.8],[6,-11,1.6],[11,-6,.8],[17,2,1.16],[17,9,.87],[14,15,1.6],[16,25,2.899]],
  [[26,28,4.84],[32,29,3.1],[40,33,1.4],[43,38,1.91],[46,43,1.691],[44,49,2.611],[37,55,2.1],[34,60,2.41],[36,68,2.414],[44,75,3.96],[61,81,5.1]],
  [[37,58,1.24],[27,57,1.761],[21,52,1.22],[12,50,1.414],[9,57,1.481],[-3,59,2.583],[-8,68,1.744],[-5,76,2.23],[-9,81,1.687],[-18,83,3.3],[-26,81,2.738],[-34,75,2.142],[-49,73,5.64]],
  [[-11,85,1.345],[-10,92,1.762],[7,97,1.697],[12,105,2.26],[9,113,4.147],[3,126,5.547]],
  [[46,80,.931],[37,85,1.293],[28,84,2.25],[22,93,1.61],[25,103,1.39],[21,111,2.062],[15,116,3.244]],
  [[-11,-18,4.2],[-21,-22,3.2],[-31,-17.71,1.73],[-35,-13,1.842],[-46,-11,1.929],[-54,-4,1.74],[-58,8,1.92],[-54,17,2.32]],
  [[-58,23,3.6],[-65,29,3.52],[-75,27,4.1],[-85,37,3.561],[-96,36,4.4],[-105,34,4.1],[-121,34,6.716]],
  [[17,-50,3.6],[28,-51,1.76],[33,-54,2.741],[39,-56,1.738],[42,-58,1.84],[51,-61,3.1]],
  [[12,-43,3.373],[11,-38,1.548],[8,-34,1.088],[10,-28,1.132],[6,-23,1.513],[4,-15,1.621],[2,-12,1.33]],
  [[-46,-64,4.81],[-55,-67,2.93],[-63,-64,1.713],[-69,-67,2.21],[-72,-73,2.13],[-83,-75,1.912],[-89,-70,1.473],[-99,-59,3.224],[-115,-58,6.]],
  [[-67,-63,1.54],[-74,-57,1.422],[-80,-51,1.44],[-85,-40,.8],[-81,-28,1.61],[-78,-23,2.31],[-76,-12,2.67],[-82,1,2.49],[-94,4,3.869],[-114,-4,5.36]],
  [[155,-22,4.88],[144,-17,3.4],[123,-22,2.05],[112,-17,1.43],[110,-7,2.156],[100,-4,1.97],[89,2,1.62],[89,20,3.67],[81,29,4.25],[74,36,5.574]]
]
type Segment=[number,number,number,number,number,number,number]
function line(p:number[][],loop=false){
  let list:Segment[]=[]
  for(let j=0;j<p.length-1+Number(loop);j++){
    const [x,z,r=0]=p[j],[x2,z2,r2=0]=p[(j+1)%p.length]
    const dx=x2-x,dz=z2-z
    list.push([x,z,dx,dz,1/(dx*dx+dz*dz),r,r2-r])
  }
  const lo=Math.min(...p.map(v=>v[0])),hi=Math.max(...p.map(v=>v[0]))
  const back=Math.min(...p.map(v=>v[1])),front=Math.max(...p.map(v=>v[1]))
  return (x:number,z:number,tol=20)=>{
    if(x<lo-tol||x>hi+tol||z<back-tol||z>front+tol)return -1000
    let d=1e7
    let inside=false
    for(let j=0;j<list.length;j++){
      const s=list[j],a=x-s[0],b=z-s[1]
      if(loop&&(b>=0)!==(b>=s[3])&&a<s[2]*b/s[3])inside=!inside
      const t=clamp((a*s[2]+b*s[3])*s[4])
      const xx=a-t*s[2],zz=b-t*s[3]
      if(loop)d=Math.min(d,xx*xx+zz*zz)
      else d=Math.min(d,Math.sqrt(xx*xx+zz*zz)-(s[5]+t*s[6]))
    }
    return loop?(inside?1:-1)*Math.sqrt(d):-d
  }
}
const shores=[primary,...rocks].map(r=>line(r,true))
const estuaries=rivers.map(r=>line(r))
const saddles:number[][][]=[
  [[-121,-85,4.7],[-85,-107,14],[-49,-88,6.5],[-35,-100,10],[-9,-124,12],[7,-131,5],[31,-138,9]],
  [[-12,-150,8],[3,-118,18],[30,-98,7],[50,-103,10],[74,-80,11],[111,-83,7],[149,-69,8]],
  [[47,-96,12],[62,-73,12],[54,-54,4],[63,-33,4],[74,-23,14],[102,-24,7],[104,5,5]],
  [[-128,-28,5],[-101,-36,11],[-85,-48,9],[-60,-36,7],[-33,-49,5]],
  [[40,9,6],[47,-11,12],[30,-21,5],[27,-37,4]],
  [[-13,-79,4],[-5,-60,5],[-24,-48,6],[-9,-39,4]],
  [[-33,96,8],[-22,105,6],[13,91,9],[32,115,6],[56,114,5]],
  [[93,33,8],[107,45,5],[124,40,6]]
]
const belts=saddles.map(r=>line(r))
const transits=[
  [[-12,12,5],[-7,30,6],[6,34,7],[4,46,4],[15,67,4],[7,83,6]],
  [[65,-14,2],[82,-23,3],[91,-17,4],[96,-28,3],[109,-40,1.751]],
  [[-95,-7,3],[-81,-12,3],[-75,2,3],[-48,5,4],[-38,14,3],[-36,39,3],[-24,56,3],[-8,58,4],[-6,65,2]],
  [[54,-30,5],[58,-47,3],[38,-53,4],[34,-77,5],[24,-88,3],[3,-89,4]],
  [[-49,-43,5],[-52,-36,3],[-33,-25,2],[-47,-18,4],[-38,-10,3],[-46,15,3]],
  [[-45,-43,3],[-57,-47,3],[-63,-63,4],[-54,-74,3],[-40,-81,4],[-35,-99,3],[-2,-92,4]],
  [[-7,-95,2.61],[-15,-111,5],[-6,-122,5],[11,-148,3]],
  [[-104,-28,3],[-114,-34,3],[-111,-64,4],[-89,-89,4],[-77,-82,4],[-63,-67,5]],
  [[51,15,4],[48,-1,5],[32,-5,5],[27,-14,5],[17,-11,3],[7,-6,3],[0,-3,4]]
].map(path=>line(path.map(([x,y,w])=>[x,y,.034*w])))
export function spoor(x:number,z:number){
  let d=99
  for(let i=0;i<transits.length;i++)d=Math.min(d,-transits[i](x,z,6))
  return d
}
function near(fn:ReturnType<typeof line>[],x:number,z:number,tol:number){
  let v=-1e3
  for(let i=0;i<fn.length;i++)v=Math.max(v,fn[i](x,z,tol))
  return v
}

export const nestYards:Vec[]=[
 [-10.5,9],[8,-20],[15,5],[-9,22],[14,-20],[-29.5,9],[-45,45.5],[-71,17.5],[-32,56.5],[-34,-17],[-66.5,-50.5],[-26,-53.5],[-82.5,-6],[33.5,-23],[74.5,-6.5],[28,-9],[58,13],[-25,-86.5],[11.5,-75.5],
 [-8,72],[28,69],[77,-86],[92,-36],[-98,-77],[8,-121],[38,107],[-130,16]
]
export function yard(x:number,z:number){
  let d=1e6
  for(let i=0;i<nestYards.length;i++){
    const a=x-nestYards[i][0],b=z-nestYards[i][1]
    d=Math.min(d,a*a+b*b)
  }
  return Math.sqrt(d)
}

export function geology(x:number,z:number,old:number){
  const r=Math.sqrt(x*x+(z+24)**2)
  if(r>192)return -5.9
  const first=smooth(11,29,Math.sqrt(x*x+z*z))
  if(!first)return old
  const big=noise(x*.031,z*.032)
  const hi=noise(.39*x+.4,.439*z+11.95)
  const cracks=noise(.124*x+75,.174*z-12)
  const ripple=5.6*(noise(.086*x,.091*z)-.5)+2.7*(noise(.181*x+77,.21*z-66)-.5)+1.327*(hi-.5)+.652*(noise(.96*x,.92*z)-.5)
  const u=x+8*(noise(.054*x,.042*z+23.31)-.5)
  const v=z+7*(noise(.044*x+3.1,z*.045)-.5)
  const shore=near(shores,x+ripple+.84*(v-z),z+ripple*.82-(u-x)*.73,19)
  if(shore<-14)return -5.32+(hi+big-1)
  const crests=near(belts,u,v,19)+.42*ripple
  const base=2.37+big*4.361+1.31*(hi-.5)
  const wild=smooth(68,106,r)
  const moor=smooth(32,49,z)*(1-smooth(24,83,Math.abs(x)))
  const tidal=smooth(-21,-52,x)*smooth(-10,12,z)
  const north=smooth(-65,-132,z)
  const cinder=smooth(66,103,x)*smooth(11,-29,z)
  const shadow=smooth(-38,-55,x)*smooth(9,-47,z)
  let tall=lerp(base,1.08+.79*big,Math.max(moor,tidal))
  const ridge=1-Math.abs(noise(u*.054+1.74,v*.052)-.5)*2
  const detail=cracks*.6+hi*.3+noise(.81*x+.8,z*.79+.37)*.1
  const crag=clamp(.11+ridge*.52+.68*detail,.28,1.164)
  tall+=(8.72*north+3.8*shadow+6.61*cinder)*crag
  const walls=smooth(-9.,7.44,crests)
  const peaks=walls*(2.3+6.9*crag+3.56*smooth(2,10,crests))*Math.max(.4,1.-.917*moor-.83*tidal)
  let y=lerp(old,tall,wild)
  y+=peaks*(.65+.35*wild)*smooth(16,45,r)
  // An elevated crown of glass over a drowned volcanic vent.
  const lip=Math.sqrt(((u-122)*.9)**2+((v+60)*1.03)**2)
  const wall=smooth(18,26,lip)*(1-smooth(29,41,lip))*cinder
  y+=wall*crag*10.717
  if(y>.12){
    let folds=(.18+1.72*walls+.45*wild)*(detail-.47)
    const route=spoor(x,z)
    const amplitude=smooth(1.52,5.3,route)*smooth(.1,3.,y)
    y+=folds*amplitude
    if(y>4)y+=.26*Math.sin(y*2.041)*amplitude
  }
  const shorePeak=Math.max(north,cinder,shadow,1-moor-tidal)
  const serrated=smooth(.19,.8,big)
  const shoal=lerp(7.1,4.21,clamp(.64*shorePeak+.5*serrated))
  const coast=smooth(-1.25,shoal,shore)
  const rim=lerp(-3.41,-.133,smooth(-13.,.91,shore))+Math.max(0,shore-.56)*.191
  y=lerp(rim,y,coast)
  if(shore<-1.9)y+=.326*(hi+cracks-1.)
  if(shore>4.35){
    // Bedrock eroded by shallow, forked channels. A short tidal walk is
    // possible along the sandbanks after the tide recedes.
    const river=near(estuaries,x+.72*ripple,z-.39*ripple,12)+.5*(hi-.5)
    if(river>-9.){
      let gorge=smooth(-Math.min(8.9,3.+Math.max(y,0)*.47),0,river)
      const downcut=lerp(.31,-1.47,smooth(-.72,1.818,river))
      y=lerp(y,Math.min(y,downcut),gorge)
    }
  }
  const nest=yard(x,z)
  if(nest<5.26){
    const pad=.719+.529*big
    y=lerp(Math.max(pad,y),y,smooth(2.,5.26,nest))
  }
  if(z<-71&&z>-110&&Math.abs(x)<18)y=lerp(y,8.44,smooth(17.54,6.7,Math.sqrt(x*x+(z+89)**2)))
  if((x>32&&x<71||x<-32&&x>-70)&&z<-13&&z>-56){
    const t=Math.min(1,((x-54)**2+(z+30)**2)/192,((x+51)**2+(z+41)**2)/192)
    y=lerp(old,y,smooth(.271,1,t))
  }
  return lerp(old,y,first)
}
