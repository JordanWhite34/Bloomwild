extends Control
const Editor=preload("res://ui/editor.gd")
var e:Editor
var graphics=false
func capture(tag:String):
    for j in 3:await get_tree().process_frame
    if e.s.adjusting() and not e.s.dragging:
        e.s.resolve_surface()
        await get_tree().process_frame
    if graphics:
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(Wild.captures+"editor-"+tag+".png")
    print("Shot ",tag,"  ",e.s.size,"  ",e.s.actor.sculpt.lod,"  ",e.bar.scroll_vertical)

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Veyr","owned":Wild.book.defaultParts,"dna":17},1)
    e.s.stopped=true
    await capture("open")
    if "--only" in OS.get_cmdline_user_args():get_tree().quit();return
    e.act("group:Spine")
    await capture("spine")
    e.act("group:Face")
    e.act("earType:"+Wild.book.earTypes[1])
    e.act("page:Traits")
    e.act("slot:mouth")
    await capture("traits")
    e.act("slot:back")
    e.act("part:wings")
    assert(not e.w.restriction.is_empty())
    if "--wing" in OS.get_cmdline_user_args():
        await capture("glide")
        e.act("action:Idle")
        e.s.stopped=true
        await capture("fold")
        get_tree().quit()
        return
    e.act("revert")
    e.act("page:Details")
    await capture("details")
    e.act("detail:branch")
    e.act("copy")
    e.act("mirror")
    e.act("remove")
    e.act("tone:belly")
    await capture("antler")
    e.act("undo")
    e.act("redo")
    e.act("page:Paint")
    e.act("palette:1")
    e.act("motif:rosettes")
    e.act("coat:fur")
    await capture("fur")
    e.act("paintmode:Brush")
    e.act("brush:scar")
    var s=e.s
    s.stopped=true
    for j in 2:await get_tree().process_frame
    var p=s.mapped(s.actor.r.core)
    s.begin(p,MOUSE_BUTTON_LEFT,false,false)
    s.move(p+Vector2(77,-84))
    s.finish()
    assert(e.w.draft.marks.size()==1)
    await capture("scar")
    await e.act("save")
    e.act("library")
    await capture("library")
    e.act("load:0")
    e.act("back")
    assert(e.modal=="confirm")
    e.act("cancel_modal")
    e.act("randomize")
    e.act("erase_all")
    e.act("reset")
    e.act("apply")
    assert(e.closing)
    print("editor OK")
    get_tree().quit()
