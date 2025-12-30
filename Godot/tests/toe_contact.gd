extends "res://tests/surface_lab.gd"
const Beast=preload("res://actors/beast.gd")
const SHORE=Vector2(-28.,28.)
const LENS=Vector3(-33.31,3.964,11.52)
const AIM=Vector3(-38.,3.32,18.14)
const TOUCHES=[Vector2(-28.,28.),Vector2(-12.,7.),Vector2(41.,-21.),Vector2(-56.,33.),
    Vector2(-76.,-43.),Vector2(-26.,10.),Vector2(-21.,13.),Vector2(-22.,44.)]
var checked=0
var failures=0

func check(q:bool,label:String):
    checked+=1
    if q:return
    failures+=1
    if failures<5:push_error(label)

func face(b,at:Vector2,k:float,yaw:float):
    b.ground_enabled=true
    b.position=Wild.point(at)
    b.surface_y=b.position.y
    b.rotation.y=yaw
    b.scale=Vector3.ONE*k
    b.walking=.0
    b.run=.0
    b.phase=.0
    b.animate(.0)

func terrain(b):
    var s=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    var k=.25
    var off=Vector2(-49.,4.) if b.r.colossus else Vector2(-37.,19.)
    var n=137 if b.r.colossus else 78
    for iz in n:
        for ix in n:
            var p=off+Vector2(ix,iz)*k
            var a=Wild.soil(p)
            var q=Vector3(p.x,a-.001,p.y)
            var d=Wild.soil(p+Vector2(k,.0))-Wild.soil(p-Vector2(k,.0))
            var h=Wild.soil(p+Vector2(.0,k))-Wild.soil(p-Vector2(.0,k))
            s.set_normal(Vector3(-d,2.*k,-h).normalized())
            s.add_vertex(q)
            var v=ix+n*iz
            if ix and iz:
                for j in [v-n-1,v-n,v-1,v-1,v-n,v]:s.add_index(j)
    var m=MeshInstance3D.new()
    m.mesh=s.commit()
    var mat=StandardMaterial3D.new()
    mat.roughness=.972
    mat.albedo_color=Color("615849")
    m.material_override=mat
    view.pivot.add_child(m)
    return m

func scene(label:String,lensat:Vector3,look:Vector3,fov:float):
    view.lens.fov=fov
    view.lens.look_at_from_position(lensat,look)
    for j in 2 if i==0 else 1:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var result=view.get_texture().get_image().save_png(Wild.captures+label+".png")
    print("Captured ",label," ",result)
    i+=1

func visual(g:Dictionary,label:String,k:float):
    var m=times(g,label)
    view.show_model(m,false,-.714,.162)
    var b=view.subject
    b.wetness=1. if "wet" in args else .0
    face(b,SHORE,k,PI)
    view.lights[0].directional_shadow_max_distance=46.
    var land=terrain(b)
    if b.r.colossus and "bank" in args:
        await scene(label+"-bank",LENS,AIM,47.)
    var shot=5 if b.r.colossus else 3
    for leg in [shot,1]:
        var pad=b.transform*b.pose[18+leg]*b.r.paw_transform(leg)
        var size=pad.basis.y.length()
        var d=pad.basis.orthonormalized()
        var c=pad*Vector3(.0,.12,.171)
        var pose="front" if leg==shot else "rear"
        if "claws" in args:
            await scene(label+"-"+pose+"claws",c+d*Vector3(-.367,.285,.892)*size,c,31.)
        if "ankle" in args:
            var center=c+.087*size*Vector3.UP-.044*d.z*size
            await scene(label+"-"+pose+"ankle",center+d*Vector3(-1.126,.074,.337)*size,center,44.)
        if "toes" in args:
            await scene(label+"-"+pose+"toes",c+d*Vector3(-.331,.717,.41)*size,c,32.)
    land.free()

func deform(s,b,v):
    var bind=Vector3(s.bones[4*v],s.bones[4*v+1],s.weights[4*v+1])
    return b.transform*b.bound(s.verts[v],bind)

func distance(q:Vector3)->float:
    return q.y-Wild.height(q.x,q.z)

