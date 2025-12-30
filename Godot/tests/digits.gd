extends Node
# Inspect the actual deformed geometry at the builder's curl and talon
# limits, including the autonomous grip layered on top of the resting pose.
# --qa              Full library, moving pincers, clenching and claw limits.
# --qa stress       Additionally sweep all toe counts and intermediate sizes.
# --qa rest         Only the authored meshes and the paired ornament hinges.
const Sculpt=preload("res://actors/sculpt.gd")
const Design=preload("res://simulation/designs.gd")
const Giant=preload("res://actors/colossus.gd")
const Joint=preload("res://simulation/appendages.gd")
var errors:=0
var checked:=0
var poses:=0
var stress:bool="stress" in OS.get_cmdline_user_args()
var folded:=0
var debug:bool="debug" in OS.get_cmdline_user_args()

func require(test:bool,label:String):
    if test:return
    errors+=1
    if errors<12:push_error(label)

func examine(p:PackedVector3Array,n:PackedVector3Array,tri:PackedInt32Array,label:String,begin:int=0,end:int=-1):
    var first:=-1
    var reversed:=0
    var collapsed:=0
    var deep:=1.
    var limit:=tri.size() if end<0 else end
    require(begin<limit and begin%3==0 and limit%3==0,label+" missing or incomplete triangles")
    for k in range(begin,limit,3):
        var a:=tri[k]
        var b:=tri[k+1]
        var c:=tri[k+2]
        var face:=(p[c]-p[a]).cross(p[b]-p[a])
        var normal:=(n[a]+n[b]+n[c])
        if not face.is_finite() or not normal.is_finite() or face.length_squared()<=.0:
            collapsed+=1
        elif face.dot(normal)<=.0:
            var cosine:=face.normalized().dot(normal.normalized())
            reversed+=1
            if cosine<deep:
                deep=cosine
                first=a
    var detail:="%s  count %d  backward %d  collapsed %d  minimum %.3f  at %d"%[label,(limit-begin)/3,reversed,collapsed,deep,first]
    if debug and reversed+collapsed>0:print(detail)
    require(reversed+collapsed==0,detail)
    checked+=int((limit-begin)/3)
    poses+=1
    folded+=reversed+collapsed

func materials():
    for form in Joint.DIGITS:
        for count in Joint.DIGITS[form]:
            for detail in ["","_game","_light"]:
                for part in ["sole_","ungual_"]:
                    var key=part+form+str(count)+detail
                    var d=Wild.mesh_data("fauna",key)
                    examine(d.xyz,d.norm,d.indices,key)
    for shape in ["appendant_pincer","appendant_strider"]:
        for detail in ["","_game","_light"]:
            var key=shape+detail
            var d=Wild.mesh_data("fauna",key)
            examine(d.xyz,d.norm,d.indices,key)

func sculpt(g:Dictionary,level:int):
    var s=Sculpt.new()
    s.g=g
    s.f=g.form
    s.r=Sculpt.Physique.new(g)
    s.lod=level
    return s

func skin(s,pose:Array,start:int,end:int,p:PackedVector3Array,n:PackedVector3Array):
    for k in range(start,end):
        var a:Transform3D=pose[s.bones[4*k]]
        var b:Transform3D=pose[s.bones[4*k+1]]
        var w:float=s.weights[4*k+1]
        var v:Vector3=s.verts[k]
        var q:Vector3=s.normals[k]
        p[k]=(a*v).lerp(b*v,w)
        n[k]=(a.basis*q).lerp(b.basis*q,w).normalized()

func pose_hand(g:Dictionary,level:int,fitted:bool):
    var s=sculpt(g,level)
    var wrist=20
    var finger=0
    var knuckle:Vector3
    var palm:Transform3D
    var first:=0
    var stop:=-1
    var offset:=0
    var style=g.joints[1]
    if fitted:
        s.decoration(0)
        var arm=s.r.carriers[0][0].chain
        first=arm.section.first
        stop=s.marks[0].end
        offset=arm.section.base
        wrist=arm.root+3
        finger=arm.root+4
        knuckle=arm.knuckle
        palm=arm.palm
        style=arm.foot.joints
    else:
        s.pads_for(2)
        var limb=s.r.legs[2]
        finger=limb.fingers
        knuckle=limb.knuckle
        palm=limb.palm
    var label:="%s grip%d curl %.3f L%d"%["fitted" if fitted else "native",style.digits,style.curl,level]
    var poses_local=[]
    poses_local.resize(Wild.BONE_NAMES.size()+s.r.joint_count)
    poses_local.fill(Transform3D.IDENTITY)
    var p:PackedVector3Array=s.verts.duplicate()
    var n:PackedVector3Array=s.normals.duplicate()
    examine(p,n,s.indices,label+" rest",first,stop)
    for amount in [.471,1.]:
        Sculpt.Fit.close_fingers(poses_local,wrist,finger,palm,knuckle,style.curl,amount)
        skin(s,poses_local,offset,s.verts.size(),p,n)
        examine(p,n,s.indices,label+" grasp "+str(amount),first,stop)

