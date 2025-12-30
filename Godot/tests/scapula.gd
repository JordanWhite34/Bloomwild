extends "res://tests/regalia.gd"

const View=preload("res://ui/specimen.gd")
const Beast=preload("res://actors/beast.gd")
const Colossus=preload("res://actors/colossus.gd")
const SET=["stalker","naked","grazer","nautil","zephyr","pipkin","brist","six","biped","epic"]
const MODES=["side","hip","arm","back","gallop","reach","tuck","bank","turn"]
var view:View
var args=OS.get_cmdline_user_args()

func lineage(key:String)->Dictionary:
    if key=="epic":return Colossus.genome()
    var g=Design.clean(Wild.book.bestiary[key].look if key in Wild.book.bestiary else Wild.book.base)
    if key in ["naked","six","biped"]:
        g.quills=.0
        g.form.crown="bare"
        g.form.back="smooth"
        g.coatType="slick"
        Wild.style(g,["#544d44","#a18f73","#825f43"])
        if key=="six":
            g.form.feet="six"
            g.form.length=1.396
            g.limb=.941
        if key=="biped":
            g.posture="raptor"
            g.joints[1].mode="hand"
            g.joints[1].sole="grip"
    return Design.clean(g)

func hold(a:Beast,mode:String):
    a.phase=1.21
    a.walking=.0 if mode=="side" else .871
    a.run=.0
    a.wetness=.412
    a.ground_enabled=false
    if mode in ["gallop","reach","bank","turn"]:
        a.run=.931
        a.phase=3.922 if mode!="reach" else .621
    if mode=="bank":
        a.ground_enabled=true
        a.position=Vector3(-12.32,0.,1.81)
        a.surface_y=Wild.height(a.position.x,a.position.z)
    else:a.position=Vector3.ZERO
    if mode=="tuck":a.phase=5.342
    a.animate(.981)

func proof(model:Dictionary,key:String,mode:String):
    var phi=-1.517
    var theta=.074
    if mode in ["hip","back","turn"]:
        phi=-2.481 if mode!="hip" else -2.184
        theta=.287
    elif mode=="arm":
        phi=-.887
        theta=.147
    elif mode in ["tuck","bank"]:
        phi=-1.287
        theta=-.368
    var e:=Vector3(sin(phi)*cos(theta),sin(theta),cos(phi)*cos(theta))
    view.show_model(model,false,phi,theta)
    var b=view.subject
    b.eye_override=.0
    hold(b,mode)
    if "clay" in args:
        var material=StandardMaterial3D.new()
        material.albedo_color=Color("887c6e")
        material.roughness=.694
        b.body.material_override=material
    if "mask" in args:
        var debug=Shader.new()
        debug.code="shader_type spatial; render_mode unshaded, cull_disabled; void fragment(){ ALBEDO=mix(vec3(.01,.037,.04),vec3(1.,.459,.11),1.-COLOR.a)*(NORMAL.z*.37+.53); }"
        var mat=ShaderMaterial.new()
        mat.shader=debug
        b.body.material_override=mat
    var r=model.rig
    var aim=(b.pose[0]*r.core)-Vector3.UP*.156+b.position
    var factor=r.g.form.length
    var span=2.368*factor
    if mode=="arm":
        aim=b.pose[30]*r.legs[-2].hip-Vector3.UP*.039+b.position
        span=1.584*sqrt(factor)
    if mode=="hip":
        aim=b.pose[29]*r.legs[0].hip-Vector3.UP*.096+b.position
        span=1.586*sqrt(factor)
    if mode in ["gallop","reach","back","turn"]:
        span*=1.104
        aim.y-=.107
    view.lens.look_at_from_position(aim+e*.5*span/tan(deg_to_rad(view.lens.fov)*.5),aim)
    for _frame in 2:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var tag=key+"_"+mode
    var result=view.get_texture().get_image().save_png(Wild.captures+tag+".png")
    print("Captured ",tag," ",result)
    check(result==OK,tag+" view")

