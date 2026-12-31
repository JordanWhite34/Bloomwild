extends "res://tests/moves.gd"
func cost(list:Array)->int:
    return list.reduce(func(sum,id):return sum+int(Wild.book.parts[id].price),0)

func shot(id:String):
    await get_tree().process_frame
    await get_tree().process_frame
    await snap("tech-"+id)

func inspect(id:String)->Rect2:
    for row in hud.hits:
        if row[0]==id:return row[1]
    return Rect2()

func position_lens(at:Vector3,yaw:float,pitch:float,distance:float,fov=39.):
    var cam=view.cam
    cam.frame_point=at
    cam.photo_yaw=yaw
    cam.photo_pitch=pitch
    cam.photo_dist=distance
    panels.photo_mods.photo_fov=fov
    panels.photo_controls=false
    update_photo()

func exercise():
    var quick="--brief" in OS.get_cmdline_user_args()
    stage()
    w.p.stage=3
    w.p.seen=Wild.book.bestiary.keys()
    w.p.friends=1
    w.p.mutations=1
    w.refresh_goals()
    key(KEY_V)
    await get_tree().process_frame
    check("builder",edit and not edit.modal)
    var e=edit
    e.s.stopped=true
    var header=find_ui("open_moves")
    var designs=find_ui("library")
    check("header",header!=null and designs!=null and not header.get_global_rect().intersects(designs.get_global_rect()))
    key(KEY_X)
    check("browser by key",edit.modal=="moves")
    await shot("spit")
    for id in ["pounce","rise","scoop","brace","dance"]:
        await press_ui("move:tab:"+id)
        check("tab "+id,e.moves.browse==id)
        if not quick or id in ["brace","scoop"]:await shot(id)
    await press_ui("move:fit:part_plumes")
    check("auto insert",e.modal=="" and e.w.draft.get("technique")=="dance" and e.w.price==cost(["part_plumes"]) and e.page=="Details")
    check("one undo",e.w.prior.size()==1)
    e.act("undo")
    check("restored",not e.w.is_dirty)
    e.act("redo")
    check("redo",e.w.draft.technique=="dance" and e.w.price==cost(["part_plumes"]))
    await get_tree().process_frame
    await press_ui("open_moves")
    check("best fit",e.modal=="moves" and e.moves.browse=="dance")
    await press_ui("move:tab:spit")
    await press_ui("move:fit:part_bladder")
    check("sac",e.w.draft.technique=="spit" and e.w.price==cost(["part_plumes","part_bladder"]))
    key(KEY_X)
    await get_tree().process_frame
    await press_ui("move:tab:rise")
    await press_ui("move:fit:wings")
    check("mount wings",not e.modal and e.w.draft.form.back=="wings" and e.w.price==cost(["part_plumes","part_bladder","wings"]) and e.w.draft.technique=="rise")
    await shot("wing")
    key(KEY_X)
    await get_tree().process_frame
    await press_ui("move:tab:pounce")
    await press_ui("move:fit:claws")
    check("claws",e.w.price==cost(["part_plumes","part_bladder","wings","claws"]) and e.w.draft.technique=="pounce")
    key(KEY_X)
    await get_tree().process_frame
    await press_ui("move:tab:spit")
    await shot("choice")
    await press_ui("move:pick")
    check("select an old move",e.w.price==cost(["part_plumes","part_bladder","wings","claws"]) and e.w.draft.technique=="spit")
    var dna=w.player.dna
    await press_ui("apply")
    check("bought once",not edit and w.player.dna==dna-cost(["part_plumes","part_bladder","wings","claws"]) and w.special.active=="spit")
    tick(.11)
    await shot("wheel")
    var t=inspect("technique")
    var c=inspect("cycle")
    check("separate call and move",t.has_area() and not t.intersects(inspect("call")))
    check("switch action",c.has_area() and not c.intersects(t) and not c.intersects(inspect("evolve")))
    key(KEY_Z)
    check("next move",w.special.active=="rise")
    tick(.022)
    await get_tree().process_frame
    hit_key(hud,"cycle")
    check("cycle button",w.special.active=="pounce")
    key(KEY_Z)
    key(KEY_Z)
    check("wrap",w.special.active=="spit")
    tick(.46)
    await get_tree().process_frame
    motion(t.get_center()*hud.unit)
    await shot("tip")
    motion(Vector2(30,328))
    clear_area()
    var enemy=animal(Vector2(0,-10.1),"brist")
    w.battle=.0
    view.move(.01,true)
    key(KEY_X)
    for i in 5:tick(.077)
    check("projectile in flight",not w.special.projectile.is_empty())
    await shot("hunt")
    key(KEY_P)
    var pos0=w.special.projectile.get("pos",Vector3.ZERO)
    position_lens(Wild.point(Vector2(0,-4.59),1.16),-1.14,.143,8.3,44.)
    tick(.31)
    await shot("stream")
    check("photo pause",w.special.projectile.get("pos")==pos0)
    key(KEY_ESCAPE)
    for i in 7:tick(.044)
    await shot("toxin")
    check("poisoned",enemy.venom>0.)
    clear_area()
    key(KEY_Z)
    check("flight active",w.special.active=="rise")
    tick(.128)
    await get_tree().process_frame
    hit_key(hud,"technique")
    for i in 4:tick(.094,Vector2.UP,false,true)
    check("launch button",w.b.jump>2. and view.actors.hero.spread>.82)
    if not quick:
        await shot("leaping")
        key(KEY_P)
        position_lens(view.actors.hero.position+Vector3.UP*1.24,-2.72,.211,6.8,38.)
        await shot("wings")
        key(KEY_ESCAPE)
    clear_area()
    key(KEY_Z)
    key(KEY_Z)
    check("display active",w.special.active=="dance")
    var friend=animal(Vector2(-.0,-5.4),"mippit")
    w.events.clear()
    w.player.yaw=PI
    tick(.1)
    key(KEY_X)
    for i in 6:tick(.112)
    check("display",view.actors.hero.display_amt>.52 and friend.mode=="curious")
    if not quick:
        key(KEY_P)
        position_lens(Wild.point(Vector2(0,-1.67),1.38),-1.44,.207,7.1,38.)
        await shot("court")
        key(KEY_ESCAPE)
    await get_tree().process_frame

func flight():
    await entered_world
    manual_mode=true
    await exercise()
    await shutdown_test()

