extends "res://tests/editor.gd"
const Samples=preload("res://tests/studies_catalog.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Plate=preload("res://ui/specimen.gd")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if graphics and not "--row-only" in OS.get_cmdline_user_args():
        print("Preparing plates")
        var card=Plate.new()
        add_child(card)
        card.setup()
        card.size=Vector2i(478,373)
        card.headroom=.3
        var data=Sculpt.new().run(Samples.shoal(),0)
        for opt in [[true,-1.087,.115,"diver"],[true,-1.34,.08,"diver-side"],[false,-1.18,.069,"diver-body"]]:
            print("Preparing ",opt[3])
            card.show_model(data,opt[0],opt[1],opt[2])
            for _frame in 2:
                card.render_target_update_mode=SubViewport.UPDATE_ONCE
                await get_tree().process_frame
                await RenderingServer.frame_post_draw
            var saved=card.get_texture().get_image().save_webp(Wild.captures+opt[3]+".webp",true,.969)
            if saved!=OK:push_error("Plate "+opt[3])
        card.queue_free()
    e=Editor.new()
    add_child(e)
    e.setup({"name":"Veyr","model":Samples.plain(),"dna":30,"owned":Wild.book.defaultParts},4,"Details")
    var s=e.s
    s.stopped=true
    s.show_angle("Whole")
    e.mirror=true
    e.place_detail("horns",Samples.ANCHOR.duplicate(true))
    s.resolve_surface()
    e.act("repeat_part")
    var tool=e.rows
    e.act("row:Spine")
    for param in Samples.ROW:tool.sliders[param].value=Samples.ROW[param]
    print("Fit ",tool.plan.root)
    var frozen=Samples.Origin.Design.clean(tool.plan.draft)
    var mantle=Samples.mantle()
    if not mantle or JSON.stringify(mantle)!=JSON.stringify(frozen):
        print("DIFFERING ",frozen.keys().filter(func(k):return JSON.stringify(mantle.get(k))!=JSON.stringify(frozen[k])))
        if mantle:
            for i in mini(frozen.decorations.size(),mantle.decorations.size()):
                var l=frozen.decorations[i]
                var r=mantle.decorations[i]
                if JSON.stringify(l)!=JSON.stringify(r):
                    for k in l:
                        if JSON.stringify(l[k])!=JSON.stringify(r.get(k)):print(i," · ",k," ",l[k]," vs ",r.get(k))
                    break
        push_error("Mantle study and editor result differ")
        print("First ",frozen.decorations[0])
        if mantle:print("Offline ",mantle.decorations[0])
        get_tree().quit(1)
        return
    s.yaw=-1.16
    s.pitch=.218
    s.resolve_surface()
    await capture("spine-row")
    e.act("row:before")
    await capture("original")
    e.act("row:preview")
    e.act("row:guides")
    s.yaw=-1.93
    s.pitch=.316
    s.resolve_surface()
    await capture("mantle")
    get_tree().quit()

