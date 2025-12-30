extends RefCounted
const Muzzle=preload("res://actors/muzzle.gd")
const Parts=preload("res://simulation/parts.gd")
const Outsole=preload("res://actors/outsole.gd")
const FINGER_BASE=Vector3(.0,.112,.144)
const FINGER_MIDDLE=Vector3(.0,.089,.244)
const THUMB_BASE=Vector3(.067,.101,.018)

static func grip_joint(palm:Transform3D,curl:float)->Vector3:
    var bend:=Basis(Vector3.RIGHT,.561*(.247+curl))
    return palm*(FINGER_BASE+bend*(FINGER_MIDDLE-FINGER_BASE))

# Tail-to-nose cross sections, calculated in a neutral pose. All anatomical
# sites share this coordinate system, including marks, edit handles and IK.
const SKULL=[
    Vector4(-.36,-.086,.149,.192),Vector4(-.259,-.048,.279,.277),Vector4(-.109,-.011,.349,.335),
    Vector4(.03,.002,.348,.318),Vector4(.177,-.016,.308,.271),Vector4(.293,-.056,.245,.184),
    Vector4(.412,-.084,.213,.136),Vector4(.565,-.079,.187,.113),Vector4(.664,-.069,.151,.085),
    Vector4(.7,-.079,.074,.041),Vector4(.717,-.066,.002,.002)]
var g:Dictionary
var form:Dictionary
var core:Vector3
var head:Vector3
var eyes:Vector3
const ORBIT=46
var orbits:Array[Dictionary]=[]
var jaw:Vector3
var neck:Vector3
var ears:PackedVector3Array
var tail:PackedVector3Array
const Colossus=preload("res://actors/colossus.gd")
const Myology=preload("res://actors/myology.gd")
const Fascia=preload("res://actors/fascia.gd")
var girdles:Array[Fascia]=[]
const Caudal=preload("res://simulation/caudal.gd")
var caudal:Caudal
var slant:float
var throat_relief=1.
const Larynx=preload("res://actors/larynx.gd")
var hyoid:Larynx
var skull_mobility=1.
const Stride=preload("res://actors/stride.gd")
var gait:String
var rhythm=Stride.NATURAL
var drop=.0
var sway=1.
var colossus:bool
var visor:bool
var legs:Array[Dictionary]=[]
var wings:PackedVector3Array
var patagia:Array=[]
var biped:bool
var creeping=false
var ground_pairs=0
var slope:float
var half:float
var width:float
var depth:float
var size:float
var length_factor:float
var mounts:Array=[]
var anchors:Array=[]
var carriers:Array=[]
var joint_count=0
var living:Array=[]
var placed_eyes=false
var leg_rings:Array=[]
const Spine=preload("res://simulation/spine.gd")
var column:Spine
var portrait:Array
var rostral=.0
var nose_width=.0
var cranial=.0
var face_rise=.0
var face_dip=.0
var custom_jaw=false
var vision=""
var nasal_fit:=Transform3D.IDENTITY
var eye_line=.0
var rostral_bones:PackedVector3Array
var head_span=1.
var hidden_eyes=false
var socket_u=.386
var socket_c=.271
var socket_width=.1
var socket_depth=.28
var eye_slot=Vector3.ZERO
var shoulder_ring:Vector4
var collar_ring:Vector4
var chest_rate:Vector4
var nape_rate:Vector4
# A short fillet retains the opening of the atlas and the full mouth and
# orbit profiles. Express its tangent per unit distance along the skull.
var occiput_delta=Vector3.ZERO
var occiput_start=.0
var occiput_run=.0

const Relief=preload("res://simulation/sculpt_field.gd")
var contours:Relief
var mouth_shift:=Vector3.ZERO
var facial_seats:Dictionary={}

# The simulator only needs metres per stride. Hundreds of sleeping animals
# can be initialized without constructing a head, feet or sculpt canvas.
static func stride_for(model:Dictionary)->float:
    var upright=model.posture=="raptor"
    var reach:float=model.backLength if upright else (model.frontLength+model.backLength)*.5
    var body=model.form
    var result=clampf(pow(body.height*reach,.629),.681,1.372)*clampf(pow(body.length*model.stance,.32),.85,1.116)
    result*=1.156 if body.feet=="springs" else .859 if body.feet=="six" else 1.077 if upright else .948 if model.posture=="brute" else 1.
    if model.has("motion"):result*=float(model.motion.get("step",1.))
    return result*float({"lumber":.824,"slink":.936,"spring":1.164,"pace":1.103,"wade":.911}.get(model.get("gait","adapt"),1.))

func set_timing(model:Dictionary):
    gait=model.get("gait","adapt")
    length_factor=stride_for(model)
    rhythm=Stride.profile(model)
    var data=model.get("motion",{})
    drop=data.get("drop",.0)
    sway=data.get("sway",1.)

