extends Node
const C=preload("res://simulation/colonies.gd")
const View=preload("res://ui/specimen.gd")
const Garden=preload("res://world/foliage.gd")
func _ready():
    var v=View.new()
    add_child(v)
    v.setup()
    v.subject.visible=false
    v.size=Vector2i(338,191)
    v.lights[0].rotation=Vector3(-1.19,.3,0.)
    v.lights[1].rotation=Vector3(-.47,3.12,.58)
    v.lights[2].rotation=Vector3(-.25,-1.52,.0)
    v.world.environment.ambient_light_energy=.699
    var g=Garden.new()
    v.pivot.add_child(g)
    for key in C.NESTS:
        var nest=g.instance("nest_"+key,"wood",Vector3.ZERO)
        var bound=nest.mesh.get_aabb()
        var focus=bound.get_center()
        var extent=maxf(bound.size.x,bound.size.z)
        var span=maxf(bound.size.y,extent*.76)
        var offset=Vector3(.328,.732,.982).normalized()*(span*.572/tan(deg_to_rad(v.lens.fov*.5)))
        v.lens.look_at_from_position(focus+offset,focus)
        for i in 2:
            v.render_target_update_mode=SubViewport.UPDATE_ONCE
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
        var out=v.get_texture().get_image()
        print(key," ",out.get_used_rect())
        if out.save_webp("res://assets/plates/nest_"+key+".webp",true,.974)!=OK:
            push_error("Cannot save nest plate")
            get_tree().quit(1)
        nest.queue_free()
    get_tree().quit()

