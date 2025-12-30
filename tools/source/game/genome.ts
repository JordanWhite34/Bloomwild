export const slots = ['crown','mouth','back','feet','tail'] as const
export type Slot = typeof slots[number]
export const partNames = {
  crown:['frills','ears','antlers','cap','horn'],
  mouth:['snout','beak','fangs','tusks'],
  back:['smooth','plates','petals','wings','fins'],
  feet:['paws','claws','springs','webbed','six'],
  tail:['leaf','club','lantern','sting','plume']
} as const
export type Part = typeof partNames[Slot][number]
export type Parts = {[S in Slot]:typeof partNames[S][number]}
export const patterns=['freckles','bands','blaze','plain'] as const
export type Pattern=typeof patterns[number]
export const measures=['length','bulk','height','head','tailSize'] as const
export type Measure=typeof measures[number]
export type Genome = Parts & Record<Measure,number> & {
  coat:string; belly:string; accent:string; motif:Pattern
}
export const palettes = [
  ['#26cabc','#fff2c6','#ff7659'],
  ['#ae8aff','#ffecf6','#4ce9df'],
  ['#ffae3f','#fff3cf','#f05250'],
  ['#e8669f','#ffe8ae','#702761'],
  ['#559eff','#d5fbff','#ffd358'],
  ['#9dd23e','#fff5b6','#f78541'],
  ['#41446b','#b5caeb','#ff5387'],
  ['#fff3d3','#e5eff7','#79c2f4']
]
export const initial:Genome={
  coat:'#426d70',belly:'#c9b58c',accent:'#cf7137',
  motif:'bands',length:1,bulk:1,height:1,head:1,tailSize:1,
  crown:'frills',mouth:'snout',back:'smooth',feet:'paws',tail:'leaf'
}
export const coat = (a:number, parts:Partial<Genome>):Genome=>({
  ...initial,motif:'freckles',coat:palettes[a][0],belly:palettes[a][1],accent:palettes[a][2],...parts
})

