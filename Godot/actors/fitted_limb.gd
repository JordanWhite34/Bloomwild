extends RefCounted
# A placed limb has its own four skinning bones. These pivots are the
# cross sections of the continuous Blender loft in appendant.py.
# An unfitted pincer reserves a separate hinge for each opposed hook.
const Physique=preload("res://actors/physique.gd")
const Joints=preload("res://simulation/appendages.gd")
const REST=[Vector3.ZERO,Vector3(.093,.473,.166),Vector3(.127,.847,-.171),Vector3(.082,1.146,.052)]
const FINGER_BASE=Physique.FINGER_BASE
const FINGER_MIDDLE=Physique.FINGER_MIDDLE
const THUMB_BASE=Physique.THUMB_BASE
const CONTROLS=[[],["bow","lift","bend"],["heelSpan","ankle","heel"],["base","palm","reach"]]

var root:int
var planted:bool
var hand:bool
var grasping:bool
var chela:bool
var handedness:float
var chelae:Array[Vector3]=[]
var chela_space:Basis
var chela_ratio:float
var shaft_lengths:Vector4
var first_vertex:int=-1
var mesh_key:String
var knuckle:Vector3
var points:Array[Vector3]=[]
var maps:Array[Transform3D]=[]
var normals:Array[Basis]=[]
var edit_axes:Basis
var paw=1.
var foot:Dictionary={}
var shoe:Physique.Outsole
var palm=Transform3D.IDENTITY
var roll_rate=2.46
var section:Dictionary={}
var source:Transform3D

# A pincer swings forward when it closes. Use the radial direction of
# the barrel instead of the local normal of a wrinkle. Let an inward
# user pose establish its own, less restrictive clearance.
var radial:=Vector3.ZERO
var upper_axis:=Vector3.ZERO
var elbow_limit:=.0
var wrist_limit:=.0

func seat_arm(item:Dictionary,ordinal:int):
    if not hand or item.zone!="body" or item.get("site"):return
    upper_axis=(points[1]-points[0]).normalized()
    if upper_axis.length_squared()<.99:return
    var angle:float=item.angle*(1. if ordinal==0 else -1.)
    radial=Vector3(sin(angle),cos(angle),.0)
    elbow_limit=minf(upper_axis.dot(radial)-.123,.475)
    wrist_limit=minf(.83*(points[1]-points[0]).length(),.68*radial.dot(points[3]-points[0]))

# C1 contact. Begin absorbing the turn before reaching the stop so
# a held bite can travel smoothly through a full stride.
static func ease_contact(depth:float,radius:float)->float:
    if depth<=-radius:return .0
    if depth>=radius:return depth
    return (depth+radius)*(depth+radius)/(4.*radius)

func shoulder(pose:Array,base:Transform3D,bite:float):
    if radial==Vector3.ZERO:return
    var arm:Transform3D=pose[root]
    var normal:Vector3=(base.basis*radial).normalized()
    var direction:Vector3=(arm.basis*upper_axis).normalized()
    var rise:=normal.dot(direction)
    var limit:=elbow_limit+.224*bite*(1.-smoothstep(-.283,.331,elbow_limit))
    var adjust:=ease_contact(limit-rise,.119)
    var origin:=arm*points[0]
    var elbow:=arm*points[1]
    var anchor:=elbow
    if adjust>.00001:
        var tangent:=direction.slide(normal)
        var fade:=smoothstep(.006,.119,tangent.length_squared())
        var target:=rise+adjust*fade
        var goal:=normal*target+tangent.normalized()*sqrt(maxf(.0,1.-target*target))
        var roll:=Basis(Quaternion(direction,goal.normalized()))
        anchor=origin+roll*(elbow-origin)
        pose[root]=Transform3D(roll,origin-roll*origin)*arm
    # Preserve the reach of the lunge with the forearm. Use the same
    # rigid rotation about the elbow for wrist, hand and both hooks.
    var wrist:Vector3=pose[root+3]*points[3]
    var forearm:=wrist-elbow
    var aim:=forearm+(elbow-anchor)*.863
    var depth:float=(anchor+aim-origin).dot(normal)
    var shift:=ease_contact(wrist_limit-depth,.139)
    if adjust<.00001 and shift<.00001:return
    aim+=normal*shift
    var turn:=Basis.IDENTITY
    if forearm.length_squared()>.0001 and aim.length_squared()>.0001:
        var from:=forearm.normalized()
        var to:=aim.normalized()
        var reach:=from.lerp(to,smoothstep(.17,.586,from.dot(to))).normalized()
        turn=Basis(Quaternion(from,reach))
    var follow:=Transform3D(turn,anchor-turn*elbow)
    for j in range(root+1,root+4):pose[j]=follow*pose[j]

