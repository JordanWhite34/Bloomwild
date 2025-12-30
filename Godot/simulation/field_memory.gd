extends RefCounted
# Restore the visible field without resuming an attack, path request,
# escort or trial. Positions and motion come from bounded numbers only.
const Design=preload("res://simulation/designs.gd")
const RECHARGE={"dash":2.91,"heal":12.,"sense":6.2}
const RANGE=32.
const MAX_NEIGHBORS=192

static func finite(value)->bool:
    return (value is float or value is int) and is_finite(value)

static func pack(w)->Dictionary:
    var b=w.b
    var field={}
    if w.contact_call.ready>w.clock:field.voice=w.contact_call.ready-w.clock
    for key in RECHARGE:
        if w.cooldown[key]>.0:field[key]=w.cooldown[key]
    if w.scanned>.0:field.scan=w.scanned
    if b.wet>.0:field.wet=b.wet
    if b.gust>.0:field.gust=b.gust
    if b.exhausted>.0:field.exhausted=b.exhausted
    if b.jump>.001 and not w.tailwind.active and not w.trial and not w.ranges.job and not w.epic.active and not w.down:
        var air={"height":b.jump,"rise":b.vy,"speed":b.speed,"air":b.air,"jumps":b.jumps}
        if b.glide and w.has_wings():air.glide=maxf(.0,w.p.distance-b.glide_start)
        if b.has("lifted"):air.lifted=true
        if b.has("windborne"):
            air.windborne=true
            air.bank=w.wind.rolling
            air.pitch=w.wind.climb
            if w.wind.flare>0.:air.flare=w.wind.flare
            air.beat=maxf(.0,w.wind.chirp-w.clock)
            if w.wind.canopy.active:air.canopy=w.wind.canopy.snapshot()
            if w.sky.company:air.flock=w.sky.snapshot()
        if b.has("spent"):air.spent=b.spent
        field.air=air
    var nearby={}
    for a in w.animals:
        if a.mode=="dead" or a.boss or a.role=="raider" or a.has("crossing") or a.has("meeting"):continue
        var care=a.tame>.0 or a.hp<w.fauna[a.kind].health
        var local=not a.has("flight") and w.player.pos.distance_squared_to(a.pos)<=RANGE*RANGE
        if not local and not care:continue
        var row={}
        if local:
            row.at=[a.pos.x,a.pos.y,a.yaw]
            if a.wet>.0:row.wet=a.wet
        if a.tame>.0:row.trust=a.tame
        if not a.ally and a.hp<w.fauna[a.kind].health:
            row.health=a.hp
            if a.get("healing",false):row.healing=true
        if row:nearby[a.id]=row
        if nearby.size()>=MAX_NEIGHBORS:break
    if nearby:field.nearby=nearby
    return field

static func restore_neighbors(w,field):
    if not field is Dictionary or not field.get("nearby") is Dictionary:return
    var count=0
    for id in field.nearby:
        count+=1
        if count>MAX_NEIGHBORS:break
        if not id is String or id not in w.actors:continue
        var a=w.actors[id]
        var row=field.nearby[id]
        if not row is Dictionary or not w.live(a) or a.boss or a.role=="raider":continue
        var life=w.fauna[a.kind].health
        a.hp=Design.number(row.get("health"),1.,life,a.hp)
        if row.get("healing") is bool and row.healing and a.hp<life*.64:a.healing=true
        a.tame=Design.number(row.get("trust"),.0,92.,a.tame)
        var at=row.get("at")
        if not at is Array or at.size()!=3 or not at.all(finite):continue
        var pt=Vector2(at[0],at[1])
        if pt.distance_to(w.player.pos)>RANGE+.5 or pt.distance_to(w.CENTER)>Wild.LIMIT+.1:continue
        # Do not move an unrelated family from the far side of the map.
        if a.kind not in w.p.friendships and pt.distance_to(a.pos)>80.:continue
        a.pos=Wild.resolve(pt,.431*a.size,Wild.floor_at(pt)+.16)
        a.yaw=wrapf(at[2],-PI,PI)
        a.y=Wild.floor_at(a.pos)
        a.ground=a.y
        a.swim=Wild.soil(a.pos)<-.248
        a.wet=Design.number(row.get("wet"),.0,1.,1. if a.swim else .0)
        if a.role=="wild" and a.den and a.kind in w.p.friendships and a.home.distance_squared_to(a.pos)>144.:
            a.homebound=true
        elif a.role=="wild" and not a.den and a.home.distance_to(a.pos)>80.:a.home=a.pos
        if a.role in ["wild","young","forager"]:a.goal=a.pos

static func restore_body(w,field,where:Vector2):
    if not field is Dictionary:return
    var b=w.b
    w.contact_call.ready=w.clock+Design.number(field.get("voice"),.0,21.,.0)
    for key in RECHARGE:
        w.cooldown[key]=Design.number(field.get(key),.0,RECHARGE[key],.0)
    w.scanned=Design.number(field.get("scan"),.0,w.sense_duration,.0)
    b.wet=Design.number(field.get("wet"),.0,1.,1. if b.swim else .0)
    b.exhausted=Design.number(field.get("exhausted"),.0,.982,.0)
    if w.instinct_call=="gust":
        b.gust=Design.number(field.get("gust"),.0,clampf(w.cooldown.call-16.,.0,8.),.0)
    var air=field.get("air")
    if not air is Dictionary:return
    for key in ["height","rise","speed","air","jumps"]:
        if not finite(air.get(key)):return
    if air.height<=.001 or air.height>280. or absf(air.rise)>103. or air.rise>24.:return
    if air.speed<.0 or air.speed>36. or air.air<.0 or air.air>1. or air.jumps!=floorf(air.jumps) or air.jumps<1 or air.jumps>3:return
    var at=Wild.resolve(where,.478,Wild.floor_at(where)+air.height+.114)
    if at.distance_squared_to(where)>.04:return
    w.player.pos=at
    b.ground=Wild.floor_at(at)
    b.jump=air.height
    b.y=b.ground+b.jump
    b.swim=Wild.soil(at)<-.249 and b.jump<.133
    b.jumps=int(air.jumps)
    b.vy=air.rise
    b.speed=air.speed
    b.air=air.air
    if not w.has_wings():return
    if w.p.finished and w.p.longestGlide>=80. and air.get("lifted") is bool and air.lifted:b.lifted=true
    if air.get("windborne") is bool and air.windborne:
        b.windborne=true
        w.wind.rolling=Design.number(air.get("bank"),-.557,.557,.0)
        w.wind.climb=Design.number(air.get("pitch"),-.399,.176,.0)
        if air.rise<.0:w.wind.flare=Design.number(air.get("flare"),.0,1.,.0)
        w.wind.chirp=w.clock+Design.number(air.get("beat"),.0,1.473,.0)
        w.sky.restore(w,air.get("flock"))
    if finite(air.get("spent")):
        var column=w.wind.source(at)
        if column and column.id==air.spent:b.spent=column.id
    # The player can hold the glide through the next step. Releasing it
    # ends this attempt when control resumes, just as in uninterrupted play.
    var span=air.get("glide")
    if not finite(span) or span<.0 or span>w.p.distance+.01 or span>w.p.longestGlide+.01:return
    b.glide=true
    b.glide_start=w.p.distance-span
    if air.has("canopy"):w.wind.canopy.restore(w,air.canopy)
