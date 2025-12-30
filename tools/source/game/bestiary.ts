import {coat,blueprint,type Blueprint, type Genome, type Ornament, type Feature} from './genome'
import type { Region } from '../world/island'

export const species=['puffle','mippit','brist','nautil','glint','pipkin','vesper','cinder','grazer','zephyr','warden','solstice'] as const
export type Species=typeof species[number]
export type Temper='gentle'|'wary'|'hunter'|'guardian'
export interface SpeciesInfo{
  name:string
  habitat:Region
  temper:Temper
  color:string
  size:number
  health:number
  power:number
  speed:number
  notes:number
  description:string
  gift:string
  look:Blueprint
}
const extra=(type:Feature,u:number,angle:number,size=1,zone:'head'|'body'='body',tilt=0,twist=0,mirrored=true,tone:Ornament['tone']='accent'):Ornament=>(
  {type,u,angle,size,zone,tilt,twist,mirrored,tone}
)
function build(base:Genome,shapes:Partial<Blueprint>={},decorations:Ornament[]=[]){
  const natural:Blueprint={...blueprint(base),...shapes,decorations}
  return natural
}
export const bestiary:Record<Species,SpeciesInfo>={
  puffle:{name:'Reedhare',habitat:'meadow',temper:'gentle',color:'#ffd460',size:.676,health:40,power:6,speed:2.17,notes:3,
    description:'Small herding grazers of the valley floor. A three-note call keeps the young together in tall grass.',
    gift:'Sunfruit restores 10 more food.',
    look:build(coat(2,{length:.79,bulk:1.115,head:1.001,height:.76,crown:'ears',tail:'plume',tailSize:.614,motif:'blaze'}),{eyes:1.065,iris:'#947252',snout:.808},[extra('tufts',.38,1.27,.731)])},
  mippit:{name:'Suncrest',habitat:'meadow',temper:'gentle',color:'#ffa6cf',size:.808,health:53,power:8,speed:2.54,notes:3,
    description:'These fleet-footed foragers spread pollen at dawn. Red feathers signal a healthy adult.',
    gift:'Recover health more quickly when full.',
    look:build(coat(3,{length:.953,height:.986,head:.916,back:'petals',tail:'leaf',tailSize:.618,crown:'frills',accent:'#fff4ad',mouth:'beak'}),{crownSize:.684,iris:'#8d4979'},[extra('feelers',.407,.648,.936,'head')])},
  brist:{name:'Thornback',habitat:'meadow',temper:'wary',color:'#b0e476',size:.937,health:74,power:12,speed:2.186,notes:4,
    description:'Thick plates protect the spine. A short rush with those tusks drives even a hunter back.',
    gift:'Take 10% less damage.',
    look:build(coat(5,{bulk:1.262,height:.645,head:.868,back:'plates',crown:'horn',mouth:'tusks',tail:'club',tailSize:.63,accent:'#ecbd51',motif:'bands'}),{eyes:.886,snout:1.153,crownSize:.753,iris:'#b3842d'})},
  nautil:{name:'Saltfin',habitat:'coast',temper:'gentle',color:'#62f0e1',size:.758,health:52,power:8,speed:3.27,notes:4,
    description:'Follows the shallows in flashing blue shoals. A kick of its webbed feet sends it skipping across the surface.',
    gift:'Swim 45% faster.',
    look:build(coat(4,{height:.742,length:1.326,back:'fins',feet:'webbed',mouth:'beak',accent:'#37f5bb',tail:'plume',motif:'bands'}),{iris:'#259c92'},[extra('sails',.43,.248,1.361),extra('flippers',.306,1.331,.93)])},
  glint:{name:'Pearlstrider',habitat:'coast',temper:'wary',color:'#78cfff',size:1.055,health:94,power:13,speed:2.915,notes:4,
    description:'Its pearl-tipped tail draws motes out of the mist. Look near the blue pools at the edge of the island.',
    gift:'Sense reaches farther.',
    look:build(coat(7,{height:1.377,length:1.237,head:.862,bulk:.826,crown:'antlers',back:'fins',feet:'webbed',tail:'lantern',accent:'#6391ff',motif:'freckles'}),{snout:1.113,iris:'#7059bf'},[extra('gems',.435,.725,1.05),extra('gems',.221,.859,.645)])},
  pipkin:{name:'Duskcap',habitat:'glade',temper:'gentle',color:'#e3a3fe',size:.7,health:69,power:9,speed:2.5,notes:4,
    description:'A ring of light marks each year of growth. These shy singers answer only familiar melodies.',
    gift:'A duet allows one extra mistake.',
    look:build(coat(1,{height:.835,head:1.185,bulk:1.081,length:.749,crown:'cap',tail:'lantern',tailSize:.64,coat:'#8f69e8',accent:'#f679ba'}),{eyes:1.157,snout:.728,iris:'#28cbd3'},[extra('flowers',.376,.631,.836)])},
  vesper:{name:'Nightstalker',habitat:'glade',temper:'hunter',color:'#e175fb',size:.999,health:113,power:16,speed:3.82,notes:5,
    description:'A six-legged night hunter. Tame its curiosity with a sunfruit before singing. Beware its venomous lunge.',
    gift:'Bites inflict an extra 4 damage.',
    look:build(coat(6,{height:1.049,bulk:.803,length:1.41,crown:'ears',mouth:'fangs',feet:'six',tail:'sting',motif:'bands',accent:'#be62fe'}),{gaze:1.121,eyes:.803,iris:'#e242ff',crownSize:.623},[extra('eyes',.715,.833,.78,'head'),extra('spikes',.422,.634,1.18)])},
  cinder:{name:'Cinderjaw',habitat:'ridge',temper:'hunter',color:'#ff7d5b',size:1.105,health:129,power:19,speed:3.49,notes:5,
    description:'It stalks the amber hills in pairs. Dash out of its charge, then strike while it catches its breath.',
    gift:'Bites restore 3 health.',
    look:build(coat(2,{length:1.192,bulk:1.074,height:1.163,crown:'horn',back:'plates',mouth:'fangs',feet:'claws',tail:'sting',motif:'bands',coat:'#bb5035',accent:'#ffa92c',belly:'#ffd687'}),{eyes:.941,iris:'#dc842c',snout:1.18},[extra('spikes',.533,1.188,1.073),extra('tufts',.245,1.463,1.4,'head')])},
  grazer:{name:'Highhorn',habitat:'ridge',temper:'wary',color:'#ffd090',size:1.328,health:158,power:17,speed:2.636,notes:5,
    description:'On long springy legs it reaches the highest branches. A Highhorn will stand its ground for its herd.',
    gift:'Jump 20% higher.',
    look:build(coat(2,{height:1.675,length:1.115,bulk:.994,head:.851,mouth:'beak',crown:'antlers',feet:'springs',tail:'leaf',coat:'#ffa153',accent:'#803472'}),{snout:1.091,iris:'#73cd7f',crownSize:1.24,spine:[{lift:0,width:.84},{lift:0,width:1},{lift:0,width:1},{lift:.11,width:1},{lift:.454,width:.841}]},[extra('plumes',.376,.281,1.427)])},
  zephyr:{name:'Skyshrike',habitat:'summit',temper:'wary',color:'#9ef2fa',size:1.112,health:126,power:17,speed:3.861,notes:5,
    description:'Rides the updrafts of the high plateau. Its plumage shimmers with the colors of the northern sky.',
    gift:'Dash returns 25% sooner.',
    look:build(coat(7,{length:1.224,bulk:.828,height:1.134,head:.911,crown:'frills',mouth:'beak',back:'wings',feet:'claws',tail:'plume',accent:'#65dcfa'}),{backSize:1.26,iris:'#6059ba'},[extra('sails',.38,.164,1.263,'head')])},
  warden:{name:'Crownfang',habitat:'ridge',temper:'guardian',color:'#ff8851',size:1.585,health:260,power:24,speed:3.679,notes:6,
    description:'Keeper of the Ember Heart. Its roar scatters even the boldest packs. It respects both courage and kindness.',
    gift:'Attack with a powerful ally.',
    look:build(coat(6,{length:1.191,bulk:1.317,height:1.116,crown:'horn',back:'plates',mouth:'tusks',feet:'claws',tail:'club',motif:'bands',coat:'#773951',accent:'#ff7c2d',belly:'#ffbf58'}),{eyes:.846,iris:'#ff9900',snout:1.189,crownSize:1.28},[extra('horns',.38,.644,1.652,'head'),extra('sails',.692,.164,1.937),extra('spikes',.222,.696,1.244)])},
  solstice:{name:'Auralis',habitat:'summit',temper:'guardian',color:'#ffe783',size:1.807,health:392,power:27,speed:3.872,notes:7,
    description:'The first voice of the island. Awakened when three ancient blooms sing as one, it guards the last step of your journey.',
    gift:'Walk with the first voice.',
    look:build(coat(0,{length:1.228,bulk:1.107,height:1.39,head:.903,crown:'antlers',back:'wings',mouth:'fangs',feet:'six',tail:'lantern',coat:'#219583',accent:'#ffbe36',belly:'#fff2b6'}),{eyes:1.058,iris:'#ff8131',backSize:1.44,crownSize:1.357},[extra('gems',.75,.263,1.37,'head'),extra('feelers',.47,.99,1.384,'head'),extra('plumes',.377,.385,1.66),extra('plumes',.263,.883,1.429)])}
}

