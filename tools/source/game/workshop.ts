
export type Snapshot={model:Blueprint,name:string}
export const changes=(value:number)=>value>0?'+'+value:value<0?String(value):''
export const boneNames=['Pelvis','Haunch','Loin','Rib cage','Withers']
export const ornamentNames={spikes:'Spines',plumes:'Plumes',eyes:'Eye',sails:'Sail',feelers:'Antenna',flowers:'Rosette',gems:'Crystals',flippers:'Flipper',horns:'Horn',fins:'Barbs',tufts:'Tuft',plates:'Scutes'}
export const slotNames={crown:'Head',mouth:'Jaws',back:'Back',feet:'Feet',tail:'Tail'}
export const slotIcon={crown:'animal',mouth:'jaws',feet:'paw',tail:'tail',back:'spinal'}
export const symbols={life:'heart',power:'bite',agility:'dash',voice:'sing',guard:'shield'}
export const structuralGroups={
  Frame:['length','bulk','mass','neck','throat','shoulder','haunch'],
  Head:['head','skullWidth','snout','muzzleWidth','jaw','brow','cheek'],
  Face:['eyes','gaze','ear','earTilt','crownSize','whiskers'],
  Limbs:['height','frontLength','backLength','limb','forearm','thigh','stance','hock','legAngle'],
  Paws:['pawSize','toeSpread','clawSize'],
  Tail:['tailSize','tailBase','tailCurl','tailSway','fanSize'],
  Crest:['backSize','quills','maneDensity'],
  Spine:[]
} as const
export type Section=keyof typeof structuralGroups
export const blueprints=['Frame','Head','Face','Spine','Limbs','Paws','Tail','Crest'] as const
export const ornamentControls={size:['Size',.18,2.16],tilt:['Tilt',-1.21,1.21],twist:['Rotation',-Math.PI,Math.PI],u:['Position',.02,.98],angle:['Around body',-Math.PI,Math.PI]} as const
export type Adjustment=keyof typeof ornamentControls
