import type {Progress} from './entities'
import { type Site,sites,siteKeys } from '../world/island'
import type {Part} from './genome'

export const levelNames=['Hatchling','Forager','Pathfinder','Wayfarer','Elder','Origin']
export type Need='food'|'meet'|'adapt'|'friend'|'discover'|'fossil'|'bloom'|'return'|'free'
export type Goal={kind:Need;label:string;have:number;total:number;hint:string;site?:Site}
const step=(kind:Need,label:string,have:number,total:number,hint:string,site?:Site):Goal=>({kind,label,have:Math.min(have,total),total,hint,site})
function bloomGoal(id:Site,p:Progress){
  const data={
    grove:['Echo the grove','Listen at the violet bloom and sing back three melodies.'],
    ember:['Face Crownfang','Earn the guardian’s trust with three sunfruit or defeat it in battle.'],
    tide:['Run the tide','Dash through nine rings around the lagoon before the tide turns.'],
    star:['Awaken Auralis','Bring four sunfruit for a peaceful meeting, or challenge the first voice in battle.']
  }[id]
  return step('bloom',data[0],+p.blooms.includes(id),1,data[1],id)
}
export const chapters=[
  {title:'First steps',body:'Beyond the nest lies a valley full of life. Find some food and get close to a wild creature.',reward:14},
  {title:'A kind of your own',body:'Unlock a useful adaptation. Meet your neighbors with a song or test your strength.',reward:18},
  {title:'Beyond the vale',body:'Discover five species and choose one path. Dig for fossils, help a wild nest or try two different body moves.',reward:22},
  {title:'The wild chorus',body:'Three wild blooms hold the rhythms of the island. Visit them in any order to wake the heart of Starfall.',reward:32},
  {title:'The first voice',body:'Climb the northern plateau. Only the great Auralis stands between you and the song of a new generation.',reward:42},
  {title:'A new generation',body:'Your song now echoes through the island. Return to the nest and gather your kin.',reward:55},
  {title:'Free roam',body:'The valley is yours to explore. Fill your field guide, master the tide run and shape your own lineage.',reward:0}
]
export const trials:Record<Site,{title:string;description:string;primary:string;peace?:string;fruit?:number;reward:string;icon:string;part:Part}> = {
  grove:{title:'Echo Bloom',description:'The bloom plays three melodies, each one longer than the last. Echo the notes in order. You can ask the flower to repeat the tune at any time.',primary:'Listen to the bloom',reward:'Lyre antlers · +1 pack slot',icon:'music',part:'antlers'},
  tide:{title:'Tide Run',description:'Race through nine glowing gates around the lagoon in 44 seconds. Your sprint will not use stamina during this trial. Dash across deep water or evolve an aquatic trait.',primary:'Start the run',reward:'Tide sails · faster swimming',icon:'waves',part:'fins'},
  ember:{title:'Ember Heart',description:'Crownfang guards this sacred clearing. Offer three sunfruit and learn its call, or evade its shockwaves and strike between charges.',primary:'Challenge Crownfang',peace:'Offer 3 sunfruit',fruit:3,reward:'Shield scales · +15 max health',icon:'flame',part:'plates'},
  star:{title:'The first voice',description:'Auralis waits among the roots of Starfall. Sing the oldest song on the island or hold your ground against the might of its storm.',primary:'Challenge Auralis',peace:'Offer 4 sunfruit',fruit:4,reward:'Membrane wings · return to the nest',icon:'star',part:'wings'}
}
export function agenda(p:Progress):Goal[]{
  switch(p.stage){
    case 0:return [
      step('food','Eat sunfruit',p.eaten,2,'Look for glowing orange fruit on broad leaves. Click it or move close and press E.'),
      step('meet','Meet a creature',p.met,1,'Walk close to a wild creature to learn about its species.')]
    case 1:return [
      step('friend','Befriend or hunt',p.friends+p.defeated,1,'Stand near a creature and sing its tune back to it, or use Bite to hunt.'),
      step('adapt','Evolve a new trait',p.mutations,1,'Open Evolve and spend DNA on an adaptation. Confirm the change to keep it.')]
    case 2:return [
      step('discover','Discover species',p.seen.length,5,'Search outside the vale. Visit Mooncap Grove to the west or Ember Heights to the east.'),
      step('fossil','Unearth fossils',p.fossils.length,3,'Use Sense to find spiral fossils. Approach one and press E to dig.')]
    case 3:return (['grove','tide','ember'] as const).map(k=>bloomGoal(k,p))
    case 4:return [bloomGoal('star',p)]
    case 5:return [step('return','Return to your nest',0,1,'Follow the nest on your compass. At the nest, gather your family to finish Creature Stage.')]
    default:return [
      step('free','Discover all species',p.seen.length,12,'Explore all five habitats to find the rarest creatures.'),
      step('free','Befriend species',p.friendships.length,10,'Offer a hunter a sunfruit before you sing to it.')]
  }
}
