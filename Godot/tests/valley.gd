extends Node3D
const Climate=preload("res://world/climate.gd")
const Ground=preload("res://world/terrain.gd")
const Foliage=preload("res://world/foliage.gd")
const Sim=preload("res://simulation/simulation.gd")
const Beast=preload("res://actors/beast.gd")
func _ready():
    var w=Sim.new()
    var c=Climate.new()
    add_child(c)
    c.setup()
    c.apply(w.day,w.days,w.clock,w.region)
    var g=Ground.new()
    add_child(g)
    g.setup(c)
    var garden=Foliage.new()
    add_child(garden)
    garden.setup(w,c)
    var cam=Camera3D.new()
    add_child(cam)
    cam.fov=46.
    cam.position=Vector3(0,4.045,8.08)
    cam.look_at(Vector3(0,2.793,.0))
    var a=Beast.new()
    add_child(a)
    a.rebuild(w.player.model)
    a.position=Wild.point(w.player.pos)
    a.rotation.y=w.player.yaw
    a.ground_enabled=true
    a.surface_y=w.b.ground
    a.animate(.5)
    var paws=PackedVector3Array()
    for i in 6:paws.append(a.transform*(a.pose[i+18]*a.r.legs[i].foot) if i<a.r.legs.size() else Vector3(0,42,0))
    g.update(a.position,paws,.0)
    garden.move(w,cam.global_position,true)
    print("Valley ready ",a.position," ",a.rotation.y, " ",a.r.head)
    for i in 5:await get_tree().process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(Wild.captures+"valley.png")
        print(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," tris, ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draws")
    print("done")
    get_tree().quit()

