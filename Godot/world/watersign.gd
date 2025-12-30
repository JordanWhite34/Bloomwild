extends MultiMeshInstance3D
# Share a small set of pressure waves between the reflective river film,
# the sea and the droplets leaving the surface. Each hit stays in world
# space even as a paw lifts or its owner turns around.
const Streams=preload("res://simulation/streams.gd")
const Spray=preload("res://shaders/watersign.gdshader")
const LIMIT=12
const LIFE=1.22
const FALL=.66

class Toe:
    var point=Vector3.INF
    var level=-INF
    var gap=INF
    var lift=.0
    var last=-1.
    var pose:Transform3D
    var reach:Vector3
    var soak=-99.

class Walker:
    var rig=0
    var toes={}
    var origin=Vector2.INF
    var shift:Vector2
    var size:float
    var hero:bool
    var motion:float
    var wake=Vector2.INF
    var side=1.
    var last=-1.
    var last_sound=-1.

# No texture uploads or work over the whole screen. An empty bounding
# rectangle costs one uniform test. Only wet pixels near a hit run the waves.
class Film:
    var materials:Array
    var positions=PackedVector4Array()
    var travel=PackedVector4Array()
    var box:Rect2
    var count=0
    var active=0

    func _init(mats:Array):
        materials=mats
        positions.resize(LIMIT)
        travel.resize(LIMIT)

    func ripple(row:Dictionary,motion:float):
        var p=Wild.pos(row.at)
        if count==0:box=Rect2(p,Vector2.ZERO)
        else:box=box.expand(p)
        positions[count]=Vector4(p.x,p.y,row.age,row.force*motion)
        travel[count]=Vector4(row.speed.x,row.speed.y,row.radius,row.stroke)
        count+=1

    func publish():
        if count or active:
            var low=box.position-Vector2.ONE*2.87
            var high=box.end+Vector2.ONE*2.87
            for m in materials:
                if count!=active:m.set_shader_parameter("wet_count",count)
                if count:
                    m.set_shader_parameter("wet_bounds",Vector4(low.x,low.y,high.x,high.y))
                    m.set_shader_parameter("wet_origin",positions)
                    m.set_shader_parameter("wet_travel",travel)
        active=count
        count=0

var stream:Film
var falls:Film
var sea:Film
var layer=ShaderMaterial.new()
var walkers={}
var next={}
var hits=[]
var dt=.0
var elapsed=.0
var focus=Vector2.ZERO
var last_wet=-1.
var last_at=Vector2.INF
var last_sound=-1.
var sound={}
var serial=0

func setup(ground):
    name="Water drawn from a step"
    stream=Film.new([ground.cascades.flow,ground.cascades.river])
    falls=Film.new([ground.cascades.cataracts.surface])
    sea=Film.new([ground.waves])
    ground.cascades.posed_contacts=true
    for m in stream.materials:m.set_shader_parameter("tracks",false)
    layer.shader=Spray
    layer.render_priority=5
    material_override=layer
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=droplets()
    multimesh.instance_count=LIMIT
    multimesh.visible_instance_count=0
    visible=false

func droplets()->ArrayMesh:
    # The first five drops each pull a tapering filament behind them.
    # One vertex stream per burst, no emitter or node per footprint.
    var v=PackedVector3Array()
    var uv=PackedVector2Array()
    var pair=PackedVector2Array()
    var index=PackedInt32Array()
    var rand=RandomNumberGenerator.new()
    rand.seed=19521359
    for i in 21:
        var ray=Vector3(i*2.39996,rand.randf_range(1.18,2.42),rand.randf_range(.26,1.32))
        var size=rand.randf_range(.008,.021)
        var seed=rand.randf()
        for bands in ([1,3] if i<5 else [1]):
            for j in bands+1:
                var n=v.size()
                if j<bands:index.append_array([n,n+1,n+2,n+2,n+1,n+3])
                for side in [-1.,1.]:
                    v.append(ray)
                    uv.append(Vector2(side,float(j)/bands))
                    pair.append(Vector2(size,seed+(2. if bands>1 else .0)))
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=v
    arrays[Mesh.ARRAY_TEX_UV]=uv
    arrays[Mesh.ARRAY_TEX_UV2]=pair
    arrays[Mesh.ARRAY_INDEX]=index
    var mesh=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return mesh

func reset():
    walkers.clear()
    next.clear()
    hits.clear()
    sound.clear()
    last_sound=-1.
    last_wet=-1.
    last_at=Vector2.INF
    elapsed=.0
    if stream:
        stream.publish()
        falls.publish()
        sea.publish()
        multimesh.visible_instance_count=0
        visible=false

# The simulation still owns jumps, dashes and first immersion. Hand the
# cadence back to it if there is no live recent contact, or after a cut.
func heard(at:Vector2,clock:float)->bool:
    return clock>=last_wet and clock-last_wet<.354 and at.distance_squared_to(last_at)<7.84

func begin(delta:float,at:Vector2):
    dt=delta
    elapsed+=dt
    focus=at
    next={}
    for i in range(hits.size()-1,-1,-1):
        hits[i].age+=dt
        if hits[i].age>=LIFE:hits.remove_at(i)