func _init(t:Transform3D,motion:Dictionary,g:Dictionary):
    source=t
    var item=motion.part
    var j:Dictionary=item.get("limb",Joints.DEFAULT)
    root=motion.index
    hand=item.type=="pincer"
    mesh_key="appendant_"+item.type
    grasping=hand and j.sole=="grip"
    chela=hand and j.sole=="auto"
    handedness=motion.side
    planted=not hand and item.get("plant",true)
    var side=motion.side
    var s:Vector3=motion.size.abs()
    var raw:Array[Vector3]=[]
    for p in REST:raw.append(t*p)
    var steering=Basis(Vector3.UP,side*j.turn)
    # The planted sole lives in the ground plane, irrespective of the
    # socket's tilt. A suspended limb is edited in its own moving frame.
    if planted:
        edit_axes=Basis(Vector3.RIGHT*side,Vector3.UP,Vector3.BACK)
    else:
        edit_axes=Basis(t.basis.x.normalized(),-t.basis.y.normalized(),t.basis.z.normalized())
    edit_axes=edit_axes.scaled_local(Vector3(s.x,s.y,s.z))
    points.append(raw[0])
    points.append(raw[1]+edit_axes*Vector3(j.bow,j.lift,j.bend))
    points.append(raw[2]+edit_axes*Vector3(j.heelSpan,j.ankle,j.heel))
    points.append(raw[3]+edit_axes*Vector3(j.base,-j.palm,j.reach))
    var forward=t.basis.z.normalized()
    var mirror=signf(t.basis.determinant())
    if planted:
        forward=steering*forward.slide(Vector3.UP).normalized()
    paw=item.size*j.paw*clampf(sqrt(item.width),.72,1.43)
    var fitted=j.sole in Joints.DIGITS
    var height=.111*paw
    var end=t.basis
    if planted:
        var out=Vector3.DOWN.cross(forward).normalized()
        var cap=Vector3(s.x*mirror,clampf(s.y,item.size*.693,item.size*1.34),t.basis.z.length())*j.paw
        end=Basis(out,Vector3.DOWN,forward).scaled_local(cap)
        if not fitted:
            height=.114*cap.y
            roll_rate=minf(3.25,.927/(.34*cap.z+.116*absf(cap.x)))
        # The length dial adds or removes flex instead of pushing a
        # planted sole through the floor. Retain the placed bend axis.
        var flex=t.basis.z.slide(Vector3.UP)*(sqrt(item.stretch)-1.)
        points[1]+=flex*.341
        points[2]-=flex*.329
        var change=height-raw[3].y
        var span=raw[0].y-height
        points[1].y+=change*.411
        points[2].y+=change*.739
        points[3].y=height
        # Keep the hock above the sole even when a large foot is
        # mounted below the belly on a very short leg.
        span=maxf(.083,span)
        points[1].y=clampf(points[1].y,height+.198*span,height+.924*span)
        points[2].y=clampf(points[2].y,height+.062*span,points[1].y-.061*span)
    else:
        end=t.basis*Basis(Vector3.UP,j.turn*mirror)
        end=end.scaled_local(Vector3.ONE*j.paw)
    # Avoid a collapsed inverse on extreme designs. A very short bone
    # keeps its original direction and a small fraction of its length.
    for i in [2,1]:
        var length=raw[i].distance_to(raw[i+1])
        if points[i].distance_to(points[i+1])<length*.11:
            points[i]=points[i+1]+(raw[i]-raw[i+1])*.11
    if points[1].distance_to(points[0])<.014:
        points[1]=points[0]+(raw[1]-raw[0]).normalized()*.014
    var widths=[sqrt(j.jointScale),sqrt(j.jointScale*j.tendon),sqrt(j.tendon*j.paw)]
    for i in 3:
        var a=raw[i+1]-raw[i]
        var b=points[i+1]-points[i]
        var axis=a.normalized()
        var width=widths[i]
        var size=Basis.IDENTITY.scaled(Vector3.ONE*width)
        var extension=b.length()/a.length()-width
        size.x+=axis*axis.x*extension
        size.y+=axis*axis.y*extension
        size.z+=axis*axis.z*extension
        var basis=Basis(Quaternion(axis,b.normalized()))*size*t.basis
        maps.append(Transform3D(basis,points[i]-basis*REST[i]))
    maps.append(Transform3D(end,points[3]-end*REST[3]))
    shaft_lengths=Vector4(.194*t.basis.y.length(),points[0].distance_to(points[1]),
        points[1].distance_to(points[2]),points[2].distance_to(points[3]))
    if chela:
        chela_space=end.orthonormalized()
        chela_ratio=end.x.length()/maxf(.001,end.y.length())
        for sign_ in [-1.,1.]:
            var pin=Vector3(.082+.072*sign_,1.184,.069+.009*sign_)
            chelae.append(maps[3]*pin)
            maps.append(maps[3])
    seat_arm(item,motion.ordinal)
    for frame in maps:normals.append(frame.basis.inverse().transposed())
    # Paw models are Y-up, fingers forward (+Z), thumb on local +X.
    # A hand continues along the forearm instead of pointing at the sky.
    var up=Vector3.UP if planted else -t.basis.y.normalized()
    if hand:
        forward=(points[3]-points[2]).normalized()
        up=(-t.basis.z).slide(forward).normalized()
        if up.length_squared()<.01:up=t.basis.y.slide(forward).normalized()
    var right=up.cross(forward).normalized()
    var palm_axis=Basis(right,forward.cross(right).normalized(),forward)
    if not planted:palm_axis*=Basis(Vector3.BACK if hand else Vector3.UP,j.turn*mirror)
    var scale=Vector3(mirror*clampf(sqrt(item.width),.621,1.61),1.,clampf(sqrt(item.depth),.68,1.64))*paw
    var base=palm_axis.scaled_local(scale)
    palm=Transform3D(base,points[3]-base*Vector3(0,.111,.018 if hand else .0))
    if grasping:knuckle=Physique.grip_joint(palm,j.curl)
    if not fitted:return
    var count=j.digits if j.digits in Joints.DIGITS[j.sole] else Joints.NATURAL[j.sole]
    foot={"sole":j.sole,"digits":count,"nails":j.nails,"nail_size":g.clawSize*(.49 if j.nails=="short" else 1.),
          "hand":hand,"joints":j,"paw":paw}
    if planted:
        roll_rate=Physique.sole_roll(foot,base)
        shoe=Physique.Outsole.new(foot,palm,false,-1)

