extends "res://tests/scoop.gd"
const Marks=preload("res://simulation/markings.gd")
const Cold=preload("res://simulation/coldlight.gd")

func around(site:int,offset=Vector2.ZERO):
    w.clock+=32.
    w.settle(shoals.sites[site].home+offset)
    w.started=true
    w.day=.853
    top(site)
    w.player.yaw=Wild.aim(shoals.sites[site].members[0].pos-w.player.pos)

func swim(seconds:float,step=1./30.,live=false):
    var done=.0
    while done<seconds-.00001:
        var dt=minf(step,seconds-done)
        if live:w.update(dt)
        else:
            w.clock+=dt
            w.coldlight.step(w,dt)
        shoals.step(dt)
        done+=dt

func watch():
    for hour in [0.,5.499,5.5,6.1,13.,18.49,18.5,23.99]:check(Cold.dark(hour/24.)==(hour>=18.5 or hour<5.5),"Night window %.3f"%hour)
    var s=shoals.sites[0]
    around(0)
    check(s.rays>0 and w.b.swim,"Home has a resident Veilray.")
    w.day=.51
    w.act("hail")
    check(not w.coldlight.guest and w.contact_call.ready>w.clock,"Daytime calls still reach the valley")
    around(0)
    for key in ["stun","dash","bite"]:
        w.b[key]=.18
        check(not w.coldlight.hail(w),key+" must not start a visit")
        w.b[key]=.0
    w.battle=.81
    check(not w.coldlight.hail(w),"Battle")
    w.battle=.0
    w.b.swim=false
    check(not w.coldlight.hail(w),"Dry ground")
    w.b.swim=true
    w.ranges.job={"type":"pace"}
    check(not w.coldlight.hail(w),"No active jobs")
    w.ranges.job={}
    w.coldlight.step(w,.03)
    check(w.coldlight.prompt,"Offer the call when it can land")
    w.act("hail")
    check(w.coldlight.guest==s and not w.coldlight.prompt,"Invite a real ray")
    var dna=w.player.dna
    w.player.pos+=Vector2.RIGHT*1.4
    swim(.1)
    check(not w.coldlight.guest and not w.p.coldlight,"Swimming away cancels")
    around(0)
    w.act("hail")
    swim(.48)
    var freeze=[s.time,w.coldlight.elapsed,w.coldlight.near]
    for i in 45:shoals.step(.0,true)
    check(freeze==[s.time,w.coldlight.elapsed,w.coldlight.near],"A still camera pass never earns progress")
    swim(7.,1./30.,true)
    check(w.p.coldlight and w.player.dna==dna+Cold.PRIZE,"Waiting for a ray grants one discovery")
    check(w.save_pending,"Discovery requests a save")
    var prize=w.player.dna
    around(0)
    w.act("hail")
    swim(7.)
    check(w.player.dna==prize and w.coldlight.answered,"Return visit without farming")
    var data=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    var saved=Archive.unpack(data)
    check(saved.p.coldlight and not saved.coldlight.guest,"Save and restore permanent reward")
    var g=w.player.model.duplicate(true)
    Marks.store(g,{"glow":2.175})
    check(g.markings.glow==1.,"Clamp bright")
    Marks.store(g,{"glow":-27.})
    check(not g.has("markings"),"Clamp dark")
    Marks.store(g,{"glow":NAN})
    check(not g.has("markings"),"Bad value")
    Marks.inherit(g,{"markings":{"glow":.94}},.5)
    check(is_equal_approx(g.markings.glow,.47),"Inherit a partial charge")

func survey():
    var n=0
    var tries=0
    var missed=[]
    for s in shoals.sites:
        if not s.members:shoals.spawn(s)
        if not s.rays:continue
        n+=1
        if n%8!=1 and not s.index==0:continue
        around(s.index)
        if not w.coldlight.hail(w):
            missed.append(-1-s.index)
            continue
        var m=s.members[0]
        var dry=false
        var dt=1./[24.,30.,60.][s.index%3]
        var before=m.pos
        var jump=.0
        for i in ceili(14./dt):
            swim(dt,dt)
            dry=dry or shoals.room(m.pos)<m.clearance-.002
            jump=maxf(jump,m.pos.distance_to(before))
            before=m.pos
            if w.coldlight.answered:break
        if not w.coldlight.answered:missed.append(s.index)
        check(not dry,"Surface clearance at %d"%s.index)
        check(jump<.27,"Continuous approach at %d, %.3f"%[s.index,jump])
        tries+=1
    print("Residents %d. Tried %d, missed "%[n,tries],missed)
    check(missed.is_empty(),"Reach the hearts of surveyed schools")

func _ready():
    for node in [cam,sky,land]:add_child(node)
    cam.current=true
    sky.setup()
    sky.apply(.853,1,8.23,"meadow")
    land.relief=Wild.relief_texture()
    install(Sim.new())
    change("High")
    watch()
    change("Balanced")
    survey()
    print("Coldlight %d checks, %d failures"%[checks,failures])
    get_tree().quit(1 if failures else 0)