func watch(beast,id:String)->Walker:
    var p=Wild.pos(beast.position)
    var size=beast.scale.y
    var row:Walker=walkers.get(id)
    if not beast.swimming and beast.position.y>maxf(.786,1.19*size) and size<1.64:
        if Vector2i((p/Streams.CELL).floor()) not in Streams.buckets and (not row or elapsed-row.last>1.36):return null
    if not row or row.rig!=beast.r.get_instance_id() or row.origin.distance_to(p)>maxf(1.83,23.*dt):
        row=Walker.new()
        row.origin=p
        row.rig=beast.r.get_instance_id()
        row.hero=id=="player"
    row.shift=(p-row.origin)/dt
    row.origin=p
    row.size=size
    row.motion=beast.walking
    next[id]=row
    if beast.swimming or beast.r.creeping:
        glide(beast,row)
        return null
    row.wake=Vector2.INF
    return row

func water(p:Vector2)->float:
    var line=Streams.waterline(p)
    if not is_finite(line) or line<.0:line=.0
    var depth=line-Wild.soil(p)
    # A sheet in free fall several metres above a creature is not a pool.
    return line if depth>.012 and (line==.0 or depth<1.12) else -INF

func glide(beast,walker:Walker):
    # Follow the actual sway of the sternum. Alternating side eddies
    # retain the drag trail through a turn, including a legless animal.
    var xform=beast.transform*beast.pose[beast.CHEST]
    var chest=beast.r.core+Vector3(.0,.0,.39*beast.r.half)
    var p=Wild.pos(xform*chest)
    var previous=walker.wake
    walker.wake=p
    walker.toes.clear()
    if not previous.is_finite() or elapsed-walker.last<.153:return
    var distance=p.distance_to(previous)
    if distance<.35*dt or distance>maxf(1.61,dt*24.):return
    var width=clampf(beast.r.width*.861*walker.size,.093,.93)
    var flank=p+walker.side*width*Wild.pos(xform.basis.x).normalized()
    var level=water(flank)
    if not is_finite(level):
        flank=p
        level=water(p)
    if not is_finite(level):return
    walker.side*=-1.
    walker.last=elapsed
    var force=(.19+.39*smoothstep(.27,4.,distance/dt))*sqrt(walker.size)
    wave(walker,Vector3(flank.x,level,flank.y),walker.shift,width*.83,force,.0)

func trace(beast,leg:Dictionary,bone:int,level:float)->Vector3:
    # A foot below the surface is moving a column of water around its
    # ankle. Trace the actual shin through the water, including a sloping
    # hock, an edited knee or an add-on strider.
    var graft=leg.has("chain")
    var ankle=leg.index+2 if graft else beast.ANKLE+bone-beast.TOE
    var lower=leg.index+1 if graft else beast.LOWER+bone-beast.TOE
    var end:Vector3=leg.toe if graft else leg.foot
    var a=beast.transform*(beast.pose[ankle]*end)
    var h=beast.transform*(beast.pose[ankle]*leg.heel)
    if h.y<level:
        a=h
        h=beast.transform*(beast.pose[lower]*leg.knee)
    return a.lerp(h,clampf((level-a.y)/maxf(.001,h.y-a.y),.0,1.))

func foot(beast,walker:Walker,bone:int,at:Transform3D,leg:Dictionary,lift:float):
    var toe:Toe=walker.toes.get(bone)
    if not toe:
        toe=Toe.new()
        var graft=leg.has("chain")
        var shoe=leg.chain.shoe if graft else leg.shoe
        toe.pose=leg.chain.palm if graft else beast.r.paw_transform(bone-beast.TOE)
        # The outsole already carries the tuned forward span, toe spread
        # and claw extension. Older three-toed mounts have no outsole.
        toe.reach=toe.pose.basis.z*.218 if not shoe else (shoe.left+shoe.right)*.397
        walker.toes[bone]=toe
    var pad=at*toe.pose
    var p=pad.origin+at.basis*toe.reach
    var pos=Wild.pos(p)
    var level=water(pos)
    if not is_finite(level) and p.distance_squared_to(pad.origin)>.0036:
        var heel=water(Wild.pos(pad.origin))
        if is_finite(heel):
            level=heel
            p=pad.origin
    var gap=p.y-level
    if gap<.008:
        toe.soak=elapsed
        walker.last=elapsed
    var last=toe.point
    var before=toe.gap
    var high=toe.lift
    var old=toe.level
    toe.point=p
    toe.gap=gap
    toe.lift=lift
    toe.level=level
    if not last.is_finite() or elapsed-toe.last<.089:return
    var speed=(p-last)/dt
    if speed.length_squared()>1231.:return
    var entering=gap<.008 and before>=.008
    var rising=before<=.0 and gap>.0 and speed.y>.16
    # In deep water a foot may never clear the surface. The end of its
    # downward stroke still transfers momentum up the shin.
    var planting=gap<=.0 and high>.002 and lift<=.002 and elapsed-toe.last>.159
    if not entering and not rising and not planting:return
    if entering and speed.length_squared()<.037 and not planting:return
    var radius=clampf((pad.basis.x.length()+pad.basis.z.length())*.111,.042,.59)
    if rising and not is_finite(gap):
        p=last
        level=old
    elif is_finite(before) and not planting:
        # Resolve a crossing between frames at the water plane, especially
        # at a gallop. Never move the stamp off a curved bank.
        var fraction=clampf(before/(before-gap),.0,1.) if absf(before-gap)>.0001 else 1.
        var cut=last.lerp(p,fraction)
        var test=water(Wild.pos(cut))
        if is_finite(test):
            p=cut
            level=test
    if gap<-.132 and planting:
        var shin=trace(beast,leg,bone,level)
        var water_y=water(Wild.pos(shin))
        if is_finite(water_y) and absf(water_y-level)<.126:
            p=shin
            level=water_y
            radius*=.764
    var damp=1.-.48*smoothstep(.18,.685,-gap)
    var effort=.323+.294*walker.motion+.389*smoothstep(.13,3.35,absf(speed.y))
    var force=effort*clampf(sqrt(radius/.171),.54,1.42)*damp
    var motion=Wild.pos(speed).lerp(walker.shift,.31)
    if rising:force*=.564
    wave(walker,Vector3(p.x,level,p.z),motion,radius,force,-1. if rising else 1.)
    toe.last=elapsed