func probes(g:Dictionary,label:String,k:float):
    var b=Beast.new()
    add_child(b)
    b.rebuild(g,2)
    var s=Sculpt.new()
    s.g=g
    s.f=g.form
    s.r=b.r
    var tips=[]
    for j in b.r.legs.size():
        var l=b.r.legs[j]
        if l.hand or l.off:continue
        s.pads_for(j)
        var id="digits"+str(j)
        var ids=[]
        var nails=s.organs[id]
        for toe in l.digits:
            var length=int(nails.count/l.digits)
            var index=nails.base+(toe+1)*length-1
            ids.append(index)
        tips.append(ids)
    var errors=PackedFloat32Array()
    var shore=.0
    var wings=b.r.patagia.size()*Wild.Wings.Patagium.JOINTS
    if b.r.colossus:
        check(b.r.joint_count==wings+48,"six four-fingered feet")
        var preview=Sculpt.new().rig_only(g,0)
        check(preview.joint_count==b.r.joint_count,"preview uses identical claw pivots")
    for p in TOUCHES:
        if Wild.soil(p)<-.39:continue
        for j in 10:
            face(b,p,k,PI+.2*PI*j)
            for leg in tips.size():
                var e=[]
                for v in tips[leg]:
                    var gap=distance(deform(s,b,v))
                    e.append(snappedf(gap,.001))
                    errors.append(absf(gap))
                    check(is_finite(gap),"nonfinite tip")
                    if p==SHORE and j==0:shore=maxf(shore,absf(gap))
                if p==SHORE and j==0:
                    var l=b.r.legs[leg]
                    var pad=b.transform*b.pose[18+leg]*b.r.paw_transform(leg)
                    var arch=pad*Vector3(.0,.0,.0)
                    print("%s leg %d center %s floor %.3f gap %s"%[label,leg,arch,distance(arch),e])

    errors.sort()
    print("%s count %d tip error quartiles %.4f %.4f %.4f p95 %.4f max %.4f"%[label,errors.size(),errors[errors.size()/4],errors[errors.size()/2],errors[3*errors.size()/4],errors[95*errors.size()/100],errors[-1]])
    var epic=b.r.colossus
    check(errors[errors.size()/2]<(.009 if epic else .014),"median gap "+label)
    check(errors[95*errors.size()/100]<(.031 if epic else .073),"95th percentile gap "+label)
    check(shore<(.017 if epic else .025),"riverbank stance "+label)
    # Swing phase, abrupt rearing, touchdown, water transition, and
    # preview idle cannot drag the tips back to the riverbed.
    if epic:
        face(b,SHORE,k,PI)
        var open=b.pose.duplicate()
        for frame in 12:
            b.rear_up=frame/11.
            b.animate(.041*frame)
            for t in b.pose:check(t.is_finite(),"rearing pose")
            var shoe=b.r.legs[5].shoe
            for ray in shoe.rays.size():
                var id=shoe.first+ray*2+1
                if frame==11:check(b.pose[id].is_equal_approx(b.pose[23]),"released tips")
        b.rear_up=.0
        b.animate(.0)
        for l in b.r.legs:
            for j in l.digits*2:
                var id=l.shoe.first+j
                check(b.pose[id].is_equal_approx(open[id]),"deterministic contact")
        for state in ["air","swimming","asleep","ground_enabled"]:
            b.set(state,1. if state=="air" else state!="ground_enabled")
            b.animate(.0)
            for leg in b.r.legs.size():
                var l=b.r.legs[leg]
                for j in l.digits*2:
                    var id=l.shoe.first+j
                    check(b.pose[id].is_equal_approx(b.pose[18+leg]),"released "+state)
            b.set(state,.0 if state=="air" else state=="ground_enabled")
    b.free()

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var captures=DisplayServer.get_name()!="headless"
    if captures:
        prepare()
        view.pivot.get_child(-1).visible=false
        view.world.environment.ssao_radius=.824
    for name in ["behemoth","hero"]:
        var epic=name=="behemoth"
        var g=Colossus.genome() if epic else Wild.book.base
        var k=4.32 if epic else 1.
        if captures:
            if name in args:await visual(g,name,k)
        else:probes(g,name,k)
    print("Toe contact ",checked," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
