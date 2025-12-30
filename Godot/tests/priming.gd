extends "res://tests/rest_stops.gd"

const TIDE=preload("res://world/pelagic.gd")

func bench(column):
    var times=[]
    var builders=[]
    var stages=[]
    var steps=0
    var rounds=0
    var before=Time.get_ticks_usec()
    while steps<240:
        var step=column.progress
        var ready=column.loaded
        if ready and column.reef and column.garden_primed:break
        if ready and not column.reef:break
        var starter=Time.get_ticks_usec()
        column.tick(.016,false)
        var sample=(Time.get_ticks_usec()-starter)*.001
        if column.progress!=step:times.append(Vector2(step,sample))
        elif ready:
            builders.append(sample)
            if sample>=2.25:stages.append(Vector2(builders.size(),sample))
        steps+=1
        if not ready and column.frames_thread and column.frames_thread.is_alive():
            rounds+=1
            if steps>12:await get_tree().process_frame
        elif steps%8==0:await get_tree().process_frame
    var total=(Time.get_ticks_usec()-before)*.001
    if stages:print("Reef loading steps above 2.25 ms ",stages)
    var peak=builders.max() if builders else .0
    print("Cold water ",times," reef stages ",builders.size()," steps ",steps," peak ",peak," ms wall ",total," waiting ",rounds)
    check("surface prepared",column.loaded and (not column.reef or column.garden_primed) and not column.hot and not column.visible)
    check("whole light atlas",not column.frames_thread and column.caustic_map.get_layers()==column.SPAN and column.caustic_map.has_mipmaps())
    check("two nursery levels",column.suncup.models.size()==2 and column.suncup.models[0].mesh.get_faces().size()/3==74928 and column.suncup.models[1].mesh.get_faces().size()/3==15408)

func flight():
    await entered_world
    manual_mode=true
    w.started=true
    check("no ocean resources at home",not view.water_column)
    for i in 3:
        var column=TIDE.new()
        view.add_child(column)
        column.setup(view)
        for j in i:column.prepare()
        column.free()
        check("close at approach "+str(i),not w.dive.contact.is_valid())
    var p=w.dive.SITES.wall[1]
    w.settle(p)
    w.b.safe=90.
    w.update(.04)
    view.move(.04,true)
    check("only when swimming",view.water_column and w.b.swim and not w.dive.active)
    var c=view.water_column
    if not c:await shutdown_test();return
    await bench(c)
    var input_start=Time.get_ticks_usec()
    w.act("dive")
    var active_start=Time.get_ticks_usec()
    c.tick(.018,false)
    print("First active water tick ",(Time.get_ticks_usec()-active_start)*.001," ms after ",(active_start-input_start)*.001," ms input")
    for i in 34:w.update(.053)
    view.move(.031,true)
    var sea=c.suncup
    check("land quiescent",view.actors.below and view.actors.visible_animals.is_empty() and not view.garden.visible and not view.ground.visible)
    check("drawn shelter",sea.is_visible_in_tree() and sea.last=="wall" and sea.models[0].visible and not sea.models[1].visible)
    check("on sand",absf(sea.position.y-Wild.soil(p))<.214 and Wild.pos(sea.position).distance_to(p)<.112)
    var eye=Vector3(p.x,-1.,p.y+21.8)
    sea.tick(w.dive,.02,eye,43.,.4,false)
    check("distant shelter",not sea.models[0].visible and sea.models[1].visible)
    for t in [0.,.1,.5,1.,2.]:
        sea.tick(w.dive,.08,eye,43.+t,.4,false)
    check("live surface",sea.material.get_shader_parameter("current")==1. and sea.material.get_shader_parameter("clock")==45.)
    w.dive.groups[0].secure(w,w.dive)
    var row=panels.reef_point("wall")
    check("partial marker",row.type.contains("1 of 2") and w.dive.progress_at(w,"wall")==1 and not w.p.reefs)
    for j in 100:sea.tick(w.dive,.057,eye,51.,.3,false)
    check("half open",absf(sea.open-.5)<.001 and w.dive.arrived>.0)
    w.dive.groups[1].secure(w,w.dive)
    check("reunited",w.dive.progress_at(w,"wall")==2 and not w.p.reef_young and panels.reef_point("wall").icon=="check")
    for j in 100:sea.tick(w.dive,.057,eye,55.,.3,true)
    check("open",sea.open>.99 and sea.material.get_shader_parameter("current")<.3)
    w.act("jump")
    for j in 48:w.update(.057)
    view.move(.033,true)
    check("land resumes",not view.actors.below and view.garden.visible)
    check("backs out cleanly",not c.hot and not c.visible and c.loaded and view.ground.visible and (not c.reef or not c.reef.active))
    await shutdown_test()