func moisture(row:Walker,bone:int)->float:
    if not row:return .0
    return 1.-smoothstep(.0,1.36,elapsed-row.toes[bone].soak)

func wave(row:Walker,at:Vector3,speed:Vector2,radius:float,power:float,stroke:float):
    var range2=focus.distance_squared_to(Wild.pos(at))
    var force=clampf(power,.073,1.21)
    # Reserve room for the player's stride in a crowded ford. Retire the
    # oldest distant wildlife wave first, never the nearby player wake.
    if hits.size()>=LIMIT:
        var drop=-1
        var least=INF
        for i in hits.size():
            var h=hits[i]
            if h.hero and not row.hero:continue
            var weight=h.force*(LIFE-h.age)/(1.+.063*focus.distance_squared_to(Wild.pos(h.at)))
            if weight<least:
                least=weight
                drop=i
        if drop<0 or not row.hero and least>force*LIFE/(1.+.063*range2):return
        hits.remove_at(drop)
    serial+=1
    var film=sea
    if at.y>.0:
        film=stream
        for site in Streams.falls:
            if site.bounds.has_point(Wild.pos(at)):
                film=falls
                break
    hits.append({"at":at,"surface":film,"force":force,"radius":radius,"speed":speed.limit_length(5.7),
        "stroke":stroke,"hero":row.hero,"age":.0,"seed":fposmod(serial*.618034,1.)})
    var gap=lerpf(.239,.15,smoothstep(1.37,6.34,row.shift.length())) if row.hero else .331
    if stroke<.0 or elapsed-row.last_sound<gap:return
    if not row.hero and (range2>209. or elapsed-last_sound<.183):return
    var priority=force/(1.+.073*range2)+(2. if row.hero else .0)
    if sound and priority<sound.priority:return
    sound={"priority":priority,"row":row,"at":Wild.pos(at),"force":force}

func finish(w):
    walkers=next
    if sound:
        var who:Walker=sound.row
        var pitch=clampf(1.086-.263*sound.force+.127*fposmod(serial*.425,1.)-.107*(who.size-1.),.647,1.31)
        var gain=(.147+.244*sound.force) if who.hero else (.066+.145*sound.force)
        # The very first crossing can share a frame with the simulation's
        # immersion sound or landing. Keep one uncut clap in that window.
        if w.clock<w.last_step_sound or w.clock-w.last_step_sound>.092:
            w.sound("splash",pitch,gain,sound.at)
            w.events[-1].hero_step=who.hero
        if who.hero:
            last_at=who.origin
            last_wet=w.clock
        who.last_sound=elapsed
        last_sound=elapsed
        sound.clear()
    var count=0
    var bounds=AABB()
    var calm=Wild.settings.reduce_motion
    for row in hits:
        row.surface.ripple(row,.56 if calm else 1.)
        if row.age>=FALL or calm or row.force<.196:continue
        if Wild.settings.quality=="Performance" and not row.hero:continue
        if not count:bounds=AABB(row.at,Vector3.ZERO)
        else:bounds=bounds.expand(row.at)
        var velocity:Vector2=row.speed
        var forward=Vector3(velocity.x,.0,velocity.y)
        var axis=forward.normalized() if forward.length_squared()>.0001 else Vector3.FORWARD
        var xform=Transform3D(Basis(Vector3.UP.cross(axis),Vector3.UP,axis*(.01+velocity.length())),row.at)
        multimesh.set_instance_transform(count,xform)
        multimesh.set_instance_custom_data(count,Color(row.age,row.force,row.radius,row.seed+2.*row.stroke))
        count+=1
    stream.publish()
    falls.publish()
    sea.publish()
    multimesh.visible_instance_count=count
    if count:multimesh.custom_aabb=bounds.grow(2.38)
    visible=count>0
