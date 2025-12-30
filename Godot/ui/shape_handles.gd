extends RefCounted
const Kit=preload("res://ui/kit.gd")
const Form=preload("res://simulation/part_shape.gd")

static func angle(t:Transform3D,cam:Camera3D)->Vector3:
    var y=t.basis.y.normalized()
    var v=cam.basis.z.slide(y)
    if v.length()<.191:v=t.basis.x
    v=v.normalized()
    return (v+.284*y+.077*Vector3.UP).normalized()

static func frame(carrier:Dictionary)->Array:
    var t:Transform3D=carrier.transform
    var u=carrier.shape
    var a=t*u.station(0)
    var b=t*u.station(1)
    var c=t*u.station(2)
    var span=maxf((a-b).length(),maxf((a-c).length(),(b-c).length()))
    var ring=maxf(t.basis.x.length(),t.basis.z.length())
    return [maxf(.94,span*1.94+.527*ring),t*u.middle]

static func bind(c:Dictionary)->Vector3:
    return c.binding if c.start<0 else Vector3(c.start,c.start,0.)

static func choose(s,pair:Array)->int:
    if pair.size()<2:return 0
    if s.dragging=="shape":return int(s.grip.flip)
    if s.focus=="Attachment":return mini(s.focus_side,pair.size()-1)
    return int(s.camera.position.distance_squared_to(pair[1].transform.origin)<s.camera.position.distance_squared_to(pair[0].transform.origin))

static func ribbon(s,points:PackedVector2Array,tone:Color):
    s.overlay.draw_polyline(points,Color("061217c6"),4.15,true)
    s.overlay.draw_polyline(points,tone,1.49,true)

static func clear_point(s,p:Vector2,used:Array,preferred:Vector2)->Vector2:
    var aim=p.clamp(Vector2(33.,112.),s.size-Vector2(33.,132.))
    var point=aim
    for i in 32:
        var clear=true
        for other in used:
            if point.distance_squared_to(other)<40.*40.:clear=false;break
        if clear:break
        point=(aim+preferred.rotated(TAU*float(i%8)/8.)*(45.+47.*floorf(i/8.))).clamp(Vector2(33.,112.),s.size-Vector2(33.,132.))
    used.append(point)
    return point

static func pins(s,rig,draw=true):
    if s.selected<0 or s.selected>=rig.carriers.size():return
    var pair=rig.carriers[s.selected]
    if not pair or not pair[0].has("shape"):return
    var j=choose(s,pair)
    var carrier=pair[j]
    var t:Transform3D=carrier.transform
    var shape=carrier.shape
    var b=bind(carrier)
    var p=s.rig_point(t.origin,b)
    var direction=(s.rig_point(t*Vector3.UP,b)-p).normalized()
    if direction.length_squared()<.1:direction=Vector2.UP
    var used=[p]
    if draw:
        # Only a visual guide. The model itself is the original sculpt
        # carried through the continuous deformation field.
        var path=PackedVector2Array()
        for k in 25:
            var u=k/24.
            var base=shape.middle*4.*u*(1.-u)+shape.tip*u*(2.*u-1.)
            path.append(s.rig_point(t*shape.map(base).origin,b))
        ribbon(s,path,Kit.GOLD)
        s.overlay.draw_circle(p,7.,Color("041318cc"),true,-1,true)
        s.overlay.draw_circle(p,4.,Kit.GOLD,true,-1,true)
    var marks=[]
    for k in [1,2]:
        var posed=s.actor.bound(t*shape.station(k),b)
        var exact=s.mapped(posed)
        var handle=clear_point(s,exact,used,direction)
        if draw and (exact-handle).length_squared()>4.:ribbon(s,PackedVector2Array([exact,handle]),Kit.GOLD)
        s.pins.append({"type":"shape","index":s.selected,"flip":bool(j),"joint":k,"label":str(k),
            "on":s.shape_point==k,"mode":"bend","posed":posed,"point":handle,
            "tip":"Bend the middle" if k==1 else "Extend and bend the tip"})
        marks.append([posed,handle,exact])
    var k=clampi(s.shape_point,1,2)
    var station=marks[k-1]
    var wide=direction.orthogonal()
    if wide.x<0.:wide=-wide
    var d=s.model.decorations[s.selected]
    var amount=d.barrel if k==1 else d.flare
    var gap=65.+32.*(amount-1.)
    var control=clear_point(s,station[1]+gap*wide,used,wide)
    if draw:
        s.overlay.draw_dashed_line(station[1],control,Color("071615bd"),4.,5.,true)
        s.overlay.draw_dashed_line(station[1],control,Kit.IVORY,1.5,5.,true)
    s.pins.append({"type":"shape","index":s.selected,"flip":bool(j),"joint":k,"label":"width",
        "on":false,"mode":"girth","posed":station[0],"point":control,"axis":wide,"tip":"Thicken or taper"})

static func begin(s):
    var g=s.grip
    var c=s.actor.r.carriers[g.index][int(g.flip)]
    g.data=s.model.decorations[g.index].duplicate()
    g.height=c.shape.height
    var b=bind(c)
    var tr=s.actor.pose[int(b.x)].basis
    if b.x!=b.y:
        var other=s.actor.pose[int(b.y)].basis
        tr=Basis(tr.x.lerp(other.x,b.z),tr.y.lerp(other.y,b.z),tr.z.lerp(other.z,b.z))
        if absf(tr.determinant())<.001:tr=s.actor.pose[int(b.x)].basis
    g.inverse=(s.actor.basis*tr*c.transform.basis).inverse()
    var depth=-s.camera.to_local(s.actor.transform*g.posed).z
    g.step=2.*depth*tan(deg_to_rad(s.camera.fov*.5))/s.size.y

static func move(s,dx:float,dy:float):
    var g=s.grip
    var middle=g.joint==1
    var old=g.data
    if g.mode=="girth":
        var name="barrel" if middle else "flare"
        s.controlled.emit("d_"+name,old[name]+g.axis.dot(Vector2(dx,dy))*.0121)
        g.tip=("Middle" if middle else "Tip")+" girth   %.2f×"%s.model.decorations[g.index][name]
        return
    var v=g.inverse*((s.camera.basis.x*dx-s.camera.basis.y*dy)*g.step)/g.height
    var x="curveSide" if middle else "endSide"
    var z="curveFore" if middle else "endFore"
    s.controlled.emit("d_"+x,old[x]+v.x)
    s.controlled.emit("d_"+z,old[z]+v.z)
    if middle:s.controlled.emit("d_hinge",old.hinge+v.y)
    else:s.controlled.emit("d_stretch",old.stretch*(1.+v.y))
    g.tip="Bend middle" if middle else "Tip   ·   %.2f× length"%s.model.decorations[g.index].stretch
