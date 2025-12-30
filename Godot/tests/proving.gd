extends "res://tests/pilot.gd"

func state()->Dictionary:
    var data=Archive.pack(w).duplicate(true)
    data.erase("date")
    return data

func updrafts(sim):
    check("mapped springs",sim.thermals.size()==Wild.Continent.LIFTS.size())
    for spring in sim.thermals:
        var p:Vector2=spring.pos
        var cell=Vector2i(floori(p.x/Wild.TREE_CELL),floori(p.y/Wild.TREE_CELL))
        var margin=INF
        for x in range(-1,2):
            for z in range(-1,2):
                for row in Wild.tree_cells.get(cell+Vector2i(x,z),[]):
                    var radius=maxf(row.radius,minf(22.,row.height*.305))
                    margin=minf(margin,p.distance_to(Wild.at(row))-radius)
        check(spring.id+" dry ground",Wild.soil(p)>.0)
        check(spring.id+" open sky %.2f"%margin,margin>=3.)
        check(spring.id+" clear approach",p.distance_to(Wild.resolve(p,.57,Wild.floor_at(p)+.2))<.01)
        sim.settle(p)
        sim.interact(spring)
        check(spring.id+" takes off",sim.b.vy>10. and sim.b.jump>.05)

func flight():
    await entered_world
    manual_mode=true
    tick(.04)
    var baseline=state()
    var wildlife=w.animals.duplicate(true)
    var hero=view.actors.hero
    enter_editor()
    var editor=edit
    await get_tree().process_frame
    var original=edit.w.draft.duplicate(true)
    check("test available",editor.testable)
    edit.w.start()
    edit.w.adjust("sensorCurl",.747)
    edit.changed()
    var next=edit.w.draft.duplicate(true)
    check("edited",original!=next)
    var price=edit.w.price
    await snap("prove-edit")
    key(KEY_T)
    if not proving:
        check("launched",false)
        await shutdown_test()
        return
    check("launched",proving.sim!=w and not edit.visible and not get_viewport().disable_3d)
    check("fresh body",proving.actors.hero!=hero and proving.actors.hero.body.mesh==edit.s.actor.body.mesh and proving.actors.field_source=="studio")
    check("isolated",proving.sim.player.model==next and not is_same(proving.sim.player.model,edit.w.draft))
    check("world connection",proving.lens.current and not view.actors.visible and not view.cam.current and proving.signs.visible)
    tick(.04)
    await snap("prove-bank")
    var family=proving.relatives
    check("solo first",not family.active)
    var close_zoom=proving.sim.camera_zoom
    var close_pitch=proving.sim.camera_pitch
    key(KEY_H)
    family.flush()
    check("make room for group",proving.sim.camera_zoom>1.35 and proving.sim.camera_pitch>0.)
    tick(.033)
    check("preview family",family.ready_count==3 and family.built==2 and family.visible)
    var copies=proving.sim.animals.size()
    check("no residents added",copies==w.animals.size())
    check("relatives from draft",family.actors[2].body.mesh==proving.actors.hero.body.mesh and family.actors[1].g==family.recipe_for(1) and family.actors[0].g==family.recipe_for(0))
    check("same before work",state()==baseline and w.animals==wildlife)
    key(KEY_2)
    check("summoned",family.joins==1)
    for i in 22:tick(.032)
    check("call response",family.actors[0].call_amt>.23)
    await snap("prove-pack")
    key(KEY_H)
    check("restore shoulder camera",is_equal_approx(proving.sim.camera_zoom,close_zoom) and is_equal_approx(proving.sim.camera_pitch,close_pitch))
    key(KEY_H)
    var tracks=[]
    for d in family.data:tracks.append(d.pos)
    for i in 58:tick(.033,Vector2.UP,true,false)
    for i in 3:
        var a=family.data[i]
        check("family moves "+str(i),a.pos.distance_to(tracks[i])>.82 and absf(a.ground-Wild.floor_at(a.pos))<.0001)
    await snap("prove-pack-run")
    proving.travel(1)
    check("travel together",family.data.all(func(a):return a.pos.distance_to(proving.sim.player.pos)<10.))
    await snap("prove-pack-ford")
    proving.travel(0)
    key(KEY_H)
    check("toggle off",not family.visible and not family.active)
    key(KEY_H)
    tick(.033)
    check("reuse adults",family.built==2 and family.actors.all(func(a):return a.visible))
    key(KEY_H)
    var start=proving.sim.player.pos
    for i in 24:tick(.033,Vector2.UP,i>10,false)
    check("walked",start.distance_to(proving.sim.player.pos)>1.)
    key(KEY_SPACE)
    for i in 6:tick(.033,Vector2.UP,true,true)
    check("jump",proving.sim.b.jump>0.)
    key(KEY_R)
    check("reset",proving.sim.player.pos==start and proving.sim.b.jump<=0.)
    for i in [KEY_1,KEY_2,KEY_F,KEY_3,KEY_Z,KEY_X]:key(i)
    check("bite call feed",proving.sim.b.bite>0. and proving.sim.b.sing>0. and proving.sim.b.eat>0.)
    for i in 10:tick(.025)
    key(KEY_TAB)
    check("hide",not proving.chrome.visible)
    key(KEY_TAB)
    check("show",proving.chrome.visible)
    for i in range(1,4):
        proving.travel(i)
        check("location "+str(i),proving.place==i and proving.sim.b.y==Wild.floor_at(proving.sim.player.pos))
        for j in 7:tick(.032)
        if i==1:await snap("prove-ford")
        if i==2:
            await snap("prove-lift")
            key(KEY_E)
            tick(.033)
            check("updraft",proving.sim.b.vy>10.)
            for j in 11:tick(.022,Vector2.UP,true,true)
            check("ascending",proving.sim.b.jump>2. and not proving.lift())
    check("stood here",proving.sim.player.pos.distance_to(w.player.pos)<.2)
    updrafts(proving.sim)
    key(KEY_ESCAPE)
    await get_tree().process_frame
    check("back",not proving and edit==editor and edit.visible and edit.is_processing())
    check("value",edit.w.draft==next and edit.w.price==price and edit.w.is_dirty)
    check("restored",view.actors.hero==hero and view.actors.visible and view.cam.current and get_viewport().disable_3d)
    var result=state()
    for k in baseline:
        if baseline[k]!=result.get(k):print("different ",k)
    check("true world frozen",result==baseline and w.animals==wildlife)
    edit.act("undo")
    check("undo",edit.w.draft==original)
    edit.act("redo")
    check("redo",edit.w.draft==next)
    await snap("prove-return")
    edit.act("test_field")
    tick(.033,Vector2.LEFT,true)
    check("back again",proving and proving.actors.field_source=="studio")
    proving.exit_field()
    await get_tree().process_frame
    check("repeat safely",not proving and edit.w.draft==next and state()==baseline)
    edit.act("page:Traits")
    edit.act("slot:back")
    edit.act("part:wings")
    check("preview locked part",edit.w.draft.form.back=="wings" and not edit.w.restriction.is_empty())
    var with_wings=edit.w.draft.duplicate(true)
    var spending=edit.w.price
    edit.act("test_field")
    proving.travel(2)
    tick(.017)
    check("wings ready",proving.sim.has_wings() and proving.sim.special.active=="rise")
    key(KEY_E)
    for j in 39:tick(.033,Vector2.UP,true,true)
    check("wings open",proving.sim.b.glide and proving.actors.hero.spread>.91)
    check("went downhill",proving.sim.b.jump>4.)
    key(KEY_TAB)
    await snap("prove-glide")
    key(KEY_TAB)
    key(KEY_R)
    key(KEY_H)
    var flight_team=proving.relatives
    flight_team.flush()
    key(KEY_E)
    for j in 47:tick(.033,Vector2.UP,true,true)
    check("wing measurements",is_instance_valid(edit.lift_label) and "descent" in edit.lift_label.text)
    var flying=0
    for i in 3:
        var d=flight_team.data[i]
        var body=flight_team.actors[i]
        if i==2:check("no aerial hatchlings",not d.has("flight") and not body.glide)
        elif d.has("flight"):
            flying+=1
            check("draft relative in flight",d.y>d.ground+.16 and body.spread>.6 and not body.swimming)
    print("Preview soaring ",flying," fit ",flight_team.data[0].aero," / ",flight_team.data[1].aero)
    check("winged relatives follow rider",flying>0)
    key(KEY_TAB)
    await snap("prove-flight")
    key(KEY_R)
    check("no loose wings",flight_team.data.all(func(d):return not d.has("flight")))
    key(KEY_T)
    check("locked again",edit.w.draft==with_wings and not edit.w.restriction.is_empty() and edit.w.price==spending and w.player.dna==baseline.player.dna)
    check("no preview unlocks",Archive.pack(w).player.owned==baseline.player.owned)
    edit.act("undo")
    check("wing undo",edit.w.draft==next)
    exit_editor(false,{},"")
    tick(.033)
    check("discard",not edit and view.actors.hero==hero and not get_viewport().disable_3d and w.player.dna==baseline.player.dna)
    await shutdown_test()

