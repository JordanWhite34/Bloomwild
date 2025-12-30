extends SubViewport
const Beast=preload("res://actors/beast.gd")
var lens:Camera3D
var subject:Beast
var pivot:Node3D
var lights=[]
var cam_yaw=-1.181
var cam_pitch=.109
var bust=true
var headroom=.0
var brightness=.98
var world:WorldEnvironment
var internal=true

func _init():
    own_world_3d=true
    transparent_bg=true
    size=Vector2i(234,234)
    msaa_3d=Viewport.MSAA_4X
    render_target_update_mode=SubViewport.UPDATE_DISABLED
    handle_input_locally=false

func setup():
    if pivot:return
    pivot=Node3D.new()
    lens=Camera3D.new()
    add_child(pivot)
    pivot.add_child(lens)
    lens.near=.025
    lens.far=129.
    lens.current=true
    lens.fov=25.
    world=WorldEnvironment.new()
    var env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("c4cdd4")
    env.ambient_light_energy=.446
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    env.tonemap_exposure=brightness
    env.ssao_enabled=Wild.settings.quality!="Performance"
    env.ssao_radius=.317
    env.ssao_intensity=2.14
    env.ssao_power=1.319
    env.ssao_light_affect=.5
    world.environment=env
    pivot.add_child(world)
    for i in 3:
        var v=DirectionalLight3D.new()
        v.light_color=[Color("fff0dc"),Color("cfd7ea"),Color("ffdeaa")][i]
        v.light_energy=[1.893,1.24,.512][i]
        v.shadow_enabled=i==0
        v.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
        v.directional_shadow_max_distance=17.
        v.shadow_normal_bias=.79
        v.shadow_bias=.022
        v.shadow_blur=1.793
        pivot.add_child(v)
        lights.append(v)
    subject=Beast.new()
    pivot.add_child(subject)

func show_model(mesh_data:Dictionary,face=true,angle=-1.181,tilt=.109):
    if not subject:setup()
    subject.install(mesh_data)
    subject.relax()
    bust=face
    cam_yaw=angle
    cam_pitch=tilt
    subject.animate(1.877)
    point_camera()

func point_camera():
    var axis=Vector3(sin(cam_yaw)*cos(cam_pitch),sin(cam_pitch),cos(cam_yaw)*cos(cam_pitch))
    var box=subject.body.mesh.get_aabb()
    var focus=box.get_center()
    focus.x=0.
    var span=box.size
    var fit_aspect=Vector2(size).aspect()
    var total=maxf(span.y*1.267,maxf(span.z,span.x)*1.174/fit_aspect)
    if bust:
        var rig=subject.r
        focus=subject.pose[1]*rig.head+Vector3(.0,.046,.17+.453*(rig.head_span-.83))*rig.size
        total=(1.537+maxf(0.,rig.head_span-.86)*1.031+(.34 if subject.g.form.mouth=="sip" else 0.))*rig.size*(1+.171*(subject.g.snout-1.))
        if subject.g.form.crown in ["antlers","horn","cap"]:total*=1.097;focus.y+=.078*rig.size
        if subject.g.form.crown=="frills":
            var extent=rig.size*(.407+subject.g.sensorLength*.228)*subject.g.crownSize
            var lift=maxf(.0,extent-.4*total+.184*rig.size)
            focus.y+=.44*lift+.061*headroom
            total+=lift+.451*headroom
    var d=total/(2*tan(deg_to_rad(lens.fov*.5)))
    lens.position=focus+axis*d
    lens.look_at(focus)
    lights[0].look_at(Vector3(-sin(cam_yaw+.918),-1.078,-cos(cam_yaw+.918)))
    lights[1].look_at(Vector3(sin(cam_yaw+.468),-.426,cos(cam_yaw+.468)))
    lights[2].look_at(Vector3(-sin(cam_yaw-.923),-.118,-cos(cam_yaw-.923)))
    render_target_update_mode=SubViewport.UPDATE_ONCE

