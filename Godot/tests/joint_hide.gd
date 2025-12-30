extends Node
# Geometric checks for the player's articulated hide and osteoderms.
# Sample both sides after arbitrary, one-sided sculpt edits. Reconstruct
# posed surfaces on the CPU to catch folded plate margins in a stride.
const Sculpt=preload("res://actors/sculpt.gd")
const Origin=preload("res://simulation/founders.gd")
const Beast=preload("res://actors/beast.gd")
const Field=preload("res://simulation/sculpt_field.gd")
var checks:=0
var failures:=0
var faces:=0
var leg_samples:=0
var worst_error:=.0

func verify(ok:bool,reason:String):
    checks+=1
    if not ok:
        failures+=1
        if failures<11:push_error(reason)

func verify_socket(s:Sculpt):
    for part in s.surfaces:
        if part.part<1 or part.part>6:continue
        var rig=s.r
        var leg:int=part.part-1
        var largest:=.0
        var split:=0
        for id in range(part.begin,part.end):
            var i:int=id*4
            var u:float=s.atlas[i]
            var phi:=atan2(s.atlas[i+1],s.atlas[i+2])
            var surface:=rig.leg_point(leg,u,phi)
            var gap:float=surface[0].distance_to(s.verts[id])
            largest=maxf(gap,largest)
            var pair:Vector3=surface[1]
            if s.bones[i]!=int(pair.x) or s.bones[i+1]!=int(pair.y) or absf(s.weights[i+1]-pair.z)>.0002:
                split+=1
            leg_samples+=1
        worst_error=maxf(worst_error,largest)
        verify(largest<.0003,"socket mismatch on limb %d, %.6f m"%[leg,largest])
        verify(split==0,"socket bindings on limb %d"%leg)

# A cut end above the hide reads as a separate rectangular tab.
# Sample the ring around the top of the neck and the first three
# thoracic plates, including both edges of each of those rings.
func check_beds(s:Sculpt):
    const NAPE_COLS=12
    const NAPE_ROWS=14
    const BEDS=[.99,.942,.942]
    for part in ["dorsal","nape"]:
        verify(s.organs.has(part),"no "+part+" geometry for fitted stems")
        if not s.organs.has(part):continue
        var organ=s.organs[part]
        var spine=part=="nape"
        var n=NAPE_COLS if spine else Sculpt.Carapace.SECTIONS[0]
        var rows=NAPE_ROWS if spine else Sculpt.Carapace.STATIONS[0].size()
        var highest:=-INF
        for i in (7 if spine else BEDS.size()):
            var u:float=.913-.126*i if spine else BEDS[i]
            var section:=s.r.throat_section(u) if spine else s.r.section(u)
            var axis:=Vector3(0.,section.y,section.z)
            var first:int=organ.base+i*n*rows
            for j in n:
                var p:Vector3=s.verts[first+j]
                var h:Vector3=s.r.neck_point(u,.0) if spine else s.r.point_on("body",u,atan2(p.x/section.x,(p.y-axis.y)/section.w))
                highest=maxf(highest,(p-h).dot((h-axis).normalized()))
        verify(highest<-.003,"%s basal ring exposed, %.4f m"%[part,highest])