func _init(model:Dictionary):
    g=model
    if g.get("relief"):
        contours=Relief.new()
        contours.load_model(g)
    colossus=g.get("colossus",false) and g.form.feet=="six"
    visor=g.get("ridgeBill",false) and g.form.mouth=="nut"
    form=g.form
    gait=g.get("gait","adapt")
    portrait=Wild.Faces.FORMS[g.cranium]
    rostral=clampf(g.snout*float(portrait[1]),.318,1.963)
    if g.cranium=="adze":rostral=clampf(rostral*1.344,.367,2.141)
    nose_width=clampf(g.muzzleWidth*float(portrait[2]),.372,2.113)
    cranial=clampf(g.dome*float(portrait[3]),.641,1.817)
    face_rise=float(portrait[5])+g.nasalArc
    face_dip=float(portrait[6])+g.profile
    custom_jaw=form.mouth in Wild.Faces.DIETS or form.mouth=="beak"
    vision=g.vision
    hidden_eyes=vision in ["cyclops","blind"]
    eye_line=.066+g.browSpace+(.21*(cranial-1.))
    nasal_fit=Muzzle.seat(g,visor)
    biped=g.posture=="raptor"
    creeping=Parts.Joints.groupless(g)
    for j in (3 if form.feet=="six" else 2):
        if Parts.Joints.kind(g,j)=="walk":ground_pairs+=1
    var h:float=form.height
    var b:float=form.bulk
    var a:float=g.backLength if biped else (g.frontLength+g.backLength)*.5
    slope={"runner":.111,"stalker":.045,"brute":-.051,"raptor":.326}[g.posture]
    slope+=(.042 if biped else .496)*h*(g.frontLength-g.backLength)
    core=Vector3(0,.791*h*a+.303*b+(.231 if biped else 0.0),0)
    width=.397*b*g.mass
    depth=.457*b
    half=1.003*form.length
    if creeping:
        core.y=depth*.889
        slope=.016
        half*=1.257
    size=form.head
    column=Spine.new(g.spine)
    head=Vector3(0,core.y+slope+.433*g.neck+curve(1).x+(.211 if g.posture=="runner" else 0.0),half+.422+.409*g.neck+maxf(-.03,.337*(size-1)))
    if g.cranium=="adze":
        head.z+=.128*size
        head.y-=.031*size
    head.z+=g.get("reachHead",.0)
    head.y+=g.get("liftHead",.0)
    var first=section(0)
    var front=section(1)
    var skull_start=skull(.088)
    head.y=maxf(head.y,front.y+.111*g.neck)
    # Preserve room for the occiput and throat under the jaw when a large
    # skull is dragged back against a very short or heavily raised neck.
    var thickness:=maxf(maxf(front.x,front.w),maxf(skull_start.z,skull_start.w))
    var rise:=absf(head.y+skull_start.y-front.y)
    var collar:=.104+.411*thickness+.294*rise
    var available:float=head.z+skull_start.x-front.z
    # Smooth bound: moving a handle at the end of its range still nudges
    # the head without allowing an inverted section.
    if available<collar+.084:
        head.z=front.z-skull_start.x+collar+.084*exp((available-collar)/.084-1.)
    if visor:
        head.z+=.175
        head.y+=.142
    var throat=head+Vector3(0,skull_start.y,skull_start.x)-Vector3(0,front.y,front.z)
    var neck_pitch=atan2(throat.y,throat.z)*.58
    # Keep the inner curve from folding back through the first ring on
    # a short, upright neck, even with a very thick throat selected.
    var limit=.646*throat.z/(PI*maxf(front.w,skull_start.w))
    slant=clampf(neck_pitch,-limit,limit)
    neck=Vector3(0,front.y,front.z)+throat*.154
    fit_neck(front,skull_start)
    # The same fold depth that reads as a tendon on a slender neck can
    # pinch a broad, short one. Keep folds in scale with their spacing.
    var ratio:float=throat.z/maxf(.17,thickness)
    throat_relief=lerpf(.112,1.,smoothstep(.31,2.18,ratio))
    if colossus:throat_relief*=.584
    # Reserve a section of neck for the turning head's inside curve.
    # On thick-necked bodies most of a glance should come from the eyes.
    skull_mobility=clampf(.474*throat.z/maxf(.135,maxf(front.x,skull_start.z)),.18,1.)
    caudal=Caudal.new(g,first)
    caudal.sacrum(section(.016))
    caudal.contours=contours
    for t in [0,.36,.691,.966]:tail.append(caudal.point(t))
    for side in [-1,1]:
        ears.append(head+Vector3(side*.226*face_width(-.166),.16*(.42+.58*cranial),-.166)*size)
        rostral_bones.append(head+snout_point(Vector3(.236*side,-.036,.298),true)*size)
    for anchor in [Vector3(0,.065,.451),Vector3(0,-.039,.714),Vector3(0,-.336,.884)]:
        rostral_bones.append(head+snout_point(anchor,true)*size)
    rostral_bones.append(head+snout_point(Vector3(.0,-.163,.142),true)*size)
    var eye_z=.144+.226*(1-g.gaze)
    eyes=head+Vector3(0,eye_line,eye_z)*size
    if vision=="cyclops":
        var tile=point_on("head",.376-.174*g.browSpace,.0)
        eyes=tile+Vector3(.0,.011,.01)*size
    if not visor:
        # Locate the canthus on this particular skull. A tall brow, a
        # compressed jaw and a long beak have different optical axes.
        var low=.166
        var high=.538
        for i in 11:
            var mid=.5*(low+high)
            if skull(mid).x<eye_z*size:low=mid
            else:high=mid
        socket_u=.5*(low+high)
        var ring=skull(socket_u)
        socket_c=clampf((eye_line*size-ring.y)/maxf(.001,ring.w),-.421,.748)
        socket_width=clampf(.087*size*(.826+.263*g.eyes)/maxf(.057,skull(socket_u+.031).x-skull(socket_u-.031).x)*.062,.058,.153)
        socket_depth=clampf(.085*size*(.844+.261*g.eyes)/maxf(.011,ring.w),.132,.542)
        eye_slot=point_on("head",(socket_u-.088)/.912,acos(socket_c))
    if contours:fit_facial_seats()
    hyoid=Larynx.new(self)
    build_orbits()
    jaw=head+Vector3(0,-.161,-.01)*size+mouth_shift
    var end_length={"pick":1.4,"shears":.811,"sieve":1.,"croc":1.,"sip":.97,"borer":.641,"raker":.931,"nut":.81,"beak":.86}.get(form.mouth,.746)
    if form.mouth=="pick":end_length+=.314*(g.fangLength-1.)
    head_span=snout_point(Vector3(0,0,end_length),true).z
    set_timing(model)
    var pairs=3 if form.feet=="six" else 2
    for i in pairs:
        for side in [-1,1]:add_leg(i,side,pairs)
        var l:Dictionary=legs[i*2]
        if not l.off:girdles.append(Fascia.new(i*2,l,section(l.u),half,colossus and not l.hand))
        var pitch=toe_roll(i*2)
        legs[i*2].roll_rate=pitch
        legs[i*2+1].roll_rate=pitch
    for i in legs.size():leg_rings.append(leg_profile(i))
    for side in [-1,1]:
        wings.append(point_on("body",.762,side*.727))
    Wild.Wings.Patagium.allocate(self)
    # Reserve the paired hand joints after the wing skeleton but before
    # any optional fittings. The preview and baked mesh share the order.
    for i in legs.size():
        var limb:Dictionary=legs[i]
        if not limb.hand or limb.sole!="grip":continue
        limb.fingers=Wild.BONE_NAMES.size()+joint_count
        limb.palm=paw_transform(i)
        limb.knuckle=grip_joint(limb.palm,limb.joints.curl)
        joint_count+=3
    for i in legs.size():
        var limb:Dictionary=legs[i]
        if limb.off or limb.hand:continue
        var palm=paw_transform(i)
        var start=Wild.BONE_NAMES.size()+joint_count
        limb.shoe=Outsole.new(limb,palm,colossus,start)
        # Only flying bird feet need the extra knuckles. Each rear toe
        # bends against the forward fan when the animal gathers its feet.
        if limb.sole=="bird" and (form.back=="wings" or "membrane" in Parts.types(g)):
            limb.shoe.flying(limb,palm,start)
        joint_count+=2*limb.shoe.rays.size()
    for mark in g.decorations:
        var pair=[]
        var bones=[]
        for mult in ([1,-1] if mark.mirrored else [1]):
            var zone=Parts.paired_zone(mark.zone,mult<0)
            var t=mount(zone,mark.u,mark.angle*mult,mark.twist*mult,mark.tilt,mark.get("roll",0.)*mult)
            pair.append(t)
            bones.append(binding(zone,mark.u,mark.angle*mult))
        mounts.append(pair)
        anchors.append(bones)
        carriers.append([])

func curve(u:float)->Vector3:
    return column.at(u)

# (radius across, centre elevation, distance along, radius vertically)
func section(u:float)->Vector4:
    var z=2*u-1
    var c=curve(u)
    var shoulder=exp(-(u-.787)*(u-.787)*28)*g.shoulder
    var rump=exp(-(u-.201)*(u-.201)*43)*g.haunch
    var mid=exp(-(u-.532)*(u-.532)*38)
    var h=.647+.348*shoulder+.299*rump+.277*mid
    var w=.637+.377*shoulder+.336*rump+.27*mid
    var y=core.y+c.x+z*slope+.041*rump+.077*shoulder+.028*sin(u*5.174)+smoothstep(.783,1.126,u)*.169*(g.neck-.459)
    var ry=depth*h*c.z
    var bound=(.157 if not creeping else -.063)+ry
    y+=log(1+exp(13*(bound-y)))/13
    return Vector4(width*c.y*w,y,z*half,ry)

# The library is in head coordinates, with both eyes looking forward
# and slightly out. Give each eye a local hinge and optical axis. Keeping
# the cornea spherical prevents narrow skulls from crushing the pupil.
func build_orbits():
    if vision=="blind":return
    var count={"paired":2,"four":4,"six":6,"cyclops":1}[vision]
    for i in count:
        var sign_x=1. if i%2 or vision=="cyclops" else -1.
        var rest=Basis.from_euler(Vector3(-.048,.918*sign_x,.115*sign_x))
        var world=Basis(Vector3.UP,(g.gaze-1.)*.567*sign_x)*Basis(Vector3.BACK,g.eyeCant*sign_x)*rest
        var span=face_width((eyes.z-head.z)/size)
        var x=(.299+.049*(g.gaze-1.)+.021*(1.-g.eyes))*span+.016-.18*maxf(-.016,eye_line-.077)
        var center=eyes+Vector3(sign_x*x*size,0.,0.)
        var factor=g.eyes*clampf(1.+.257*(span-1.),.892,1.143)
        if vision=="cyclops":
            center=eyes
            world=Basis.from_euler(Vector3(-.423,0.,0.))
            factor=g.eyes*1.283
        elif i>=2:
            var back=i>=4
            center=point_on("head",.149 if back else .234,(1.373 if back else 1.19)*sign_x)
            center.x+=.006*sign_x*size
            world=Basis(Vector3.UP,(.591 if back else .378)*sign_x)*Basis(Vector3.BACK,.097*sign_x)*rest
            factor=g.eyes*(.481 if back else .59)
        if visor and i<2:
            var eye_z=.174-.137*(g.gaze-1.09)
            var eye_y=.086+g.browSpace
            var s=Vector3(.397*sign_x,eye_y,eye_z)
            if vision=="cyclops":
                s=Vector3(.0,.326+g.browSpace,.405)
                world=Basis.from_euler(Vector3(-.594,.0,.0))
            else:
                world=Basis.from_euler(Vector3(-.056,(.748+.397*(g.gaze-1.09))*sign_x,(.153+g.eyeCant-.139)*sign_x))
            center=head+visor_point(s)*size
            factor=.692*(g.eyes/.889)*(1.29 if vision=="cyclops" else 1.)
            if contours:center+=organ_shift("socket",sign_x)
        elif vision!="cyclops" and i<2:
            center=eye_slot
            center.x*=sign_x
            if contours and sign_x<.0:center=point_on("head",(socket_u-.088)/.912,-acos(socket_c))
            var inset=lerpf(.008,-.012,clampf(g.eyes-.386,.0,1.))
            center.x+=sign_x*size*inset
            center.y=lerpf(center.y,eyes.y,.231)
        var neutral=Vector3(.299*sign_x,.066,.144)
        var turn=world*rest.transposed()
        var move=Transform3D(turn.scaled(Vector3.ONE*factor),(center-head)/size-turn*neutral*factor)
        orbits.append({"bone":ORBIT+4*i,"axis":world,"center":center,"at":move,"side":sign_x,"radius":size*factor*.764,
            "pupil":center+world*Vector3(-sign_x*.02,.002,.065)*size*factor*.764})

