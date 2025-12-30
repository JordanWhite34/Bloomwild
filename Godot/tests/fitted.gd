extends "res://tests/joints.gd"
const Sculpt=preload("res://actors/sculpt.gd")
const Beast=preload("res://actors/beast.gd")
const Joints=preload("res://simulation/appendages.gd")
const Terrain=preload("res://tests/footing.gd")
const LEG={"zone":"body","angle":-1.481,"u":.508,"size":.931,"tilt":.243,"twist":.254,"roll":.212,"plant":true}
const ARM={"zone":"body","u":.717,"angle":-1.694,"tilt":.531,"roll":-.31,"size":.843,"twist":.343}

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    validation()
    shapes()
    var owned=Wild.book.defaultParts.duplicate()
    for part in ["strider","pincer"]:owned.append(Parts.shop_name(part))
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Longstep","owned":owned,"dna":0},6,"Details")
    e.s.stopped=true
    e.s.t=.641
    for kind in ["strider","pincer"]:
        await customize(kind)
        var draft=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft)))
        if kind=="strider":footing(draft)
        stack(draft)
        e.s.show_angle("Whole")
        e.act("action:Idle")
        e.s.stopped=true
        e.act("remove")
    print("Fitted limbs passed")
    get_tree().quit()

func validation():
    var old=Design.ornament("strider",true,0)
    old.erase("limb")
    var arm=Design.ornament("pincer",false,1)
    arm.limb={"sole":"hoof","nails":[],"digits":5,"paw":INF,"turn":-99,"curl":0.5,"bend":"x","mode":"off"}
    var g=Design.clean({"form":{},"decorations":[old,arm,{"type":"eyes","limb":{"digits":3}}]})
    assert(g.decorations[0].limb==Joints.fitted())
    var j=g.decorations[1].limb
    assert(j.sole=="hoof" and not j.digits and j.nails=="natural" and j.turn==Joints.RANGES.turn[1])
    assert(j.paw==1. and j.bend==.0 and j.curl==.5 and not j.has("mode"))
    assert(not g.decorations[2].has("limb"))
    var leg=g.decorations[0]
    leg.merge(LEG,true)
    leg.limb.bow=.82
    leg.limb.heelSpan=-.24
    leg.limb.bend=-.394
    leg.limb.heel=.409
    var rig=Sculpt.new().rig_only(g,0)
    for socket in rig.carriers[0]:
        var chain=socket.chain
        var p=chain.points
        assert(chain.knee_at(p[0],p[2]).distance_to(p[1])<.0001)

func shapes():
    # Exercise every exported shaft, pad and nail combination, including
    # the cap boundary in the two independently decimated meshes.
    var g=Design.clean(Wild.book.base)
    var tested=0
    for kind in ["strider","pincer"]:
        var d=Design.ornament(kind,true,0)
        d.merge(LEG if kind=="strider" else ARM,true)
        d.limb.merge({"paw":1.33,"nails":"hook","curl":.62,"bend":-.26,"bow":.23},true)
        g.decorations=[d]
        for form in Joints.DIGITS:
            d.limb.sole=form
            for count in Joints.DIGITS[form]:
                d.limb.digits=count
                var last=INF
                for level in 3:
                    var m=Sculpt.new()
                    m.g=g
                    m.f=g.form
                    m.r=Sculpt.Physique.new(g)
                    m.lod=level
                    m.decoration(0)
                    assert(m.verts.size()<last)
                    last=m.verts.size()
                    for i in m.verts.size():assert(m.verts[i].is_finite() and m.normals[i].is_finite())
                    for i in m.indices:assert(i>=0 and i<m.verts.size())
                    for bone in m.bones:assert(bone>=0 and bone<Wild.BONE_NAMES.size()+m.r.joint_count)
                    for carrier in m.r.carriers[0]:
                        var section=carrier.chain.section
                        assert(section.base<section.nail_base and section.nail_base<section.end)
                    tested+=1
    print("Fitted extremities ",tested)

func pin(j:int)->Dictionary:
    for p in e.s.pins:
        if p.type=="fit_joint" and p.joint==j:return p
    return {}

func pose_shot(label:String):
    e.s.stopped=true
    e.s.dirty=true
    await capture(label)

func manipulate(j:int,delta:Vector2):
    var p=pin(j)
    var before=e.w.selected.limb.duplicate()
    var history=e.w.prior.size()
    assert(p and p.point.y>=112. and p.point.y<=e.s.size.y-145.)
    await drag(p.point,p.point+delta)
    await pose_shot(e.w.selected.type+("-mirror" if p.flip else "")+"-joint"+str(j))
    assert(e.fitted_joint==j and e.w.prior.size()==history+1)
    assert(pin(j).point.distance_to(p.point+delta)<2.)
    var after=e.w.selected.limb.duplicate()
    assert(before!=after and e.w.price==0)
    e.act("undo")
    assert(e.w.selected.limb==before)
    e.act("redo")
    assert(e.w.selected.limb==after)
    for i in 3:await get_tree().process_frame

