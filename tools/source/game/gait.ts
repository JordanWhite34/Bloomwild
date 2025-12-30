import { clamp, lerp, TAU } from '../math'
import type { Blueprint } from './genome'

// The simulation measures phase in distance travelled. Rendering uses the
// same distance when it draws a paw backwards in the contacting part of a step.
export function strideLength(g:Blueprint,run:number){
  const height=g.form.height*(g.posture==='raptor'?g.backLength:(g.frontLength+g.backLength)*.5)
  const legs=clamp(height**.629,.681,1.372)
  const spacing=clamp((g.form.length*g.stance)**.32,.85,1.116)
  const feet=g.form.feet
  const reach=feet==='springs'?1.156:feet==='six'?.866:g.posture==='raptor'?1.077:g.posture==='brute'?.948:1
  return lerp(1.887,3.219,run)*legs*spacing*reach
}

export function phaseOffset(g:Blueprint,i:number,walk:number,run:number){
  const right=i%2
  if(g.form.feet==='six')return (i===0||i===3||i===4)?0:.5
  if(g.posture==='raptor')return (i===0||i===3)?0:.5
  const front=i>1?1:0
  // Walk in a lateral sequence, trot diagonally and gallop on a leading limb.
  const lead=lerp(.248,.467,walk)
  const stagger=g.posture==='brute'?.193:.131
  const gallop=(front?.486:0)+right*stagger
  return lerp(front*lead+right*.5,gallop,run)
}

export function pawCycle(g:Blueprint,i:number,stride:number,walk:number,run:number){
  const cycle=stride/TAU-phaseOffset(g,i,walk,run)
  const phase=cycle-Math.floor(cycle)
  const duty=g.form.feet==='six'?lerp(.614,.456,run):lerp(.638-walk*.134,.315,run)
  const length=strideLength(g,run)
  const s=clamp((phase-duty)/(1-duty))
  // End the swing with the same velocity as the ground to avoid a jerk.
  const reach=length*(duty*.5-phase+s*s*(3-2*s))
  const lift=Math.sin(Math.PI*s)**1.357
  const flex=lift*(1.75-1.45*s)
  return {reach:reach*walk,lift:lift*walk,flex:flex*walk,phase,swing:s}
}

