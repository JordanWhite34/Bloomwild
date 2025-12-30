extends "res://tests/regalia.gd"
const View=preload("res://ui/specimen.gd")
const Beast=preload("res://actors/beast.gd")
const EXTRAS=["armor","barbs","fang","talon","bladder","gills","plates","scales","fins","sails",
        "tendril","proboscis","gems","lure","flippers","web","maw","beaklet"]
var args=OS.get_cmdline_user_args()
var view:View

func sample(kind:String)->Dictionary:
    var g=Design.clean(Wild.book.base)
    var d=Design.ornament(kind,false,0)
    d.zone="body"
    d.u=.539
    d.angle=.0
    d.offset=.0
    d.twist=.0
    d.tilt=.0
    d.size=1.
    d.stretch=1.
    d.width=1.
    d.depth=1.
    g.decorations=[d]
    return Design.clean(g)

func assembly(kind:String,level:int,actor):
    var g=sample(kind)
    var intake=kind in ["maw","beaklet"]
    var model=Sculpt.new()
    var data=model.run(g,level,true)
    var size=model.verts.size()
    var shell=Shape.shell_key(kind)
    var raw=Wild.mesh_data("fauna",shell+["","_game","_light"][level])
    check(raw.count==size,kind+" count")
    check(model.indices==raw.indices,kind+" triangles")
    var plate=0
    var talon=0
    var webbed=0
    var glow=0
    var organ=0
    var active=0
    var faults=0
    for i in size:
        var first=model.bones[4*i]
        var second=model.bones[4*i+1]
        var w=model.weights[4*i+1]
        var layer=model.rest[4*i+3]
        var z=model.atlas[4*i+2]
        var emission=model.atlas[4*i+3]
        if layer==-6. and z<-.5:webbed+=1
        if layer==-7. and z==3.:plate+=1
        if layer==-7. and z==4.:talon+=1
        if emission<-.005:glow+=1
        if first>=Wild.BONE_NAMES.size():active+=1
        if first==Wild.BONE_NAMES.size()+1:organ+=1
        if not model.verts[i].is_finite() or not model.normals[i].is_normalized():faults+=1
        if first<0 or second<0 or first>=Wild.BONE_NAMES.size()+data.rig.joint_count:faults+=1
        if w<.0 or w>1. or absf(model.weights[4*i]+w-1.)>.0001:faults+=1
    check(faults==0,kind+" invalid "+str(faults))
    if kind in ["armor","barbs","plates","scales","fins"]:check(plate>35,kind+" growth bands")
    if kind in ["fang","talon"]:check(talon>20,kind+" enamel")
    if kind in ["sails","web","fins","flippers"]:check(webbed>44,kind+" vascular folds")
    if kind in ["gems","lure"]:check(glow>12,kind+" glow")
    if kind in ["tendril","proboscis"] or intake:check(active==size,kind+" dynamic")
    if intake:
        check(organ>.24*size,kind+" lower hinge")
        actor.install(data)
        actor.bite=.0
        actor.animate(.73)
        var first=actor.pose[Wild.BONE_NAMES.size()+1]
        actor.bite=.891
        actor.animate(.73)
        var next=actor.pose[Wild.BONE_NAMES.size()+1]
        check(first.is_finite() and next.is_finite(),kind+" hinge pose")
        check(not first.is_equal_approx(next),kind+" open")

func bent_plates():
    # These presets pull the old lighting normals through the opposite
    # surface at the rim. A bend must keep every paint and mount index.
    for kind in ["armor","barbs","scales","plates"]:
        var g=sample(kind)
        var neutral=Sculpt.new()
        neutral.run(g.duplicate(true),0,true,true)
        Shape.preset(g.decorations[0],"Fan" if kind=="plates" else "Sweep")
        var s=Sculpt.new()
        s.run(g,0,true,true)
        check(s.verts!=neutral.verts and s.indices==neutral.indices,kind+" changed topology")
        check(s.atlas==neutral.atlas and s.colors==neutral.colors,kind+" moved paint")
        check(s.weights==neutral.weights and s.bones==neutral.bones,kind+" changed bindings")
        var inside=0
        for j in range(0,s.indices.size(),3):
            var a:int=s.indices[j]
            var b:int=s.indices[j+1]
            var c:int=s.indices[j+2]
            var face:Vector3=(s.verts[c]-s.verts[a]).cross(s.verts[b]-s.verts[a])
            inside+=int(face.dot(s.normals[a]+s.normals[b]+s.normals[c])<.0)
        check(inside==0,kind+" reversed shading "+str(inside))

func proof(kind:String):
    var model=Sculpt.new().run(sample(kind),0,true)
    var phi=-1.1 if kind not in ["sails","fins"] else -1.39
    if kind in ["web","flippers","proboscis","tendril"]:phi=-.417
    if kind in ["maw","beaklet"]:phi=-1.763
    var theta=.29 if kind not in ["armor","plates","scales","gills"] else 1.17
    if kind in ["maw","beaklet"]:theta=.824
    view.show_model(model,false,phi,theta)
    var b=view.subject
    b.bite=.93 if kind in ["maw","beaklet"] else .0
    b.animate(.691)
    var points=model.data.verts
    var box=AABB(points[0],Vector3.ZERO)
    for j in range(0,points.size(),5):
        var a=model.data.bones[4*j]
        var c=model.data.bones[4*j+1]
        var w=model.data.weights[4*j+1]
        box=box.expand(b.bound(points[j],Vector3(a,c,w)))
    var size=box.size
    var aim=box.get_center()
    var span=maxf(.371,size.length()*.921)
    if kind in ["lure","tendril","proboscis","web","flippers"]:span*=1.164
    var to=Vector3(sin(phi)*cos(theta),sin(theta),cos(phi)*cos(theta))
    view.lens.look_at_from_position(aim+to*.5*span/tan(deg_to_rad(view.lens.fov)*.5),aim)
    for j in 2:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var result=view.get_texture().get_image().save_png(Wild.captures+kind+".png")
    print("Captured ",kind," ",result)
    check(result==OK,kind+" screenshot")

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if DisplayServer.get_name()=="headless":
        var actor=Beast.new()
        add_child(actor)
        for k in EXTRAS:
            inspect_mesh(k)
            for j in 3:assembly(k,j,actor)
        actor.free()
        bent_plates()
    else:
        view=View.new()
        add_child(view)
        view.setup()
        view.size=Vector2i(419,348)
        view.msaa_3d=Viewport.MSAA_DISABLED
        view.transparent_bg=false
        view.world.environment.background_color=Color("434a49")
        for k in EXTRAS:
            if k in args or "all" in args:
                await proof(k)
    print("Secondary organs ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