# Rigid appliances follow their attachment without distorting enamel,
# the oral cavity or the jaw hinge. Sample each side independently.
func facial_shift(u:float,angle:float)->Vector3:
    if not contours:return Vector3.ZERO
    var ut:=.088+.912*u
    var b:=skull(ut)
    var sn:=sin(angle)
    var cn:=cos(angle)
    var m:=facial_planes(ut,sn,cn)
    var radial:=cranial_skin(ut,sn,cn,b,m)
    return radial*contours.sample("head",u,sn,cn)

func fit_facial_seats():
    var muzzle:=.258 if visor else .303 if custom_jaw else .529
    var jaw_base:=facial_shift(.299,PI)
    var fore:=facial_shift(muzzle,PI)
    var lower:=jaw_base*.159+fore*.187
    var side_sum:=Vector3.ZERO
    var crown:bool=form.crown=="horn" or form.crown=="cap"
    for k in 2:
        var side:=2.*k-1.
        var ear:=facial_shift(.111,side*.936)
        var temple:=facial_shift(.159,side*.831)
        var cheek:=facial_shift(.223,side*1.892)
        var lip:=facial_shift(muzzle,side*1.948)
        var crown_offset:=facial_shift(.238,.0) if crown else temple
        facial_seats[side]={"ears":ear,"cheeks":cheek,"crown":crown_offset,
            "nose":facial_shift(.441 if g.nose=="high" else .675,side*.859),
            "nosebridge":facial_shift(.323,.0),"nape":facial_shift(.136,.0)}
        if visor:
            # The shield has its own tear duct. Its shell follows the
            # cheek rather than the recessed orbital cavity underneath.
            facial_seats[side].socket=facial_shift(.249,side*1.317)
        ears[k]+=ear
        side_sum+=lip*.221+cheek*.106
    mouth_shift=lower+side_sum
    for k in rostral_bones.size():rostral_bones[k]+=mouth_shift

func organ_shift(label:String,side:float)->Vector3:
    if not contours or not facial_seats:return Vector3.ZERO
    if label in ["organ","jaw","lips","teeth","tusks","oral"] or (label=="nose" and custom_jaw):
        return mouth_shift
    return facial_seats[side].get(label,Vector3.ZERO)

# The jaw swings under the cheek. The mastoid remains fixed to the skull
# while the masseter and loose throat share some of the mandibular arc.
func jaw_binding(t:float,c:float)->Vector3:
    if visor or c>=-.078 or t<.114 or t>.567:return Vector3(1,1,0)
    var underside=smoothstep(.078,.762,-c)
    var rear=smoothstep(.114,.349,t)
    var fore=1.-smoothstep(.362,.558,t)
    var scale=.79 if custom_jaw else 1.
    var weight=underside*rear*fore*scale*(.327+.097*underside)
    return Vector3(1.,3.,weight)

# Section sampled by the hull, flexible facial sheets and the picker.
# Recessing the lower muzzle into the upper lip keeps the palate clear
# when the mandible opens. Keep an uninterrupted shadow-free taper.
func cranial_skin(t:float,sn:float,cn:float,b:Vector4,m:Vector4)->Vector3:
    var rise=cn*b.w+m.y
    if cn<0 and not visor:
        var seat=smoothstep(.397,.573,t)*(1.-smoothstep(.708,.877,t))
        var fold=smoothstep(.123,.889,-cn)
        rise*=1.-(.209+.326*fold)*seat-.112*smoothstep(.633,.816,t)
    return Vector3(sn*b.z*m.x,rise,.0)

func face_width(z:float)->float:
    var cheek=1+(g.cheek-1)*exp(-(z-.031)*(z-.031)*34)*.716
    return lerpf(g.skullWidth*cheek*float(portrait[4]),nose_width,smoothstep(.119,.483,z))

func rise(z:float)->float:
    var bridge=exp(-(z-.36)*(z-.36)*22.)
    return .067*(cranial-1.)+face_rise*bridge+face_dip*smoothstep(.167,.84,z)

func cheek_drop(z:float)->float:
    return .067*(cranial-1.)+.18*face_rise*exp(-(z-.36)*(z-.36)*22.)+face_dip*smoothstep(.167,.84,z)

func length_at(z:float,appendage=false)->float:
    if z<.139:return z
    if appendage and custom_jaw:return .139+(z-.139)*clampf((.356+.644*rostral)*g.mouthDepth,.427,2.25)
    return .139+(z-.139)*rostral*g.mouthDepth

func snout_point(pos:Vector3,appendage=false,jaw_part=false)->Vector3:
    var p=pos
    var front=smoothstep(.174,.509,p.z)
    var wide=face_width(p.z)
    if appendage and custom_jaw:
        wide=lerpf(wide,(wide*.653+.347),front)
    p.x*=wide*lerpf(1.,g.lipSize,front if not appendage else smoothstep(.132,.323,p.z))
    if jaw_part:
        p.y=-.164+(pos.y+.164)*g.jaw
        p.y+=cheek_drop(pos.z)
    else:
        var depth=lerpf(1.,g.ceres,front)
        var smooth_nose=rise(pos.z)
        p.y=-.132+(p.y+.132)*depth
        p.y+=lerpf(cheek_drop(p.z),smooth_nose,smoothstep(-.128,.097,pos.y))
    p.z=length_at(p.z,appendage)
    return p

func jaw_profile(z:float)->float:
    if not custom_jaw:return 1.
    return 1.-smoothstep(.271,.497 if form.mouth!="raker" else .563,z)*.993

# Skull sections store longitudinal offset, elevation, half width, half depth.
# Continuous deformation across the bill, palate and visor. The same
# coordinates carry the tear ducts, jaws and armour edge during a roar.
func visor_point(p:Vector3)->Vector3:
    var front=smoothstep(-.107,.693,p.z)
    var cheek=smoothstep(-.446,.139,p.z)
    var left=1.-smoothstep(-.223,.096,p.y)
    var shape=clampf((portrait[2]/1.392)*g.muzzleWidth/.889,.529,1.763)
    var width=lerpf(g.skullWidth/1.228,g.lipSize/1.047,front)
    var depth=clampf((g.snout/.919)*(g.mouthDepth)*pow(float(portrait[1])/.762,.46),.432,2.011)
    var rise=(g.nasalArc-.034)*4.*front*(1.-front)
    var jowl=g.jaw/1.114
    var temple=(1.-smoothstep(.041,.418,p.z))*smoothstep(-.412,.077,p.z)
    var x=p.x*lerpf(1.,clampf(.438*shape+.562*width,.621,1.497),cheek)
    x*=1.+.368*(g.cheek-1.081)*temple
    var y=p.y*lerpf(g.dome/1.119,g.ceres,front)*lerpf(1.,jowl,left)
    y+=.116*(g.brow-1.173)*temple*smoothstep(.078,.189,p.y)
    y=lerpf(p.y,y,cheek)+rise+front*(g.profile+.062)*.469
    var z=p.z+(p.z-.069)*front*(depth-1.)*.761
    return Vector3(x,y,z)

func skull(u:float)->Vector4:
    var q:=skull_profile(u)
    if u>.088 and u<.221 and occiput_run>.0:
        var at:=maxf(.0,q.x-occiput_start)
        var rem:=1.-clampf(at/occiput_run,.0,1.)
        var blend:=at*rem*rem
        q.y+=blend*occiput_delta.y
        q.z+=blend*occiput_delta.x
        q.w+=blend*occiput_delta.z
    return q