func customize(kind:String):
    var hand=kind=="pincer"
    var native=e.w.draft.joints.duplicate(true)
    e.place_detail(kind,ARM if hand else LEG)
    e.s.show_angle("Whole")
    await pose_shot(kind+"-transform")
    assert(e.s.tweak and e.s.gizmos.size()>=3 and e.w.selected.mirrored)
    e.act("limb_page:Joints")
    await pose_shot(kind+"-handles")
    assert(e.s.focus=="Attachment" and e.s.gizmos.is_empty())
    assert(e.s.actor.r.carriers[0].size()==2)
    var original=e.s.actor.r.carriers[0][1].chain.points.duplicate()
    await manipulate(1,Vector2(24,32) if hand else Vector2(42,-26))
    await manipulate(2,Vector2(31,-24) if hand else Vector2(-37,21))
    await manipulate(3,Vector2(-26,-20) if hand else Vector2(42,13))
    var other=e.s.actor.r.carriers[0][1].chain.points
    for i in range(1,4):assert(other[i].distance_to(original[i])>.008)
    if not hand:
        assert(is_equal_approx(original[3].y,other[3].y))
        # Turn to the mirrored side and switch off ground contact.
        e.s.show_angle("Side")
        e.s.yaw=PI*.5
        for i in 3:await get_tree().process_frame
        e.act("limb_page:Joints")
        e.act("plant")
        await pose_shot("strider-free")
        assert(not e.s.actor.r.carriers[0][1].chain.planted and pin(3).flip)
        await manipulate(3,Vector2(-15,-11))
        assert(absf(e.w.selected.limb.palm)>.001)
        e.act("undo")
        e.act("plant")
        e.s.show_angle("Whole")
        for i in 3:await get_tree().process_frame
    e.act("limb_page:Tip")
    e.act("f_sole:grip" if hand else "f_sole:bird")
    e.act("f_digits:5" if hand else "f_digits:4")
    e.act("f_nails:hook")
    await pose_shot(kind+"-tip")
    assert(e.s.pins.is_empty())
    e.s.begin(e.s.size*.5,MOUSE_BUTTON_LEFT,false,false)
    assert(e.s.dragging=="orbit")
    e.s.finish()
    var style=e.w.selected.limb
    assert(style.nails=="hook" and style.digits==(5 if hand else 4))
    if hand:
        e.act("action:Bite")
        e.s.clock=.306
        await pose_shot("pincer-clasp")
        assert(e.s.actor.bite>.98)
        e.act("action:Idle")
        e.s.stopped=true
        e.w.start()
        e.change_held("f_curl",.648)
        e.end_edit()
        await pose_shot("pincer-curl")
    e.act("handles")
    assert(e.limb_page=="Joints")
    await pose_shot(kind+"-custom")
    e.act("handles")
    await pose_shot(kind+"-rest")
    e.act("action:Walk")
    e.s.clock=.419
    await pose_shot(kind+"-walk")
    assert(e.w.draft.joints==native and e.w.price==0 and e.w.restriction.is_empty())
    e.act("copy")
    e.act("reset_fit")
    assert(e.w.ornaments[0].limb!=e.w.ornaments[1].limb and e.w.price==0)
    e.act("remove")
    assert(e.w.selected.limb==style)
    e.act("limb_page:Transform")
    await pose_shot(kind+"-ring")
    assert(e.s.tweak and e.s.gizmos.size()>=3)

func footing(g:Dictionary):
    var a=Beast.new()
    add_child(a)
    var d=g.decorations[0]
    var worst=.0
    var tested=0
    for form in ["auto","hoof","bird"]:
        d.limb.sole=form
        d.limb.digits=Joints.NATURAL.get(form,0)
        a.rebuild(g,0)
        a.ground_enabled=true
        for at in Terrain.PICK:
            if Wild.soil(at)<0:continue
            a.position=Wild.point(at)
            a.surface_y=a.position.y
            for step in 8:
                a.rotation.y=step*TAU/8
                a.animate(.19*step)
                for m in a.r.living:
                    var toe=a.transform*m.chain.point(3,a.pose)
                    worst=maxf(worst,absf(toe.y-m.toe.y-Wild.soil(Wild.pos(toe))))
                    tested+=1
        a.ground_enabled=false
        a.walking=1.
        for step in 32:
            a.phase=step*TAU/32
            a.animate(.0)
            for m in a.r.living:
                var planted=m.chain.point(3,a.pose)
                assert(planted.y>=m.toe.y-.0001)
        a.relax()
    print("Added contacts ",tested,"  peak error ",worst)
    assert(worst<.051)
    a.queue_free()

func child(g:Dictionary,assembly:Dictionary,parent:int,side:int,tri:int):
    var d=Design.ornament("eyes",true,g.decorations.size())
    d.size=.219
    var carrier=assembly.rig.carriers[parent][side]
    var handle=assembly.handles[2*parent+side]
    var hit=Design.Grafts.hit(carrier,handle,tri,assembly.data,Vector3(.16,.31,.53),g.decorations[parent])
    d.merge(hit,true)
    g.decorations.append(d)

