extends Control
const Studio=preload("res://ui/studio.gd")
const UI=preload("res://ui/kit.gd")
func _ready():
    var s=Studio.new()
    add_child(s)
    s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    s.setup(Wild.book.base.duplicate(true))
    s.stopped=true
    for j in 5:await get_tree().process_frame
    var p=s.mapped(s.actor.r.core)
    print("hit ",p," ",s.hit(p))
    s.painting=true
    s.brush.ink="#c34a30"
    s.brush.brush="scar"
    s.begin(p,MOUSE_BUTTON_LEFT,false,false)
    s.move(p+Vector2(115.,-86.))
    s.finish()
    for j in 2:await get_tree().process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(Wild.captures+"studio-lit.png")
    print(s.actor.g.marks)
    get_tree().quit()
