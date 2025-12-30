extends Node

# Probe both extremes of the takeoff disc. Motion runs unmodified at
# three frame rates so a timestep can't hide a missed branch or a jump
# that fails at a high refresh rate.
const Archive=preload("res://simulation/archive.gd")
var tested=0
var failed=0
var worst_drift=.0
var peak=.0
var farthest=.0

func check(ok:bool,id:String):
    tested+=1
    if ok:return
    failed+=1
    if failed<=18:push_error("Canopy "+id)

func state(s):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(s))))

func launch(s,at:Vector2):
    s.settle(at)
    s.jump_held=true
    s.auto_walk=Vector2.ZERO
    s.act("jump")

func frame(s,dt:float):
    s.clock+=dt
    s.p.elapsed+=dt
    s.move(dt)
    s.sky.step(s,dt)

func ascend(s,q,rate:int,origin:Vector2):
    var route=s.wind.canopy
    var dt=1./rate
    var token=q.key+" "+str(rate)+" Hz"
    launch(s,origin)
    var height=s.b.y
    var gain=.0
    var err=.0
    var inside=true
    var saw=false
    var bank=.0
    for i in rate*43:
        var old=s.player.pos
        frame(s,dt)
        var speed=old.distance_to(s.player.pos)/dt
        peak=maxf(peak,speed)
        if not route.active:break
        saw=saw or s.b.glide
        gain=maxf(gain,s.b.y-height)
        height=s.b.y
        var radial=s.player.pos-q.center
        if i>rate*3:
            err=maxf(err,absf(radial.length()-q.radius))
        if s.b.y<q.roof-.15 and s.player.pos.distance_to(q.point)>route.RADIUS+.1:inside=false
        if s.b.y>q.roof+12.:bank+=speed*dt
        if i==rate*4 and rate==60:
            var again=state(s)
            check(again.wind.canopy.current==q and again.b.glide and absf(again.b.y-s.b.y)<.05,token+" climbs after reload")
        if route.emerged:break
    print("Ascent ",token,"   peak %.2f/%.1f  drift %.3f  arc %.2f"%[s.b.y,q.top,err,bank])
    worst_drift=maxf(worst_drift,err)
    check(inside and saw and gain<=14.2*dt,token+" on path")
    check(route.emerged and q.key in s.p.canopies and absf(s.b.y-q.top)<.33 and bank>21.,token+" summit")
    check(err<.51,token+" circuit")
    if not route.emerged:return
    if rate==60:
        check(s.sky.reachable(s)==q,token+" reached residents")
        s.act("hail")
        check(s.sky.company.size()==2,token+" hailed")
        if s.sky.company:
            for a in s.sky.company:
                farthest=maxf(farthest,a.pos.distance_to(s.player.pos))
                check(a.rate*q.turn<0.,token+" heading")
            var other=state(s)
            check(other.sky.company.size()==2 and other.wind.canopy.emerged and other.p.canopies==s.p.canopies,token+" birds saved")
            for i in rate*6:frame(s,dt)
            check(not route.active and not s.sky.answering and s.sky.company.size()==2 and s.b.glide,token+" ride into the open")
    else:
        if rate==24:s.auto_walk=q.center.direction_to(s.player.pos)
        else:s.jump_held=false
        for j in 8:frame(s,dt)
        check(not route.active and s.b.glide==s.jump_held,token+" release")

func _ready():
    var s=Archive.World.new()
    s.p.stage=5
    s.p.level=6
    s.started=true
    var routes=s.wind.canopy
    var seed=s.player.dna
    check(routes.sites.size()==9,"tree count")
    var first=routes.sites.choir
    launch(s,first.point)
    for i in 31:frame(s,.021)
    check(not routes.active and not s.p.canopies,"wingless jump")
    s.player.model.form.back="wings"
    if not "wings" in s.player.owned:s.player.owned.append("wings")
    s.refresh_stats()
    s.refresh_goals()
    launch(s,first.point)
    s.auto_walk=Vector2.RIGHT
    for i in 23:frame(s,.022)
    check(not routes.active,"running jump")
    launch(s,first.point)
    for i in 110:frame(s,.021)
    check(routes.active,"caught the wind")
    s.jump_held=false
    frame(s,.021)
    s.jump_held=true
    for i in 36:frame(s,.021)
    check(not routes.active and not s.p.canopies,"released early")
    for rate in [24,60,90]:
        for key in routes.sites:
            var q=routes.sites[key]
            var along=q.center.direction_to(q.point)
            var offset=along*3.72 if rate==24 else -along*3.72 if rate==90 else Vector2.ZERO
            ascend(s,q,rate,q.point+offset)
    check(s.player.dna-seed==routes.REWARD*routes.sites.size(),"once per tree")
    check(not routes.goal(s),"no more markers to chase")
    check(peak<15.34,"bank speed")
    print("Maximum lateral speed %.2f, course error after 3 seconds %.3f, answer distance %.1f"%[peak,worst_drift,farthest])
    print("Canopy ",tested," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)

