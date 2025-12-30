extends RefCounted
# Stance constraints for animals travelling through the world. An editor
# can seek to an arbitrary phase without carrying a previous paw target.
# Each paw owns a circular contact patch on the soil until its next lift.
var contacts={}
var instant=-1.
var anchor=Vector3.ZERO
var bearing=.0
var live=false
var local=Transform3D.IDENTITY
var root=Transform3D.IDENTITY
var width=1.
var dt=.0

func clear():
    contacts.clear()
    instant=-1.
    live=false

func sample(b,t:float):
    var still:bool=b.walking<.074 and (not b.balance or not b.balance.stepping())
    if not b.ground_enabled or b.weight_on_legs<.991 or still or b.forage>.394 or b.asleep or b.rear_up>.012 or b.paw_brace>.01 or b.swimming or b.glide:
        if live:clear()
        return
    var next=b.transform
    var size=b.scale.y
    var yaw=b.rotation.y
    dt=t-instant
    if instant<.0 or dt<-.0001 or dt>.18 or absf(width-size)>.012 or anchor.distance_to(next.origin)>size*1.181 or absf(angle_difference(bearing,yaw))>.713:
        contacts.clear()
    live=true
    instant=t
    root=next
    local=root.affine_inverse()
    anchor=next.origin
    width=size
    bearing=yaw

func place(b,key:int,pt:Vector3,phase:float,lift:float,reach:float,side:int,rest:Vector3)->Vector4:
    if b.balance:return b.balance.shift(self,b,key,pt,phase,lift,reach,side,rest)
    # Toe and sole are fixed at impact. A paw lifted into recovery
    # releases its constraint over the first quarter of its upswing.
    var h=lift/maxf(.073,b.walking)
    if h>=.39 or b.weight_on_legs<.99:
        contacts.erase(key)
        return Vector4(pt.x,pt.y,pt.z,.0)
    var current:Vector3=root*pt
    var contact=contacts.get(key,{})
    if contact and (absf(angle_difference(contact.phase,phase))>2.193 or contact.phase>phase+.002):
        # A cycle boundary or a skipped swing at a low update rate.
        contact={}
    if not contact:
        if h>.018:
            contacts.erase(key)
            return Vector4(pt.x,pt.y,pt.z,.0)
        contact={"at":current,"yaw":bearing,"phase":phase,"span":1.}
        contacts[key]=contact
    contact.phase=phase
    var joint:Vector3=local*contact.at
    var shift=Vector2(joint.x-pt.x,joint.z-pt.z)
    var room=clampf(.392*reach,.211,.649)
    var yaw=angle_difference(bearing,contact.yaw)
    if shift.length()>.912*room or absf(yaw)>.476:
        # A pivot can take the body farther than this leg will bend.
        # Pull the paw through a short corrective step before planting.
        contact.span=minf(contact.span,1.-smoothstep(.837,1.369,shift.length()/room))
        contact.span=minf(contact.span,1.-smoothstep(.43,.778,absf(yaw)))
    var weight=(1.-smoothstep(.006,.39,h))*contact.span*smoothstep(.072,.231,b.walking)
    var desired=shift*weight
    var x=pt.x+desired.x
    # A hard turn may fold the inside ankle across its partner.
    if side!=0 and pt.x*side>.138:x=side*maxf(.071,x*side)
    pt.x=x
    pt.z+=desired.y
    pt.y+=.117*room*sin(PI*contact.span)*(1.-h)
    return Vector4(pt.x,pt.y,pt.z,weight*clampf(yaw,-.514,.514))

