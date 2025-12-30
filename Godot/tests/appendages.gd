extends "res://tests/regalia.gd"
const View=preload("res://ui/specimen.gd")
const Beast=preload("res://actors/beast.gd")
const HAND={"zone":"body","u":.731,"angle":-1.671,"tilt":.638,"roll":.383,"size":1.081,"twist":.471}
const LEG={"zone":"body","u":.484,"angle":-1.478,"tilt":.167,"roll":.186,"size":.983,"twist":.287}
const WIDTH=Vector3(.219,.417,.364)
var view:View
var args=OS.get_cmdline_user_args()

func sample(arm:bool,fitted:bool,mirrored=true)->Dictionary:
    var g=Design.clean(Wild.book.base)
    g.quills=.0
    g.form.crown="bare"
    var item=Design.ornament("pincer" if arm else "strider",mirrored,0)
    item.merge(HAND if arm else LEG,true)
    item.width=1.
    item.stretch=1.
    item.depth=1.
    item.bend=1.
    if fitted:item.limb.merge({"sole":"grip" if arm else "rake","digits":4},true)
    g.decorations=[item]
    return Design.clean(g)

func mesh(kind:String):
    var count=99999
    var shaft_count=99999
    for ext in ["","_game","_light"]:
        var raw=Wild.mesh_data("fauna",Shape.shell_key(kind)+ext)
        check(raw.count<count,kind+" detail order")
        var shafts=Sculpt.Fit.shaft_count(raw.joints)
        check(shafts<shaft_count,kind+" shaft order")
        count=raw.count
        shaft_count=shafts
        var fingers=[0,0]
        var nails=0
        var errors=0
        for id in count:
            var joint=raw.joints[id]
            if joint.x<.0 or joint.x>5. or joint.y<.0 or joint.y>5.:errors+=1
            if joint.z<.0 or joint.z>1.:errors+=1
            if joint.x<3. and id>=shaft_count:errors+=1
            if joint.x>=3. and id<shaft_count:errors+=1
            if joint.w< -1.5:nails+=1
            if joint.x>=4.:fingers[int(joint.x)-4]+=1
            if not raw.norm[id].is_normalized() or not raw.xyz[id].is_finite():errors+=1
        for j in range(0,raw.indices.size(),3):
            var tip=raw.indices[j]>=shaft_count
            for k in 3:
                if (raw.indices[j+k]>=shaft_count)!=tip:errors+=1
                if raw.indices[j+k]>=raw.count:errors+=1
        check(errors==0,kind+" invalid vertices "+str(errors))
        check(nails>9,kind+" nail beds")
        if kind=="pincer":check(mini(fingers[0],fingers[1])>12,"chelae")

func attributes(data:Dictionary,arm:bool):
    var count=[0,0]
    var last=[.0,.0]
    var length=[.0,.0]
    var claws=0
    var faults=0
    var points=data.data
    for side in 2:
        var handle=data.handles[side]
        var first=data.rig.carriers[0][side].chain.first_vertex
        var last_index=first
        for j in range(handle.begin,handle.end):
            last_index=maxi(last_index,points.indices[j])
        for i in range(first,last_index+1):
            var layer=points.rest[4*i+3]
            var a=i*4
            if not points.verts[i].is_finite() or not points.normals[i].is_normalized():faults+=1
            if layer==-7. and points.atlas[a+2]==4.:claws+=1
            if layer<8.5:continue
            count[side]+=1
            var u=points.atlas[a]
            var sn=points.atlas[a+1]
            var cn=points.atlas[a+2]
            var arc=points.atlas[a+3]
            if arc<.0099 or arc>=.26:faults+=1
            if absf(sn*sn+cn*cn-1.)>.0001:faults+=1
            if layer!=(10. if side==0 else 9.):faults+=1
            if u<=.0 or u>1.:faults+=1
            if arc>length[side]:length[side]=arc
            if u>last[side]:last[side]=u
            if points.bones[a]<Wild.BONE_NAMES.size():faults+=1
    check(faults==0,"bad shaft layers "+str(faults))
    check(count[0]>2000 and count[0]==count[1],"shaft symmetry")
    check(last[0]>.999 and last[1]>.999,"station at wrist")
    check(length[0]>.019 and length[1]>.019,"arc distance")
    check(claws>37,"toe or finger hooks")
    if arm:
        for side in 2:
            var slot=data.rig.carriers[0][side]
            check(slot.count==6,"automatic chelae hinge count")

