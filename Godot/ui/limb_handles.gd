extends RefCounted

const Kits=preload("res://ui/kit.gd")
const Fit=preload("res://actors/fitted_limb.gd")

static func end_center(chain:Fit)->Vector3:
    if chain.foot:
        var center=.045 if chain.foot.sole=="hoof" else .163 if chain.hand else .145
        return chain.palm*Vector3(0,.097,center)
    return chain.maps[3]*Vector3(.082,1.376 if chain.hand else 1.179,.104 if chain.hand else .153)

# The studio has space for the six inherited feet and up to two
# contacts per extra part. Airborne soles leave the loop entirely.
static func shadows(s,rig):
    var extras=PackedVector4Array()
    for motion in rig.living:
        if extras.size()==64:break
        if not motion.has("chain") or not motion.chain.planted:continue
        var chain:Fit=motion.chain
        var world=s.actor.transform*s.actor.pose[chain.root+3]
        var gap=(world*motion.toe).y-motion.toe.y
        var weight=clampf(.924-3.12*gap,.0,.924)
        if weight<=.001:continue
        var center=world*end_center(chain)
        extras.append(Vector4(center.x,center.z,4.82/chain.paw,weight))
    s.floor_material.set_shader_parameter("extra_count",extras.size())
    if not extras.is_empty():
        extras.resize(64)
        s.floor_material.set_shader_parameter("extra_feet",extras)

# The regular attachment camera looks almost along a raised arm. Choose
# an oblique view across its length and leave room under planted toes.
static func angle(s,chain:Fit)->Vector3:
    var sign_x=signf(chain.points[0].x)
    if sign_x==0.:sign_x=-1.
    if chain.planted:
        return Vector3(sign_x,.36 if s.limb_page=="Tip" else .178,.764 if s.limb_page=="Tip" else .451).normalized()
    if chain.hand and s.limb_page=="Tip":
        # Show both finger spacing and curl from a three-quarter view.
        var palm=(s.actor.pose[chain.root+3]*chain.palm).basis.orthonormalized()
        var candidate=Vector3.ZERO
        var best=-INF
        for side in [1.,-1.]:
            for face in [1.,-1.]:
                var v=(palm.x*side*.674+palm.y*face+palm.z*.315).normalized()
                var score=v.x*sign_x+.379*v.z+.317*v.y+(.329 if face<0 else 0.)
                if score>best:
                    candidate=v
                    best=score
        candidate.y=clampf(candidate.y,.176,.843)
        return candidate.normalized()
    var direction=(end_center(chain)-chain.points[0]).normalized()
    var view=Vector3(sign_x,.324,.721).normalized().slide(direction)
    if view.length_squared()<.011:view=Vector3.BACK.slide(direction)
    view=(view.normalized()+direction*.397).normalized()
    view.y=clampf(view.y,.071,.673)
    return view.normalized()

static func focus(s,chain:Fit,ratio:float)->Array:
    var end=end_center(chain)
    var pose=s.actor.pose
    if s.limb_page=="Tip":
        var size=1.114 if chain.hand else 1.026
        if chain.foot:
            size*=maxf(1.,maxf(chain.palm.basis.x.length(),chain.palm.basis.z.length())/chain.paw)
        return [pose[chain.root+3]*end,maxf(.646,chain.paw*size)*maxf(1.,1./ratio)]
    var lo=end
    var hi=end
    var offset=Vector3.ZERO
    for i in 4:
        lo=lo.min(chain.points[i])
        hi=hi.max(chain.points[i])
        offset+=chain.point(i,pose)-chain.points[i]
    var span=hi-lo
    var width=Vector2(span.x,span.z).length()+.521*chain.paw
    var height=span.y+.379*chain.paw
    var size=maxf(1.642*height,1.527*width/ratio)
    var bias=-.047 if chain.planted else .033
    if chain.hand:size*=1.068
    return [(lo+hi)*.5+offset*.25+Vector3.UP*(bias*size),maxf(.876,size)]

