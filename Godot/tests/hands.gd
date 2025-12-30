extends "res://tests/surface_lab.gd"

const Beast=preload("res://actors/beast.gd")
const WIDTH=Vector3(.239,.307,.454)
const VIEWPOINTS={
    "lateral":Vector3(-1.2,.471,.43),
    "underside":Vector3(-.331,-1.,.496),
    "overhead":Vector3(.438,1.,.578),
    "tip":Vector3(-.132,.227,1.),
    "medial":Vector3(.849,-.331,.343),
}
var total=0
var fails=0

func check(ok:bool,detail:String):
    total+=1
    if ok:return
    fails+=1
    if fails<11:push_error(detail)

func hand(id:int,curl:float)->Dictionary:
    var g=beast(false,"adze")
    g.form.crown="bare"
    g.quills=.0
    g.joints[1].mode="hand"
    g.joints[1].palm=-.047
    g.joints[1].base=.427
    g.joints[1].reach=.297
    g.joints[1].turn=-.139
    g.joints[1].sole="grip"
    g.joints[1].digits=id
    g.joints[1].paw=1.317
    g.joints[1].curl=curl
    g.joints[1].nails="hook" if "hook" in args else "short" if "short" in args else "natural"
    return Design.clean(g)

func bind(data:Dictionary,v:int)->Vector3:
    return Vector3(data.bones[4*v],data.bones[4*v+1],data.weights[4*v+1])

func camera(id:String,model:Dictionary):
    var b=view.subject
    view.show_model(model,false,-.721,.197)
    b=view.subject
    b.bite=.999 if 'bite' in args else .0
    b.wetness=.097
    b.animate(.767)
    var wrist:Transform3D=b.pose[20]*b.r.paw_transform(2)
    var box:=AABB(wrist*Vector3(.0,.107,.142),Vector3.ZERO)
    var start=model.data.verts.size()
    var last=-1
    for section in model.surfaces:
        if not section.has("organ") or section.organ.get("leg")!=2:continue
        var q=section.organ
        start=mini(start,q.base)
        last=maxi(last,q.base+q.count)
    for v in range(start,last,7):box=box.expand(b.bound(model.data.verts[v],bind(model.data,v)))
    var aim=box.get_center()
    var span=maxf(.793*wrist.basis.y.length(),box.size.length()*.901)
    for key in VIEWPOINTS:
        if "all" not in args and key not in args:continue
        var to=(wrist.basis*VIEWPOINTS[key]).normalized()
        var top=(wrist.basis.z if absf(VIEWPOINTS[key].y)>.91 else wrist.basis.y).normalized()
        view.lens.look_at_from_position(aim+to*.5*span/tan(deg_to_rad(view.lens.fov)*.5),aim,top)
        for j in 2 if i==0 else 1:
            view.render_target_update_mode=SubViewport.UPDATE_ONCE
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
        var result=view.get_texture().get_image().save_png(Wild.captures+id+"-"+key+".png")
        print("Captured ",id,"-",key," ",result)
        i+=1

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if DisplayServer.get_name()!="headless":
        prepare()
        for digits in [3,4,5]:
            if str(digits) not in args:continue
            for q in ["open","rest","grip"]:
                if q not in args:continue
                var curl={"open":-.219,"rest":.291,"grip":1.067}[q]
                var g=hand(digits,curl)
                var label=q+str(digits)
                var model=times(g,label)
                await camera(label,model)
        print("Done.")
        get_tree().quit()
        return
    coverage()
    coexistence()
    print("Hands ",total," checks, ",fails," failures")
    get_tree().quit(1 if fails else 0)

