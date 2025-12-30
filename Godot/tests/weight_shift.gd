extends "res://tests/stance.gd"
# Reversals and stops run the ordinary field controller and the live
# player, including the first and last fractions of a stride.
const Sim=preload("res://simulation/simulation.gd")
const Herd=preload("res://world/population.gd")
const START=Vector2(-2.,1.6)
var w:Sim
var group:Herd
var player:Beast
var peak_head=.0
var drift=.0
var loaded=.0
var extension=.0
var measured=0
var repeated=0
var heading_error=.0

func reset(id:String):
    w.settle(START)
    w.started=true
    w.b.stun=.0
    w.b.rest=.0
    w.b.safe=30.
    w.b.lean=.0
    w.b.stride=.34
    w.b.look=.0
    w.player.stamina=100.
    w.player.yaw=.0
    w.events.clear()
    w.cancel_route()
    if player.g.get("foundation")!=id:
        w.player.model=Family.design(id)
        w.refresh_stats()
        group.grow(w)
    group.player(w,.0,true)

func frame(dt:float,dir:Vector2):
    w.auto_walk=dir
    var n=ceili(dt/.028)
    for j in n:
        w.clock+=dt/n
        w.move(dt/n)
    var pos=w.player.pos
    var yaw=w.player.yaw
    var speed=w.b.speed
    var phase=w.b.stride
    group.player(w,dt)
    test(w.player.pos==pos and w.player.yaw==yaw and w.b.speed==speed and w.b.stride==phase,"presentation changes movement")
    test(Wild.pos(player.position).distance_to(pos)<.00001,"follows position exactly")

func pose_repeat():
    var sample=player.pose.duplicate()
    var placement=player.transform
    group.player(w,.0)
    test(player.balance!=null and player.balance.repeated,"recognises repeated frame")
    test(player.transform.is_equal_approx(placement),"hold transform")
    var identical=true
    for j in sample.size():
        if not sample[j].is_equal_approx(player.pose[j]):identical=false
    test(identical,"hold pose")
    repeated+=1

func maneuver(id:String,hz:int,event:String,turn:float):
    reset(id)
    var dt=1./hz
    var eyes=Vector3.ZERO
    var feet={}
    var total=.0
    var arc=.0
    var peak=.0
    var settle=.0
    var bank=.0
    var pitch=.0
    var stationary=.0
    var started=.0
    var span=.0
    var flight=.0
    var longest=.0
    var key=id+"/"+event+"/"+str(hz)
    for i in range(-roundi(.633*hz),roundi(.626*hz)):
        var direction=Vector2.DOWN if i<0 else Wild.dir(turn)
        if event=="start" and i<0 or event=="stop" and i>=0:direction=Vector2.ZERO
        frame(dt,direction)
        var at=player.transform*(player.pose[Beast.HEAD]*player.r.eyes)
        if i>=0:
            arc=maxf(arc,eyes.distance_to(at))
            if i==0:started=w.b.speed
            var balance=player.balance
            if turn!=.0:
                bank=maxf(bank,signf(turn)*balance.bank)
                if i*dt>.417:settle=maxf(settle,absf(angle_difference(w.player.yaw,player.rotation.y)))
            if event=="stop":pitch=maxf(pitch,-balance.drive)
            if event=="start":pitch=maxf(pitch,balance.drive)
            if i%8==0:pose_repeat()
        eyes=at
        var supports=0
        for j in player.r.legs.size():
            var leg=player.r.legs[j]
            if leg.hand or leg.off:continue
            var sole=player.pose[Beast.TOE+j]*leg.foot
            var foot=player.transform*sole
            var h=sole.y-leg.foot.y-player.ground_at(sole)
            if h<=.042:supports+=1
            if i>=0:
                var hip=player.pose[Beast.UPPER+j]*leg.hip
                span=maxf(span,hip.distance_to(sole)/leg.span)
                var before=feet[j]
                if h<=.017 and before.h<=.017:
                    var slip=Wild.pos(foot-before.foot).length()
                    total+=slip
                    peak=maxf(peak,slip)
                    measured+=1
                if i*dt>.51 and event=="stop":stationary=maxf(stationary,h)
            feet[j]={"foot":foot,"h":h}
        if i>=0:
            flight=.0 if supports else flight+dt
            longest=maxf(longest,flight)
    drift+=total
    peak_head=maxf(peak_head,arc*hz)
    heading_error=maxf(heading_error,settle)
    extension=maxf(extension,span)
    loaded=maxf(loaded,peak)
    if event=="start":test(started>.1,key+" responds on first tick")
    if id=="stalker":
        test(span<1.114,key+" joint extension "+str(span))
        test(arc*hz<32.,key+" limits head motion "+str(arc*hz))
        test(total<.176 and peak<.097,key+" planted slip "+str([peak,total]))
        test(longest<.089,key+" weight transfer "+str(longest))
        test(stationary<.009,key+" settled feet "+str(stationary))
        if event in ["start","stop"]:test(pitch>.21,key+" longitudinal load")
    if turn!=.0:
        test(bank>.26,key+" banks into turn")
        test(settle<.079,key+" faces travelled direction")

func interruptions():
    reset("stalker")
    var dt=1./60.
    for k in 24:frame(dt,Vector2.DOWN)
    for k in 4:frame(dt,Vector2.RIGHT)
    pose_repeat()
    w.b.stride+=.33
    group.player(w,.0)
    test(not player.balance.repeated and player.balance.rate==.0,"seek discards old stance")
    w.player.pos+=Vector2(.01,.0)
    group.player(w,.0)
    test(not player.balance.repeated,"placement invalidates pose")
    w.preview_scale=1.193
    group.player(w,.0)
    test(not player.balance.repeated and player.balance.rate==.0,"scale invalidates pose")
    w.preview_scale=.0
    for k in ["bite","eat","dash","jump","air","swim","glide","rest"]:
        var value=w.b[k]
        w.b[k]=true if value is bool else .3
        group.player(w,dt)
        test(player.balance==null and absf(angle_difference(player.rotation.y,w.player.yaw))<.0001,k+" releases turn")
        w.b[k]=value
        frame(dt,Vector2.DOWN)
    group.player(w,.0,true)
    test(player.balance==null and not player.contact_patch.live,"forced framing releases stance")
    frame(dt,Vector2.DOWN)
    group.grow(w)
    group.player(w,.0)
    test(not player.balance.repeated,"rig replacement")

func _ready():
    w=Sim.new()
    w.p.elapsed=10.
    group=Herd.new()
    add_child(group)
    group.setup(w)
    player=group.hero
    for hz in [30,60,120]:
        maneuver("stalker",hz,"start",.0)
        maneuver("stalker",hz,"stop",.0)
        maneuver("stalker",hz,"turn",PI*.5)
        maneuver("stalker",hz,"turn",deg_to_rad(-179.))
    for id in ["flint","piper","veil","dust","littoral"]:maneuver(id,60,"turn",PI*.5)
    interruptions()
    group.free()
    print("Planted ",measured," samples, drift ",drift," m, peak ",loaded," m, head ",peak_head," m/s")
    print("Repeated ",repeated," angle ",heading_error," stretch ",extension)
    print("Weight shift ",checks," checks, ",faults," failures")
    get_tree().quit(int(faults>0))
