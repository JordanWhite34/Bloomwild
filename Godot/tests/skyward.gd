extends "res://tests/rest_stops.gd"
const TICK=1./30.
const Summit=4

func equip(s):
    s.p.stage=5
    s.p.level=6
    s.p.blooms=["tide","grove","ember","star"]
    if "wings" not in s.player.owned:s.player.owned.append("wings")
    s.player.model.form.back="wings"
    s.player.food=94.
    s.p.seen=Wild.book.species.duplicate()
    s.p.zones=Wild.regions.duplicate()
    s.started=true
    s.refresh_stats()
    s.refresh_goals()
    s.waypoint={}
    s.events.clear()

func places():
    var s=Archive.World.new()
    equip(s)
    var fault=0
    var alt=.0
    var max_error=.0
    var sights=0
    var failures=[]
    var customs={}
    var no_bird=[]
    var wrong=0
    for id in s.thermals.size():
        var source=s.thermals[id]
        var site=s.wind.source(source.pos)
        var group=s.sky.flock(s,site)
        if group.size()<2:no_bird.append(id)
        for member in group:
            customs[member.kind+str(member.build)]=true
            for k in 45:
                s.sky.circle(member,site,k*.4)
                if member.y<Wild.floor_at(member.pos)+2. or not member.pos.is_finite():wrong+=1
            sights+=1
        for fps in [24,60,90]:
            s.settle(source.pos)
            s.auto_walk=Vector2.ZERO
            s.jump_held=true
            s.interact(source)
            var high=.0
            for _j in 7*fps:
                s.move(1./fps)
                high=maxf(high,s.b.y)
            max_error=maxf(max_error,absf(high-site.top))
            alt=maxf(alt,high)
            if absf(high-site.top)>.3 or not s.b.glide or s.b.vy>=.0:
                fault+=1
                failures.append([source.id,fps,high,site.top,s.b.vy])
            s.jump_held=false
            for _j in 4*fps:s.move(1./fps)
            if s.b.glide or s.b.jump>0. or s.b.has("spent") or s.b.has("windborne"):fault+=1
    print("Column survey ",s.thermals.size()," sites, ",sights," birds, ",customs," top ",snappedf(alt,.1)," error ",snappedf(max_error,.001)," failed ",failures.slice(0,2)," empty ",no_bird)
    check("height and landing at 24/60/90 Hz",not fault)
    check("scouted with flying families",not no_bird and not wrong and customs.size()==6)
    var here=s.thermals[Summit]
    s.settle(here.pos)
    s.battle=6.31
    s.act("jump")
    s.jump_held=true
    for _k in 40:s.move(TICK)
    check("no lift in combat",not s.b.has("windborne") and s.b.jump<3.)
    s.settle(here.pos)
    s.battle=.0
    s.player.model.form.back="smooth"
    s.refresh_stats()
    s.interact(here)
    var peak=.0
    for _k in 55:
        s.move(TICK)
        peak=maxf(peak,s.b.jump)
    check("standing launch works without wings",peak>4. and peak<6. and not s.b.has("windborne"))
    var g=s.stock.member("zephyr",0).duplicate(true)
    g.form.back="smooth"
    g.decorations=[]
    check("flightless redesign",s.stock.assign(s,"zephyr",g))
    check("sky changes with anatomy",not s.sky.flock(s,s.wind.source(here.pos)))