func clenches():
    var g=Design.clean(Wild.book.base)
    g.clawSize=1.38
    var d=Design.ornament("pincer",false,0)
    d.merge({"zone":"body","u":.731,"angle":-1.671,"tilt":.638,"roll":.383,"size":1.081,"twist":.471},true)
    for fitted in [false,true]:
        g.decorations=[d] if fitted else []
        var j=d.limb if fitted else g.joints[1]
        j.sole="grip"
        j.nails="hook"
        if not fitted:j.mode="hand"
        for num in Joint.DIGITS.grip:
            j.digits=num
            for curl in [Joint.RANGES.curl[1],.476,Joint.RANGES.curl[2]]:
                j.curl=curl
                for level in 3:pose_hand(g,level,fitted)

func hinges():
    # Off-centre placement, an asymmetric stride and both sides of the
    # same ornament. Inspect the distal section of the moving arm while
    # closing around its edited pivot. The shaft has its own flex test.
    for kind in ["pincer","strider"]:
        var g=Design.clean(Wild.book.base)
        var d=Design.ornament(kind,true,0)
        d.merge({"zone":"body","u":.668,"angle":-1.541,"tilt":.426,"roll":.269,"size":1.162,"twist":.318},true)
        g.decorations=[d]
        for stretch in [.786,1.326]:
            d.width=stretch
            d.stretch=1./stretch
            d.limb.merge({"ankle":.091,"heel":-.186,"jointScale":1.247,"turn":-.337,"tendon":1.218,"paw":1.213},true)
            for level in 3:
                var s=sculpt(g,level)
                s.decoration(0)
                var raw=Wild.mesh_data("fauna","appendant_"+kind+["","_game","_light"][level])
                var shaft=Sculpt.Fit.shaft_count(raw.joints)
                var first:=0
                while first<raw.indices.size() and raw.indices[first]<shaft:first+=3
                require(first>0 and first<raw.indices.size(),kind+" missing distal surface")
                for side in 2:
                    var arm=s.r.carriers[0][side].chain
                    var start=s.marks[side].begin+first
                    var stop=s.marks[side].end
                    var label:="%s side %d width %.3f L%d"%[kind,side,d.width,level]
                    var p:PackedVector3Array=s.verts.duplicate()
                    var n:PackedVector3Array=s.normals.duplicate()
                    examine(p,n,s.indices,label+" rest",start,stop)
                    if kind=="strider":continue
                    var bind=[]
                    bind.resize(Wild.BONE_NAMES.size()+s.r.joint_count)
                    bind.fill(Transform3D.IDENTITY)
                    for amount in [.0,1.]:
                        arm.chela_pose(bind,amount)
                        skin(s,bind,arm.first_vertex+shaft,arm.first_vertex+raw.count,p,n)
                        examine(p,n,s.indices,label+" hinge "+str(amount),start,stop)

func lengths():
    for giant in [false,true]:
        var g=Giant.genome() if giant else Design.clean(Wild.book.base)
        var j=g.joints[0]
        j.mode="walk"
        for shape in Joint.DIGITS:
            j.sole=shape
            var limits=Wild.book.limits.clawSize
            for variant in Joint.DIGITS[shape] if stress else [Joint.NATURAL[shape]]:
                j.digits=variant
                # Short nails scale by .49. Include both ends of their
                # rounded bevel and its transition to the uncut surface.
                var reaches=[limits[1],.327,.513,.778,.927,1.094,1.181,1.281,1.497,limits[2]] if stress else [limits[1],limits[2]]
                for reach in reaches:
                    g.clawSize=reach
                    g.toeSpread=Wild.book.limits.toeSpread[1 if reach<.513 or (reach>1. and reach<1.47) else 2]
                    for mode in ["short","hook"]:
                        j.nails=mode
                        for level in 3:
                            var s=sculpt(g,level)
                            s.pads_for(0)
                            var code=shape+str(j.digits)+["","_game","_light"][level]
                            var pad=Wild.mesh_data("fauna","sole_"+code)
                            var label:="%s %s %s %.3f"%["giant" if giant else "native",code,mode,g.clawSize]
                            examine(s.verts,s.normals,s.indices,label+" skin",0,pad.indices.size())
                            examine(s.verts,s.normals,s.indices,label+" nail",pad.indices.size())

func _ready():
    materials()
    hinges()
    if not "rest" in OS.get_cmdline_user_args():
        clenches()
        lengths()
    print("Digits ",poses," surfaces, ",checked," triangles, ",folded," collapsed or reversed, ",errors," failures")
    get_tree().quit(1 if errors else 0)
