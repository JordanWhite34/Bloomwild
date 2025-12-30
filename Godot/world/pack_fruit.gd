extends RefCounted
var fruit:MeshInstance3D
var skin:Material

func grip(b)->Transform3D:
    var r=b.r
    var lip=r.head+Vector3(.0,-.157,r.head_span*.943)*r.size
    var span=clampf(.59*b.scale.x*r.size,.487,.81)
    var tilt=b.pose[b.HEAD].basis.orthonormalized()
    var stem=(tilt*Basis(Vector3.RIGHT,-.74)).scaled(Vector3.ONE*span/b.scale.x)
    return Transform3D(stem,b.pose[b.HEAD]*lip-stem.y*.84)

func turn(b,pivot:Vector3,change:Basis,bones:Array):
    var m=Transform3D(change,pivot-change*pivot)
    for i in bones:b.pose[i]=m*b.pose[i]

func animate(b,order,t:float):
    var bow=smoothstep(.0,order.PICK_TIME,order.dip)
    b.glance=.0
    b.aim_offset=Vector2(.0,.17*bow)
    b.nod=.04+.16*bow
    b.bite=.24 if order.picked else .24*bow
    b.animate(t)
    if bow<=.001:return
    # Tilt the shoulders to reach the branch, keeping the front feet
    # planted. The last small adjustment stays in the neck and skull.
    var target=b.transform.affine_inverse()*order.target
    var chest=b.pose[0]*b.r.core
    var mouth=grip(b)*Vector3(.0,.414,.0)
    var offset=target-chest
    var from=mouth-chest
    var pitch=atan2(from.y,from.z)-atan2(offset.y,offset.z)
    turn(b,chest,Basis(Vector3.RIGHT,clampf(pitch,-.31,.75)*bow),[30,31,26,27,38,39]+Wild.HEAD_JOINTS)
    for j in b.r.legs.size():
        if not b.r.legs[j].rear and not b.r.legs[j].off:b.step(j)
    var neck=b.pose[31]*b.r.neck
    var delta=(grip(b)*Vector3(.0,.414,.0))-neck
    if (target-neck).length_squared()>.001:
        var aim=Quaternion(delta.normalized(),(target-neck).normalized())
        var turn_by=Quaternion.IDENTITY.slerp(aim,minf(bow,.63/maxf(.001,aim.get_angle())))
        turn(b,neck,Basis(turn_by),[31]+Wild.HEAD_JOINTS)
    for slot in b.r.living:b.attachment(slot,t)
    b.apply_pose()

func move(actors,w):
    if fruit:fruit.visible=false
    if not w.orders.picked:return
    var row=actors.models.get(w.orders.runner.id)
    if not row or not row.beast.visible:return
    if not fruit:
        fruit=MeshInstance3D.new()
        fruit.name="Sunfruit"
        fruit.mesh=preload("res://world/rare_meshes.gd").new().build("sentinel")
        fruit.material_override=skin
        actors.add_child(fruit)
    fruit.transform=row.beast.transform*grip(row.beast)
    fruit.visible=true