# Multiple curled rests, nail lengths and mesh levels exercise the same
# skeleton. A grasping hand attached as a planted foot stays rigid.
func coverage():
    for digits in [3,4,5]:
        var g=hand(digits,[-.234,.081,1.089][digits-3])
        g.joints[1].nails=["natural","short","hook"][digits-3]
        for level in 3:
            var s=Sculpt.new()
            s.g=g
            s.f=g.form
            s.lod=level
            var r=Sculpt.Physique.new(g)
            s.r=r
            check(r.joint_count==6,"two three-joint hands")
            for id in [2,3]:
                var first=s.verts.size()
                s.pads_for(id)
                var start=r.legs[id].fingers
                check(start==Wild.BONE_NAMES.size()+3*(id-2),"bilateral order")
                var count=[0,0,0]
                var vtx=0
                for v in range(first,s.verts.size()):
                    var a=int(s.bones[v*4])
                    var b=int(s.bones[v*4+1])
                    var blend=s.weights[v*4+1]
                    if b>=start and b<=start+2 and blend>.997:count[b-start]+=1
                    if not s.verts[v].is_finite() or not s.normals[v].is_normalized():continue
                    if not a in [18+id,32+id,start]:continue
                    if not b in [18+id,start,start+1,start+2]:continue
                    if blend<.0 or blend>1.:continue
                    vtx+=1
                check(vtx==s.verts.size()-first,"invalid finger vertex or influence")
                check(count[1]>9 and count[2]>(digits-1)*9,"thumb and fingers carry rigid nails")
        g.joints[1].mode="walk"
        var rigid=Sculpt.Physique.new(g)
        check(not rigid.legs[2].has("fingers") and rigid.joint_count==0,"walking on hands")
    var six=hand(3,.0)
    six.form.feet="six"
    for j in six.joints:
        j.mode="hand"
        j.sole="auto"
    check(Sculpt.Physique.new(six).joint_count==18,"six automatic hands")
    six.joints[1].mode="off"
    six.joints[2].sole="rake"
    check(Sculpt.Physique.new(six).joint_count==6,"disabled or raking hands use no finger slots")

# A claw-mounted ornament stays glued to its original triangle, even if
# the playing model is using a coarser LOD or carrying other limbs.
func coexistence():
    var g=hand(5,-.207)
    g.form.back="wings"
    g.flightSurface="drake"
    var arm=Design.ornament("pincer",true,0)
    arm.merge({"zone":"body","u":.656,"angle":-1.531,"tilt":.367,"size":.731},true)
    arm.limb.merge({"digits":4,"sole":"grip","nails":"short"},true)
    var b=Beast.new()
    add_child(b)
    var base=Sculpt.new().run(g)
    var nail:Dictionary
    var first=-1
    for section in base.surfaces:
        if section.get("organ",{}).get("key")!="ungual_grip5":continue
        if section.organ.leg!=2:continue
        nail=section.organ
        first=section.first+9
        break
    check(first!=-1,"missing nails")
    if first<0:
        b.free()
        return
    var horn=Design.ornament("horns",true,1)
    horn.merge(Sculpt.Grafts.native_hit(nail,2,first,base.data,WIDTH,base.rig),true)
    horn.size=.339
    g.decorations=[arm,horn]
    g=Design.clean(JSON.parse_string(JSON.stringify(g)))
    check(g.decorations.size()==2 and g.decorations[1].has("site"),"restore native nail mount")
    var start=Wild.BONE_NAMES.size()+2*Wild.Wings.Patagium.JOINTS
    for lod in 3:
        var rig=Sculpt.new().rig_only(g,lod)
        b.rebuild(g,lod)
        check(rig.joint_count==b.r.joint_count,"preview skeleton count")
        check(b.r.legs[2].fingers==start and b.r.legs[3].fingers==start+3,"wing and hand separation")
        for j in 2:
            var carrier=b.r.carriers[0][j]
            check(carrier.start==start+6+j*7 and carrier.count==7,"placed hands after native hands")
            check(b.r.anchors[1][j].y==start+2+3*j or b.r.anchors[1][j].x==start+2+3*j,"nail binding")
        var finger=base.data.verts[base.data.indices[first]]
        var thumb=base.data.verts[nail.base+nail.count-1]
        var local=b.r.legs[2].palm.affine_inverse()
        var rest_finger=local*finger
        var rest_thumb=local*thumb
        for frame in 11:
            b.phase=TAU*frame*.1
            b.walking=sin(b.phase*.5)
            b.bite=frame*.1
            b.animate(.081*frame)
            for t in b.pose:check(t.is_finite(),"non-finite joint motion")
            var contact=b.bound(b.r.mounts[1][0].origin,b.r.anchors[1][0])
            var actual=Vector3.ZERO
            for k in 3:
                var v=base.data.indices[first+k]
                actual+=WIDTH[k]*b.bound(base.data.verts[v],bind(base.data,v))
            check(contact.distance_to(actual)<.00003,"nail graft slipped")
            var wrist=local*b.pose[20].affine_inverse()
            var end=wrist*(b.pose[start+2]*finger)
            var opposed=wrist*(b.pose[start+1]*thumb)
            if frame==0:
                check(end.distance_to(rest_finger)<.00001 and opposed.distance_to(rest_thumb)<.00001,"open rest")
            if frame==10:
                check(end.y<rest_finger.y-.11 and end.z<rest_finger.z-.11,"folds down and back")
                check(end.distance_to(rest_finger)>.19,"clench")
                check(opposed.x<rest_thumb.x-.081,"thumb opposition")
    b.free()
