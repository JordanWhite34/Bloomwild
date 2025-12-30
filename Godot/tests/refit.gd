extends "res://tests/sockets.gd"

func settle():
    for frame in 3:await get_tree().process_frame
    # Release queues a full-detail mesh. Three UI frames may still show
    # the previous edit, especially while a foot is being re-fitted.
    if e.s.adjusting() or e.s.pending or e.s.actor.sculpt.lod!=0:
        e.s.resolve_surface()
        await get_tree().process_frame
    assert(e.s.actor.sculpt.lod==0 and not e.s.adjusting())

func control(id:String)->Control:
    for c in e.find_children("*","Control",true,false):
        if c.get_meta("action_id","")==id and c.is_visible_in_tree():return c
    return null

func round_trip(model:Dictionary)->Dictionary:
    return Design.clean(JSON.parse_string(JSON.stringify(model)))

func _ready():
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Refit","owned":Wild.book.defaultParts,"dna":250},6,"Details")
    e.s.stopped=true
    await settle()
    var animal=e.s.actor
    e.bar.scroll_vertical=226
    await settle()
    var shop_scroll=e.bar.scroll_vertical
    assert(shop_scroll>0)
    e.act("detail:eyes")
    await settle()
    var initial=animal.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
    assert(control("tone:iris").get_meta("active"))
    assert(control("tone:iris").get_global_rect().end.x<=control("color:detail").global_position.x)
    e.act("tone:belly")
    await settle()
    assert(initial!=animal.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR])
    assert(Design.part_color(e.w.draft,e.w.selected)==e.w.draft.form.belly)
    var saved=round_trip(e.w.draft)
    assert(Design.tone_of(saved.decorations[0])=="belly")
    e.act("tone:iris")
    await settle()
    assert(initial==animal.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR])
    for key in ["eyes","stalk"]:
        var old=Design.ornament(key,true,0)
        old.tone="coat"
        saved.decorations=[old]
        var restored=round_trip(saved)
        assert(Design.part_color(restored,restored.decorations[0])==restored.iris)
        old.tint="#876541"
        restored=round_trip(saved)
        assert(Design.part_color(restored,restored.decorations[0])==old.tint)
    e.act("part_page:Shop")
    await settle()
    assert(e.bar.scroll_vertical==shop_scroll)
    e.act("detail:stalk")
    e.act("tone:coat")
    e.act("remove")
    assert(e.w.picked==0)
    e.act("undo")
    assert(e.w.picked==1 and Design.tone_of(e.w.selected)=="coat")
    e.act("redo")
    e.act("remove")
    assert(e.w.selected.is_empty())
    e.act("undo")
    assert(e.part_page=="Edit" and e.w.selected.type=="eyes")
    e.act("reset")
    e.act("detail:eyes")
    e.act("undo")
    e.act("redo")
    assert(e.w.picked==0 and e.w.selected.type=="eyes")
    e.act("reset")
    e.s.show_angle("Paws")
    await settle()
    surface_hit(["pads"])
    assert(achieved.has("pads"))
    e.place_detail("spikes",achieved.pads)
    e.w.start()
    e.change_held("d_size",1.6)
    e.end_edit()
    await settle()
    var mount=animal.r.mounts[0][0].origin
    e.act("part_reset")
    await settle()
    assert(e.w.selected.zone==achieved.pads.zone and e.w.selected.site.surface=="pads")
    assert(e.w.selected.size==1. and animal.r.mounts[0][0].origin.distance_to(mount)<.001)
    e.act("undo")
    assert(is_equal_approx(e.w.selected.size,1.6))
    e.act("reset")
    e.act("page:Anatomy")
    e.act("group:Limbs")
    e.act("gait:lumber")
    assert(e.s.action=="Walk" and control("action:Walk").get_meta("active"))
    e.act("pair:0")
    e.act("mode:off")
    e.act("page:Parts")
    e.act("detail:web")
    assert(e.w.selected.zone=="foot2")
    assert(round_trip(e.w.draft).decorations[0].zone=="foot2")
    e.act("page:Anatomy")
    e.act("pair:1")
    e.act("mode:off")
    e.act("page:Parts")
    e.act("detail:talon")
    assert(e.w.selected.zone=="body")
    assert(round_trip(e.w.draft).decorations[1].zone=="body")
    e.act("page:Paint")
    e.act("paintmode:Brush")
    assert("Pinch or wheel to zoom" in e.tips.text)
    assert(e.Kit.FONT.get_string_size(e.tips.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<e.tips.size.x)
    print("Refit passed: pigment links, shop scroll, selection, paw sockets, gait and camera hints")
    get_tree().quit()