# Shaft and terminal meshes are independent connected components in all
# three Blender exports. The terminal vertices start at primary bone 3.
static func shaft_count(bindings:PackedVector4Array)->int:
    var a=0
    var b=bindings.size()
    while a<b:
        var i=(a+b)>>1
        if bindings[i].x<2.5:a=i+1
        else:b=i
    return a

# Match the physical distance on native legs. This keeps a fixed pore
# size when the player stretches segments or changes joint positions.
func shaft_arc(t:float)->float:
    var q=shaft_lengths
    return q.x*clampf(t/.091,.0,1.)+q.y*clampf((t-.091)/.286,.0,1.)+q.z*clampf((t-.377)/.286,.0,1.)+q.w*clampf((t-.663)/.259,.0,1.)

func chela_pose(pose:Array,amount:float):
    # The hook tips are 0.492 units above the hinge, 0.083 from the
    # central plane. Limit closure by the edited aspect ratio so a
    # stretched or reflected hand still closes around the same gap.
    var stop=atan2(.075*chela_ratio,.492)
    var open=clampf(-.079*chela_ratio,-.252,-.027)
    var pull=lerpf(open,stop,clampf(amount,.0,1.))
    for j in 2:
        var turn=Basis(Vector3.BACK,pull*(1. if j else -1.))
        var rot=chela_space*turn*chela_space.transposed()
        var p=chelae[j]
        pose[root+4+j]=pose[root+3]*Transform3D(rot,p-rot*p)