func check_shell(s:Sculpt,model:Dictionary,tail_only:=false):
    var a:=Beast.new(false)
    add_child(a)
    a.g=model
    a.r=s.r
    a.browser.fit(a.r)
    a.pose.resize(Wild.BONE_NAMES.size()+a.r.joint_count)
    a.pose.fill(Transform3D.IDENTITY)
    for name in ["dorsal","tailshield"]:verify(name in s.organs,"missing "+name)
    var points:=PackedVector3Array()
    var normals:=PackedVector3Array()
    points.resize(s.verts.size())
    normals.resize(points.size())
    for sample in 7:
        a.relax()
        a.walking=0. if sample==0 else 1.
        a.phase=1.629*sample
        a.run=1. if sample>=4 else .0
        a.animate(1.877)
        for region in s.surfaces:
            if not region.has("organ") or region.organ.surface not in ["dorsal","tailshield"]:continue
            var bed=region.organ
            if tail_only and bed.surface!="tailshield":continue
            for j in range(bed.base,bed.base+bed.count):
                var p:Vector3=s.verts[j]
                var n:Vector3=s.normals[j]
                var t:Transform3D=a.pose[s.bones[4*j]]
                var u:Transform3D=a.pose[s.bones[4*j+1]]
                var w:float=s.weights[4*j+1]
                points[j]=(t*p).lerp(u*p,w)
                normals[j]=(t.basis*n).lerp(u.basis*n,w).normalized()
            var reversed:=0
            var broken:=0
            for j in range(region.first,region.first+region.triangles,3):
                var x:int=s.indices[j]
                var y:int=s.indices[j+1]
                var z:int=s.indices[j+2]
                var at:=points[x]
                var plane:Vector3=(points[z]-at).cross(points[y]-at)
                var normal:Vector3=normals[x]+normals[y]+normals[z]
                if not normal.is_finite() or not plane.is_finite():broken+=1
                if plane.dot(normal)<.0:reversed+=1
                faces+=1
            verify(broken==0,bed.surface+" invalid posed surface")
            verify(reversed==0,"%s pose %d reversed %d"%[bed.surface,sample,reversed])
    a.free()

# A broad, tight curl used to fold back onto the last three shingles.
# Keep the original peeled lip while seating its root beneath the skin.
func check_curl():
    var g=preload("res://simulation/templates.gd").sculpt("bur")
    var meridian:=.453*.261
    var s:=Sculpt.new()
    s.run(g,0,false,true)
    verify(s.organs.has("tailshield"),"curl without tail shield")
    if not s.organs.has("tailshield"):return
    var high:=-INF
    var axis:Vector3=s.r.caudal.point(meridian)
    var section:Basis=s.r.caudal.axes(meridian)
    var radial:=s.r.caudal.radii(meridian)
    for j in Sculpt.Carapace.SECTIONS[1]:
        var root:Vector3=s.verts[s.organs.tailshield.base+j]
        var offset:=section.inverse()*(root-axis)
        var angle:=atan2(offset.x/radial.x,offset.y/radial.y)
        var skin:=s.r.caudal.surface(meridian,angle)
        high=maxf(high,(root-skin).dot((skin-axis).normalized()))
    verify(high<-.003,"tail shield root exposed %.4f m"%high)
    check_shell(s,g,true)

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var g:=Origin.design("stalker")
    var high:=Sculpt.new()
    high.run(g,0,false,true)
    verify_socket(high)
    check_beds(high)
    check_shell(high,g)
    check_curl()
    # The muscle field may be mirrored, while hand sculpting is local.
    var changed:=g.duplicate(true)
    var brush=Field.new()
    brush.load_model(changed)
    brush.mirror=false
    brush.dab(1,Vector2(.625,.38),Vector2(2.2,1.1),.833)
    brush.save(changed)
    var edited:=Sculpt.new()
    edited.run(changed,0,false,true)
    verify(high.indices==edited.indices,"brush changed topology")
    verify_socket(edited)
    check_beds(edited)
    var move:=[.0,.0]
    for part in high.surfaces:
        if not (part.part in [1,2]):continue
        var step:int=part.part-1
        for id in range(part.begin,part.end):
            move[step]=maxf(move[step],high.verts[id].distance_to(edited.verts[id]))
    verify(move[0]>.001 and move[1]<.00001,"unilateral brush drift "+str(move))
    for level in [1,2]:
        var low:=Sculpt.new()
        low.run(changed,level,false,true)
        verify_socket(low)
    verify(faces>42000 and leg_samples>12000,"insufficient coverage")
    print("Fitted ",leg_samples," limb points, maximum error %.8f m, "%worst_error,faces," posed plate triangles")
    print("Joint hide ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
