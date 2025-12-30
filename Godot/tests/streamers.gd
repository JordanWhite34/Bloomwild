extends "res://tests/regalia.gd"
const View=preload("res://ui/specimen.gd")
const Beast=preload("res://actors/beast.gd")
const EXTRAS=["tail_leaf","tail_plume","tail_sting","tail_club","tail_lantern","wing_fins","dorsal_petals"]
var args=OS.get_cmdline_user_args()
var view:View

func genome(key:String)->Dictionary:
    var g=Design.clean(Wild.book.base)
    g.decorations=[]
    g.fanSize=1.22
    g.form.tailSize=1.12
    g.backSize=1.144
    g.form.tail=key.trim_prefix("tail_") if key.begins_with("tail_") else "leaf"
    g.form.back="fins" if key=="wing_fins" else "petals" if key=="dorsal_petals" else "smooth"
    g.tailArc=.319
    g.tailCurl=.246
    g.caudal="whip" if key in ["tail_sting","tail_club","tail_lantern"] else "taper"
    g.tipTurn=.196
    g.form.crown="bare"
    g.quills=.0
    return Design.clean(g)

func region(key:String)->String:
    return "tailtip" if key.begins_with("tail_") else "wings" if key=="wing_fins" else "dorsal"

func specimen(key:String)->Dictionary:
    var g=genome(key)
    var s=Sculpt.new()
    s.g=g
    s.f=g.form
    s.r=Sculpt.Physique.new(g)
    s.coat=Wild.color3(g.form.coat)
    s.belly=Wild.color3(g.form.belly)
    s.accent=Wild.color3(g.form.accent)
    s.dark=s.coat*.7
    s.lod=0
    if region(key)=="tailtip":s.tail_tip()
    else:s.dorsal()
    var a=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=s.verts
    a[Mesh.ARRAY_NORMAL]=s.normals
    a[Mesh.ARRAY_COLOR]=s.colors
    a[Mesh.ARRAY_BONES]=s.bones
    a[Mesh.ARRAY_WEIGHTS]=s.weights
    a[Mesh.ARRAY_INDEX]=s.indices
    a[Mesh.ARRAY_CUSTOM0]=s.rest
    a[Mesh.ARRAY_CUSTOM1]=s.atlas
    return Sculpt.assemble({"rig":s.r,"arrays":a,"handles":[],"surfaces":s.surfaces,
            "verts":s.verts.size(),"polys":s.indices.size()/3,"lod":0,
            "data":{"verts":s.verts,"bones":s.bones,"weights":s.weights}})

func proof(key:String):
    var model=specimen(key)
    var phi=-1.1
    var theta=.61
    if key=="tail_leaf" or key=="tail_plume":
        phi=-2.661
        theta=1.121
    if key=="tail_sting":theta=.274
    if key=="wing_fins":
        phi=-2.722
        theta=.779
    if key=="dorsal_petals":theta=.163
    view.show_model(model,false,phi,theta)
    var b=view.subject
    b.wetness=.47
    b.animate(.621)
    var points=model.data.verts
    var box=AABB(points[0],Vector3.ZERO)
    for j in range(0,points.size(),2):
        var a=model.data.bones[4*j]
        var c=model.data.bones[4*j+1]
        var w=model.data.weights[4*j+1]
        box=box.expand(b.bound(points[j],Vector3(a,c,w)))
    var size=box.size
    var aim=box.get_center()
    var span=size.length()*.977
    if key.begins_with("tail_"):span*=.862
    var to=Vector3(sin(phi)*cos(theta),sin(theta),cos(phi)*cos(theta))
    view.lens.look_at_from_position(aim+to*.5*span/tan(deg_to_rad(view.lens.fov)*.5),aim)
    for j in 2:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var result=view.get_texture().get_image().save_png(Wild.captures+key+".png")
    print("Captured ",key," ",result)
    check(result==OK,key+" screenshot")

func restore(s:Sculpt,key:String,kind:String):
    if key=="dorsal_petals":return
    var raw=Wild.mesh_data("fauna",key)
    var section=s.organs[kind]
    for t in [.12,.34,.58,.82]:
        var i=3*int(raw.indices.size()*t/3.)
        var ids=[raw.indices[i],raw.indices[i+1],raw.indices[i+2]]
        var deco=Design.ornament("horns",true,0)
        deco.site={"surface":kind,"key":key,"parent":-1,"ids":ids,"mix":[.231,.497,.272],"flip":false}
        var old=JSON.stringify(deco)
        var mapped=s.display_mount(deco)
        check(old==JSON.stringify(deco),"old triangle changed "+key)
        check(mapped.site.key==section.key,"migration "+key)
        for j in 2:
            var frame=Grafts.native_frame(s,mapped,j)
            check(frame and frame[0].is_finite(),"legacy orientation "+key)
            if frame:check(frame[0].basis.is_conformal(),"legacy basis "+key)

