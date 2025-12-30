extends Node
const Kind=preload("res://simulation/founders.gd")
const View=preload("res://ui/specimen.gd")
const Sculpt=preload("res://actors/sculpt.gd")
func _ready():
    var view=View.new()
    add_child(view)
    view.setup()
    view.size=Vector2i(284,222)
    for id in Kind.KIN:
        var g=Kind.design(id)
        print("Founder ",id,"  ",g.form.mouth,"  ",g.form.crown,"  ",Kind.cost(id))
        view.show_model(Sculpt.new().run(g,0),true,-1.087,.107)
        for _j in 2:
            view.render_target_update_mode=SubViewport.UPDATE_ONCE
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
        var photo=view.get_texture().get_image()
        if photo.save_webp("res://assets/plates/founder-"+id+".webp",true,.959)!=OK:
            push_error("Unable to save "+id)
            get_tree().quit(1)
            return
    print("done")
    get_tree().quit()