func verify_motion(g:Dictionary,actor:Beast):
    var arm=g.decorations[0].type=="pincer"
    var raw=Wild.mesh_data("fauna","appendant_pincer" if arm else "appendant_strider")
    var nails=[-1,-1]
    if arm:
        for i in raw.count:
            var id=int(raw.joints[i].x)-4
            if id<0:continue
            var last=nails[id]
            if last==-1 or raw.xyz[i].y>raw.xyz[last].y:nails[id]=i
    var ref=Sculpt.new().run(g)
    attributes(ref,arm)
    # After undo the rig was made without a mesh. Recover this limb's
    # own span before picking a triangle on either mirrored side.
    var cache=preload("res://ui/sculpt_cache.gd").new()
    cache.remember(ref)
    var copy=cache.recall(g)
    check(not copy.is_empty() and copy.rig!=ref.rig,"fresh rig on recall")
    if copy.is_empty():return
    for side in 2:
        var mount=copy.rig.carriers[0][side]
        var handle=copy.handles[side]
        var tri=handle.begin+3*floori((handle.end-handle.begin)*.161/3.)
        var contact=Grafts.hit(mount,handle,tri,copy.data,WIDTH,g.decorations[0])
        var anchor=mount.chain.contact(contact.site.get("guide",{}))
        var p=Vector3.ZERO
        for k in 3:p+=copy.data.verts[copy.data.indices[tri+k]]*WIDTH[k]
        check(not anchor.is_empty() and anchor[0].distance_to(p)<.00001,"recalled shaft triangle")
    if not failures:ref=copy
    var handles=ref.handles
    var slot=ref.rig.carriers[0][0]
    var tip=0
    var start=handles[0].begin
    var end=handles[0].end
    if arm:
        for j in range(start,end,3):
            var id=ref.data.indices[j]-slot.chain.first_vertex
            if raw.joints[id].x==4. and raw.xyz[id].y>1.603:
                tip=j
                break
    else:tip=start+3*floori((end-start)*.819/3.)
    for j in [tip,start+3*floori((end-start)*.161/3.)]:
        var d=Design.ornament("barbs",true,g.decorations.size())
        var hit=Grafts.hit(slot,handles[0],j,ref.data,WIDTH,g.decorations[0])
        d.merge(hit,true)
        d.size=.114
        g.decorations.append(d)
    g=Design.clean(JSON.parse_string(JSON.stringify(g)))
    check(g.decorations.size()==3,"save size")
    for j in [1,2]:
        check(g.decorations[j].site.has("guide"),"saved attachment triangle")
    for edit in [false,true]:
        if edit:
            g.decorations[0].limb.merge({"bow":.347,"bend":-.231,"ankle":.094,
                "heel":-.184,"jointScale":1.269,"turn":-.317,"tendon":1.251,"paw":1.217},true)
            g.decorations[0].width=1.191
            g.decorations[0].stretch=.743
        var high=Sculpt.new().run(g)
        for level in 3:
            actor.install(high if level==0 else Sculpt.new().run(g,level))
            for side in 2:
                var c=high.rig.carriers[0][side].chain
                for k in [1,2]:
                    var guide=g.decorations[k].site.guide
                    var exact=Vector3.ZERO
                    for j in 3:exact+=high.data.verts[c.first_vertex+int(guide.ids[j])]*guide.mix[j]
                    check(exact.distance_to(actor.r.mounts[k][side].origin)<.00001,"reshaped carrier")
            if not arm:continue
            var gaps=[INF,INF]
            for step in range(9):
                actor.walking=.0
                actor.bite=step/8.
                actor.animate(.621)
                for side in 2:
                    var c=actor.r.carriers[0][side].chain
                    var t0=actor.pose[c.root+4]
                    var t1=actor.pose[c.root+5]
                    check(t0.is_finite() and t1.is_finite(),"finite chela axes")
                    var a=t0*(c.maps[3]*raw.xyz[nails[0]])
                    var b=t1*(c.maps[3]*raw.xyz[nails[1]])
                    var gap=a.distance_to(b)
                    check(gap<=gaps[side]+.00001,"closure curve")
                    gaps[side]=gap
                    if step==0:check(gap>.197,"open hooks")
                    if step==8:check(gap<.069 and gap>.003,"contact gap "+str(gap))
                    var guide=g.decorations[1].site.guide
                    var pin=actor.r.mounts[1][side].origin
                    var bind=actor.r.anchors[1][side]
                    var target=Vector3.ZERO
                    for k in 3:target+=c.maps[3]*raw.xyz[int(guide.ids[k])]*guide.mix[k]
                    check(actor.bound(pin,bind).distance_to(t0*target)<.00001,"hook child joint")
        if arm:
            var replacement=g.duplicate(true)
            replacement.decorations[0].limb.sole="grip"
            replacement.decorations[0].limb.digits=3
            var refit=Sculpt.new().run(replacement)
            check(refit.data.verts.has(refit.rig.mounts[1][0].origin),"finger replacement")

