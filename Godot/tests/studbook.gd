extends Node
const Family=preload("res://simulation/founders.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const View=preload("res://ui/specimen.gd")
const Design=Family.Design
const Templates=Family.Plans
var view=View.new()
var target="catalog"
var size=Vector2i(676,430)
var yaw=-1.186
var pitch=.127
var bust=false
var samples=0

func _ready():
    var keys=[]
    for option in OS.get_cmdline_user_args():
        if option.begins_with("+"):keys.append(option.trim_prefix("+"))
        if option.begins_with("tag="):target=option.trim_prefix("tag=")
        if option.begins_with("yaw="):yaw=float(option.trim_prefix("yaw="))
        if option.begins_with("pitch="):pitch=float(option.trim_prefix("pitch="))
        if option.begins_with("width="):size.x=int(option.trim_prefix("width="))
        if option.begins_with("height="):size.y=int(option.trim_prefix("height="))
        if option.begins_with("samples="):samples=int(option.trim_prefix("samples="))
        if option=="--head":bust=true
    add_child(view)
    view.setup()
    view.size=size
    view.transparent_bg=false
    view.world.environment.background_color=Color("3c4240")
    view.msaa_3d=Viewport.MSAA_2X
    if not keys and not samples:
        for key in Family.KIN:keys.append("ancestor-"+key)
        keys.append_array(Wild.book.bestiary.keys())
        keys.append_array(Templates.profiles())
    for i in samples: keys.append("seed-%02d"%i)
    var out=Wild.captures+target+"/"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
    for k in keys:
        var g
        if k=="epic":g=preload("res://actors/colossus.gd").genome()
        elif k.begins_with("ancestor-"):g=Family.design(k.trim_prefix("ancestor-"))
        elif k.begins_with("seed-"):
            g=Design.clean(Wild.book.base)
            Design.mutate(g,149725+int(k.trim_prefix("seed-"))*18643)
        else:g=Templates.sculpt(k)
        if not g:push_error("Empty genome "+k);continue
        var result=Sculpt.new().run(g,0)
        view.show_model(result,bust,yaw,pitch)
        if DisplayServer.get_name()!="headless":
            view.render_target_update_mode=SubViewport.UPDATE_ONCE
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
            view.get_texture().get_image().save_png(out+k+".png")
        print(k,"  ",g.cranium,"  ",g.coatType,"  ",result.polys)
    print("done")
    get_tree().quit()
