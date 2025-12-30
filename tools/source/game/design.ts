import { blueprint,initial, type Blueprint,type Genome,type Measure,type Ornament } from './genome'
import {clamp,seeded} from '../math'
export const naturalPalettes=[
  ['#486e6c','#cfb783','#d1783d'],
  ['#604638','#b39875','#31343a'],
  ['#445069','#9babb0','#ac4a3b'],
  ['#914331','#dac39d','#312835'],
  ['#859164','#e6cf9a','#8d3929'],
  ['#b5976d','#dbd9c2','#2a3034'],
  ['#243b46','#8a7463','#bd9454'],
  ['#b4b0a4','#e9dfc9','#505e64']
]
export const allMeasures=['length','bulk','height','head','tailSize','eyes','gaze','snout','crownSize','backSize','patternScale','stance','neck','jaw','shoulder','haunch','limb','ear','quills','tailCurl','mass',
'muzzleWidth','skullWidth','brow','cheek','earTilt','whiskers','throat','frontLength','backLength','forearm','thigh','pawSize','toeSpread','clawSize','hock','legAngle','tailBase','fanSize','tailSway','maneDensity','furLength'] as const
export type Dimension=typeof allMeasures[number]
export const limits:Record<Dimension,[string,number,number]>={
  length:['Spine length',.68,1.55],bulk:['Rib cage',.64,1.4],height:['Leg length',.58,1.63],head:['Skull size',.68,1.364],
  tailSize:['Tail length',.31,1.84],eyes:['Eye size',.6,1.41],gaze:['Eye spacing',.76,1.198],snout:['Muzzle',.48,1.68],
  crownSize:['Crown span',.442,1.611],backSize:['Back crest',.46,1.64],patternScale:['Marking scale',.432,1.86],
  stance:['Leg spacing',.672,1.19],neck:['Neck height',.48,1.731],jaw:['Jaw depth',.621,1.379],
  shoulder:['Shoulders',.61,1.36],haunch:['Haunches',.63,1.36],limb:['Leg muscle',.682,1.36],
  ear:['Ear length',.32,1.71],quills:['Mane',0,1.68],tailCurl:['Tail curve',-.72,1.39],mass:['Build',.75,1.43],
  muzzleWidth:['Muzzle width',.541,1.62],skullWidth:['Skull width',.713,1.418],brow:['Brow ridge',.236,1.68],
  cheek:['Cheekbones',.625,1.334],earTilt:['Ear tilt',-.871,.857],whiskers:['Whiskers',0,1.736],throat:['Throat',.619,1.54],
  frontLength:['Front length',.69,1.38],backLength:['Rear length',.69,1.38],
  forearm:['Forelegs',.58,1.56],thigh:['Thighs',.6,1.634],pawSize:['Paw size',.616,1.724],
  toeSpread:['Toe spread',.714,1.518],clawSize:['Talons',.162,1.951],hock:['Hock bend',.413,1.787],
  legAngle:['Splay',.672,1.816],tailBase:['Tail base',.433,1.716],fanSize:['Tip size',0,1.871],
  tailSway:['Tail swing',0,1.68],maneDensity:['Quill count',0,1.84],furLength:['Fur length',.23,1.762]
}
export function getDimension(b:Blueprint,key:Dimension){
  return key in b.form ? b.form[key as Measure] : b[key as Exclude<Dimension,Measure>]
}
export function setDimension(b:Blueprint,key:Dimension,value:number){
  const [,min,max]=limits[key]
  const v=clamp(value,min,max)
  if(key in b.form)b.form[key as Measure]=v
  else b[key as Exclude<Dimension,Measure>]=v
}
export const postureNames={stalker:'Stalker',runner:'Strider',brute:'Heavyset',raptor:'Biped'}
export type Posture=keyof typeof postureNames
export const coats=['scales','hide','fur','plumage','slick'] as const
export function applyColors(model:Blueprint,palette:string[]){
  ;[model.form.coat,model.form.belly,model.form.accent]=palette
}
export const bodyPlans=[
  {name:'Ash stalker',description:'Lean, low and agile',mode:'stalker',palette:0,form:{},features:{}},
  {name:'Dune runner',description:'High-set shoulders and long legs',mode:'runner',palette:5,
    form:{length:1.07,height:1.38,head:.91,bulk:.84,tailSize:.78,motif:'bands'},
    features:{limb:.741,neck:1.517,snout:1.292,muzzleWidth:.865,skullWidth:.911,cheek:.874,brow:.766,earTilt:.16,quills:.41,coatType:'fur',ear:1.24,pupil:'horizontal',nose:'ridge',tailBase:.672,fanSize:1.278,frontLength:1.03,throat:.847,hock:1.158,pawSize:.826,whiskers:.31}},
  {name:'Ironhide',description:'A broad chest and heavy stance',mode:'brute',palette:1,
    form:{length:.964,height:.934,head:1.112,bulk:1.169,tailSize:.691,motif:'freckles'},
    features:{limb:1.136,shoulder:1.097,haunch:1.084,neck:.62,jaw:1.221,quills:.384,snout:.742,eyes:.773,brow:1.25,muzzleWidth:1.209,skullWidth:1.213,cheek:1.132,earType:'round',pupil:'round',throat:1.347,tailBase:1.286,fanSize:.2,tailCurl:.073,frontLength:1.126,forearm:1.072,pawSize:1.063,whiskers:.398,coatType:'hide'}},
  {name:'Ridge raptor',description:'Two legs, grasping forelimbs',mode:'raptor',palette:3,
    form:{length:1.149,height:1.09,head:.826,bulk:.91,tailSize:1.231,motif:'blaze'},
    features:{shoulder:.809,haunch:1.17,neck:1.146,snout:1.283,jaw:1.133,ear:.532,quills:1.24,tailCurl:.238,coatType:'plumage',muzzleWidth:.778,skullWidth:.831,brow:1.366,throat:.841,earType:'swept',nose:'nares',whiskers:0,clawSize:1.397,thigh:1.21,tailBase:1.18,hock:1.32}}
] as const
export function applyPlan(model:Blueprint,index:number,paint=true){
  const p=bodyPlans[index]
  const shapes=blueprint()
  const dimensions={...shapes,...p.features,...initial,...p.form}
  for(const key of allMeasures)setDimension(model,key,dimensions[key])
  model.spine=shapes.spine
  model.posture=p.mode
  model.coatType='coatType' in p.features?p.features.coatType:'scales'
  model.pupil='pupil' in p.features?p.features.pupil:'slit'
  model.earType='earType' in p.features?p.features.earType:'point'
  model.nose='nose' in p.features?p.features.nose:'pad'
  if(paint){
    model.form.motif=dimensions.motif
    applyColors(model,naturalPalettes[p.palette])
  }
}
export function wildMutation(m:Blueprint,seed:number){
  const rand=seeded(seed)
  applyPlan(m,Math.floor(rand(0,4)))
  applyColors(m,naturalPalettes[Math.floor(rand(0,naturalPalettes.length))])
  for(const key of allMeasures)setDimension(m,key,getDimension(m,key)*rand(.816,1.221))
  for(const v of m.spine){
    v.lift=rand(-.132,.142)
    v.width=rand(.842,1.159)
  }
  m.form.motif=(['bands','blaze','freckles','plain'] as const)[Math.floor(rand(0,4))]
  const choices=['gems','plumes','horns','spikes','sails','feelers','flippers','fins','plates','tufts'] as const
  m.decorations=[]
  for(let i=0;i<3;i++)m.decorations.push({
    type:choices[Math.floor(rand(0,choices.length))],zone:i===0?'head':'body',u:i===0?rand(.263,.582):rand(.168,.84),
    angle:rand(.289,1.419),size:rand(.414,1.12),tilt:rand(-.651,.197),twist:rand(-.572,.5),mirrored:true,tone:'accent'
  })
}