func skull_profile(u:float)->Vector4:
    var t=clampf(u,0,1)*10
    var i=int(t)
    var v:Vector4=SKULL[i].cubic_interpolate(SKULL[mini(i+1,10)],SKULL[maxi(0,i-1)],SKULL[mini(i+2,10)],t-i)
    var z=v.x
    if visor:
        var retreat:=smoothstep(.023,.212,z)
        return Vector4(z-.851*maxf(.0,z-.024),v.y+.089*retreat,v.z*1.317*(1.-.99*retreat),v.w*(1.-.988*retreat))*size
    var front=smoothstep(.174,.509,z)
    var alpha=jaw_profile(z)
    v.z*=face_width(z)*lerpf(1.,g.lipSize,front)*alpha
    v.w*=lerpf((cranial-.128*(cranial-1.)),g.ceres,front)*alpha
    v.w*=pow(g.jaw,.176)
    v.y+=rise(z)*(.333+.667*front)
    if custom_jaw:
        var step=maxf(0.,z-.254)
        v.x=length_at(minf(z,.254)+step/(1.+step*4.76),true)
        v.y*=lerpf(1.,.53,1.-alpha)
        if form.mouth in ["shears","raker"] and z>.411:
            # Keep the tapering skull inside the upper plate. Under a
            # strongly arched bill its last rings used to emerge through
            # the roof of the mouth as a narrow vertical spike.
            var deck:=snout_point(Vector3(.0,.009,minf(z,.254)+step/(1.+step*4.76)),true)
            v.y=lerpf(v.y,deck.y,smoothstep(.411,.517,z))
    else:
        v.x=length_at(z)
        v.y+=(g.ceres-1.)*.062*front
    if not visor and u<.204:
        # Splenius and longissimus pass behind the skull and insert high
        # on the occipital ridge, rounding out the concavity at its base.
        var union=1.-smoothstep(.057,.211,u)
        v.z*=1.+.163*union
        v.w*=1.+.179*union
    return v*size

# Shared shaping and pigment channels for the skull and edit surface.
# X is a radial multiplier, Y a local displacement. ZW are recess and wear.
func facial_planes(u:float,sn:float,cn:float)->Vector4:
    if visor:
        var socket=0. if hidden_eyes else exp(-((u-.39)*(u-.39)*116+(cn-.184)*(cn-.184)*7))
        var ridge=exp(-((u-.396)*(u-.396)*114+(cn-.536)*(cn-.536)*13))
        return Vector4(1.-.124*socket+.098*ridge*g.brow,.034*ridge*g.brow,socket,ridge)
    var facial=Myology.skull(u,sn,cn,socket_u,socket_c,socket_width,socket_depth,
            .0 if hidden_eyes else g.brow,custom_jaw)
    facial.y*=size
    return facial

# A unique sampling frame shared by the skin, brush and ornaments.
# Station u increases from tail to nose or shoulder to toes. The neutral
# axis is in rig space, sn and cn follow the paint atlas on both sides.
func skin_sample(zone:String,u:float,sn:float,cn:float,axis:Vector3,offset:Vector3)->Vector3:
    if zone=="body" and absf(cn)<.919:
        var raise:=.0
        for pad in girdles:
            if absf(u-pad.seat)<2.984*pad.reach:raise=maxf(raise,pad.relief(u,cn))
        if raise>.0:
            raise*=smoothstep(.0,.106,minf(u,1.-u))
            offset.x*=1.+raise
            offset.y*=1.+.326*raise
    if contours:return axis+offset*(1.+contours.sample(zone,u,sn,cn))
    return axis+offset

func point_on(zone:String,u:float,angle:float)->Vector3:
    var sn=sin(angle)
    var cn=cos(angle)
    if zone=="head":
        var ut=.912*u+.088
        var b=skull(ut)
        var facial=facial_planes(ut,sn,cn)
        var axis=head+Vector3(0,b.y,b.x)
        var offset=cranial_skin(ut,sn,cn,b,facial)
        return skin_sample(zone,u,sn,cn,axis,offset)
    if zone=="neck":return neck_point(u,angle)
    if zone.begins_with("leg"):return leg_point(mini(legs.size()-1,int(zone[-1])),u,angle)[0]
    if zone.begins_with("foot"):return paw_point(mini(legs.size()-1,int(zone[-1])),u,angle)
    if zone=="tail":return caudal.surface((1.-minf(u,1.))*.931,angle)
    var q=section(u)
    var m=muscle(u,angle)
    return skin_sample("body",u,sn,cn,Vector3(0,q.y,q.z),Vector3(q.x*sn*m.x,q.w*cn*m.y+m.z,0.))

func muscle(u:float,angle:float)->Vector3:
    return Myology.barrel(u,sin(angle),cos(angle))

func mount(zone:String,u:float,a:float,twist:float=0,tilt:float=0,roll:float=0)->Transform3D:
    var p=point_on(zone,u,a)
    var x=(point_on(zone,u,a+.001)-p).normalized()
    var z=(point_on(zone,u+.0007,a)-point_on(zone,u-.0007,a)).normalized()
    if zone.begins_with("leg"):
        if z.length_squared()<.1:z=Vector3.DOWN
        var dir=leg_point(mini(legs.size()-1,int(zone[-1])),u,a)
        if z.cross(x).dot(dir[0]-dir[2])<0:x=-x
    var n=z.cross(x).normalized()
    if n.length_squared()<.001 or x.length_squared()<.01:
        x=Vector3.RIGHT
        n=Vector3.UP
    var axes=Basis(x,n,x.cross(n).normalized())
    return Transform3D(axes*Basis.from_euler(Vector3(tilt,twist,roll)),p)

func binding(zone:String,u:float,angle:float=.0)->Vector3:
    if zone=="head":return jaw_binding(.088+.912*u,cos(angle))
    if zone=="neck":
        return hyoid.binding(u,cos(angle))
    if zone.begins_with("leg"):return leg_point(mini(legs.size()-1,int(zone[-1])),u,0)[1]
    if zone.begins_with("foot"):
        var j=mini(legs.size()-1,int(zone[-1]))+18
        return Vector3(j,j,0.)
    if zone=="tail":
        if caudal.stub:return Vector3(29,29,0.)
        var t=(1-u)*.931
        if caudal.kind=="rudder" and caudal.web_bind.w>-.999:
            var q:=caudal.web_bind
            if t<q.x:return Vector3(29,24,joint_arc(.0,q.x,t,q.w))
            if t<q.y:return Vector3(24,25,joint_arc(q.x,q.y,t,q.w-.263*(1.+q.w)))
            return Vector3(25,28,joint_arc(q.y,q.z,t,q.w))
        if t<.22:return Vector3(29,24,smoothstep(.0,.22,t))
        if t<.526:return Vector3(24,25,smoothstep(.22,.514,t))
        return Vector3(25,28,smoothstep(.52,.84,t))
    return torso_binding(u,sin(angle),cos(angle))

func torso_binding(u:float,sn:float,cn:float)->Vector3:
    var root:=29 if u<.5 else 30
    var weight:=Wild.smooth(.513,.091,u) if u<.5 else smoothstep(.527,.886,u)
    if cn>=.677 or cn<=-.96:return Vector3(0,root,weight)
    var moving:=.0
    var other:=.0
    var bone:=0
    var section_id:=0
    for pad in girdles:
        if absf(u-pad.seat)>=2.389*pad.reach:continue
        var carry:=pad.traction(u,cn)
        if carry>moving:
            other=moving
            moving=carry
            section_id=29 if pad.rear else 30
            bone=pad.first+6+int(sn>.0)
        else:other=maxf(other,carry)
    if moving<=.0:return Vector3(0,root,weight)
    # Where two sockets overlap the skin glides over the underlying
    # muscles. Avoid switching directly between two different leg bones.
    moving=maxf(.0,moving-.827*other)*smoothstep(.0,.166,minf(u,1.-u))
    # Transition via full weight on the nearer axial bone. The skin
    # always uses two joints, matching fitted and painted landmarks.
    if root==section_id and weight>.185:
        var influence:=moving*smoothstep(.185,.738,weight)
        if influence<.365:return Vector3(0,root,lerpf(weight,1.,smoothstep(.0,.365,influence)))
        return Vector3(root,bone,.261*smoothstep(.365,1.,influence))
    return Vector3(0,root,weight)