func assemble(key:String):
    var g=genome(key)
    var s=Sculpt.new()
    var full=s.run(g)
    var kind=region(key)
    var section=s.organs[kind]
    var lod_key="regalia_"+key
    var tail=kind=="tailtip"
    var mesh=Wild.mesh_data("fauna",lod_key)
    var copies=1 if tail else 2 if kind=="wings" else 18
    check(section.count==mesh.count*copies,"vertex count "+key)
    check(section.key==lod_key,"wrong organ "+key)
    restore(s,key,kind)
    var carrier=full.surfaces.filter(func(part):return part.has("organ") and part.organ.surface==kind)[0]
    var luminous=0
    var membrane=0
    var marks=0
    var vane=0
    var faulty=0
    var tip_hull=INF
    var exact_point=s.r.tail[3]
    for k in range(section.base,section.base+section.count):
        var id=4*k
        var v=s.verts[k]
        var n=s.normals[k]
        if not v.is_finite() or not n.is_normalized():faulty+=1
        if not is_equal_approx(s.weights[id]+s.weights[id+1],1.):faulty+=1
        if s.weights[id]<0. or s.weights[id+1]<0.:faulty+=1
        if tail:
            if s.bones[id]!=28:faulty+=1
            tip_hull=minf(tip_hull,v.distance_to(exact_point))
        if s.atlas[id+3]<-.05:luminous+=1
        if s.rest[id+3]==-6. and s.atlas[id+2]<-.5:membrane+=1
        if s.rest[id+3]==-6. and s.atlas[id+2]>1.5:vane+=1
        if s.rest[id+3]==-7. and s.atlas[id+2]==3.:marks+=1
    check(faulty==0,"bad attributes "+key)
    if tail:check(tip_hull<.137,"detached root "+key)
    if key=="tail_lantern":check(luminous>197,"light tissue "+key)
    if key=="tail_plume":check(vane>609,"barbs "+key)
    if key in ["tail_sting","tail_club","wing_fins"]:check(marks>127,"scutes "+key)
    if key in ["tail_leaf","wing_fins","dorsal_petals"]:check(membrane>297,"vascular "+key)
    var sample=[]
    for k in 7:
        var idx=carrier.first+int((.093+.132*k)*carrier.triangles/3.)*3
        var item=Design.ornament("barbs",true,k)
        var pick=Grafts.native_hit(section,-1,idx,full.data,Vector3(.389,.343,.268),s.r)
        item.merge(pick,true)
        var a=Grafts.native_frame(s,item,0)
        var b=Grafts.native_frame(s,item,1)
        check(a and b,"empty mount "+key)
        if not a or not b:continue
        var axis:Vector3=s.r.caudal.tip_frame().x
        if tail:
            var mirror=(a[0].origin-exact_point).bounce(axis)+exact_point
            check(mirror.distance_to(b[0].origin)<.00001,"tail plane "+key)
            check(a[0].basis.y.bounce(axis).distance_to(b[0].basis.y)<.00001,"tail normal "+key)
        elif kind=="wings":
            check(int(a[1].x) in [26,27,38,39],"fin bone "+key)
            check(int(b[1].x) in [26,27,38,39],"fin bone "+key)
            check(int(a[1].x)!=int(b[1].x),"mirrored fin "+key)
        sample.append([a[0],b[0]])
        g.decorations.append(item)
    g=Design.clean(JSON.parse_string(JSON.stringify(g)))
    check(g.decorations.size()==sample.size(),"save count "+key)
    for lod in 3:
        var rebuilt=Sculpt.new().rig_only(g,lod)
        for k in sample.size():
            for j in 2:
                var t=rebuilt.mounts[k][j]
                check(t.origin.distance_to(sample[k][j].origin)<.0001,"changed mount "+key)
                check(t.is_finite() and t.basis.is_conformal(),"loaded basis "+key)
    print("Mount checks ",key," ",checks," samples ",sample.size())

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if DisplayServer.get_name()=="headless":
        for k in EXTRAS:
            inspect_mesh(k)
            assemble(k)
    else:
        view=View.new()
        add_child(view)
        view.setup()
        view.size=Vector2i(513,398)
        view.msaa_3d=Viewport.MSAA_DISABLED
        view.transparent_bg=false
        view.world.environment.background_color=Color("4b5555")
        for k in EXTRAS:
            if k in args or "all" in args:
                await proof(k)
    print("Tail fans and dorsal fins ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
