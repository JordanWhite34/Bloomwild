extends Control
# Draw only real, posed joints. A shoulder belongs to the near or far side
# according to the current orbit, including the extra limbs created by a user.
const K=preload("res://ui/kit.gd")
const EDGE=Color("0b1416dc")
const STONE=Color("edf0db")
const GOLD=Color("f3bd67")
const MINT=Color("91d7c9")
var studio

func setup(desk):
    studio=desk
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    clip_contents=true

func link(a:Vector2,b:Vector2,col:Color,width=2.3):
    if not a.is_finite() or not b.is_finite():return
    if a.distance_to(b)<.25:return
    var shade=EDGE
    shade.a*=col.a
    draw_line(a,b,shade,width+2.65,true)
    draw_line(a,b,col,width,true)

func node_at(at:Vector2,col:Color,size_:float=4.):
    if not at.is_finite():return
    draw_circle(at,size_+1.59,Color(EDGE,col.a*.9),true,-1.,true)
    draw_circle(at,size_,col,true,-1.,true)
    if size_>=4:draw_circle(at,size_*.373,Color(EDGE,col.a),true,-1.,true)

func trace(points:PackedVector2Array,col:Color,limb=false):
    if points.size()<2:return
    var muted=col.a<.7
    for j in range(1,points.size()):link(points[j-1],points[j],col,1.63 if muted else 2.4 if limb else 3.)
    for j in points.size():
        node_at(points[j],col,2.31 if muted else 3.8 if j==points.size()-1 else 4.79)

func _draw():
    if not studio or not is_instance_valid(studio) or not visible:return
    var s=studio
    if not s.actor or not s.actor.r or not is_instance_valid(s.camera) or not s.camera.is_inside_tree():return
    if DisplayServer.get_name()=="headless":return
    var b=s.actor
    var r=b.r
    var facing=signf(sin(s.yaw))
    if not facing:facing=-1.
    var members=[]
    for i in r.legs.size():
        var foot=r.legs[i]
        if foot.off:continue
        var joints=PackedVector2Array([s.mapped(b.pose[6+i]*foot.hip),s.mapped(b.pose[12+i]*foot.knee),
            s.mapped(b.pose[32+i]*foot.heel),s.mapped(b.pose[18+i]*foot.foot)])
        var hidden=facing*foot.side<.0
        members.append([joints,hidden,STONE])
    for slot in r.living:
        if not slot.has("chain"):continue
        var chain=slot.chain
        var joints=PackedVector2Array()
        for j in mini(chain.points.size(),4):
            joints.append(s.mapped(b.pose[chain.root+j]*chain.points[j]))
        if joints.size()==4:members.append([joints,facing*chain.points[0].x<.0,MINT])
    for item in members:
        if item[1]:trace(item[0],Color(item[2],.343),true)
    var spine=PackedVector2Array()
    for joint in b.g.spine:
        var u=joint.station
        var cut=r.section(u)
        spine.append(s.rig_point(Vector3(.0,cut.y+.17*cut.w,cut.z),r.binding("body",u)))
    if spine.size()>=2:
        for item in members:
            if item[2]!=STONE:continue
            var end=item[0][0]
            var pin=spine[0]
            for i in range(1,spine.size()):
                var q=Geometry2D.get_closest_point_to_segment(end,spine[i-1],spine[i])
                if end.distance_squared_to(q)<end.distance_squared_to(pin):pin=q
            if end.distance_to(pin)>4.:
                draw_dashed_line(pin,end,Color(STONE,.192 if item[1] else .739),1.62,4.,true)
    var atlas=s.mapped(b.pose[b.NECK]*r.neck)
    var skull=s.mapped(b.pose[b.HEAD]*r.head)
    var jaw=s.mapped(b.pose[b.JAW]*r.jaw)
    if not r.caudal.stub:
        var caudal=PackedVector2Array([spine[0]])
        for j in 4:
            var q=s.mapped(b.pose[[b.TAIL,b.MID,b.TIP,b.TIP][j]]*r.tail[j])
            caudal.append(q)
        trace(caudal,Color(GOLD,.842),true)
    trace(PackedVector2Array([spine[-1],atlas,skull]),GOLD)
    if jaw.distance_to(skull)>4:trace(PackedVector2Array([skull,jaw]),STONE,true)
    for sign_ in [-1.,1.]:
        if b.g.form.back=="wings":
            var j=0 if sign_<0. else 1
            if j<r.wings.size():
                var root=s.mapped(b.pose[b.WING+j]*r.wings[j])
                link(spine[clampi(roundi(.7*spine.size()),0,spine.size()-1)],root,Color(STONE,.733))
                node_at(root,STONE,3.5)
    trace(spine,GOLD)
    for item in members:
        if not item[1]:trace(item[0],item[2],true)
    node_at(skull,GOLD,5.91)