func add_leg(k:int,side:int,pairs:int):
    var rear=k==0
    var mode=Parts.Joints.kind(g,k)
    var hand=mode=="hand"
    var j=Parts.Joints.limb(g,k)
    var u=clampf(Parts.Joints.socket(g,k)+j.mount,.037,.964)
    var bone=section(u)
    var build:float=g.limb*sqrt(form.bulk)*(.829 if pairs==3 else 1.0)*(g.thigh if rear else g.forearm)*(.616 if hand else 1.0)
    build=clampf(build*j.muscle,.217,minf(1.883,.712+bone.y*.72))
    var foot_scale=clampf(sqrt(build)*g.pawSize*j.paw,.324,minf(2.18,.776+bone.y*.876))
    var x=side*bone.x*(.716 if rear else .762)*j.rootSpan
    var y=maxf(.441,bone.y+(.01 if rear else .027)+j.seat*bone.w*1.526)
    var z=bone.z
    var p_y:float=y*clampf(1-.36*g.frontLength-j.palm,.124,.837) if hand else .094*foot_scale
    var f_x=side*maxf(.089,absf(x)*(1.051 if rear else 1.134)*g.legAngle+.029+j.base)
    var forward=(.291 if biped else -.019) if rear else .108
    forward+=j.reach
    if ground_pairs==1 and not hand and not biped:forward-=.47*z
    var hip=Vector3(x,y,z)
    var foot=Vector3(f_x,p_y,z+forward+(.404 if hand else 0.0))
    var long_leg=form.feet=="springs"
    var delta=(.406 if long_leg else .337 if biped else .146) if rear else -.056 if hand else -.162
    var knee=Vector3(side*maxf(.066,absf(x)+.061+j.bow),lerpf(y,p_y,.389-j.lift),z+delta*pow(form.height,.431)+j.bend)
    var ankle=( -.273 if long_leg else -.112 ) if rear else -.139 if hand else -.052
    var hock_factor=clampf((.303 if rear else .249)+j.ankle,.068,.57+j.lift)
    var heel=Vector3(side*maxf(.066,absf(f_x)+j.heelSpan),lerpf(p_y,y,hock_factor),foot.z+ankle*g.hock+j.heel)
    if colossus and not hand:
        foot_scale=Colossus.claw_scale(k,g,j)
        var span=Colossus.articulate(k,g,j,hip,side,foot_scale)
        knee=span[1]
        heel=span[2]
        foot=span[3]
    legs.append({"hip":hip,"knee":knee,"heel":heel,"foot":foot,"side":side,"rear":rear,
        "sole":Parts.Joints.sole(g,k),"digits":Parts.Joints.toes(g,k),"nails":j.get("nails","natural"),
        "nail_size":g.clawSize*(.49 if j.get("nails")=="short" else 1.),
        "hand":hand,"off":mode=="off","joints":j,"thickness":build,"paw":foot_scale,"h":bone.w,"u":u,
        "upper":hip.distance_to(knee),"lower":knee.distance_to(heel),
        "span":hip.distance_to(knee)+knee.distance_to(heel)+heel.distance_to(foot)})
    fit_flexion(legs.back())
    legs.back().fan=Vector2.ZERO if colossus else Myology.carriage(legs.back())

# Dimensionless clearance for a large joint or an unusually oblique
# shaft. These quantities depend only on the editable rest pose. They
# stay constant across the three meshes and the rig-only animation.
func fit_flexion(l:Dictionary):
    l.shank_turn=.0
    l.brace=.0
    l.thigh_turn=.0
    l.hamstring=.0
    l.thigh_relief=.0
    l.abduction=.0
    l.hock_band=Vector2(.318,.139)
    l.arm_band=Vector2(-.111,.0)
    var shaft:Vector3=l.foot-l.heel
    # The toes of a spread foot are displaced laterally. Rotate
    # more of the last band with its heel in a wide stance.
    l.toe_band=.0 if l.hand else smoothstep(.341,.562,absf(shaft.x)/maxf(.011,shaft.length()))
    if colossus or l.hand or l.off:return
    var thigh:Vector3=l.knee-l.hip
    var shin:Vector3=l.heel-l.knee
    var paw:Vector3=l.foot-l.heel
    var axis:=thigh.normalized()
    var bend:=thigh.angle_to(shin)
    var ankle:=shin.angle_to(paw)
    var girth:float=l.thickness*(.221 if l.rear else .184)
    var upper:float=girth/maxf(.02,l.upper)
    var lower:float=girth/maxf(.02,l.lower)
    var joint:float=l.joints.jointScale
    # Rotate the section planes on horizontal bones, preserving a
    # shoulder at the socket and fanning the hamstrings over the knee.
    var slant:=1.-smoothstep(.341,.509,-axis.y)
    l.shank_turn=smoothstep(2.203,2.369,maxf(bend,ankle))*smoothstep(1.43,1.99,ankle)
    l.thigh_turn=slant*maxf(smoothstep(1.29,1.761,joint),smoothstep(.433,.67,absf(axis.z)))
    l.thigh_turn*=1.-.379*smoothstep(1.11,1.71,bend)
    l.hamstring=slant*smoothstep(1.67,2.21,bend)*smoothstep(.47,.94,joint*upper)
    if not l.rear:
        # A long, upright upper arm swings from near the top of its
        # cuff. Share a little more rotation with the shoulder cap.
        var stride:float=(l.hip.y-l.foot.y)/maxf(.1,l.span)
        var high:=smoothstep(.87,.977,stride)*smoothstep(.31,.394,upper)
        var low:=smoothstep(.45,.572,upper)*smoothstep(.71,.846,stride)
        l.arm_band=Vector2(-.111,.0).lerp(Vector2(-.197,.147),low)
        l.arm_band=l.arm_band.lerp(Vector2(-.022,-.029),high)
        l.abduction=smoothstep(.684,.878,lower*l.joints.tendon)
        return
    # Allow the rings above a deeply folded ankle to converge more
    # slowly as a foot rises to pass under the belly. Use the same
    # curve for all detail levels, attachments and brush picks.
    var deep:=smoothstep(1.606,1.944,ankle)*smoothstep(.28,.394,lower)
    var thick:=smoothstep(.512,.743,lower)
    var flex:=maxf(deep,thick)*(1.-smoothstep(.841,1.378,lower))
    var spring:=smoothstep(1.97,2.168,ankle)*deep
    l.hock_band=l.hock_band.lerp(Vector2(.346,.047),flex)
    l.hock_band=l.hock_band.lerp(Vector2(.288,-.083),spring)
    # A thick joint on a short bone has little room to fold. A wide,
    # straight leg needs lateral room when passing under the pelvis.
    var doubled:=smoothstep(2.301,2.539,ankle)*smoothstep(.31,.431,upper)
    l.thigh_relief=maxf(smoothstep(.849,1.396,upper*joint),doubled)
    var splayed:=smoothstep(1.27,1.84,ankle)*(1.-smoothstep(.63,.812,-axis.y))
    # Stop opening a joint that is already folded past a right angle.
    splayed*=smoothstep(1.096,1.202,joint)*(1.-smoothstep(1.62,1.83,bend))
    l.abduction=maxf(smoothstep(.979,1.456,lower*joint),splayed)
    var stifle:=smoothstep(.94,1.061,maxf(upper,lower)*joint)
    var heel_load:=smoothstep(1.09,1.62,girth/maxf(.02,paw.length()))
    var oblique:=(1.-smoothstep(.73,.94,bend))*(1.-smoothstep(.62,.811,-axis.y))
    oblique*=smoothstep(.4,.53,upper)
    l.brace=maxf(oblique,maxf(stifle,heel_load))*(1.-smoothstep(1.53,2.08,bend))

# Determine permissible toe rotation per metre of lift once per pair.
# Use the distant mesh in every view so switching detail cannot change the
# gait. Each terminal nail still follows its own forward or rearward axis.
func toe_roll(i:int)->float:
    var l=legs[i]
    if l.off or l.hand:return .0
    return sole_roll(l,paw_transform(i).basis)

static func sole_roll(l:Dictionary,basis:Basis)->float:
    var key=l.sole+str(l.digits)+"_light"
    var axis=basis.transposed()*Vector3.BACK
    var reach=.0
    for v in Wild.mesh_data("fauna","sole_"+key).xyz:
        reach=maxf(reach,v.dot(axis))
    if l.nails!="bare" or l.sole=="hoof":
        var nail=Wild.mesh_data("fauna","ungual_"+key)
        for k in nail.count:
            var p=nail.xyz[k]
            if l.sole!="hoof":
                var d=nail.joints[k]
                var t=-1.-d.y if d.y<.0 else d.y
                p+=Vector3(d.x,0.,d.z)*(t*(l.nail_size-1.))
            reach=maxf(reach,p.dot(axis))
    return minf(3.25,.959/(reach+.016*l.paw))

func exposed(l:Dictionary)->bool:
    return not l.off and not l.hand and (l.sole=="bird" or g.coatType=="plumage")

