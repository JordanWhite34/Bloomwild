extends Node
const Sim=preload("res://simulation/simulation.gd")
var checks=0
var failures=0

func check(ok:bool,msg:String):
    checks+=1
    if not ok:
        push_error(msg)
        failures+=1

func reset(w,at=Vector2.ZERO):
    w.settle(at)
    w.started=true
    w.b.stun=.0
    w.b.safe=5.
    w.b.rest=.0
    w.cooldown.dash=.0
    w.player.stamina=100.
    w.player.yaw=.0
    w.events.clear()
    w.cancel_route()

func measure(w,hz:int):
    var step=1./hz
    var origin=Vector2(-15.2,8.4)
    var best=Vector2.ZERO
    # Choose a clear line using the same obstacle radius as movement.
    for i in 12:
        var dir=Vector2.RIGHT.rotated(i*PI/6.)
        var open=true
        for j in range(1,62):
            var point=origin+dir*(j*.084)
            if Wild.resolve(point,.478,Wild.floor_at(point)+.114).distance_to(point)>.0001:
                open=false;break
            if Wild.floor_at(point)<-.17:open=false;break
        if open:best=dir;break
    check(best!=Vector2.ZERO,"clear line")
    reset(w,origin)
    w.auto_walk=-best
    w.press_movement("dash",best)
    check(Wild.dir(w.b.dash_yaw).dot(best)>.999,"intent over last tick")
    check(w.player.stamina==83. and w.b.dash>.28,"one dash charge")
    for frame in ceili(.371*hz):w.update(step)
    var distance=w.player.pos.distance_to(origin)
    check(absf(distance-.291*16.73)<.003,"precise dash %d Hz at %.4f m"%[hz,distance])
    reset(w)
    w.press_movement("jump")
    check(w.b.jumps==1 and w.b.vy>0.,"immediate jump")
    w.press_movement("jump")
    check(not w.waiting_for,"early jump on ascent expires")
    var queued=false
    for frame in hz*2:
        if not queued and w.b.vy<-.1 and w.b.jump<.306:
            w.press_movement("jump")
            queued=true
            check(w.waiting_for=="jump","jump before touch-down accepted")
        w.update(step)
        if queued and not w.waiting_for:break
    check(queued and w.b.jumps==1 and w.b.vy>4.,"buffered jump at %d"%hz)
    for frame in hz:w.update(step,Vector2.ZERO,false,true)
    check(w.b.jump<.001 and w.b.jumps==0,"holding glide never auto-repeats")
    reset(w)
    w.cooldown.dash=.109
    w.press_movement("dash",Vector2.UP)
    check(w.waiting_for=="dash" and w.b.dash==.0,"press before cooldown")
    for i in ceili(.15*hz):w.update(step)
    check(w.player.stamina==83. and w.b.dash>.1 and Wild.dir(w.b.dash_yaw).dot(Vector2.UP)>.997,"single buffered dash")
    reset(w)
    w.cooldown.dash=.251
    w.press_movement("dash",Vector2.LEFT)
    for i in ceili(.35*hz):w.update(step)
    check(w.player.stamina==100. and w.b.dash==.0,"early dash ignored")
    reset(w)
    w.b.stun=.074
    w.press_movement("dash",Vector2.LEFT)
    w.press_movement("jump",Vector2.LEFT)
    for i in ceili(.14*hz):w.update(step)
    check(w.b.jump>.0 and w.b.dash==.0,"latest button wins")
    reset(w)
    w.cooldown.dash=.076
    w.press_movement("dash",Vector2.RIGHT)
    w.settle(Vector2.ZERO)
    for i in ceili(.18*hz):w.update(step)
    check(not w.waiting_for and not w.b.dash,"settle clears queued dash")
    reset(w)
    w.player.stamina=12.
    w.press_movement("dash",Vector2.RIGHT)
    check(w.b.dash<=.0 and w.player.stamina==12.,"dash still needs stamina")
    reset(w)
    w.b.jump=3.14
    w.b.y=w.b.ground+w.b.jump
    w.b.vy=-.23
    w.b.jumps=1
    w.press_movement("jump")
    for i in ceili(.23*hz):w.update(step)
    check(not w.waiting_for and w.b.vy<.0,"long descent discards early press")

func running(w,hz:int):
    reset(w,Vector2(-1340.,-240.))
    w.b.exhausted=.0
    w.battle=.0
    w.sprinting=true
    w.auto_walk=Vector2.UP
    var dt=1./hz
    # The sea gives a flat route with no obstacles across all sample rates.
    var steady=19.2/(19.2+13.2)
    var continuous=true
    var low=100.
    for i in 15*hz:
        w.move(dt)
        if not w.b.sprint:continuous=false
        low=minf(low,w.player.stamina)
    check(continuous and low>=25.99 and low<26.1,"sustain one pace while travelling %d Hz"%hz)
    check(absf(w.b.run-steady)<.01,"follow-camera drive is steady")
    w.press_movement("dash",Vector2.UP)
    check(w.b.dash>.28 and w.player.stamina<9.1,"one real dash in reserve")
    w.b.dash=.0
    w.sprinting=false
    var before=w.player.stamina
    w.move(dt)
    check(not w.b.sprint and w.player.stamina>before,"release recovers immediately")
    w.sprinting=true
    w.player.stamina=26.
    w.trial={"site":"tide"}
    w.move(dt)
    check(w.b.sprint and w.player.stamina>=26.,"Tide Run keeps its full-speed rules")
    w.trial={}
    w.battle=1.
    w.player.stamina=26.
    w.move(dt)
    check(w.player.stamina<26.,"a fight still consumes the reserve")

func _ready():
    var w=Sim.new()
    for hz in [15,24,30,40,60,90,120,144]:measure(w,hz)
    for hz in [24,30,60,120]:running(w,hz)
    print("Movement input ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

