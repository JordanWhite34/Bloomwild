extends Node
const Start=preload("res://simulation/founders.gd")
const Design=preload("res://simulation/designs.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Beast=preload("res://actors/beast.gd")
const Eye=preload("res://actors/placed_eye.gd")
const Grafts=Design.Grafts
var a=Beast.new()
var checks=0
var failures=0
var probes=0
var optics=0
var args=OS.get_cmdline_user_args()

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        if failures<17:push_error(label)

func creature(kind:String,shape="slit")->Dictionary:
    var g=Start.design("stalker")
    g.vision="blind"
    g.form.crown="bare"
    g.earType="none"
    g.pupil=shape
    var m=Design.ornament(kind,true,0)
    m.merge({"u":.453,"angle":.864,"size":.844,"tilt":.234,
        "roll":-.123,"width":1.28,"depth":.86,"stretch":1.139},true)
    g.decorations=[m]
    return g

func bind_at(s,id:int)->Vector3:
    return Vector3(s.bones[4*id],s.bones[4*id+1],s.weights[4*id+1])

func sample(s,id:int)->Vector3:
    return a.bound(s.verts[id],bind_at(s,id))

# Ray-test the same posed triangles used for hit testing in Parts. A gap
# between the closed lids is visible here even if both hinges have turned.
func visible_lens(s,side:int,profile=.0)->int:
    var handle=s.marks[side]
    var eye=a.r.carriers[0][side].eye
    var local=(a.pose[eye.support]*eye.globe).affine_inverse()
    var faces=PackedVector3Array()
    var points={}
    for i in range(handle.begin,handle.end):
        var id=s.indices[i]
        if not points.has(id):points[id]=local*sample(s,id)
        faces.append(points[id])
    var cast=TriangleMesh.new()
    cast.create_from_faces(faces)
    var count=0
    var dir=Vector3(profile,.0,1.).normalized()
    for j in range(-9,10):
        for i in range(-14,15):
            var pt=Vector3(.072*i,.071*j,.93)
            var hit=cast.intersect_ray(pt+dir*2.,-dir)
            probes+=1
            if not hit:continue
            var id=s.indices[handle.begin+int(hit.face_index)*3]
            if s.rest[4*id+3]<-7.:count+=1
    return count

func direction(eye)->Vector3:
    var ray=(a.pose[eye.start+Eye.LOOK].basis*eye.axis.z).normalized()
    return a.pose[1].basis.inverse()*ray

func exercise(kind:String,shape:String,lod:int):
    var g=creature(kind,shape)
    var s=Sculpt.new()
    a.install(s.run(g,lod))
    a.relax()
    var label=kind+" "+shape+" "+str(lod)
    check(a.r.orbits.is_empty() and a.r.placed_eyes,"native eyes absent")
    check(a.r.joint_count==2*Eye.count(kind),"two independent sockets "+label)
    var rig=Sculpt.new().rig_only(g,lod)
    check(rig.joint_count==a.r.joint_count,"cached rig matches "+label)
    var first=a.r.carriers[0][0].eye
    var pair=a.r.carriers[0][1].eye
    check(first.mirrored!=pair.mirrored,"reflection "+label)
    a.eye_override=.0
    a.aim_offset=Vector2(-.374,.0)
    a.animate(1.377)
    var left=[direction(first),direction(pair)]
    var size=a.pose[first.start+Eye.PUPIL].basis.determinant()
    a.aim_offset=Vector2(.374,.0)
    a.darkness=1.
    a.animate(1.377)
    check(direction(first).x>left[0].x+.02 and direction(pair).x>left[1].x+.02,"same fixation "+label)
    check(a.pose[first.start+Eye.PUPIL].basis.determinant()>1.42*size,"dilation "+label)
    for eye in [first,pair]:
        var support=a.pose[eye.support]
        var center=eye.globe.origin
        for i in [Eye.LOOK,Eye.TOP,Eye.BOTTOM]:
            check((support*center).distance_to(a.pose[eye.start+i]*center)<.0001,"orbital pivot "+label)
    var open=visible_lens(s,0)
    a.eye_override=.52
    a.animate(1.377)
    var half=visible_lens(s,0)
    a.eye_override=1.
    a.animate(1.377)
    var shut=visible_lens(s,0)
    var side=visible_lens(s,1,.84)
    if "--verbose-eye" in args:print(label," ",[open,half,shut,side])
    check(open>160 and half>40 and half<open*.76,"blink covers lens "+label)
    check(shut==0 and side==0,"fully closed "+label+" "+str([shut,side]))
    a.eye_override=-1.
    a.asleep=true
    a.animate(4.931)
    check(a.close_lids==1. and visible_lens(s,1)==0,"sleep "+label)
    a.asleep=false
    a.animate(.8)
    check(a.close_lids==.0,"wake "+label)
    a.animate(3.19)
    check(a.close_lids>.99 and visible_lens(s,0)==0,"automatic blink "+label)
    if a.draw_skin:
        for index in range(first.start,pair.start+Eye.count(kind)):
            var gpu=RenderingServer.skeleton_bone_get_transform(a.skeleton,index)
            check(gpu.is_equal_approx(a.pose[index]),"uploaded skin transform "+label)
    optics+=2

func _ready():
    add_child(a)
    if "--plates" in args:
        await plates()
        get_tree().quit(int(failures>0))
        return
    for kind in ["eyes","stalk"]:
        for shape in Wild.book.pupils:
            for level in 3:exercise(kind,shape,level)
        legacy(kind)
    test_layers()
    extreme()
    population()
    print("Eye sockets ",optics,". Rays ",probes,". Checks ",checks,". Failures ",failures)
    get_tree().quit(int(failures>0))

func attach(g:Dictionary,parent:int,side:int,joint:int,goal:Vector3,kind:String)->Dictionary:
    var s=Sculpt.new()
    var model=s.run(g,0)
    var handle=model.handles[2*parent+side]
    var carrier=model.rig.carriers[parent][side]
    var eye=carrier.eye
    var best=INF
    var target=-1
    for tri in range(handle.begin,handle.end,3):
        var id=s.indices[tri]
        var k=bind_at(s,id)
        if int(k.y if k.z>.5 else k.x)!=carrier.start+joint:continue
        var delta=goal.distance_squared_to(eye.inverse*s.verts[id])
        if delta<best:
            best=delta
            target=tri
    check(target>=0,"target on "+kind)
    var contact=Grafts.hit(carrier,handle,target,model.data,Vector3(.43,.38,.19),g.decorations[parent])
    var m=Design.ornament(kind,true,g.decorations.size())
    m.merge(contact,true)
    g.decorations.append(m)
    return m

func layers():
    var g=creature("stalk")
    var extra=attach(g,0,1,Eye.BULB,Vector3(.0,.997,.069),"eyes")
    extra.merge({"size":.386,"width":1.613,"depth":.573,"twist":.447,"tilt":.231,
        "stretch":.938,"roll":-.318,"tint":"#3cbcbc"},true)
    var lash=attach(g,1,0,Eye.TOP,Vector3(.0,.646,.85),"tufts")
    lash.size=.156
    var stripe=attach(g,0,0,Eye.SHAFT,Vector3(.0,-1.95,-2.27),"gems")
    stripe.size=.194
    return Design.clean(JSON.parse_string(JSON.stringify(g)))

func test_layers():
    var g=layers()
    check(g.decorations.size()==4 and g.decorations[1].site.flip,"nested save and reflection")
    check(g.decorations[1].tint=="#3cbcbc","separate iris dye")
    var original
    for lod in 3:
        var s=Sculpt.new()
        a.install(s.run(g,lod))
        a.relax()
        if lod==0:original=a.r
        var rig=Sculpt.new().rig_only(g,lod)
        var preview=Sculpt.new().run(g,lod,true).rig
        for i in 4:
            for side in 2:
                for r in [a.r,rig,preview]:
                    check(r.mounts[i][side].is_equal_approx(original.mounts[i][side]),"consistent attachment")
                    check(r.anchors[i][side].is_equal_approx(original.anchors[i][side]),"consistent joint")
        for k in 12:
            a.eye_override=.5-.5*cos(k*PI*.2)
            a.walking=.87
            a.run=.614
            a.phase=k*.758
            a.glance=.55*sin(k*.62)
            a.nod=.3*cos(k*.411)
            a.darkness=.5+.5*sin(k*.283)
            a.animate(1.+k*.131)
            for side in 2:
                var parent=a.r.carriers[0][1-side].eye
                var child=a.r.carriers[1][side].eye
                var root=a.r.mounts[1][side].origin
                var pin=a.r.mounts[2][side].origin
                var boss=a.r.anchors[2][side]
                var visible=a.bound(pin,boss)
                check((a.pose[parent.support]*root).distance_to(a.pose[child.start]*root)<.00015,"child follows stalk")
                check((a.pose[child.start+Eye.TOP]*pin).distance_to(visible)<.00015,"lash follows upper lid")
                check(a.pose[child.start+Eye.LOOK].basis.determinant()>.1,"no folded nested eye")

func legacy(kind:String):
    var stalk=kind=="stalk"
    var g=creature(kind)
    var gem=Design.ornament("gems",true,1)
    gem.size=.17
    # Before the articulated bulb, both kinds of eye saved only joint 0.
    gem.site={"parent":0,"flip":false,"weights":[0,0,0],
        "at":[0.,.66,.224] if stalk else [0.,.282,.041],
        "normal":[0.,.6,.8] if stalk else [0.,1.,0.],
        "axis":[0.,.8,-.6] if stalk else [0.,0.,1.]}
    g.decorations.append(gem)
    g=Design.clean(JSON.parse_string(JSON.stringify(g)))
    var original
    for lod in 3:
        var s=Sculpt.new()
        a.install(s.run(g,lod))
        a.relax()
        if lod==0:original=a.r
        for r in [a.r,Sculpt.new().rig_only(g,lod),Sculpt.new().run(g,lod,true).rig]:
            for j in 2:
                var eye=r.carriers[0][j].eye
                var k=r.anchors[1][j]
                var p=r.mounts[1][j].origin
                check(p.distance_to(original.mounts[1][j].origin)<.0001,"same legacy seat")
                check(absf((eye.inverse*p).length()-1.)<.032,"seated on cornea "+kind)
                check(int(k.x)-eye.start in [Eye.LOOK,Eye.PUPIL],"legacy optical binding")
        check(g.decorations[1].site.weights==[0.,0.,0.],"source is immutable")

# Move a nested assembly to several unrelated host surfaces, preserving the
# exact local optical sample even when its eyelid needs a new resting angle.
func extreme():
    var g=layers()
    var mount=g.decorations[0]
    for zone in ["body","head","leg2","foot2","tail"]:
        mount.merge({"zone":zone,"angle":1.518,"twist":-2.347,"width":.334,
            "depth":2.339,"stretch":1.872,"roll":.661,"flip":true},true)
        a.rebuild(g,2)
        a.relax()
        a.walking=1.
        a.bite=.814
        a.phase=.993
        a.glance=-.63
        a.darkness=1.
        a.eye_override=.727
        a.animate(2.591)
        for i in range(1,g.decorations.size()):
            var site=g.decorations[i].site
            for j in 2:
                var parent=a.r.carriers[site.parent][int(bool(j)!=site.flip)].eye
                var where=parent.mount if i==3 else parent.globe
                var point=where*Grafts.vec(site.at)
                var root=a.r.mounts[i][j].origin
                check(point.distance_to(root)<.0001,"reseated "+zone)
                check(a.bound(root,a.r.anchors[i][j]).is_finite(),"finite pose "+zone)
    g.decorations=[]
    for i in Design.MAX_DETAILS:
        var m=Design.ornament("stalk",true,i)
        m.zone="body"
        m.u=(i+1.)/(Design.MAX_DETAILS+1.)
        g.decorations.append(m)
    a.rebuild(g,2)
    a.animate(.718)
    var last=a.r.carriers.back().back().eye
    check(last.support==Wild.BONE_NAMES.size()+Design.MAX_DETAILS*14-1,"last optional joint")
    check(last.support<a.pose.size() and a.pose[last.support].is_finite(),"large saved design")

func population():
    # A custom yearling has inherited eyes and a second, fitted pair.
    var g=creature("eyes")
    g.vision="six"
    for lod in 3:
        var rig=Sculpt.new().rig_only(g,lod)
        var model=Sculpt.new().run(g,lod)
        model.rig=rig
        a.install(model)
        a.relax()
        a.animate(.87)
        check(rig.orbits.size()==6 and rig.placed_eyes,"combined eye sets")
        var pivot=a.pose[1]*rig.head
        var scale=Basis.IDENTITY.scaled(Vector3.ONE*1.181)
        var age=Transform3D(scale,pivot-scale*pivot)
        for k in Wild.HEAD_JOINTS:a.pose[k]=age*a.pose[k]
        for slot in rig.living:a.attachment(slot,.87)
        for c in rig.carriers[0]:
            check(a.pose[c.start].is_equal_approx(a.pose[1]),"yearling carries extra eyes")


# Use the actual skinned model for the two shop miniatures. The fitting
# path isolates a single part and leaves the normal placement code intact.
func plates():
    if DisplayServer.get_name()=="headless":
        check(false,"The plate renderer needs a display")
        return
    var v=preload("res://ui/specimen.gd").new()
    add_child(v)
    v.setup()
    v.size=Vector2i(192,192)
    v.world.environment.ambient_light_energy=.647
    v.lights[1].light_energy=1.52
    for kind in ["eyes","stalk"]:
        var g=creature(kind)
        var stalk=kind=="stalk"
        g.form.motif=Wild.book.patterns[3]
        g.form.coat="#746652"
        var part=Design.ornament(kind,false,0)
        part.merge({"zone":"body","u":.51,"angle":.0,"tilt":.0 if stalk else .91,"size":1.},true)
        g.decorations=[part]
        v.show_model(Sculpt.new().run(g,0,true))
        var b=v.subject
        b.eye_override=.0
        b.animate(1.837)
        var eye=b.r.carriers[0][0].eye
        var basis=(b.pose[eye.start].basis*(eye.holder if stalk else eye.axis)).orthonormalized()
        var focus=b.pose[eye.start]*eye.mount*Vector3(.0,.287,.078) if stalk else b.pose[eye.support]*eye.globe.origin
        var side=.223 if stalk else .294
        var angle=.406 if stalk else .089
        var direction=(basis.z+side*basis.x+angle*basis.y).normalized()
        var d=(.881 if stalk else .533)/(2.*tan(deg_to_rad(v.lens.fov*.5)))
        var up=basis.y+(.223 if stalk else .0)*basis.x
        v.lens.look_at_from_position(focus+d*direction,focus,up)
        v.lights[0].look_at(-(.341*direction+.691*basis.y+.558*basis.x))
        v.lights[1].look_at(-(.618*direction-.18*basis.y-.531*basis.x))
        for i in 2:
            v.render_target_update_mode=SubViewport.UPDATE_ONCE
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
        var photo=v.get_texture().get_image()
        check(photo.save_webp("res://assets/plates/detail-"+kind+".webp",true,.971)==OK,kind+" icon")
        print("Rendered ",kind)