func leg_profile(i:int)->Array:
    var l:Dictionary=legs[i]
    var rear:bool=l.rear
    l.rail=Vector2.ZERO if colossus else Myology.extension(l,biped,g.coatType=="plumage",form.feet=="springs")
    var hip:Vector3=l.hip
    var knee:Vector3=l.knee
    var heel:Vector3=l.heel
    var foot:Vector3=l.foot
    var above=minf(.914*l.h,.549)*minf(1,g.limb*1.1)
    var d=clampf((1.319 if rear else 1.251)*pow(form.length,.29),.955,1.486)
    var h=hip.y
    var x=hip.x
    var z=hip.z
    var shoulder=Vector3(29 if rear else 30,6+i,0)
    var thigh=Vector3(6+i,12+i,0)
    var shin=Vector3(12+i,32+i,0)
    var ankle=Vector3(32+i,18+i,0)
    # Position, section radii, pair of joints, blending weight and value.
    var rows=[
        [Vector3(x*.467,h+above+.008,z-.116),Vector2(.06,.133),shoulder,0,0],
        [Vector3(x*.653,h+above*.792,z-.117),Vector2(.558,d*.615),shoulder,.11,.063],
        [Vector3(x*.871,h+above*.494,z-.086),Vector2(.879,d*.868),shoulder,.243,.108],
        [hip+Vector3(0,0,-.032),Vector2(1.084,d),shoulder,.36,.167],
        [hip.lerp(knee,.218),Vector2(1.071,d*1.009),shoulder,.729,.19],
        [hip.lerp(knee,.471),Vector2(.934,d*.921),thigh,0,.254],
        [hip.lerp(knee,.736),Vector2(.811,d*.802),thigh,.109,.281],
        [hip.lerp(knee,.89),Vector2(.658,.826),thigh,.341,.341],
        [knee,Vector2(.613,.733),thigh,.527,.384],
        [knee.lerp(heel,.187),Vector2(.561,.688),thigh,.826,.423],
        [knee.lerp(heel,.418),Vector2(.506,.638),thigh,.961,.465],
        [knee.lerp(heel,.723),Vector2(.39,.498),shin,.164,.552],
        [knee.lerp(heel,.898),Vector2(.421,.498),shin,.32,.611],
        [heel,Vector2(.447,.505),shin,.537,.645],
        [heel.lerp(foot,.225),Vector2(.411,.487),shin,.941,.684],
        [heel.lerp(foot,.556),Vector2(.41,.491),ankle,.111,.761],
        [heel.lerp(foot,.779),Vector2(.485,.577),ankle,.467,.84],
        [foot,Vector2(.574,.661),ankle,.743,.904],
        [foot-Vector3(0,.026,.009)*l.paw,Vector2(.261,.239),ankle,1,.948]
    ]
    # The carpus tapers into the fitted palm. This joint remains inside
    # the palm even when a heavy forearm carries a very small hand.
    if l.hand:rows[-1][0]=paw_transform(i)*Vector3(0,.103,.043)
    var wrist=(.066 if l.hand else .081 if l.sole=="bird" else .097)*l.paw
    var taper_to=wrist/maxf(.001,(.221 if rear else .184)*l.thickness*.574)
    for row in rows:
        var at=row[4]
        var bulge=exp(-pow((at-.381)*12.,2.))
        var taper=exp(-pow((at-.594)*7.,2.))
        row[1]*=(1.+(l.joints.jointScale-1.)*bulge+(l.joints.tendon-1.)*taper)
        if l.hand:
            var forearm=smoothstep(.306,.478,at)*(1.-smoothstep(.661,.854,at))
            var extensor=exp(-pow((at-.478)*11.,2.))
            row[1]*=Vector2(1.+.188*forearm+.142*extensor,1.+.157*forearm+.093*extensor)
        var end=smoothstep(.654,.904,at)
        row[1]*=lerpf(1.,taper_to,end)
        row[1].x*=lerpf(1.,minf(1.,g.toeSpread),end)
    if colossus and not l.hand:
        Colossus.brace(rows,i/2,l.joints)
        round_joints(rows,6 if i<=1 else 3)
    else:
        Fascia.anchor(rows,l,section(l.u),section(clampf(l.u-.044/half,.0,1.)))
        fit_shank(rows,l,i,wrist)
    weight_bands(rows,i)
    return rows

# The extensor of the elbow follows a long convex arc. The point of the
# hock overhangs a narrower cannon bone, with the Achilles to the rear.
# Smooth the guides in physical distance, respecting very short limbs.
func fit_shank(rows:Array,l:Dictionary,i:int,wrist:float):
    var girth:float=(.221 if l.rear else .184)*l.thickness
    var load:float=smoothstep(.714,1.318,l.thickness)
    var heel:float=smoothstep(.714,1.307,l.joints.tendon)
    var cannon:float=clampf(wrist/girth,.189,.992)
    var rear:bool=l.rear
    for j in range(2,rows.size()-1):
        var row:Array=rows[j]
        var u:float=row[4]
        var flare:=Myology.hill((u-.475)*9.64)
        var carry:=Myology.hill((u-.386)*7.63)
        var stifle:=Myology.hill((u-.356)*23.)
        var soleus:=Myology.hill((u-.563)*11.1)
        var malleolus:=Myology.hill((u-.671)*12.636)
        var side:=1.-.051*flare+.068*carry-.036*stifle+.101*soleus+.117*malleolus
        var depth:=1.-.06*flare+.044*carry+.113*soleus+.074*malleolus
        # Allow the tendons to fan out to either side of a bent joint.
        # In profile, leave a softer, narrower transition behind the knee.
        var fat:=smoothstep(.269,.571,girth/maxf(.02,minf(l.upper,l.lower)))
        var cradle:=Myology.hill((u-.373)*8.814)*fat
        side+=.054*cradle
        depth-=.089*cradle
        # Allow overlapping muscles to slide past the hip instead of
        # compressing their whole cross section into the same space.
        if l.hamstring>.0:row[1]*=1.-.073*hamstring_band(l,u)
        if l.thigh_relief>.0:row[1]*=1.-.188*thigh_band(l,u)
        row[1]*=Vector2(side,depth)
        if l.hand and l.sole=="grip" and u>=.552:
            # The radius and ulna narrow together towards the wrist.
            # Follow the palm's direction before the hand bends away.
            var converge:=smoothstep(.541,.874,u)
            var neck:=wrist/girth
            var cross_radius:=lerpf(.643,neck*1.107,converge)
            var depth_radius:=lerpf(.742,neck*.956,converge)
            row[1]=row[1].lerp(Vector2(cross_radius*minf(1.,g.toeSpread),depth_radius),smoothstep(.553,.738,u))
            if u>.799:
                var seat:=paw_transform(i)*Vector3(.0,.111,lerpf(-.082,-.029,smoothstep(.827,.895,u)))
                row[0]=row[0].lerp(seat,.751*smoothstep(.796,.879,u))
        elif not l.hand and u>=.552:
            var transition:=smoothstep(.612,.923,u)
            var radius:=.403+.031*load+.018*heel+.044*soleus
            var bulk:=lerpf(radius,cannon*1.079,transition)
            var stay:=Myology.hill((u-.696)*9.77)
            var thickness:=Vector2(bulk,bulk*1.113+.057*stay)
            thickness.x*=lerpf(1.,minf(1.,g.toeSpread),transition)
            row[1]=row[1].lerp(thickness,smoothstep(.561,.779,u)*.864)
            if l.sole=="hoof":
                var channel:=smoothstep(.515,.796,u)*(1.-smoothstep(.811,.917,u))
                row[1]*=1.-.172*channel
            row[0].z+=.016*girth*sin(u*12.)
        elif u>.19 and u<.507:
            var sweep:=Myology.hill((u-.343)*11.7)
            row[0].z+=(.021 if rear else -.017)*girth*sweep
    var crease=Vector3(l.knee-l.hip).angle_to(l.heel-l.knee)
    round_joints(rows,6 if l.hand else 4 if crease>1.664 else 3)
    # Preserve a short straight run of bone on each side of a flexed
    # knee. No joint or pivot moves. The plantar tendon stays behind it.
    if not l.hand and l.sole=="bird":
        # Deepen the narrow tendon and bury its end inside the central
        # foot cushion so that the toe roots carry the heel during load.
        for j in range(15,19):
            var u:float=rows[j][4]
            var socket:float=smoothstep(.802,.914,u)*l.rail.y
            rows[j][1]*=Vector2(1.-.193*socket,1.-.172*socket)
    # Avoid stretching a wide foot pad through a very short pastern.
    var tight:=smoothstep(.667,.848,.097*l.paw/maxf(.02,l.foot.distance_to(l.heel)))
    if tight>.0 and not l.hand:
        for j in range(11,rows.size()-1):
            var u:float=rows[j][4]
            rows[j][1]*=1.-.14*tight*smoothstep(.547,.749,u)*(1.-smoothstep(.886,.946,u))
    var rail:Vector2=l.rail
    if rail.x>.001:
        var forward:float=maxf(.0,l.knee.z-rows[8][0].z)
        var reach:float=maxf(.0,rows[13][0].z-l.heel.z)
        for row in rows:
            var u:float=row[4]
            var knee:=Myology.hill((u-.373)*12.47)
            var heel_hook:=Myology.hill((u-.638)*18.13)
            row[0].z+=rail.x*(.396*knee*forward-.599*heel_hook*reach)