func pose_check(s,key:String):
    # A bright crease may be an inverted triangle rather than a normal.
    # Inspect the real two-bone pose, including the contractile flank.
    var a=Beast.new(false)
    add_child(a)
    a.g=s.g
    a.r=s.r
    a.browser.fit(a.r)
    a.pose.resize(Wild.BONE_NAMES.size()+a.r.joint_count)
    a.pose.fill(Transform3D.IDENTITY)
    var n:int=s.ring_size
    var start:int=n*s.first_row
    var count:int=n*(s.body_sections+1)
    var points:=PackedVector3Array()
    var normal:=PackedVector3Array()
    points.resize(count)
    normal.resize(count)
    var peak:=0
    var most:=1.
    var worst:=""
    for k in 14:
        a.walking=1.
        a.run=1. if k>=4 else .0
        a.phase=TAU*k/10.
        a.ground_enabled=k>11
        if a.ground_enabled:
            a.position=Vector3(-12.32+(k-12)*.341,0.,1.81)
            a.surface_y=Wild.height(a.position.x,a.position.z)
        a.animate(1.57+k*.091)
        for j in count:
            var id:=start+j
            var i0:Transform3D=a.pose[s.bones[4*id]]
            var i1:Transform3D=a.pose[s.bones[4*id+1]]
            var p:Vector3=s.verts[id]
            var v:Vector3=s.normals[id]
            var w:float=s.weights[4*id+1]
            points[j]=(i0*p).lerp(i1*p,w)
            normal[j]=(i0.basis*v).lerp(i1.basis*v,w).normalized()
        var bad:=0
        for j in range(n,count-n):
            var next:=j+1 if (j+1)%n!=0 else j+1-n
            var face:Vector3=(points[j+n]-points[j]).cross(points[next]-points[j]).normalized()
            var score:=face.dot(normal[j])
            if score<.0 or not is_finite(score):bad+=1
            if score<most:
                most=score
                worst="frame %d @ ring %d angle %d"%[k,j/n,j%n]
        peak=maxi(peak,bad)
        check(bad==0,key+" posed flank "+str(k)+" crossed "+str(bad))
    a.free()
    print(key," L",s.lod," mobile flank peak ",peak," least %.3f"%most," ",worst)

func compare(key:String,level:int):
    var s=Sculpt.new()
    var model=s.run(lineage(key),level,false,true)
    var r=model.rig
    var covered:=0
    var outer:=0
    var moving:=0
    var errors:=0
    var highest:=-10.
    for j in range(s.first_row,s.first_row+s.body_sections+1):
        var u:float=s.ring_config[j][3]
        for k in s.ring_size:
            var id:int=j*s.ring_size+k
            var mask:float=1.-s.colors[id].a
            var bone:Vector3=r.binding("body",u,TAU*float(k)/s.ring_size)
            if s.bones[id*4]!=int(bone.x) or s.bones[id*4+1]!=int(bone.y) or absf(s.weights[id*4+1]-bone.z)>.0002:errors+=1
            if mask>.97:covered+=1
            elif mask>.02:outer+=1
            if int(bone.y) in range(6,12) and bone.z>.032:moving+=1
    check(errors==0,key+" L"+str(level)+" active trunk pickers")
    # Tail begins on the pelvis, including if its first segment turns.
    var tail:Vector3=r.binding("tail",1.)
    check(int(tail.x)==29 and tail.z<.00001,key+" tail pivot")
    var largest:=.0
    for j in s.ring_size:
        var phi=TAU*float(j)/s.ring_size
        var diff:float=r.point_on("tail",1.,phi).distance_to(r.point_on("body",.0,phi))
        largest=maxf(largest,diff)
    check(largest<.00004,key+" sacral cross section "+str(largest))
    var limbs=0
    for part in s.surfaces:
        if part.part<1 or part.part>6:continue
        limbs+=1
        var merged:=0
        var foot:=0
        for id in range(part.begin,part.end):
            var hue:float=s.atlas[id*4]
            var mask:float=1.-s.colors[id].a
            if mask>.81:merged+=1
            if hue>.543 and mask>.0:foot+=1
            if id>=part.begin+part.columns:continue
            var p:Vector3=s.verts[id]
            var u=clampf(.5+.5*p.z/r.half,.0,1.)
            var sec:Vector4=r.section(u)
            var phi:=atan2(p.x/sec.x,(p.y-sec.y)/sec.w)
            var cap:Vector3=r.point_on("body",u,phi)
            var depth:float=(p-Vector3(.0,sec.y,p.z)).normalized().dot(p-cap)
            highest=maxf(highest,depth)
        check(merged>1,key+" L"+str(level)+" shared skin near leg "+str(part.part))
        check(foot==0,key+" distal skin")
    if limbs:
        check(covered>4 and outer>2,key+" L"+str(level)+" trunk mask")
        check(highest<-.008,key+" L"+str(level)+" cap "+str(highest))
        if key in ["naked","stalker","grazer","six"]:check(moving>3,key+" active chest")
    if level==0 and key in ["stalker","grazer","six","epic","biped"]:pose_check(s,key)
    print(key," L",level," rims ",covered," falloff ",outer," tension ",moving," open end margin %.4f"%highest)

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if DisplayServer.get_name()=="headless":
        var choices=SET.duplicate()
        if "all" in args:
            for key in Wild.book.bestiary:
                if key not in choices:choices.append(key)
        for key in choices:
            if "only" in args and key not in args:continue
            compare(key,0)
            if key in ["naked","stalker","grazer","six","epic"]:
                compare(key,1)
                compare(key,2)
    else:
        view=View.new()
        add_child(view)
        view.setup()
        view.size=Vector2i(662,432)
        view.msaa_3d=Viewport.MSAA_DISABLED
        view.transparent_bg=false
        view.world.environment.background_color=Color("4c5152")
        for key in SET:
            if key not in args and "all" not in args:continue
            var model=Sculpt.new().run(lineage(key),1 if "light" in args else 0)
            for mode in MODES:
                if mode in args:await proof(model,key,mode)
    print("Shoulder skin ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
