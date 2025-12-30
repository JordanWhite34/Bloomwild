extends "res://tests/pilot.gd"

const FPS=60.
func study_file(breakup):
    var triangles=0
    var valid=true
    var high=.0
    var width=.0
    var orientations=[]
    var rest_error=.0
    for take in breakup.data:
        for k in take.pieces:
            var geom=k.mesh.surface_get_arrays(0)
            var v=geom[Mesh.ARRAY_VERTEX]
            var s=geom[Mesh.ARRAY_TEX_UV]
            var t=geom[Mesh.ARRAY_TEX_UV2]
            triangles+=v.size()/3
            var axis=Basis(breakup.rotation(k.rotation[0]))
            for i in v.size():
                var p=k.center[0]+axis*v[i]-Vector3.UP*breakup.start_height
                var birth=Vector3(s[i].x,s[i].y,t[i].x)
                rest_error=maxf(rest_error,p.distance_to(birth))
            var spin=.0
            for i in breakup.ticks:
                valid=valid and k.center[i].is_finite() and k.rotation[i].is_finite()
                high=maxf(high,k.center[i].y)
                width=maxf(width,Wild.pos(k.center[i]).length())
                if i>0:spin+=1.-k.rotation[i].dot(k.rotation[i-1])
            orientations.append(spin)
        check("audible bounce follows first impact",take.echo>=5 and take.echo<36 and take.source<16)
    print("Chert ",triangles," faces, peak ",high," radius ",width," rest error ",rest_error," m")
    check("no disconnected strata",rest_error<.0003)
    check("three fractures all settle in target",valid and breakup.data.size()==3 and high>1. and width>2. and width<4. and triangles==18472)
    check("rotation from contacts",orientations.max()>.074)

func source(wet):
    var best=INF
    var chosen=Vector2.ZERO
    var e=w.epic
    var q=e.BANK+Vector2(-8.5,1.3) if not wet else Vector2(-19.,15.)
    for x in range(-34,36):
        for y in range(-33,37):
            var p=q+Vector2(x,y)*.34
            var level=Wild.soil(p)
            var liquid=view.crossing.surge.shoreline(p)
            var cliff=absf(level-Wild.soil(p+Vector2(.6,.4)))
            if wet and (level>liquid-.129 or level<liquid-.971):continue
            if not wet and (level<liquid+.23 or cliff>.071):continue
            if not wet and w.animals.any(func(a):return p.distance_squared_to(a.pos)<9.):continue
            var d=q.distance_to(p)+cliff*5.
            if d<best:
                best=d
                chosen=p
    return chosen

func pose(target):
    var e=w.epic
    e.active=true
    e.present=true
    e.known=true
    e.body=e.FORD
    e.yaw=Wild.aim(target-e.body)
    e.stride=.316
    e.weight=.0
    e.hp=e.max_hp
    e.low=false
    e.cycle=1
    e.injured=.0
    e.counter=.0
    e.anatomy.sync(w,e)
    w.settle(target+Vector2(5.4,.0))
    w.player.health=w.health_max
    w.player.stamina=100.
    w.b.safe=.0
    w.b.immunity=.0
    w.b.stun=.0
    w.cooldown.dash=.0
    w.camera_pitch=.0
    w.camera_yaw=PI-.13
    w.camera_zoom=1.
    w.player.yaw=e.yaw+PI
    e.begin("sweep")
    e.threat=target
    view.move(.02,true)
    hud.tick(.02)

func closeup(label,target:Vector2):
    if not visual:return
    var at=Wild.point(target)
    at.y=maxf(at.y,view.crossing.surge.shoreline(target))
    view.cam.fov=40.
    view.cam.look_at_from_position(at+Vector3(2.19,2.641,-4.61),at+Vector3(.0,.411,.0))
    hud.no_labels=true
    await snap(label)
    hud.no_labels=false

func attempt(type:int):
    var e=w.epic
    var cross=view.crossing
    var target=source(type==2)
    print("Throw ",type," ",target," soil ",Wild.soil(target)," water ",cross.surge.shoreline(target))
    pose(target)
    var debris=cross.debris
    if type==0:study_file(debris)
    var old=debris.made
    var cues=debris.cues
    var hp=w.player.health
    var step=1./FPS
    var pause_valid=true
    var travel_limit=.0
    for i in 82:
        w.update(step)
        handle_events()
        hud.tick(step)
        if visual and i in [22,34,41,49,63,78]:
            view.move(step)
            hud.tick(step)
        else:cross.step(step)
        if i==22:
            check("single stone flying",cross.stone.visible and debris.made==old)
            if visual and type==0:await snap("cast")
        if i==34:
            check("impact parts the grass",view.ground.reed.get_shader_parameter("talus").w>.5)
            check("stone opens once",debris.made==old+1 and not cross.stone.visible and debris.selected==type)
            if debris.active:
                var piece=debris.active.back().pieces[0]
                var prior=piece.transform
                for _n in 6:cross.step(.0)
                pause_valid=prior==piece.transform
        if i in [34,41,63,78] and type!=1:
            if i==41:
                view.cam.move(w,view.actors.hero,.016,true)
                if visual:await snap("impact-"+str(type))
            if type==0 or i in [34,63]:await closeup("break-"+str(type)+"-"+str(i),target)
        for batch in debris.active:
            if not batch.group.visible:continue
            for stone in batch.pieces:
                travel_limit=maxf(travel_limit,Wild.pos(stone.position).length())
    check("frozen during photo mode",pause_valid)
    check("single secondary rattle",cues+1==debris.cues)
    check("clear dodge never tints the screen red",hud.hit_alpha==.0)
    check("rubble stays inside strike and deals no extra damage",hp==w.player.health and travel_limit<e.STONE_RADIUS)
    check("one impact per throw",debris.made==old+1)
    cross.step(7.9)
    check("contact retires",not debris.active.any(func(row):return row.group.visible))
    check("grass recovers",view.ground.reed.get_shader_parameter("talus").w==.0)
    e.begin("rest")
    cross.step(.04)

func flight():
    await entered_world
    manual_mode=true
    w.p.level=2
    w.p.stage=1
    w.started=true
    w.refresh_stats()
    w.refresh_goals()
    for kind in 3:await attempt(kind)
    check("batch is reused",view.crossing.debris.active.size()==1)
    Wild.settings.reduce_motion=true
    pose(w.epic.BANK)
    w.epic.hit=true
    view.crossing.step(.57)
    check("reduced motion keeps damage cue only",not view.crossing.debris.active[0].group.visible and view.crossing.debris.made==3)
    Wild.settings.reduce_motion=false
    w.damage(17.,"colossus",w.epic.FORD)
    handle_events()
    check("direct impact flashes",hud.hit_alpha>.0)
    await shutdown_test()