func round_joints(rows:Array,count:int):
    # Round the centerline at the elbow and ankle. A knee owes much of
    # its angular prominence to the extensor passing over the patella.
    for pass_id in count:
        var guide:=rows.duplicate(true)
        for j in range(2,rows.size()-2):
            var a:Array=guide[j-1]
            var b:Array=guide[j]
            var c:Array=guide[j+1]
            var u:float=b[4]
            var d0:float=a[0].distance_to(b[0])
            var d1:float=c[0].distance_to(b[0])
            var t:=lerpf(d0/maxf(.001,d0+d1),.5,.672*Myology.hill((u-.465)*3.021)+.391*Myology.hill((u-.723)*7.51))
            var disp:=.149+.644*Myology.hill((u-.365)*8.76)+.578*Myology.hill((u-.644)*9.22)
            var fusion:=.206+.314*Myology.hill((u-.417)*8.)+.284*Myology.hill((u-.634)*9.)
            if pass_id:disp*=.861
            rows[j][0]=b[0].lerp(a[0].lerp(c[0],t),disp)
            rows[j][1]=b[1].lerp(a[1].lerp(c[1],t),fusion)

func weight_bands(rows:Array,i:int):
    # Ring numbers are artistic landmarks. Skinning uses distance along
    # the limb, to avoid doubling the twist where these rings are close.
    var length=.0
    var prev:Vector3=rows[0][0]
    for row in rows:
        length+=maxf(.002,prev.distance_to(row[0]))
        row.append(length)
        prev=row[0]
    var anchor=[0,5,11,15,18]
    var joints=[.0,.248,.512,.752 if colossus else .744,.916]
    var k=0
    for j in rows.size():
        if j>anchor[k+1]:k+=1
        var row=rows[j]
        var q=inverse_lerp(rows[anchor[k]][5],rows[anchor[k+1]][5],row[5])
        row.append(lerpf(row[4],lerpf(joints[k],joints[k+1],q),.736))
        var blend:=limb_weights(i,row[6])
        row[2]=Vector3(blend.x,blend.y,0.)
        row[3]=blend.z

func limb_weights(i:int,u:float)->Vector3:
    var rear:bool=legs[i].rear
    var broad:=colossus and rear
    var thigh:=rear and not colossus
    var cuff:=.291 if thigh else .248
    var shin:=.535 if broad else .533 if thigh else .512
    var pastern:=.808 if broad else .786 if colossus else .748
    # The gluteal fibres continue farther down the thigh than those of
    # the shoulder. Shift their weight up to the root of a high stride.
    if u<=cuff+.000001:
        var slope:Vector2=legs[i].arm_band
        var upper:=joint_arc(.0,cuff,u,-.02,-.02) if thigh else joint_arc(.058,cuff,u,slope.x,slope.y)
        return Vector3(29 if rear else 30,6+i,upper)
    # A splayed rear leg brings the ankle under a near-horizontal shin.
    # Keep the knee weight on the outer side of that deeper bend.
    if u<=shin+.000001:
        var knee:=joint_arc(cuff,shin,u,.0 if broad else .121,-.17 if broad else .256) if rear else joint_arc(cuff,shin,u)
        return Vector3(6+i,12+i,knee)
    if u<=pastern+.000001:
        var band:Vector2=Vector2(.576,.09) if broad else legs[i].hock_band if rear else Vector2(.241,.0)
        var heel:=joint_arc(shin,pastern,u,band.x,band.y)
        return Vector3(12+i,32+i,heel)
    var splay:float=legs[i].toe_band
    var roll:=.049-.131*splay if rear else -.209*splay
    var sweep:=.237 if rear else .237-.19*splay
    return Vector3(32+i,18+i,joint_arc(pastern,.953,u,sweep,roll))

# Positive slope spreads rotation towards both ends. On the hock, a
# cubic ease-in concentrates twist on just a few rows inside the fold.
# Bias displaces the midpoint while keeping both endpoints fixed.
static func joint_arc(a:float,b:float,u:float,slope:float=-.111,bias:float=.0)->float:
    var q=clampf((u-a)/(b-a),0.,1.)
    return q+q*(1.-q)*(slope*(1.-2.*q)+bias)

static func hamstring_band(l:Dictionary,u:float)->float:
    return l.hamstring*smoothstep(.083,.199,u)*(1.-smoothstep(.24,.369,u))

static func thigh_band(l:Dictionary,u:float)->float:
    return l.thigh_relief*smoothstep(.024,.209,u)*(1.-smoothstep(.264,.435,u))

# Give a reaching forearm cross sections normal to its shaft. Horizontal
# sections collapse in profile as the elbow and wrist approach one height.
# The same frame carries fitted ornaments through the bend.
func limb_section(i:int,u:float)->Basis:
    var l=legs[i]
    var wide:bool=colossus and not l.hand
    if u<=.122 and not wide and l.thigh_turn==.0 and l.thigh_relief==.0:return Basis.IDENTITY
    var upper=(l.knee-l.hip).normalized()
    var lower=(l.heel-l.knee).normalized()
    var wrist=(l.foot-l.heel).normalized()
    var dir=upper.lerp(lower,smoothstep(.163,.581,u) if wide else smoothstep(.17,.587,u))
    dir=dir.lerp(wrist,smoothstep(.449,.781,u) if wide else smoothstep(.437,.872,u))
    if l.hand and u>.807:dir=dir.lerp(paw_transform(i).basis.z.normalized(),smoothstep(.807,.924,u))
    var reach=float(l.upper+l.lower)
    var press=smoothstep(.121,.296,(.221 if l.rear else .184)*l.thickness/reach)
    var bend=.793 if l.hand else (.399-.173*press)*(1.-smoothstep(.632,.944,u))
    if wide:bend=.831*(1.-smoothstep(.584,.934,u))
    var open=smoothstep(-.341,.029,u) if wide else smoothstep(.122,.307,u)
    dir=Vector3.DOWN.lerp(dir,bend*open)
    dir.y=minf(-.174,dir.y)
    var section:=Basis(Quaternion(Vector3.DOWN,dir.normalized()))
    if l.thigh_turn>.0 and u<.436:
        var fan:float=.41*l.thigh_turn*smoothstep(.06,.219,u)*(1.-smoothstep(.215,.436,u))
        var normal:=Vector3.DOWN.lerp(upper,fan).normalized()
        section=Basis(Quaternion(Vector3.DOWN,normal))*section
    if (l.shank_turn>.0 or l.abduction>.0) and u>.291 and u<.946:
        var t:float=l.shank_turn
        var tibia:=.222*t*smoothstep(.291,.453,u)*(1.-smoothstep(.498,.636,u))
        var hook:=.29*t*smoothstep(.561,.693,u)*(1.-smoothstep(.851,.946,u))
        hook=maxf(hook,.304*l.abduction*smoothstep(.49,.665,u)*(1.-smoothstep(.625,.918,u)))
        var sweep:Vector3=Vector3.DOWN.lerp(lower,tibia)+hook*wrist
        section=Basis(Quaternion(Vector3.DOWN,sweep.normalized()))*section
    # Use the bisector through the bend before adding the separate
    # pull of the flexor and extensor on either side of the kneecap.
    if l.hamstring>.0 and u<.591:
        var pole:Vector3=(upper+1.355*lower).normalized()
        var flow:=.189*smoothstep(.048,.181,u)*(1.-smoothstep(.38,.544,u))
        var bisector:=Vector3.DOWN.lerp(pole,flow).normalized()
        var bias:float=l.hamstring*smoothstep(.049,.14,u)*(1.-smoothstep(.392,.591,u))
        section=Basis(Quaternion(Vector3.DOWN,(-section.y).lerp(bisector,bias).normalized()))
    if l.thigh_relief>.0 and u<.435:
        var outward:=.068*thigh_band(l,u)
        section=Basis(Quaternion(Vector3.DOWN,Vector3.DOWN.lerp(upper,outward).normalized()))*section
    if l.hamstring>.0 and u<.58:
        var flexor:=.067*hamstring_band(l,u)
        var extensor:float=.106*l.hamstring*smoothstep(.321,.442,u)*(1.-smoothstep(.462,.58,u))
        var direct:Vector3=Vector3.DOWN+flexor*upper+extensor*lower
        section=Basis(Quaternion(Vector3.DOWN,direct.normalized()))*section
    return section

