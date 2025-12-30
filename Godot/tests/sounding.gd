extends "res://tests/deepbells.gd"

const Event=preload("res://simulation/sounding.gd")
var min_gap=INF
var max_step=.0
var max_turn=.0
var max_child=.0
var closest_player=INF
var air=.0
var high=.0
var struck=0
var bad_spots=[]

func place(place_id:String,arc:float,phase:float,bearing:float,radius:float):
    var family=w.tidebells
    family.start(w,place_id)
    family.arc=arc
    family.clock=phase
    family.position(w,.0,true)
    var yaw=family.rot[0]+bearing
    var at=Wild.pos(family.adult)+Wild.dir(yaw)*radius
    w.settle(at)
    w.camera_yaw=yaw
    w.camera_pitch=.129
    w.player.yaw=yaw+PI
    w.b.safe=150.
    w.started=true
    w.player.food=100.
    family.step(w,.017)
    w.contact_call.ready=w.clock

func trace(family,span:float,age_before:float,old:Vector3,turn:float,sibling:PackedVector3Array):
    var e=family.breach
    var v=family.adult.distance_to(old)/span
    var spin=absf(family.tilt[0]-turn)/span
    max_step=maxf(max_step,v)
    max_turn=maxf(max_turn,spin)
    var surface=Vector3(w.player.pos.x,.0,w.player.pos.y)
    var along=family.along()*cos(family.tilt[0])-Vector3.UP*sin(family.tilt[0])
    var gap=INF
    for offset in [-8.6,-5.,-3.,.0,4.,8.]:
        var at=family.adult+along*offset
        gap=minf(gap,at.y-Wild.soil(Wild.pos(at)))
        closest_player=minf(closest_player,at.distance_to(surface))
    if gap<min_gap and gap<1.35:
        bad_spots.append([family.id,snappedf(family.arc,.01),e.age,gap])
    min_gap=minf(min_gap,gap)
    for j in 2:
        var calf=family.young[j]
        verify(calf.y<-1. and calf.y>Wild.soil(Wild.pos(calf))+1.,"calf submerged")
        max_child=maxf(max_child,calf.distance_to(sibling[j])/span)
    high=maxf(high,family.adult.y)
    if family.adult.y>.0:air+=span
    if age_before>Event.OUT and e.age<Event.ENTRY and e.age>0.:
        var t=(age_before+e.age)*.5-Event.OUT
        var vy=(family.adult.y-old.y)/span
        verify(absf(vy-(Event.VY-9.81*t))<.0027,"ballistic ascent and descent")
        var lateral=Wild.pos(family.adult-old)/span
        verify(lateral.distance_to(e.course*e.SURGE)<.021,"constant airborne velocity")
        verify(absf(angle_difference(family.rot[0],Wild.aim(e.course)))<.0001,"turns underwater")
    if e.ring_age>.0 and e.ring_age<3.:
        verify(e.impact.length_squared()>99. and e.impact.y==.0,"fixed splash")
    for event in w.events:
        if event.event=="breach":
            struck+=1
            verify(event.at==Wild.pos(e.impact),"localized impact")
    w.events.clear()

func traverse(span:float,phase:float,k:String,index:int):
    var b=w.tidebells
    var e=b.breach
    place(k,index*TAU/24.,phase,1.61 if index%2 else -1.327,18.528)
    verify(e.can_call(w,b),"eligible at "+k)
    var currency=w.player.dna
    w.clock+=.061
    w.act("hail")
    verify(e.ask>0. and not e.active,"resident reply")
    var before=struck
    var told=false
    var was=false
    var here=Vector3.ZERO
    for j in int(14./span):
        var age=e.age
        var old=b.adult
        var prev=b.tilt[0]
        var sibling=b.young.duplicate()
        w.clock+=span
        b.step(w,span)
        if e.active:
            told=true
            verify(not b.playing and not e.can_call(w,b),"no overlapping invitation")
        trace(b,span,age,old,prev,sibling)
        if e.ring_age>.1:
            if was:verify(e.impact==here,"impact stays in the same place")
            here=e.impact
            was=true
        if told and not e.active:break
    verify(told and not e.active,"response completes "+k)
    verify(struck-before==1,"one impact per call")
    verify(w.player.dna==currency,"no repeated payment")

func automatic():
    var b=w.tidebells
    find_song("sound")
    for high_note in b.refrain:
        w.act("use" if high_note else "sense")
        for j in 10:tick()
    verify(b.breach.ask>0. and not b.breach.active,"surface reward queued")
    for i in 40:tick()
    verify(not b.breach.active,"waits under water")
    var earned=w.player.dna
    w.act("jump")
    var crest=-INF
    for i in 223:
        tick()
        crest=maxf(crest,b.adult.y)
    print("First ascent ",crest,"  ",b.range_to," m  ",w.player.pos)
    verify(not b.breach.active and crest>3.9,"first ascent")
    verify(w.player.dna==earned,"single credit")

func dodge():
    var b=w.tidebells
    var e=b.breach
    place("strait",.714,10.,.0,10.)
    e.promise()
    for j in 40:
        b.step(w,.023)
    verify(not e.active and e.ask>0.,"swimmer in the way")
    verify(not e.give_room,"no flicker on brief crossings")
    for j in 43:b.step(w,.023)
    verify(e.give_room and e.obstructed<1.92,"waiting for the swimmer")
    w.settle(w.player.pos+Wild.pos(b.along()).orthogonal()*16.)
    for j in 105:b.step(w,.023)
    verify(not e.give_room,"clear the view for the leap")
    verify(e.active,"launch once safe")
    w.dive.breath=1.
    start()
    var blocked=false
    for j in 164:
        tick()
        if e.active and b.playing:blocked=true
    verify(not blocked and w.dive.active,"safe to dive again")
    w.settle(w.nest.pos)
    for j in 10:tick()
    verify(not b.present,"leave the coast")

func _ready():
    w=Sim.new()
    place("sound",1.2,8.,1.57,23.)
    verify(not w.tidebells.breach.can_call(w,w.tidebells),"no call before song")
    automatic()
    w=Sim.new()
    w.p.bells=["sound","reach","strait"]
    for k in w.tidebells.SONGS:
        for n in 24:
            var span=[1./24.,1./43.,1./60.,1./125.][n%4]
            traverse(span,n*3.56,k,n)
    print("Adult ",max_step," m/s, ",max_turn," rad/s.  Calves ",max_child," m/s  bottom ",min_gap," m  high ",high," m  air ",air/72.," s  player ",closest_player," m")
    print("Shallow water ",bad_spots.slice(-4))
    verify(min_gap>1.241,"flukes clear")
    verify(max_step<11.38 and max_turn<2.1 and max_child<8.42,"continuous movement")
    verify(closest_player>6.47,"safe clearance")
    verify(air>113. and high>4. and high<4.57,"body leaves water")
    dodge()
    print("Sounding ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

