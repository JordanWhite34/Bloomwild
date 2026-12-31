extends Node

# Photograph each low-detail tree from two sides for world/woodline.gd.
# Needs a renderer. See the woodline section of BUILD.md.
const Garden=preload("res://world/foliage.gd")
const Woodline=preload("res://world/woodline.gd")
const DETAIL=4

func _ready():
    if DisplayServer.get_name()=="headless":
        push_error("The woodline bake needs a renderer")
        get_tree().quit(1)
        return
    var garden=Garden.new()
    var studio=SubViewport.new()
    studio.size=Woodline.CELL*DETAIL
    studio.own_world_3d=true
    studio.transparent_bg=true
    studio.debug_draw=Viewport.DEBUG_DRAW_UNSHADED
    studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    var lens=Camera3D.new()
    lens.projection=Camera3D.PROJECTION_ORTHOGONAL
    lens.far=900.
    studio.add_child(lens)
    var subject=MeshInstance3D.new()
    subject.material_override=garden.kind_material("distant")
    studio.add_child(subject)
    add_child(studio)
    var sheet=Image.create_empty(Woodline.CELL.x*Woodline.FORMS.size(),Woodline.CELL.y*2,false,Image.FORMAT_RGBA8)
    for i in Woodline.FORMS.size():
        subject.mesh=garden.template(Woodline.FORMS[i]+"_sky")
        var frame:Rect2=Woodline.frame(subject.mesh)
        lens.keep_aspect=Camera3D.KEEP_HEIGHT
        lens.size=frame.size.y
        # Stretch the subject instead of the pixels to fill its cell.
        var stretch=frame.size.y*Woodline.CELL.x/(Woodline.CELL.y*frame.size.x)
        lens.position=Vector3(0,frame.get_center().y,340.)
        for side in 2:
            subject.basis=Basis.from_scale(Vector3(stretch,1.,1.))*Basis(Vector3.UP,side*PI*.5)
            for k in 6:await RenderingServer.frame_post_draw
            var shot=studio.get_texture().get_image()
            shot.convert(Image.FORMAT_RGBA8)
            shot.fix_alpha_edges()
            shot.resize(Woodline.CELL.x,Woodline.CELL.y,Image.INTERPOLATE_LANCZOS)
            sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,Woodline.CELL),Vector2i(i,side)*Woodline.CELL)
    sheet.fix_alpha_edges()
    sheet.save_png(ProjectSettings.globalize_path("res://assets/materials/woodline.png"))
    print("Woodline ",sheet.get_size())
    garden.free()
    get_tree().quit()
