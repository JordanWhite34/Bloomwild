extends "res://tests/editor.gd"
const View=preload("res://ui/specimen.gd")
const Beast=preload("res://actors/beast.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Joints=preload("res://simulation/appendages.gd")
const Design=preload("res://simulation/designs.gd")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if Wild.test_run and "--plates" in OS.get_cmdline_user_args() and graphics:
        get_tree().quit(0 if await plates() else 1)
        return
    if not compatibility() or not meshes() or not nails() or not mounts() or not strides() or not forearms():
        get_tree().quit(1)
        return
    if not await studio():
        get_tree().quit(1)
        return
    print("Paw tests passed, 24 forms at 3 mesh levels, legacy mounts and pair editing")
    get_tree().quit()

func compatibility():
    var old=Wild.book.base.duplicate(true)
    old.erase("joints")
    var g=Design.clean(old)
    assert(g.joints[0].sole=="auto" and g.joints[0].nails=="natural")
    var forms={"paws":"paw","webbed":"web","claws":"rake","springs":"spring","six":"paw"}
    for slot in forms:
        g.form.feet=slot
        assert(Joints.sole(g,0)==forms[slot])
        assert(Joints.toes(g,0)==Joints.NATURAL[forms[slot]])
    g.joints[1].mode="hand"
    assert(Joints.sole(g,2)=="grip" and Joints.sole(g,1)=="paw")
    var safe=Joints.clean([{"sole":false,"digits":-1,"nails":[],"curl":INF},
        {"sole":"hoof","digits":5,"curl":87.},{"sole":"grip","digits":3.5}])
    assert(safe[0]==Joints.DEFAULT and safe[1].digits==0 and safe[2].digits==0)
    assert(safe[1].curl==Joints.RANGES.curl[2])
    assert(not Joints.known_foot("../paw_paws") and not Joints.known_foot("sole_web9"))
    return true

func sculpt(g:Dictionary,level:int=0):
    var s=Sculpt.new()
    s.g=g
    s.f=g.form
    s.r=Sculpt.Physique.new(g)
    s.lod=level
    s.pads_for(0)
    return s

func meshes():
    var g=Wild.book.base.duplicate(true)
    var data=g.joints[0]
    data.mode="walk"
    data.nails="natural"
    for shape in Joints.DIGITS:
        data.sole=shape
        for n in Joints.DIGITS[shape]:
            data.digits=n
            var suffix=shape+str(n)
            var previous=99999
            for level in 3:
                var s=sculpt(g,level)
                var tag=["","_game","_light"][level]
                var skin=Wild.mesh_data("fauna","sole_"+suffix+tag)
                var nail=Wild.mesh_data("fauna","ungual_"+suffix+tag)
                assert(s.verts.size()==skin.count+nail.count and s.verts.size()<previous)
                previous=s.verts.size()
                assert(nail.count%n==0 and nail.count/n>10)
                assert(s.indices.size()%3==0 and s.indices.size()>100)
                var lowest=INF
                for i in s.verts.size():
                    var p:Vector3=s.verts[i]
                    lowest=minf(lowest,p.y)
                    assert(p.is_finite() and s.normals[i].is_normalized())
                    assert(s.bones[4*i] in [18,32] and s.bones[4*i+1]==18)
                    assert(is_equal_approx(1.,s.weights[4*i]+s.weights[4*i+1]))
                # Calibrate contact to the sole. A hooked tip never props
                # up the creature or pokes through the support plane.
                assert(lowest>=-.0001 and lowest<.034)
                for i in s.indices:assert(i>=0 and i<s.verts.size())
                if level==0:
                    assert(s.organs.pads0.key=="sole_"+suffix)
                    assert(s.organs.digits0.key=="ungual_"+suffix)
    return true

func nails():
    var g=Wild.book.base.duplicate(true)
    var data=g.joints[0]
    data.sole="bird"
    data.digits=4
    var base=sculpt(g)
    data.nails="short"
    var trimmed=sculpt(g)
    data.nails="hook"
    var bent=sculpt(g)
    var native=Wild.mesh_data("fauna","ungual_bird4")
    var begin=base.organs.digits0.base
    var inverse=base.r.paw_transform(0).affine_inverse()
    var roots=0
    var hallux=false
    for i in native.count:
        var attr=native.joints[i]
        var p:Vector3=inverse*base.verts[begin+i]
        var q:Vector3=inverse*trimmed.verts[begin+i]
        var r:Vector3=inverse*bent.verts[begin+i]
        if attr.y==0:
            assert(p.distance_to(q)<.00001 and p.distance_to(r)<.00001)
            roots+=1
        elif attr.y==1:
            assert((p-q).dot(Vector3(attr.x,0,attr.z))>.001)
            if attr.z<0:
                assert(p.z<q.z)
                hallux=true
        elif absf(attr.y-.5)<.01:assert(r.y>p.y+.032)
    assert(hallux and roots>=4)
    data.nails="bare"
    var bare=sculpt(g)
    assert(not bare.organs.has("digits0") and bare.verts.size()==begin)
    data.sole="hoof"
    data.digits=1
    assert(sculpt(g).organs.digits0.key=="ungual_hoof1")
    data.mode="hand"
    data.sole="grip"
    data.digits=5
    data.nails="natural"
    data.curl=Joints.RANGES.curl[1]
    var opened=sculpt(g)
    data.curl=Joints.RANGES.curl[2]
    var closed=sculpt(g)
    var tip=opened.organs.digits0.base
    inverse=opened.r.paw_transform(0).affine_inverse()
    var first:Vector3=inverse*opened.verts[tip]
    var last:Vector3=inverse*closed.verts[tip]
    var thumb:Vector3=inverse*opened.verts[-1]
    var opposed:Vector3=inverse*closed.verts[-1]
    assert(last.y<first.y-.096 and opposed.x<thumb.x-.08)
    assert(opened.verts[0].distance_to(closed.verts[0])<.00001)
    return true

func forearms():
    var g=Wild.book.base.duplicate(true)
    g.joints[1].mode="hand"
    g.joints[1].bend=-.381
    g.joints[1].palm=.106
    var rig=Sculpt.Physique.new(g)
    for index in [2,3]:
        var limb=rig.legs[index]
        var axis=(limb.heel-limb.knee).normalized()
        var normal=rig.limb_section(index,.552)*Vector3.DOWN
        assert(normal.dot(axis)>.896)
        for j in 8:
            var site=rig.leg_point(index,.552,TAU*j/8.)
            var radial=(site[0]-site[2]).normalized()
            assert(absf(radial.dot(axis))<.33)
        var end=rig.leg_rings[index][-1][0]
        assert(end.distance_to(rig.paw_transform(index)*Vector3(0,.103,.043))<.00001)
    return true

func mounts():
    var g=Wild.book.base.duplicate(true)
    g.decorations=[]
    for key in ["paw_paws","claw_webbed","ungual_gecko5"]:
        var d=Design.ornament("talon",true,g.decorations.size())
        d.site={"surface":"pads" if key=="paw_paws" else "digits","key":key,
            "ids":[0,1,2],"mix":[.3,.4,.3],"parent":-1,"flip":false}
        g.decorations.append(d)
    g=Design.clean(JSON.parse_string(JSON.stringify(g)))
    var saved=g.decorations.duplicate(true)
    assert(saved.size()==3)
    g.joints[0].sole="web"
    for style in ["hook","bare"]:
        g.joints[0].nails=style
        var near=Sculpt.new()
        var output=near.run(g)
        for i in g.decorations.size():
            var item=g.decorations[i]
            var surface="pads" if i==0 or style=="bare" else "digits"
            for side in 2:
                var mapped=near.foot_mount(item,side)
                var section=near.organs[surface+str(side)]
                assert(mapped.site.key==section.key)
                var p=near.verts[section.base+mapped.site.ids[0]]
                assert(output.rig.mounts[i][side].origin.distance_to(p)<.00001)
        for level in [1,2]:
            var r=Sculpt.new().rig_only(g,level)
            for i in g.decorations.size():
                for side in 2:
                    assert(r.mounts[i][side].is_equal_approx(output.rig.mounts[i][side]))
    assert(g.decorations==saved)
    return true

# Measure the deformed tips instead of checking only the foot pivot.
# Very large talons should clear the ground during a recovery step.
func strides():
    var a=Beast.new()
    add_child(a)
    var g=Wild.book.base.duplicate(true)
    for stress in [false,true]:
        if stress:
            g.pawSize=Wild.book.limits.pawSize[2]
            g.toeSpread=Wild.book.limits.toeSpread[2]
            g.clawSize=Wild.book.limits.clawSize[2]
        for shape in Joints.DIGITS:
            for j in g.joints:
                j.sole=shape
                j.mode="walk"
                j.digits=Joints.NATURAL[shape]
                if stress:
                    j.paw=Joints.RANGES.paw[2]
                    j.nails="hook"
            a.rebuild(g,Sculpt.LOW)
            var s=Sculpt.new()
            s.g=g
            s.f=g.form
            s.r=a.r
            for index in [0,2]:
                var start=s.verts.size()
                s.pads_for(index)
                var points=s.verts.slice(start)
                for speed in [.0,1.]:
                    a.walking=1.
                    a.run=speed
                    for k in 24:
                        a.phase=TAU*k/24.
                        a.animate(k*.031)
                        for p in a.pose[18+index]*points:
                            assert(p.y>-.001 and p.is_finite())
    a.queue_free()
    return true

func control(id:String)->Button:
    for b in e.body.get_children():
        if b is Button and b.get_meta("action_id","")==id:return b
    return null

func studio():
    e=Editor.new()
    add_child(e)
    var sample=Wild.book.base.duplicate(true)
    sample.joints=Joints.clean([])
    e.setup({"model":sample,"name":"Mistcoat","owned":Wild.book.defaultParts,"dna":133},6)
    e.s.stopped=true
    var w=e.w
    var traits=Wild.stats(w.draft,6)
    var price=w.price
    var slot=w.draft.form.feet
    e.act("group:Paws")
    await capture("paw-auto")
    assert(control("sole:auto").get_meta("active"))
    for id in ["sole:web","digits:4","nails:hook"]:
        var b=control(id)
        assert(e.bar.get_global_rect().encloses(b.get_global_rect()))
        b.pressed.emit()
        assert(control(id).get_meta("active"))
    await capture("paw-web")
    var leg=e.s.actor.r.legs[0]
    assert(leg.sole=="web" and leg.digits==4 and leg.nails=="hook")
    assert(w.draft.form.feet==slot and price==w.price and traits==Wild.stats(w.draft,6))
    e.act("undo")
    assert(w.joint_set.nails=="natural")
    e.act("redo")
    assert(w.joint_set.nails=="hook")
    e.act("sole:hoof")
    assert(not control("nails:hook") and control("digits:2").get_meta("active"))
    await capture("paw-hoof")
    e.act("pair:1")
    e.act("mode:off")
    assert(not control("sole:web") and control("mode:hand"))
    control("mode:hand").pressed.emit()
    e.act("digits:5")
    e.act("nails:short")
    await capture("paw-hand")
    assert(e.s.focus=="Foot" and e.s.active_pair==1)
    assert(e.s.actor.r.legs[2].sole=="grip")
    e.change_held("j_curl",.846)
    e.end_edit()
    e.act("handles")
    await capture("paw-grasp")
    assert(is_equal_approx(w.joint_set.curl,.846))
    e.act("edit_joints")
    await capture("paw-joints")
    assert(e.group=="Limbs" and w.joint==3 and w.pair==1)
    control("group:Paws").pressed.emit()
    e.act("pair:0")
    e.act("sole:bird")
    e.act("digits:4")
    e.act("nails:hook")
    await capture("paw-bird")
    e.act("foot_view")
    assert(e.s.focus=="Whole")
    await capture("paw-full")
    w.equip("feet","six")
    w.pair=1
    w.foot_style("sole","gecko")
    var reload=Design.clean(JSON.parse_string(JSON.stringify(w.draft)))
    assert(reload.joints==w.draft.joints)
    assert(Joints.sole(reload,0)=="bird" and Joints.sole(reload,1)=="gecko")
    assert(Joints.sole(reload,2)=="grip" and Joints.toes(reload,2)==5)
    w.equip("feet",slot)
    assert(Joints.sole(w.draft,1)=="grip" and Joints.toes(w.draft,1)==5)
    return true

# Run with -- --qa --plates in a rendered editor project to rebuild the
# thumbnails from the same mesh buffers that are used for editing.
func plates():
    var view=View.new()
    add_child(view)
    view.setup()
    view.size=Vector2i(228,101)
    view.lens.projection=Camera3D.PROJECTION_ORTHOGONAL
    var result=Image.create(view.size.x*2,view.size.y*4,false,Image.FORMAT_RGBA8)
    result.fill(Color("152026"))
    var k=0
    for shape in Joints.DIGITS:
        var g=Wild.book.base.duplicate(true)
        g.joints[0].sole=shape
        g.form.coat="#85725c"
        g.form.accent="#be8445"
        g.form.belly="#d5b790"
        g.form.motif="plain"
        var build=Sculpt.new().run(g)
        view.show_model(build,false,-.949,.61)
        var subject=view.subject
        var source=build.mesh.surface_get_arrays(0)
        var subset=PackedInt32Array()
        for segment in build.surfaces:
            if not segment.has("organ") or segment.organ.leg!=0:continue
            var begin=segment.first
            subset.append_array(build.data.indices.slice(begin,begin+segment.triangles))
        assert(not subset.is_empty())
        source[Mesh.ARRAY_INDEX]=subset
        var mesh=ArrayMesh.new()
        var fmt=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source,[],{},fmt)
        subject.body.mesh=mesh
        var pivot=subject.r.paw_transform(0)
        var orientation=Vector3(-.913,.763,.677)
        if shape in ["gecko","web","bird","grip"]:orientation=Vector3(-.722,1.289,.553)
        var axis=pivot.basis.orthonormalized()*orientation.normalized()
        var camera=view.lens
        camera.look_at_from_position(pivot.origin+axis*1.765,pivot.origin)
        var inverse=camera.transform.affine_inverse()
        var box=AABB(inverse*build.data.verts[subset[0]],Vector3.ZERO)
        for id in subset:box=box.expand(inverse*build.data.verts[id])
        var aim=camera.transform*box.get_center()
        camera.look_at_from_position(aim+axis*1.765,aim)
        camera.size=maxf(box.size.y,box.size.x/Vector2(view.size).aspect())*1.104
        for frame in 2:
            view.render_target_update_mode=SubViewport.UPDATE_ONCE
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
        var image=view.get_texture().get_image()
        var status=image.save_webp("res://assets/plates/foot-"+shape+".webp",true,.974)
        assert(status==OK)
        image.convert(Image.FORMAT_RGBA8)
        result.blend_rect(image,Rect2i(Vector2i.ZERO,view.size),Vector2i(k%2,k/2)*view.size)
        k+=1
    result.save_png(Wild.captures+"footplates.png")
    view.queue_free()
    return true