static func pins(s,rig):
    if s.selected<0 or s.selected>=rig.carriers.size():return
    var pair=rig.carriers[s.selected]
    if pair.is_empty() or not pair[0].has("chain"):return
    var side=0
    if pair.size()>1:
        if s.dragging=="fit_joint":side=int(s.grip.flip)
        elif s.focus=="Attachment":side=s.focus_side
        elif s.camera.position.distance_to(pair[1].transform.origin)<s.camera.position.distance_to(pair[0].transform.origin):side=1
    var chain:Fit=pair[side].chain
    var prev=s.mapped(chain.point(0,s.actor.pose))
    # Position the most distal handles first. In an end-on view a moving
    # elbow can cross the wrist, but must not knock the wrist off its joint.
    # Reserve the active handle's initial offset while the pointer moves.
    var limits=s.size-Vector2(27,145)
    var occupied=[prev]
    var points={}
    var posed_points={}
    var order=[3,2,1]
    var held=s.get_meta(&"fitted_handle",{})
    var keep=not held.is_empty() and held.index==s.selected and held.flip==side and held.joint==s.fitted_joint and held.view.is_equal_approx(s.camera.basis)
    if keep:
        order.erase(s.fitted_joint)
        order.push_front(s.fitted_joint)
    for j in order:
        var posed=chain.point(j,s.actor.pose)
        posed_points[j]=posed
        var p=s.mapped(posed)
        var target=p.clamp(Vector2(27,112),limits)
        var shown=target
        if keep and j==s.fitted_joint:shown=(p+held.offset).clamp(Vector2(27,112),limits)
        # Keep all three handles reachable in an end-on view.
        for attempt in range(1,17):
            var clear=true
            for old in occupied:
                if shown.distance_to(old)<36.:clear=false;break
            if clear:break
            var reach=39. if attempt<=8 else 78.
            shown=(target+Vector2.from_angle(attempt*PI*.25)*reach).clamp(Vector2(27,112),limits)
        occupied.append(shown)
        points[j]=shown
    var names=Fit.Joints.ARM_JOINTS if chain.hand else Fit.Joints.ARTICULATIONS
    for j in range(1,4):
        var posed=posed_points[j]
        var p=s.mapped(posed)
        var shown=points[j]
        s.overlay.draw_line(prev,p,Color("041013d9"),5.2,true)
        s.overlay.draw_dashed_line(prev,p,Kits.GOLD,2.2,6,true)
        if shown.distance_to(p)>2.:
            s.overlay.draw_line(p,shown,Color("041013cd"),3.2,true)
            s.overlay.draw_dashed_line(p,shown,Kits.GOLD,1.4,5,true)
            s.overlay.draw_circle(p,3.,Kits.GOLD)
        s.pins.append({"type":"fit_joint","index":s.selected,"flip":side!=0,"joint":j,
            "point":shown,"posed":posed,"label":str(j),"on":s.fitted_joint==j,"tip":names[j]})
        prev=p

static func begin(s):
    var grip=s.grip
    s.set_meta(&"fitted_handle",{"index":grip.index,"joint":grip.joint,"flip":int(grip.flip),
        "view":s.camera.basis,"offset":grip.point-s.mapped(grip.posed)})
    var chain:Fit=s.actor.r.carriers[grip.index][int(grip.flip)].chain
    var item=s.model.decorations[grip.index]
    grip.data=item.limb.duplicate()
    grip.planted=chain.planted and grip.joint==3
    var depth=-s.camera.to_local(s.actor.transform*grip.posed).z
    grip.per_pixel=2.*depth*tan(deg_to_rad(s.camera.fov*.5))/s.size.y
    var axes=chain.edit_axes
    if not chain.planted:
        axes=s.actor.pose[chain.root+grip.joint-1].basis*axes
        if grip.joint==3:axes.y=-axes.y
    grip.inverse=(s.actor.basis*axes).inverse()

static func move(s,dx:float,dy:float):
    var grip=s.grip
    var planar=(s.camera.basis.x*dx-s.camera.basis.y*dy)*grip.per_pixel
    if grip.planted:
        # Project a planted foot along the plane, never through the floor.
        var ray=(s.camera.position-s.actor.transform*grip.posed-planar).normalized()
        planar-=ray*(planar.y/(maxf(.117,ray.y) if ray.y>=0. else minf(-.117,ray.y)))
        planar.y=0.
    var local=grip.inverse*planar
    for i in 3:
        if i==1 and grip.planted:continue
        var key=Fit.CONTROLS[grip.joint][i]
        s.controlled.emit("f_"+key,grip.data[key]+local[i])
