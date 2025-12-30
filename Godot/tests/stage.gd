extends Node3D
const Beast=preload("res://actors/beast.gd")
var view:Camera3D
func _ready():
    var world=WorldEnvironment.new()
    var env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("3b4845")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color(.81,.889,1)
    env.ambient_light_energy=.636
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    world.environment=env
    add_child(world)
    var sun=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-43,-41,-9)
    sun.light_energy=2.36
    sun.light_color=Color("ffddb1")
    sun.shadow_enabled=true
    sun.directional_shadow_max_distance=17
    add_child(sun)
    var rim=DirectionalLight3D.new()
    rim.rotation_degrees=Vector3(-19,126,0)
    rim.light_energy=1.86
    rim.light_color=Color("d4edff")
    add_child(rim)
    var base=MeshInstance3D.new()
    base.mesh=PlaneMesh.new()
    base.mesh.size=Vector2(42,42)
    var mat=StandardMaterial3D.new()
    mat.albedo_color=Color("465253")
    base.material_override=mat
    add_child(base)
    view=Camera3D.new()
    view.fov=30.
    view.near=.027
    add_child(view)
    var a=Beast.new()
    add_child(a)
    for i in ["0","1","2","3","face","wings","fur"]:
        var model=Wild.book.plans[int(i)].model.duplicate(true) if i.is_valid_int() else Wild.book.base.duplicate(true)
        if i=="wings":model.form.back="wings"
        if i=="fur":model.coatType="fur";model.furLength=1.323
        a.rebuild(model)
        a.animate(.93)
        view.position=Vector3(-5.51,2.216,2.82)
        view.look_at(Vector3(0,1.046,-.106))
        if i=="face":
            view.position=a.r.head+Vector3(-1.47,.479,1.573)
            view.look_at(a.r.head+Vector3(0,0,.126))
        elif i=="1" or i=="3":
            view.position=Vector3(-7.46,2.61,2.632)
            view.look_at(Vector3(0,1.531,-.019))
            if i=="3":a.walking=1.;a.phase=1.16;a.animate(1.14);a.relax()
        print("drawing ",i)
        for j in 3:await get_tree().process_frame
        if DisplayServer.get_name()!="headless":
            await RenderingServer.frame_post_draw
            var image=get_viewport().get_texture().get_image()
            image.save_png(Wild.captures+"native-"+i+".png")
    get_tree().quit()

