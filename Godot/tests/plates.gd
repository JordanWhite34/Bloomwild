extends Node
const View=preload("res://ui/specimen.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Stock=preload("res://simulation/stock.gd")
var view:View
func _ready():
    view=View.new()
    add_child(view)
    view.setup()
    var catalogue=[Stock.Epic.ID,"deepbell"]+Wild.book.bestiary.keys()+["portrait"]
    if "--deepbell" in OS.get_cmdline_user_args():catalogue=["deepbell"]
    for kind in catalogue:
        var g=preload("res://simulation/templates.gd").sculpt(kind) if kind=="deepbell" else Stock.entry(kind).look if kind!="portrait" else Wild.book.base
        print("Working on ",kind)
        var animal=Sculpt.new().run(g,0)
        for head in [true,false]:
            if kind=="portrait" and not head:continue
            view.size=Vector2i(254,254) if head else Vector2i(512,336)
            view.show_model(animal,head,-1.183 if head else -1.183,.107 if head else .149)
            var name="portrait" if kind=="portrait" else ("face-" if head else "fauna-")+kind
            for q in 2:
                view.render_target_update_mode=SubViewport.UPDATE_ONCE
                await get_tree().process_frame
                await RenderingServer.frame_post_draw
            var image=view.get_texture().get_image()
            var result=image.save_webp("res://assets/plates/"+name+".webp",true,.923)
            if result!=OK:push_error(error_string(result))
    print("done")
    get_tree().quit()

