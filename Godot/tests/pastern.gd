extends "res://tests/flexion.gd"
# An optional focused check of the actual articulated skin through
# toe-off, landing and flight. --qa all includes the whole wild roster.
const Family=preload("res://simulation/founders.gd")
var takeoffs:=0
var planted:=0
var floating:=0
var striders:=0
var peak_angle:=.0

# The two triangles in a skin cell share a diagonal. Check both
# against the mean of the normals that will be interpolated in game.
func surface(a,builder,mesh:Dictionary,label:String):
    var cols:int=mesh.columns
    var rows:int=(mesh.end-mesh.begin)/cols
    var p:=PackedVector3Array()
    var n:=PackedVector3Array()
    p.resize(rows*cols)
    n.resize(rows*cols)
    var area:=0
    var negative:=0
    var low:=1.
    for i in range(mesh.begin,mesh.end):
        var j:int=i-mesh.begin
        var t:Transform3D=a.pose[builder.bones[i*4]]
        var u:Transform3D=a.pose[builder.bones[i*4+1]]
        var w:float=builder.weights[i*4+1]
        var v:Vector3=builder.verts[i]
        var normal:Vector3=builder.normals[i]
        p[j]=(t*v).lerp(u*v,w)
        n[j]=(t.basis*normal).lerp(u.basis*normal,w).normalized()
    for row in range(1,rows-2):
        for h in cols:
            var i:=row*cols+h
            var s:=row*cols+(h+1)%cols
            var d:=p[s]-p[i+cols]
            var left:=(p[s]-p[i]).cross(p[i+cols]-p[i]).normalized()
            var right:=(p[i+cols]-p[s+cols]).cross(d).normalized()
            var a0:=left.dot((n[i]+n[s]+n[i+cols]).normalized())
            var a1:=right.dot((n[s]+n[s+cols]+n[i+cols]).normalized())
            area+=2
            low=minf(low,minf(a0,a1))
            if a0<.0:negative+=1
            if a1<.0:negative+=1
    tested+=area
    verify(negative==0 and is_finite(low),"%s folded %d/%d worst %.3f"%[label,negative,area,low])

func track(a,joints:Array,points:Array,label:String,settled:bool):
    var foot:Transform3D=a.pose[joints[3]]
    var heel:Transform3D=a.pose[joints[2]]
    var angle:=heel.basis.z.angle_to(foot.basis.z)
    var aligned:=true
    var peak:=.0
    for j in 3:
        var t:Transform3D=a.pose[joints[j]]
        var u:Transform3D=a.pose[joints[j+1]]
        var q:Vector3=points[j+1]
        if (t*q).distance_to(u*q)>.00004 or not t.is_finite():aligned=false
        peak=maxf(peak,absf(t.basis.determinant()-1.))
    verify(aligned and foot.is_finite(),label+" connected")
    if settled:
        peak_angle=maxf(peak_angle,angle)
        verify(peak<.00009,label+" segment lengths "+str(peak))
        verify(angle<1.013,label+" pastern angle "+str(angle))
        floating+=1

func check_rig(g:Dictionary,key:String):
    var b=Design.clean(g)
    b.form.back="wings"
    var builder=Sculpt.new()
    var a=Beast.new(false)
    a.g=b
    a.r=builder.rig_only(b,0)
    a.browser.fit(a.r)
    a.pose.resize(Wild.BONE_NAMES.size()+a.r.joint_count)
    a.pose.fill(Transform3D.IDENTITY)
    builder.trunk()
    var skin:Dictionary={}
    for i in a.r.legs.size():
        var leg:Dictionary=a.r.legs[i]
        if leg.off or leg.hand:continue
        var marker=builder.surfaces.size()
        builder.leg(i)
        skin[i]=builder.surfaces[marker]
    var children=[]
    for slot in a.r.living:
        if slot.has("chain") and slot.chain.planted:children.append(slot)
    for sample in 36:
        var t:=4.139+.044*sample
        a.phase=TAU*sample/19.
        a.run=1. if sample>=18 else .0
        a.walking=1.
        a.animation_phase=t*4.97
        a.air=minf(smoothstep(2.,10.,float(sample)),1.-smoothstep(24.,33.,float(sample)))
        a.glide=sample>=5 and sample<26
        a.wing_beat=.721 if a.glide else .0
        a.animate(t)
        var settled:bool=a.spread>.99999 and a.air>.99999
        for i in skin:
            var leg:Dictionary=a.r.legs[i]
            var label="%s leg %d at %d"%[key,i,sample]
            track(a,[6+i,12+i,32+i,18+i],[leg.hip,leg.knee,leg.heel,leg.foot],label,settled)
            var cycle:Vector4=Beast.Gait.cycle(a.r,i,a.phase,a.walking,a.run)
            if a.air==.0 and cycle.y<=.0001:
                var sole:Transform3D=a.pose[18+i]
                var at:Vector3=sole*leg.foot
                var expected:Vector3=leg.foot+Vector3(.0,.0,cycle.x)
                verify(at.distance_to(expected)<.00003 and sole.basis.is_equal_approx(Basis.IDENTITY),label+" unchanged plant")
                planted+=1
            if sample in [7,10,13,17,21,24,28,30]:
                surface(a,builder,skin[i],label)
                poses+=1
        for item in children:
            var j:int=item.index
            track(a,[j,j+1,j+2,j+3],item.chain.points,key+" purchase "+str(j),settled)
            striders+=1
    takeoffs+=1
    a.free()

func _ready():
    var fitted=Family.design("stalker")
    var part=Design.ornament("strider",true,fitted.decorations.size())
    part.merge({"zone":"body","angle":-1.481,"u":.508,"size":.931,"tilt":.243,"twist":.254,"roll":.212,"plant":true},true)
    fitted.decorations.append(part)
    check_rig(fitted,"fitted")
    check_rig(Family.design("piper"),"piper")
    check_rig(Colossus.genome(),"epic")
    for id in Wild.book.bestiary:
        if "all" in args or id in ["brist","nautil","pipkin","grazer","leviathan"]:check_rig(Wild.book.bestiary[id].look,id)
    verify(planted>0 and floating>100 and striders>=72 and tested>500000,"coverage")
    print("Pastern ",takeoffs," forms, ",planted," contacts, ",floating," gliding joints, ",striders," graft poses, ",tested," skin triangles, peak angle ",rad_to_deg(peak_angle))
    print("Airborne legs ",passed," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