# Hermite interpolation for the center and transverse radii. All
# resolutions, the radial picker and attachments sample the same curve.
func limb_band(i:int,j:int,k:float)->Array:
    var profile:Array=leg_rings[i]
    var pre:Array=profile[maxi(0,j-1)]
    var a:Array=profile[j]
    var b:Array=profile[j+1]
    var post:Array=profile[mini(profile.size()-1,j+2)]
    var u:=lerpf(a[4],b[4],k)
    var center:Vector3=a[0].cubic_interpolate(b[0],pre[0],post[0],k)
    var span:Vector2=a[1].cubic_interpolate(b[1],pre[1],post[1],k)
    var bind:=limb_weights(i,lerpf(a[6],b[6],k))
    return [center,span,Vector3(bind.x,bind.y,0.),bind.z,u]

func leg_point(i:int,u:float,angle:float)->Array:
    var leg:Dictionary=legs[i]
    var profile:Array=leg_rings[i]
    var j:=1
    while j<profile.size()-1 and profile[j][4]<u:j+=1
    var a:Array=profile[j-1]
    var b:Array=profile[j]
    var k:=clampf((u-a[4])/maxf(.001,b[4]-a[4]),0.,1.)
    var row:=limb_band(i,j-1,k)
    var bind:Vector3=row[2]
    bind.z=row[3]
    var sn:=sin(angle)
    var cn:=cos(angle)
    var shape:=Myology.limb(u,cn,-leg.side*sn,leg.rear,Myology.span_for(leg),leg.rail,leg.fan)
    var point:=limb_skin(i,row,limb_section(i,u),sn,cn,shape)
    return [point,bind,row[0]]

func limb_skin(i:int,row:Array,section:Basis,sn:float,cn:float,shape:Vector3)->Vector3:
    var leg:Dictionary=legs[i]
    var radius:float=(.221 if leg.rear else .184)*leg.thickness
    var x:float=row[1].x*cn*shape.x*leg.side
    var z:float=-row[1].y*sn*shape.y*leg.side
    var offset:Vector3=section*Vector3(x,.0,z)*radius
    # The lateral thigh crosses a curved sheet of skin.
    # Near the boundary, draw both sides of the crossing towards the
    # live barrel profile. The radius falls off before the groin or
    # stifle so that a swinging leg can still pass the belly.
    if leg.fan.y>.007 and leg.fan.x>.007 and cn>.122 and row[4]<.251 and row[4]>.037:
        var d:Vector3=row[0]+offset
        var u:=.5+.5*d.z/half
        if u>.007 and u<.651:
            var ring:=section(u)
            var axis:=Vector3(.0,ring.y,d.z)
            var ray:=d-axis
            var length:=ray.length()
            if length>.132:
                var bearing:=atan2(ray.x/ring.x,ray.y/ring.w)
                var sa:=sin(bearing)
                var ca:=cos(bearing)
                var skin:=Myology.barrel(u,sa,ca)
                var delta:=Vector3(ring.x*sa*skin.x,ring.w*ca*skin.y+skin.z,.0)
                var at:=skin_sample("body",u,sa,ca,axis,delta)
                var gap:=length-at.distance_to(axis)
                var cuff:=smoothstep(.037,.094,row[4])*(1.-smoothstep(.133,.251,row[4]))
                var spread:=smoothstep(.122,.633,cn)
                var reach:=Myology.hill(gap/(.467*radius))
                var slide:float=.652*spread*cuff*reach*leg.fan.x*leg.fan.y
                slide*=smoothstep(.132,.23,length)*smoothstep(.007,.069,u)*(1.-smoothstep(.38,.651,u))
                offset-=ray*(gap*slide/length)
    return skin_sample("leg"+str(i),row[4],sn,cn,row[0],offset)

func paw_transform(i:int)->Transform3D:
    var l=legs[i]
    var k=l.paw*(.867 if l.rear else .849)
    var basis=Basis.from_euler(Vector3(.791 if l.hand else 0.,(.061+l.joints.turn)*l.side,0.))
    var base=l.foot-basis*Vector3(0,l.paw*.094,0)
    return Transform3D(basis.scaled_local(Vector3(-l.side*k*g.toeSpread,k,k)),base)

func paw_point(i:int,u:float,angle:float)->Vector3:
    var t=paw_transform(i)
    var height=.085+.037*sin(u*PI)
    var radius=.128+.053*sin(u*PI-.164)
    var n=Vector3(absf(t.basis.x.x)*sin(angle)*radius,t.basis.y.length()*(.091+.087*(1-u)+height*cos(angle)),t.basis.z.length()*(.51*u-.148))
    var basis=t.basis.orthonormalized()
    if basis.determinant()<0:basis.x=-basis.x
    return t.origin+basis*n

# Both ends meet their neighbours at a shared tangent. Radii and height
# are solved in physical units, so a narrow neck still flows into the
# occipital ridge of a broad skull. Z always advances along the spine.
func fit_neck(chest:Vector4,start:Vector4):
    shoulder_ring=chest
    collar_ring=Vector4(start.z,head.y+start.y,head.z+start.x,start.w)
    var before:=section(.978)
    var after:=skull_profile(.118)
    var ahead:=Vector4(after.z,head.y+after.y,head.z+after.x,after.w)
    var distance:=collar_ring.z-shoulder_ring.z
    chest_rate=(chest-before)*distance/maxf(.001,chest.z-before.z)
    nape_rate=(ahead-collar_ring)*distance/maxf(.001,ahead.z-collar_ring.z)
    for i in [0,1,3]:
        var delta:=absf(collar_ring[i]-chest[i])
        var cap:=.029+delta*.624+minf(chest[i],collar_ring[i])*.376
        if i==1:cap=.071+delta*.791
        chest_rate[i]=clampf(chest_rate[i],-cap,cap)
        nape_rate[i]=clampf(nape_rate[i],-cap,cap)
    var step:=skull_profile(.089)
    var first:=Vector3(start.z,start.y,start.w)
    var rate:=(Vector3(step.z,step.y,step.w)-first)/maxf(.00001,step.x-start.x)
    var desired:=Vector3(nape_rate.x,nape_rate.y,nape_rate.w)/maxf(.001,distance)
    occiput_start=start.x
    occiput_run=maxf(.001,skull_profile(.221).x-start.x)
    occiput_delta=desired-rate

func throat_section(t:float)->Vector4:
    var curve:=sin(PI*t)
    var blend:=smoothstep(.0,1.,t)
    var profile:=shoulder_ring.lerp(collar_ring,blend)
    profile+=chest_rate*(t*(1.-t)*(1.-t))-nape_rate*(t*t*(1.-t))
    var fullness:float=.471*(g.throat-1.)-.027
    if colossus:
        var guard:=smoothstep(.76,1.,t)
        var turn:=shoulder_ring.lerp(collar_ring,t)
        turn.z+=.027*curve
        profile=turn.lerp(profile,guard)
        curve*=1.-guard
        fullness=(.603*(g.throat-1)+.018)
    else:curve*=curve
    profile.x*=1.+curve*fullness
    profile.w*=1.+curve*(fullness if colossus else .824*fullness)
    return profile

func throat_pitch(t:float)->float:
    var incline:=sin(PI*t)
    if not colossus:incline*=incline*.695
    else:incline*=1.-smoothstep(.781,1.,t)
    return -incline*slant

func neck_point(u:float,angle:float)->Vector3:
    var ring:=throat_section(u)
    var m:=Myology.neck(u,sin(angle),cos(angle),colossus,throat_relief)
    return neck_skin(ring,u,sin(angle),cos(angle),m)

func neck_skin(ring:Vector4,t:float,sn:float,cn:float,m:Vector2)->Vector3:
    var x:=sn*ring.x*m.x
    var y:=cn*ring.w*m.y
    var sac=hyoid.planar(t,sn,cn) if hyoid else Vector3.ZERO
    var offset:=Basis(Vector3.RIGHT,throat_pitch(t))*Vector3(x+sac.x,y+sac.y,.0)
    return skin_sample("neck",t,sn,cn,Vector3(0,ring.y,ring.z),offset)