func flight():
    await entered_world
    manual_mode=true
    if not visual:places()
    equip(w)
    var site=w.thermals[Summit]
    w.settle(site.pos)
    w.player.yaw=.0
    w.camera_yaw=PI
    w.camera_pitch=.021
    w.camera_zoom=1.14
    w.day=.428
    w.context()
    view.actors.grow(w)
    view.actors.streaming=false
    view.move(.04,true)
    for _i in 17:tick(.061)
    await photo("updraft")
    check("updraft action",w.near.get("tag")=="spring")
    key(KEY_E)
    check("rising",w.b.vy>8.)
    for i in 21:tick(.061,Vector2.ZERO,false,true)
    await photo("rising")
    check("glide climbs",w.b.glide and w.b.jump>10. and w.b.vy>6.)
    var copy=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check("rising save",copy.b.glide and copy.b.has("windborne") and absf(copy.b.jump-w.b.jump)<.1)
    var freeze=copy.b.jump
    copy.update(.08)
    check("hover before first input",is_equal_approx(freeze,copy.b.jump))
    copy.update(.08,Vector2.ZERO,false,true)
    check("resume on spread",copy.started and copy.b.jump>freeze and copy.b.glide)
    var before=w.p.distance
    for i in 42:tick(.06,Vector2.ZERO,false,true)
    check("heard from summit",not w.sky.reachable(w).is_empty())
    check("circling",view.skyflocks.airborne.size()>=2)
    await photo("kettle")
    key(KEY_Y)
    check("flock accepts hail",w.sky.company.size()==2)
    if not w.sky.company:
        await shutdown_test()
        return
    copy=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check("pending answer saved",copy.sky.answering and copy.sky.company.size()==2)
    for i in 36:copy.update(.08,Vector2.ZERO,false,true)
    check("pending answer arrives",not copy.sky.answering and copy.sky.company.size()==2 and copy.sky.company[0].has("vocal"))
    var replied=false
    var encountered=false
    var closest=INF
    for j in 173:
        tick(.061,Vector2.UP if j>9 else Vector2.ZERO,true,true)
        if w.sky.company.size()==2:
            if w.sky.company[0].has("vocal"):replied=true
            for bird in w.sky.company:
                var dx=w.player.pos.distance_to(bird.pos)
                var d=Vector2(dx,w.b.y-bird.y).length()
                closest=minf(closest,d)
                if d<12.:encountered=true
        if j==85 and not visual:check_save()
        if j in [19,46,75,125,161]:
            print("Flight ",j," altitude ",w.b.jump," v ",w.b.vy," dist ",w.p.distance-before," friends ",w.sky.company.size()," visible ",view.skyflocks.airborne.size())
            await photo("soar-"+str(j))
    check("companion answer",replied)
    check("glides alongside",encountered)
    print("Closest approach ",closest)
    check("glide record",w.p.longestGlide>=80.)
    var held=w.b.jump
    for j in 12:tick(.068,Vector2.UP,false,false)
    check("release to descend",w.b.jump<held-3. and not w.b.glide)
    var impact_velocity=.0
    var flare=.0
    var extension=.0
    for _j in 78:
        if w.b.jump>.0:impact_velocity=w.b.vy
        flare=maxf(flare,w.wind.flare)
        extension=maxf(extension,view.actors.hero.braking*view.actors.hero.spread)
        tick(.07)
    check("automatic flare",flare>.98 and extension>.72 and impact_velocity> -8.)
    check("fold on ground",w.wind.recoil==.0 and not w.wind.flare and not view.actors.hero.spread)
    check("landed",not w.b.has("windborne") and w.b.jump<=.001 and not w.b.glide)
    for _j in 140:w.update(.06)
    tick(.04)
    check("escorts depart",not w.sky.company)
    await photo("landing")
    await shutdown_test()


func check_save():
    var record=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    var loaded=Archive.unpack(record)
    var s=loaded.sky
    check("companions restored after crossing",s.company.size()==2 and not s.answering)
    if s.company.size()!=2:return
    for i in 2:
        var a=s.company[i]
        var prior=w.sky.company[i]
        check("same visitor %d"%i,a.id==prior.id and a.kind==prior.kind and a.rev==prior.rev and a.build==prior.build)
        check("same wingbeat %d"%i,a.pos.distance_to(prior.pos)<.001 and absf(a.y-prior.y)<.001 and absf(angle_difference(a.flight.phase,prior.flight.phase))<.001 and absf(a.flight.speed-prior.flight.speed)<.001)
    loaded.update(.04,Vector2.UP,true,true)
    check("voice stays quiet",s.company.size()==2 and not s.company[0].has("vocal"))
    var flock=record.field.air.flock
    for corrupt in [{"pair":[]},{"site":21.83},{"pair":[flock.pair[0],flock.pair[0]]},{"site":-2},{"site":"no"},{"pair":[null,{}]},{"elapsed":217}]:
        var invalid=flock.duplicate(true)
        invalid.merge(corrupt,true)
        s.restore(loaded,invalid)
        check("invalid flock "+str(corrupt.keys()),s.company.is_empty())
    flock.pair[1].pos=[1.e28,.12,.2]
    s.restore(loaded,flock)
    check("reject distant visitor",s.company.is_empty() and loaded.b.jump>.0)