func proof(arm:bool,fit:bool,mode:String):
    var mounted=mode=="mounted"
    var model=Sculpt.new().run(sample(arm,fit,mounted),0,not mounted)
    var phi=-1.11 if not arm else -1.839
    var theta=.189 if not arm else .533
    view.show_model(model,false,phi,theta)
    var a=view.subject
    a.wetness=.622
    a.phase=.732
    a.bite=.991 if mode=="bite" else .0
    a.animate(.931)
    var c=model.rig.carriers[0][0].chain
    var shoulder=c.point(0,a.pose)
    var wrist=c.point(3,a.pose)
    var camera=Vector3(sin(phi)*cos(theta),sin(theta),cos(phi)*cos(theta))
    var aim=shoulder.lerp(wrist,.632)
    var span=maxf(1.632,shoulder.distance_to(wrist)*1.472)
    if mounted:
        camera=Vector3(-.881,.311,.408)
        aim=Vector3(.0,model.rig.core.y-.136,.214)
        span=5.341
    elif mode!="whole":
        aim=wrist
        if arm:
            aim+=(wrist-c.point(2,a.pose))*.591
            camera=a.pose[c.root+3].basis*c.maps[3].basis*Vector3(-.137,.321,.944)
        else:aim+=Vector3(.0,.063,.143)
        span=.794
    view.lens.look_at_from_position(aim+camera.normalized()*.5*span/tan(deg_to_rad(view.lens.fov)*.5),aim)
    for _frame in 2:
        view.render_target_update_mode=SubViewport.UPDATE_ONCE
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var tag=("hand_" if arm else "leg_")+("fitted_" if fit else "original_")+mode
    var result=view.get_texture().get_image().save_png(Wild.captures+tag+".png")
    print("Captured ",tag," ",result)
    check(result==OK,tag+" screenshot")

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if DisplayServer.get_name()=="headless":
        var actor=Beast.new()
        add_child(actor)
        for arm in [false,true]:
            mesh("pincer" if arm else "strider")
            verify_motion(sample(arm,false),actor)
        actor.free()
    else:
        view=View.new()
        add_child(view)
        view.setup()
        view.size=Vector2i(543,464)
        view.msaa_3d=Viewport.MSAA_DISABLED
        view.transparent_bg=false
        view.world.environment.background_color=Color("525958")
        for arm in [false,true]:
            for fit in [false,true]:
                for mode in ["whole","tip","bite","mounted"]:
                    if mode=="bite" and not arm:continue
                    if "all" in args or mode in args:
                        await proof(arm,fit,mode)
    print("Additional limbs ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