# Resolve a fixed triangle in its original cage. Blending the three
# vertices independently prevents a long fitted spur sliding when the
# elbow, claw width or wrist height changes. The high cage is shared
# between editor, ray tests and all three distance meshes.
func contact(guide:Dictionary)->Array:
    if guide.get("key")!=mesh_key:return []
    var data=Wild.mesh_data("fauna",mesh_key)
    var point=Vector3.ZERO
    var normal=Vector3.ZERO
    var mix={}
    for j in 3:
        var id=int(guide.ids[j])
        if id<0 or id>=data.count:return []
        var bind:Vector4=data.joints[id]
        if bind.x>=3. and foot:return []
        var a=int(bind.x)
        var b=int(bind.y)
        if a>=maps.size() or b>=maps.size():return []
        var w:float=guide.mix[j]
        var u=w*(1.-bind.z)
        var v=w*bind.z
        point+=u*(maps[a]*data.xyz[id])+v*(maps[b]*data.xyz[id])
        normal+=w*(normals[a]*data.norm[id]).lerp(normals[b]*data.norm[id],bind.z).normalized()
        mix[a]=mix.get(a,.0)+u
        mix[b]=mix.get(b,.0)+v
    if normal.length_squared()<.00001:return []
    var keys=mix.keys()
    keys.sort_custom(func(i,j):return mix[i]>mix[j])
    var first=keys[0]
    var second=keys[1] if keys.size()>1 else first
    var amount=.0 if second==first else mix[second]/maxf(.0001,mix[first]+mix[second])
    return [point,normal,Vector3(first,second,amount)]

func point(id:int,pose:Array)->Vector3:
    return pose[root+id]*points[id]

# Keep the posed finger joints and nail beds rigid while the player
# closes the hand. The thumb opposes the fingers across the palm.
func grip_pose(pose:Array,amount:float):
    close_fingers(pose,root+3,root+4,palm,knuckle,foot.joints.curl,amount)

static func close_fingers(pose:Array,wrist:int,start:int,at:Transform3D,middle:Vector3,curl:float,amount:float):
    amount*=clampf(1.-.924*curl,.0,1.166)
    var space=at.basis.orthonormalized()
    for i in 2:
        var origin=at*(THUMB_BASE if i else FINGER_BASE)
        var turn=Basis(Vector3.RIGHT,.802*amount)
        if i:turn=Basis(Vector3.UP,-.593*amount)*Basis(Vector3(.69,0,-.72).normalized(),.67*amount)
        var rotation=space*turn*space.transposed()
        pose[start+i]=pose[wrist]*Transform3D(rotation,origin-rotation*origin)
    var fold=space*Basis(Vector3.RIGHT,.859*amount)*space.transposed()
    pose[start+2]=pose[start]*Transform3D(fold,middle-fold*middle)

# Fit the two long bones to the planted hock. Rotate the edited bend
# direction with the hip-to-hock axis. A forward-only pole or a clamp
# between the endpoints would erase folded or backward knees.
func knee_at(hip:Vector3,hock:Vector3)->Vector3:
    var upper=points[1]-points[0]
    var rest=points[2]-points[0]
    var span=hock-hip
    var dist=span.length()
    if dist<.0001 or rest.length_squared()<.00000001:return hip+upper
    var direction=span/dist
    var original=rest.normalized()
    var hint=upper.slide(original)
    if hint.length_squared()<.0000001:
        hint=(Vector3.BACK if absf(original.z)<.918 else Vector3.UP).slide(original)
    var bend=Quaternion(original,direction)*hint.normalized()
    var a=upper.length()
    var b=points[1].distance_to(points[2])
    var d=clampf(dist,absf(a-b),a+b)
    var along=(a*a-b*b+d*d)/(2.*d)
    var outward=sqrt(maxf(.0,a*a-along*along))
    # If the floor is beyond reach, spread the stretch proportionally.
    along+=maxf(.0,dist-d)*a/(a+b)
    return hip+direction*along+bend*outward

# A stacked ornament follows the same linear skinning map as the
# underlying triangle, including the change of shape in the neutral pose.
func frame(weights:Vector3)->Transform3D:
    var a=maps[clampi(roundi(weights.x),0,3)]
    var b=maps[clampi(roundi(weights.y),0,3)]
    var w=clampf(weights.z,.0,1.)
    if w<=.0001:return a
    var x=a.basis.x.lerp(b.basis.x,w)
    var y=a.basis.y.lerp(b.basis.y,w)
    var z=a.basis.z.lerp(b.basis.z,w)
    var result=Transform3D(Basis(x,y,z),a.origin.lerp(b.origin,w))
    if absf(result.basis.determinant())<.00000001:return a if w<.5 else b
    return result