const skins:[string,string,string,Partial<Blueprint>][]=[
  ['#bc854b','#d6c8a4','#674426',{posture:'runner',ear:1.41,neck:1.047,limb:.817,tailCurl:.311,eyes:1.077,quills:.412,coatType:'fur',furLength:1.25,earTilt:.233,nose:'ridge',muzzleWidth:.69,skullWidth:.91,cheek:1.24,whiskers:1.53,pupil:'round',pawSize:.92,frontLength:.894,backLength:1.14,hock:1.413,clawSize:.48,thigh:1.32,forearm:.887,throat:1.137,tailBase:.63}],
  ['#95503e','#d0ab79','#c28138',{posture:'raptor',coatType:'plumage',neck:1.233,limb:.784,tailCurl:.264,eyes:.861,ear:.415,pupil:'round',earType:'none',cheek:1.121,brow:.789,nose:'nares',throat:.736,clawSize:1.4,thigh:1.284,forearm:.721,muzzleWidth:.734,gaze:1.126,tailBase:.683,fanSize:1.327,backLength:1.167}],
  ['#65714e','#b48c62','#b1814f',{posture:'brute',coatType:'hide',mass:1.239,jaw:1.209,ear:.486,tailCurl:.292,limb:1.172,muzzleWidth:1.414,skullWidth:1.37,cheek:1.183,earType:'swept',pupil:'horizontal',nose:'ridge',pawSize:1.097,toeSpread:.839,whiskers:.173,clawSize:.544,legAngle:1.157,forearm:1.28,thigh:1.146,frontLength:1.18,backLength:1.042,throat:1.44,quills:.17}],
  ['#3f8582','#c7d1a6','#d69739',{coatType:'slick',ear:.324,crownSize:.779,limb:.783,quills:.19,earType:'none',throat:1.33,tailBase:1.458,legAngle:1.611,clawSize:.281,thigh:1.247,nose:'nares',pupil:'horizontal',toeSpread:1.43,whiskers:0,neck:.635,skullWidth:1.184,cheek:1.223,muzzleWidth:1.298}],
  ['#a0b2a9','#d3c8a2','#52788f',{posture:'runner',neck:1.231,coatType:'slick',ear:.567,limb:.713,tailCurl:.437,earType:'swept',tailBase:.883,thigh:1.214,gaze:1.075,quills:.532,forearm:.818,nose:'nares',pupil:'round',clawSize:.3,toeSpread:1.367,hock:1.416,whiskers:.841,cheek:.753,backLength:1.124,frontLength:1.077}],
  ['#70496b','#c8aa86','#be6752',{posture:'brute',mass:1.151,quills:.12,ear:.542,limb:1.049,coatType:'fur',earType:'round',pupil:'round',brow:1.137,legAngle:1.128,nose:'pad',pawSize:1.231,muzzleWidth:.877,skullWidth:1.082,cheek:1.174,throat:1.371,furLength:1.668,whiskers:1.693,clawSize:.554}],
  ['#313342','#7d595a','#af624c',{posture:'stalker',quills:1.418,limb:1.191,tailCurl:.932,earType:'swept',nose:'nares',legAngle:1.436,forearm:.917,thigh:1.218,tailBase:.714,whiskers:1.218,clawSize:1.49,skullWidth:.879,muzzleWidth:.715,snout:.836,cheek:.836,throat:.936,tailSway:1.48,frontLength:.898,pupil:'slit'}],
  ['#8a3e2b','#b88d68','#d58d33',{posture:'raptor',neck:1.12,ear:.661,limb:1.116,tailCurl:.13,earType:'swept',pupil:'slit',whiskers:0,clawSize:1.567,thigh:1.235,forearm:.911,brow:1.361,throat:.894,nose:'nares',skullWidth:.834,muzzleWidth:.786,tailBase:1.355,hock:1.371,frontLength:1.256}],
  ['#b68450','#d4bc91','#633331',{posture:'runner',coatType:'hide',neck:1.352,tailCurl:.333,limb:.912,quills:.173,earType:'point',earTilt:-.257,ear:1.236,nose:'ridge',pupil:'horizontal',muzzleWidth:.937,skullWidth:1.13,cheek:1.118,throat:.808,forearm:.817,thigh:1.113,tailBase:.525,clawSize:.42,toeSpread:.76,whiskers:0,frontLength:1.09,backLength:.919}],
  ['#809391','#d8c8a5','#42636a',{posture:'raptor',coatType:'plumage',ear:.385,quills:1.423,tailCurl:.143,earType:'none',pupil:'round',throat:.794,muzzleWidth:.651,skullWidth:.979,whiskers:0,tailBase:.673,clawSize:1.671,toeSpread:1.274,brow:1.276,forearm:.742,thigh:1.22,neck:1.259,snout:.912}],
  ['#592e2e','#b69367','#dc812f',{posture:'brute',limb:1.28,shoulder:1.237,haunch:1.138,mass:1.174,ear:.561,quills:1.347,earType:'round',pupil:'round',brow:1.38,neck:.868,throat:1.46,skullWidth:1.317,muzzleWidth:1.446,cheek:1.108,legAngle:1.277,forearm:1.31,thigh:1.257,tailBase:1.393,tailSway:.675,pawSize:1.127,whiskers:.346,nose:'ridge',clawSize:1.191}],
  ['#216660','#ceb66f','#d3993d',{posture:'runner',limb:1.097,quills:1.411,coatType:'scales',ear:.854,earType:'swept',pupil:'horizontal',brow:1.132,throat:1.26,skullWidth:.884,muzzleWidth:.842,whiskers:1.365,nose:'ridge',clawSize:1.213,legAngle:1.137,toeSpread:1.247,earTilt:-.328,maneDensity:1.624,tailSway:1.153,tailBase:1.16}]
]
species.forEach((id,i)=>{
  const [coat,belly,accent,extra]=skins[i]
  const m=bestiary[id].look
  Object.assign(m,extra)
  Object.assign(m.form,{coat,belly,accent})
  m.decorations=m.decorations.map(mark=>({...mark,size:.79*mark.size}))
})