export const features=['spikes','plumes','eyes','sails','feelers','flowers','gems','flippers','horns','fins','tufts','plates'] as const
export type Feature=typeof features[number]
export interface Ornament{
  type:Feature
  // A surface coordinate on the head or on one of the five trunk segments.
  zone:'head'|'body'
  u:number
  angle:number
  size:number
  tilt:number
  twist:number
  mirrored:boolean
  tone:'coat'|'belly'|'accent'
}
export const pupils=['slit','round','horizontal'] as const
export const earTypes=['point','round','swept','none'] as const
export const noses=['pad','ridge','nares'] as const
export type EarType=typeof earTypes[number]
export type Nose=typeof noses[number]
export type Pupil=typeof pupils[number]
export interface Blueprint{
  form:Genome
  spine:{lift:number;width:number}[]
  decorations:Ornament[]
  iris:string
  eyes:number
  gaze:number
  snout:number
  crownSize:number
  backSize:number
  patternScale:number
  stance:number
  posture:'stalker'|'runner'|'brute'|'raptor'
  coatType:'scales'|'hide'|'plumage'|'slick'|'fur'
  neck:number
  jaw:number
  shoulder:number
  haunch:number
  limb:number
  ear:number
  quills:number
  mass:number
  tailCurl:number
  muzzleWidth:number
  skullWidth:number
  brow:number
  cheek:number
  earTilt:number
  whiskers:number
  throat:number
  frontLength:number
  backLength:number
  forearm:number
  thigh:number
  pawSize:number
  toeSpread:number
  clawSize:number
  hock:number
  legAngle:number
  tailBase:number
  fanSize:number
  tailSway:number
  maneDensity:number
  furLength:number
  pupil:Pupil
  earType:EarType
  nose:Nose
}
export function blueprint(form=initial):Blueprint{
  return {form:{...form},spine:Array.from({length:5},()=>({lift:0,width:1})),decorations:[],iris:'#f2ab31',
    posture:'stalker',coatType:'scales',neck:1,jaw:1,shoulder:1,haunch:1,limb:1,ear:1,quills:1,tailCurl:.691,mass:1,
    muzzleWidth:1,skullWidth:1,brow:1,cheek:1,earTilt:0,whiskers:.56,throat:1,
    frontLength:1,backLength:1,forearm:1,thigh:1,pawSize:1,toeSpread:1,clawSize:1,hock:1,legAngle:1,
    tailBase:1,fanSize:1,tailSway:1,maneDensity:1,furLength:.714,pupil:'slit',earType:'point',nose:'pad',
    eyes:1,gaze:1,snout:1,crownSize:1,backSize:1,patternScale:1,stance:1}
}
export type Skill='life'|'power'|'agility'|'voice'|'guard'
interface Adaptation{
  title:string
  price:number
  level:number
  info:string
  mods:Partial<Record<Skill,number>>
}
export const parts:Record<Part,Adaptation>={
  frills:{title:'Gill fronds',price:0,level:1,info:'Bright fins amplify your song.',mods:{voice:1}},
  ears:{title:'Tall ears',price:12,level:1,info:'Sense reaches 50% farther.',mods:{agility:1,voice:1}},
  antlers:{title:'Lyre antlers',price:28,level:3,info:'Soothe a hunter without a gift. Your duet needs one fewer note.',mods:{voice:3,life:10}},
  cap:{title:'Cranial plates',price:18,level:2,info:'Regrow health at night, even when hungry.',mods:{life:16,guard:4}},
  horn:{title:'Ram horn',price:20,level:2,info:'Dash into an enemy to deal impact damage.',mods:{power:5,guard:4}},
  snout:{title:'Hunter muzzle',price:0,level:1,info:'Eat both sunfruit and fresh meat.',mods:{}},
  beak:{title:'Hooked beak',price:12,level:1,info:'Sunfruit heals twice as much and grants 2 extra DNA.',mods:{voice:1}},
  fangs:{title:'Saber teeth',price:14,level:1,info:'Restore health with every successful bite.',mods:{power:5}},
  tusks:{title:'Root tusks',price:26,level:3,info:'A heavy bite that pushes foes away.',mods:{power:10,guard:8}},
  smooth:{title:'Spinal quills',price:0,level:1,info:'A flexible ridge for quick turns.',mods:{}},
  plates:{title:'Shield scales',price:22,level:2,info:'Thick scales absorb damage and repel attackers.',mods:{guard:25,life:15}},
  petals:{title:'Display feathers',price:24,level:2,info:'Singing releases a healing pulse once every 12 seconds.',mods:{voice:2,life:10}},
  wings:{title:'Membrane wings',price:36,level:3,info:'Hold Jump while falling to glide. Catch thermals to soar.',mods:{agility:1}},
  fins:{title:'Tide sails',price:16,level:2,info:'Swim faster than you run. Dash twice as often on water.',mods:{agility:1,guard:4}},
  paws:{title:'Padded feet',price:0,level:1,info:'Light on your feet in every habitat.',mods:{}},
  claws:{title:'Raptor claws',price:14,level:1,info:'Longer reach and more bite damage.',mods:{power:5,agility:1}},
  springs:{title:'Spring heels',price:22,level:2,info:'Jump twice before landing. Higher initial leap.',mods:{agility:2}},
  webbed:{title:'Webbed feet',price:12,level:1,info:'Move at full speed in water.',mods:{agility:1,life:5}},
  six:{title:'Six legs',price:30,level:3,info:'An extra pair of legs halves the cost of sprinting.',mods:{agility:3,guard:8}},
  leaf:{title:'Steering fan',price:0,level:1,info:'A bright fan to balance your steps.',mods:{}},
  club:{title:'Stone mace',price:20,level:2,info:'Every third bite sweeps all nearby enemies.',mods:{power:6,life:12}},
  lantern:{title:'Luminous lure',price:15,level:1,info:'Fossils glow nearby. Extract 5 bonus DNA from each.',mods:{voice:1,life:6}},
  sting:{title:'Venom barb',price:27,level:3,info:'Bites poison a target for 4 seconds.',mods:{power:5}},
  plume:{title:'Tail feathers',price:20,level:2,info:'Duets forgive one missed note. Dash cools down faster.',mods:{voice:2,agility:1}}
}
export const defaultParts:Part[]=slots.map(s=>initial[s])
export const skills:Skill[]=['life','power','agility','voice','guard']
export const skillNames={life:'Health',power:'Bite',agility:'Speed',voice:'Song',guard:'Armor'}
export function attributes(g:Genome,level:number){
  const stats:Record<Skill,number>={life:100+10*(level-1),power:15+2*(level-1),agility:5,voice:1,guard:0}
  for(const key of slots){
    const part=parts[g[key]]
    for(const k of skills)stats[k]+=part.mods[k]??0
  }
  return stats
}
export function costOf(g:Genome,owned:Part[]){
  return slots.reduce((price,k)=>price+(owned.includes(g[k])?0:parts[g[k]].price),0)
}
