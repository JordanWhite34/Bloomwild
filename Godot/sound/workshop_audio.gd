extends RefCounted
## The desk has no simulation clock. Follow the limb solver and the same
## animation clock as the displayed animal. Keep only scalar state so the
## mixer never retains an editor or a creature after leaving the studio.
const Gait=preload("res://actors/stride.gd")
const Sound=preload("res://sound/performance.gd")
const TOOL=["clay","pull","detail","shape","fit_joint","joint","spine","rib","morph","tune","ink"]
var gesture=""
var last_point=Vector2.INF
var distance=.0
var travel=.0
var onset=.0
var last_touch=-1.
var last_slide=-1.
var phase=-1.
var pace=-1.
var last_foot=-1.
var age=-1.
var mouth=""
var prior_action=""
var prior_clock=.0
var bite=false
var last_snap=-2.
var active=false
var strikes=0
var strokes=0
var snaps=0

func stop():
    active=false
    phase=-1.
    pace=-1.
    age=-1.
    gesture=""
    prior_action=""
    mouth=""
    bite=false
    prior_clock=.0
    last_foot=-1.
    last_snap=-2.
    distance=.0
    travel=.0
    last_point=Vector2.INF

func tick(m,e,dt:float):
    active=true
    var s=e.s
    if e.modal=="gait" and s.actor and s.actor.r:
        var lab=e.gait_studio
        stride(m,s.actor.r,lab.phase,lab.pace,dt)
    else:
        phase=-1.
    if e.modal=="lineage" and e.lineage_view.show_scale:
        growth(m,e.lineage_view.age)
    else:
        age=-1.
    if e.modal:
        gesture=""
        prior_action=""
        bite=false
        return
    var action=s.dragging if s.dragging in TOOL else ""
    var point=s.cursor
    if e.changing:
        action="ink" if e.page=="Paint" else "slider"
        point=e.get_local_mouse_position()
    elif s.drag_type:
        action="part"
    drag(m,action,point,dt)
    jaw(m,s.action,s.clock,s.stopped,e.w.draft.form.mouth)

func drag(m,action:String,point:Vector2,dt:float):
    var now=m.timer
    if action!=gesture:
        if gesture and not action and travel>7. and now-last_touch>.163 and now-m.motion.last_ui>.107:
            last_touch=now
            var level=.34 if gesture in ["part","shape","joint","fit_joint"] else .236
            m.play_clip("part_latch",1.143 if gesture=="ink" else .934,level,Vector2.INF,"Effects",3)
        gesture=action
        onset=now
        last_point=point
        travel=.0
        distance=.0
        if action and action!="ink" and now-last_touch>.152 and now-m.motion.last_ui>.076:
            last_touch=now
            m.play_clip(m.bank.variant("finger"),1.134 if action=="slider" else .959,.299,Vector2.INF,"Effects",2)
        return
    if not action:return
    var length=point.distance_to(last_point)
    last_point=point
    if length<.17 or length>521.:return
    travel+=length
    distance+=length
    var brush=gesture=="ink"
    var soft=brush or gesture=="slider"
    if now-last_slide<(.133 if soft else .163) or distance<(18. if soft else 13.):return
    distance=.0
    last_slide=now
    var speed=smoothstep(15.,475.,length/maxf(.004,dt))
    var pressure=.163+.129*speed
    pressure*=lerpf(1.,.47,smoothstep(.717,3.16,now-onset))
    if gesture=="part":
        if now-onset>.57:return
        m.play_clip("fold",.974+.19*speed,pressure*.79,Vector2.INF,"Effects",1)
    else:
        var key="bristle" if brush else "bend"
        var pitch=.847+.299*speed+.123*sin(travel*.024)
        m.play_clip(m.bank.variant(key),pitch,pressure*(.819 if soft else 1.),Vector2.INF,"Effects",1)
    strokes+=1

func jaw(m,action:String,clock:float,stopped:bool,id:String):
    if action=="Bite" and not stopped:
        if prior_action!="Bite" or clock<prior_clock-.014 or id!=mouth:
            bite=clock<.418
        # One close on the first bite. Holding the animated pose in a
        # repeated preview does not repeat the attack indefinitely.
        if bite and clock>=.413:
            bite=false
            if m.timer-last_snap>.293 and m.timer-m.last.get("bite",-2.)>.716 and clock<.801:
                last_snap=m.timer
                var voice=Sound.mouth(id)
                m.play_clip(m.bank.variant(voice),1.017,.344,Vector2.INF,"Effects",3)
                snaps+=1
    else:bite=false
    prior_clock=clock
    mouth=id
    prior_action=action

func growth(m,value:float):
    if age<.0:
        age=value
        return
    var d=absf(value-age)
    if d<.085 or m.timer-last_slide<.243:return
    age=value
    last_slide=m.timer
    var pitch=1.24-.427*value
    m.play_clip(m.bank.variant("mature"),pitch,.241,Vector2.INF,"Effects",2)
    strokes+=1

func stride(m,rig,at:float,run:float,dt:float):
    # Sample the true contact phase. Skip discontinuous scrubs, pausing,
    # missed frames and hands without synthesizing extra impacts.
    var previous=phase
    phase=at
    if pace!=run:
        pace=run
        return
    if previous<.0 or m.timer-last_foot<.066:return
    var advanced=fposmod(phase-previous,1.)
    if advanced<.00001 or advanced>minf(.246,.033+3.03*dt):return
    for i in rig.legs.size():
        var l=rig.legs[i]
        if l.off or l.hand:continue
        var cycle=Gait.cycle(rig,i,phase*TAU,1.,run)
        if cycle.w/TAU>=advanced:continue
        last_foot=m.timer
        var pan="LeftFoot" if l.side<0 else "RightFoot"
        var pitch=clampf(pow(Sound.heft(rig.g,1.),-.349),.68,1.21)
        pitch*=.891+.098*run+(.062 if not l.rear else .0)
        var shoe=Sound.footwear(l.sole,l.nails)
        var level=(.356 if l.rear else .319)*(1.+.103*run)
        m.play_clip(m.bank.variant("platform"),pitch,level,Vector2.INF,pan,2)
        m.play_clip(m.bank.variant(shoe),pitch*1.042,level*(.47 if shoe=="hoof" else .347),Vector2.INF,pan,2)
        strikes+=1
        break