func stack(g:Dictionary):
    # Pick the mirrored nail, a pad and a point on the shaft. Put a
    # fourth ornament on the first child, then reshape the original.
    var first=Sculpt.new().run(g,0)
    var section=first.rig.carriers[0][1].chain.section
    child(g,first,0,1,section.nail_index+30)
    child(g,first,0,1,section.first+3*floori((section.nail_index-section.first)*.24))
    var start=first.handles[0].begin
    var shaft=first.rig.carriers[0][0].chain.section.first-start
    var tri=start+3*floori(.139*shaft)
    child(g,first,0,0,tri)
    var nested=Sculpt.new().run(g,0)
    child(g,nested,1,0,nested.handles[2].begin+9)
    g=Design.clean(JSON.parse_string(JSON.stringify(g)))
    assert(g.decorations[1].site.contact.surface=="digits" and g.decorations[2].site.contact.surface=="pads")
    assert(not g.decorations[3].site.has("contact") and g.decorations[4].site.parent==1)
    var rejected=g.decorations[1].site.duplicate(true)
    rejected.contact.ids[2]=-1
    assert(not Design.Grafts.clean(rejected,1).has("contact"))
    var d=g.decorations[0]
    d.width=1.31
    d.twist=.45
    d.limb.merge({"paw":1.28,"turn":.49,"curl":.877,"bend":-.274,"bow":.127},true)
    var high=Sculpt.new().run(g,0)
    var refs=high.rig.mounts
    for j in 2:
        var chain=high.rig.carriers[0][1-j].chain
        for id in [1,2]:
            var contact=g.decorations[id].site.contact
            var offset=chain.section.nail_base if id==1 else chain.section.base
            var sample=Vector3.ZERO
            for k in 3:sample+=high.data.verts[offset+int(contact.ids[k])]*contact.mix[k]
            assert(refs[id][j].origin.distance_to(sample)<.00001)
        # The child now has a moving eye and a socket. The grandchild
        # sits on the fixed rim of the socket, which follows the nail.
        var eye=high.rig.carriers[1][j].eye
        var bind=high.rig.anchors[4][j]
        assert(int(bind.x)==eye.support and bind.z==0.)
        var h=high.handles[2+int(j)]
        var surface=Vector3.ZERO
        var mix=[.16,.31,.53] if eye.mirrored==high.rig.carriers[1][0].eye.mirrored else [.31,.16,.53]
        for k in 3:surface+=high.data.verts[high.data.indices[h.begin+9+k]]*mix[k]
        var error=refs[4][j].origin.distance_to(surface)
        assert(error<.00001,"eye rim %.8f at %d"%[error,j])
    var target=Vector3.ZERO
    for k in 3:target+=high.data.verts[high.data.indices[tri+k]]*[.16,.31,.53][k]
    assert(refs[3][0].origin.distance_to(target)<.006)
    var a=Beast.new()
    add_child(a)
    for level in 3:
        a.install(high if level==0 else Sculpt.new().run(g,level))
        for id in range(1,5):
            for j in 2:assert(a.r.mounts[id][j].origin.distance_to(refs[id][j].origin)<.0001)
        a.walking=1.
        for frame in 12:
            a.phase=frame*TAU/12
            a.bite=.5+.5*sin(a.phase)
            a.animate(.067*frame)
            for t in a.pose:assert(t.is_finite())
            for j in 2:
                var chain=a.r.carriers[0][1-j].chain
                var anchor=refs[1][j].origin
                var actual=a.bound(anchor,a.r.anchors[1][j])
                var eye=a.r.carriers[1][j].eye
                assert((a.pose[eye.support]*anchor).distance_to(actual)<.00001)
                var pin=refs[4][j].origin
                assert(a.bound(pin,a.r.anchors[4][j]).distance_to(a.pose[eye.support]*pin)<.00001)
                var digit=g.decorations[1].site.contact
                var offset=high.rig.carriers[0][1-j].chain.section.nail_base
                var exact=Vector3.ZERO
                for k in 3:
                    var id=offset+int(digit.ids[k])
                    var data=high.data
                    var bind=Vector3(data.bones[4*id],data.bones[4*id+1],data.weights[4*id+1])
                    exact+=a.bound(data.verts[id],bind)*digit.mix[k]
                assert(actual.distance_to(exact)<.00001)
                if chain.grasping and a.bite>.95:
                    assert(actual.distance_to(a.pose[chain.root+3]*anchor)>.001)
    a.queue_free()
    var preview=Sculpt.new().rig_only(g,1)
    assert(preview.mounts[4][0].origin.distance_to(refs[4][0].origin)<.0001)
    for style in ["web","auto"]:
        d.limb.sole=style
        d.limb.nails="bare"
        var fallback=Sculpt.new().run(g,0)
        for id in [1,2]:
            var mount=fallback.rig.mounts[id][0].origin
            assert(mount.is_finite() and fallback.data.verts.has(mount))
    print("Stack follows ",d.type)
