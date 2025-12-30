extends "res://tests/airways.gd"
const View=preload("res://ui/specimen.gd")
const Beast=preload("res://actors/beast.gd")
const SET=["stalker","courtship","sieve","snub","drake","longjaw","grazer","cinder","warden","zephyr","mippit","nautil","brist","glint","puffle","redwind","solstice"]
var view:View
var args=OS.get_cmdline_user_args()

func lineage(key:String)->Dictionary:
    var g=Design.clean(Wild.book.bestiary[key].look if key in Wild.book.bestiary else Wild.book.base)
    if key in ["sieve","courtship","snub","drake","longjaw"]:
        g.quills=.0
        g.form.crown="bare"
        g.form.back="smooth"
        g.coatType="slick"
        Wild.style(g,["#564f48","#ac9276","#745942"])
        if key=="sieve":g.form.mouth="sieve"
        if key=="snub":
            g.cranium="feline"
            g.nose="snub"
            g.form.mouth="snout"
        if key=="drake":
            g.cranium="drake"
            g.form.mouth="tusks"
            g.nose="valve"
        if key=="longjaw":
            g.cranium="dinosaur"
            g.snout=1.172
            g.form.mouth="fangs"
            g.nose="pit"
    return Design.clean(g)

func proof(model:Dictionary,key:String,mode:String):
    var phi=-1.517
    var theta=.041
    if mode=="open":
        phi=-1.073
        theta=-.127
    elif mode=="front":
        phi=-.438
        theta=.094
    elif mode=="under":
        phi=-.824
        theta=-.847
    var e:=Vector3(sin(phi)*cos(theta),sin(theta),cos(phi)*cos(theta))
    view.show_model(model,false,phi,theta)
    var b=view.subject
    b.eye_override=.0
    b.phase=.66
    b.bite=.978 if mode=="open" else .0
    b.wetness=.471
    b.animate(.691)
    var r=model.rig
    var shift=.241*maxf(.694,r.head_span)
    var focus=Vector3(.0,-.143 if mode=="open" else -.087,shift)
    var span=(1.471 if mode=="open" else 1.234)*maxf(.927,r.head_span*.728)*r.size
    var aim=b.pose[1]*(r.head+focus*r.size)
    view.lens.look_at_from_position(aim+e*.5*span/tan(deg_to_rad(view.lens.fov)*.5),aim)
    for _frame in 2:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var tag="gular_"+key+"_"+mode
    var result=view.get_texture().get_image().save_png(Wild.captures+tag+".png")
    print("Captured ",tag," ",result)
    check(result==OK,tag+" view")

func fitting_jaw(key:String,g:Dictionary):
    var base=Sculpt.new()
    var actor=Beast.new()
    add_child(actor)
    g.decorations=[]
    g.earType="none"
    g.quills=.0
    g.form.crown="bare"
    var live=base.run(g)
    var surface="organ" if base.r.custom_jaw else "jaw"
    var organ=base.organs[surface]
    var count=0
    var plate=0
    var bad=0
    var crease=-1
    var station=.0
    var joint=.0
    var raw=Wild.mesh_data("fauna",organ.key)
    for vertex in range(organ.base,organ.base+organ.count):
        var corner=raw.joints[vertex-organ.base].w
        var a=4*vertex
        if corner>3.99:
            plate+=1
            if base.rest[a+3]!=-7. or base.atlas[a+2]!=4.:bad+=1
            if base.atlas[a]<.0 or base.atlas[a]>1.:bad+=1
        if corner>=-1.9:continue
        count+=1
        if base.bones[a]!=1 or base.bones[a+1]!=3:bad+=1
        if base.weights[a]<.0 or base.weights[a]>1.:bad+=1
        if not base.normals[vertex].is_normalized():bad+=1
        var along=.001*(floorf(-corner)-2.)
        var bend=base.weights[a+1]
        if along>.581 and along<.77 and bend>.42 and bend<.731 and crease<0:
            crease=vertex
            joint=bend
            station=along
    check(count==2160,key+" skin count")
    check(crease>=0 and station>.581,key+" flexible cheek")
    check(bad==0,key+" pigment or bone errors "+str(bad))
    if key in ["beak","nut","sieve","pick"]:check(plate>3100,key+" keratin")
    # Recover an ordinary workshop attachment on the moving part of
    # the cheek and a surface attachment along the lower skull.
    var point=base.verts[crease]
    var mark=Design.ornament("barbs",true,0)
    mark.zone="head"
    var id=crease-organ.base
    mark.site={"surface":surface,"key":organ.key,"parent":-1,"flip":false,
       "ids":[id,id,id],"mix":[1.,.0,.0]}
    var secondary=Design.ornament("gills",false,1)
    secondary.zone="head"
    secondary.u=.306
    secondary.angle=-2.58
    g.decorations=[mark,secondary]
    var clean=Design.clean(JSON.parse_string(JSON.stringify(g)))
    for lod in 3:
        var build=Sculpt.new()
        var model=build.run(clean,lod)
        actor.install(model)
        var r=actor.r
        var site=r.mounts[0][0]
        var jaw=r.anchors[0][0]
        var skin=r.anchors[1][0]
        var torso=clean.decorations[1]
        check(site.origin.distance_to(point)<.0001,key+" moving contact")
        check(skin==r.binding("head",torso.u,torso.angle) and skin.z>.16,key+" lower jaw socket")
        var errors=0
        for row in range(0,build.ring_config.size()):
            var info=build.ring_config[row]
            if info[2]!="head":continue
            var t=info[3]
            var u=(t-.088)/.912
            for j in range(0,build.ring_size,4):
                var v=row*build.ring_size+j
                var phi=TAU*j/build.ring_size
                var bind=r.binding("head",u,phi)
                if absf(bind.z-build.weights[v*4+1])>.0003:errors+=1
                if r.point_on("head",u,phi).distance_to(build.verts[v])>.0002:errors+=1
        check(errors==0,key+" posed skin mismatch "+str(errors))
        var first=.0
        for frame in 8:
            actor.bite=frame/7.
            actor.animate(.891)
            var hit=actor.bound(site.origin,jaw)
            var bone=(actor.pose[1]*point).lerp(actor.pose[3]*point,joint)
            check(hit.distance_to(bone)<.00001,key+" animated triangle")
            var gap=hit.distance_to(actor.pose[1]*point)
            if frame==0:first=gap
            if frame==7:check(gap>first+.003,key+" jaw travel")
    actor.free()

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if DisplayServer.get_name()=="headless":
        for key in ["snout","fangs","tusks"]+Sculpt.FEEDING:
            var g=lineage("courtship")
            g.form.mouth=key
            fitting_jaw(key,g)
    else:
        view=View.new()
        add_child(view)
        view.setup()
        view.size=Vector2i(678,437)
        view.msaa_3d=Viewport.MSAA_DISABLED
        view.transparent_bg=false
        view.world.environment.background_color=Color("565957")
        for key in SET:
            if key not in args and "all" not in args:continue
            var model=Sculpt.new().run(lineage(key),1 if "light" in args else 0)
            for mode in ["side","open","front","under"]:
                if mode in args:await proof(model,key,mode)
    print("Gular skin ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
