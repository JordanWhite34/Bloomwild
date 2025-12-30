extends Node3D
const Climate=preload("res://world/climate.gd")
const Ground=preload("res://world/terrain.gd")
func _ready():
    var c=Climate.new()
    add_child(c)
    c.setup()
    var g=Ground.new()
    add_child(g)
    g.setup(c)
    var cam=Camera3D.new()
    add_child(cam)
    cam.fov=46.
    cam.position=Vector3(0,3.765,7.88)
    cam.look_at(Vector3(0,2.699,.0))
    g.update(Vector3(0,1.24,0),PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]),.0)
    print("Earth ready")
    for i in 4:await get_tree().process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(Wild.captures+"earth.png")
    print("done")
    get_tree().quit()
