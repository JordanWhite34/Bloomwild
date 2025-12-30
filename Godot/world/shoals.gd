extends Node3D
# Opalfins school over sandbanks. Veilrays sweep the same channels more
# slowly, and the little fish follow the food disturbed in their wake.
const SHADER=preload("res://shaders/shoal.gdshader")
const Climate=preload("res://world/climate.gd")
const Sim=preload("res://simulation/simulation.gd")
const Ground=preload("res://world/terrain.gd")
const Beast=preload("res://actors/beast.gd")
const Scoop=preload("res://world/scoop.gd")
const REACH=5.7
const RECOVERY=42.
# Rest positions between the cutting edges, in the rostrum meshes' axes.
const TIPS={"beak":Vector3(0,-.108,.689),"sieve":Vector3(0,-.172,.842),
    "pick":Vector3(0,-.146,1.231),"croc":Vector3(0,-.138,.762),
    "raker":Vector3(0,-.168,.633),"sip":Vector3(0,-.738,.898)}
const FIELD="res://art/highlands/ocean.dat"
const CELL=48.
const BREACH_G=9.81
const PREPARE=.24
const NAMES=["opalfin","opalfin_far","veilray","veilray_far"]
const CAPACITY=[48,80,10,16]

class Swimmer:
    var ray=false
    var pos:Vector2
    var previous:Vector2
    var direction:Vector2
    var size:float
    var speed:float
    var old_speed:float
    var course:float
    var old_course:float
    var turn=.0
    var old_turn=.0
    var depth:float
    var old_depth:float
    var pitch=.0
    var old_pitch=.0
    var beat:float
    var last_beat:float
    var style:float
    var alert=.0
    var seed:float
    var radius:float
    var clearance:float
    var surface:float
    var brake=.0
    var impulse=Vector2.ZERO
    var slip=Vector2.ZERO

class School:
    var home:Vector2
    var room:float
    var index:int
    var members:Array[Swimmer]=[]
    var random=RandomNumberGenerator.new()
    var count=0
    var rays=0
    var aim:Vector2
    var direction:Vector2
    var time=.0
    var transit=.0
    var feeding=.0
    var alarm=.0
    var center=Vector2.ZERO
    var bound=4.39
    var progress=.0
    var active=false
    var resting=false
    var nibble=3.
    var glint=-1
    var eddy:Vector2
    var rise=.0
    var bite_delay=2.37
    var next_leap=18.
    var launch=-1.
    var last_launch=-1.
    var flight=.0
    var surge=.0
    var entry:Vector2
    var fall:Vector2
    var surface_time=.0
    var flank=1.

# Nine nearby travelling, finite traces. Opaque ray and fish bodies
# clip the light under the same water film as moving swimmers.
const LIMIT_FINS=9
var water:ShaderMaterial
var current_count=0
var last_count=0
var fin_positions=PackedVector4Array()
var fin_curves=PackedVector4Array()
var fin_box:Rect2
var w:Sim
var stage:Climate
var camera:Camera3D
var fisher:Beast
var spray=Scoop.new()
var sites:Array[School]=[]
var nearby:Array[School]=[]
var home_cells:Dictionary[Vector2i,Array]={}
var batches:Array[MultiMeshInstance3D]=[]
var skins:Array[ShaderMaterial]=[]
var triangles=PackedInt32Array()
var observe=false
var opalfins=PackedVector3Array()
var veilrays=PackedVector3Array()
var occupied=PackedInt32Array([0,0,0,0])
var coast=PackedByteArray()
var planes:Array=[]
var range_far=26.
var range_close=9.5
var density=.8
var tick=1./24.
var timer=.0
var last_camera=Vector3.INF
var visible_count=0
var active_count=0
var submitted_triangles=0

func setup(world:Sim,weather:Climate,eye:Camera3D,_terrain:Ground):
    name="Tidal shoals"
    w=world
    stage=weather
    water=_terrain.waves
    fin_positions.resize(LIMIT_FINS)
    fin_curves.resize(LIMIT_FINS)
    camera=eye
    var file=FileAccess.open(FIELD,FileAccess.READ)
    if not file or file.get_buffer(4).get_string_from_ascii()!="SEA1" or file.get_32()!=Wild.N:
        push_error("Missing or incompatible shoal habitat")
        return
    var count=file.get_32()
    if count!=Wild.Continent.SCHOOL_COUNT:
        push_error("Unrecognized fishing grounds")
        return
    var homes=file.get_buffer(count*12).to_vector3_array()
    coast=file.get_buffer(Wild.TOTAL)
    if homes.size()!=count or coast.size()!=Wild.TOTAL:
        push_error("Incomplete shoal habitat")
        return
    for home in homes:
        var school=School.new()
        school.home=Vector2(home.x,home.y)
        school.center=school.home
        school.room=home.z
        school.index=sites.size()
        school.progress=fposmod(school.index*.618033989,1.)
        sites.append(school)
        var cell=Vector2i((school.home/CELL).floor())
        if cell not in home_cells:home_cells[cell]=[]
        home_cells[cell].append(school)
    # One mesh per species and detail level. Both opaque skins enter the
    # water shader's depth-aware refraction pass, including the moving fins.
    for i in NAMES.size():
        var data=Wild.mesh_data("shoals",NAMES[i])
        var arrays=[]
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX]=data.xyz
        arrays[Mesh.ARRAY_NORMAL]=data.norm
        arrays[Mesh.ARRAY_INDEX]=data.indices
        var uv=PackedVector2Array()
        var tissue=PackedVector2Array()
        var channels:PackedVector4Array=data.joints
        uv.resize(channels.size())
        tissue.resize(channels.size())
        for j in channels.size():
            var a=channels[j]
            uv[j]=Vector2(a.x,a.y)
            tissue[j]=Vector2(a.z,a.w)
        arrays[Mesh.ARRAY_TEX_UV]=uv
        arrays[Mesh.ARRAY_TEX_UV2]=tissue
        var mesh=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        triangles.append(data.indices.size()/3)
        var m=MultiMesh.new()
        m.transform_format=MultiMesh.TRANSFORM_3D
        m.use_custom_data=true
        m.mesh=mesh
        m.instance_count=CAPACITY[i]
        m.visible_instance_count=0
        var skin=ShaderMaterial.new()
        skin.shader=SHADER
        skin.set_shader_parameter("ray",i>=2)
        skin.set_shader_parameter("nearby",i%2==0)
        skin.set_shader_parameter("grain",Wild.noise_map())
        Wild.bind_heights(skin)
        var batch=MultiMeshInstance3D.new()
        batch.name=NAMES[i].capitalize()
        batch.multimesh=m
        batch.material_override=skin
        batch.visible=false
        add_child(batch)
        batches.append(batch)
        skins.append(skin)
    add_child(spray)
    spray.setup(batches[0].multimesh.mesh,skins[0])
    w.coldlight.find_school=calling_distance
    quality()

func quality():
    range_far=31. if stage.high_quality else 24. if stage.advanced else 17.
    range_close=11. if stage.high_quality else 8. if stage.advanced else 4.35
    density=1. if stage.high_quality else .8 if stage.advanced else .54
    tick=1./(30. if stage.high_quality else 24. if stage.advanced else 18.)
    for school in sites:
        if school.members:adjust_count(school)
    for i in batches.size():
        var detailed=stage.high_quality and i%2==0
        batches[i].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if detailed else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        skins[i].set_shader_parameter("sight",range_far)
    timer=.0

# Values measure the distance to the nearest rock or patch of water
# shallower than 81 cm. Survey samples are one metre apart, coast values
# use 5 cm units and already include the coastline's sampling allowance.
func room(at:Vector2)->float:
    var u=at.x+Wild.HALF
    var v=at.y+Wild.Z0
    if u<0. or v<0. or u>=Wild.N-1. or v>=Wild.N-1.:return .0
    var idx=int(v)*Wild.N+int(u)
    var f=u-int(u)
    return .05*lerpf(lerpf(coast[idx],coast[idx+1],f),lerpf(coast[idx+Wild.N],coast[idx+Wild.N+1],f),v-int(v))

func spacing(s:School,at:Vector2,n:int)->float:
    var score=2.
    for i in n:
        var b=s.members[i]
        var separation=1.247 if b.ray else .676
        score=minf(score,at.distance_squared_to(b.pos)/(separation*separation))
    return score

func adjust_count(s:School):
    var previous=s.count
    # A landed fish moves into the dormant tail. Keep two study companions
    # even on Performance, and don't undo a catch by toggling detail.
    var rest:Dictionary=w.p.shoal_rest
    var key=str(s.index)
    s.resting=rest.get(key,.0)>w.p.elapsed
    if not s.resting:rest.erase(key)
    s.count=s.rays+maxi(3,roundi((s.members.size()-s.rays)*density))-int(s.resting)
    if s.resting or s.glint>=s.count:s.glint=-1
    if previous==0 or s.count<=previous:return
    # When detail goes back up, return dormant fish to an open slot in
    # their moving school. Their old positions may now contain other fish.
    for i in range(previous,s.count):
        var a=s.members[i]
        var best=-1.
        for j in 28:
            var p=s.center+Wild.dir(a.seed+2.39996323*j)*(.508*sqrt(j+1.))
            if room(p)<a.clearance+.063 or p.distance_squared_to(s.home)>76.:continue
            var score=spacing(s,p,i)
            if score>best:
                a.pos=p
                best=score
            if score>.93:break
        a.previous=a.pos
        a.direction=s.direction.rotated(.193*sin(a.seed))
        a.course=Wild.aim(a.direction)
        a.old_course=a.course
        a.depth=a.surface+.038
        a.old_depth=a.depth
        a.speed=1.
        a.old_speed=1.
        a.pitch=.0
        a.old_pitch=.0
        a.turn=.0
        a.old_turn=.0
        a.last_beat=a.beat
        a.alert=s.alarm
        s.bound=maxf(s.bound,s.center.distance_to(a.pos)+1.22)

func spawn(s:School):
    if s.members:return
    var rng=s.random
    rng.seed=163431+s.index*211
    var angle=rng.randf_range(-PI,PI)
    var forward=Vector2(sin(angle),cos(angle))
    var side=forward.orthogonal()
    var members=clampi(roundi(5.+s.room+rng.randf_range(-1.,2.)),6,13)
    var style=rng.randf()
    if s.room>=3.6 and (s.index<5 or rng.randf()<.383):
        s.rays=2 if s.room>5.1 and rng.randf()<.34 else 1
    s.direction=forward
    s.aim=s.home+forward*s.room*.73
    s.transit=rng.randf_range(1.2,2.5)
    s.time=rng.randf_range(.0,38.)
    for i in members+s.rays:
        var a=Swimmer.new()
        a.ray=i<s.rays
        a.seed=rng.randf_range(0.,TAU)
        var tint=.42 if a.ray else -.269 if i%5==3 else .0
        a.style=fposmod(style+rng.randf_range(-.126,.126)+tint,1.)
        a.size=rng.randf_range(.794,1.097) if a.ray else rng.randf_range(.553,.912)
        # The radial bound includes the whole forked tail or the ray's
        # distal rudder. Another grid cell covers interpolation at cliffs.
        a.radius=(1.321 if a.ray else .693)*a.size
        a.clearance=a.radius+.691
        a.surface=(.156+.268*a.size) if a.ray else (.14+.241*a.size)
        a.course=angle+rng.randf_range(-.313,.313)
        a.direction=Vector2(sin(a.course),cos(a.course))
        a.speed=rng.randf_range(.51,.79) if a.ray else rng.randf_range(.72,1.08)
        a.depth=a.surface+rng.randf_range(.0,.052 if a.ray else .09)
        a.beat=rng.randf_range(0.,TAU)
        var best=-INF
        for j in 21:
            var d=rng.randf_range(-1.,1.)
            var p=s.home+side*(d*minf(2.03,s.room*.51))+forward*rng.randf_range(-1.63,1.63)
            if a.ray:p=s.home+side*(1.087 if i==1 else -1.087 if s.rays==2 else .0)+forward*.84
            if room(p)<a.clearance+.061:continue
            var score=spacing(s,p,i)
            if score>best:
                a.pos=p
                best=score
            if best>.93 or a.ray:break
        if best<.0:a.pos=s.home
        a.previous=a.pos
        a.old_speed=a.speed
        a.old_course=a.course
        a.old_depth=a.depth
        a.last_beat=a.beat
        s.members.append(a)
    s.next_leap=8.41+fposmod(s.index*13.11+angle,27.)
    s.bite_delay=2.177+fposmod(angle,1.8)
    adjust_count(s)

func choose_ground(s:School):
    # Score a short feeding run, requiring water under the whole route.
    var best=-INF
    var goal=s.home
    for j in 9:
        var phi=s.random.randf_range(-PI,PI)
        var trial=s.home+Vector2(cos(phi),sin(phi))*s.random.randf_range(1.8,minf(7.,s.room*1.7))
        var open=minf(room(trial),room(trial.lerp(s.center,.5)))
        if open<1.86+.59*s.rays:continue
        var delta=trial-s.center
        var score=minf(open,3.8)+.56*minf(delta.length(),7.4)+delta.normalized().dot(s.direction)*1.56
        if score>best:
            best=score
            goal=trial
    s.aim=goal
    s.transit=s.random.randf_range(3.2,7.1)
    s.feeding=s.random.randf_range(.21,1.46) if s.random.randf()<.63 else .0

# A ray can clear parasites with a brief leap. Reserve the whole arc and
# landing run in deep water before accelerating. Time is local to a visible
# school, so entering the bay never simulates hours of off-screen movement.
func try_breach(s:School)->bool:
    var a=s.members[0]
    if s.alarm>.03 or s.resting or a.brake>.14 or a.alert>.07:return false
    if stage.rain>.62 or Wild.settings.reduce_motion or s.glint>=0 and s.nibble<1.12:return false
    var toward=w.player.pos-a.pos
    var dist=toward.length()
    if dist<4.7 or dist>24. or toward.dot(a.direction)>dist*.79:return false
    var flight=s.random.randf_range(.932,1.043)
    var surge=s.random.randf_range(2.026,2.613)
    var runout=.5*(a.speed+surge)*PREPARE
    var path=runout+surge*flight+.632
    for j in 10:
        var point=a.pos+a.direction*(path*float(j)/9.)
        if room(point)<a.clearance+.221 or point.distance_squared_to(s.home)>68.:return false
    var velocity=.5*BREACH_G*flight
    var wet_time=(velocity-sqrt(maxf(.0,velocity*velocity-2.*BREACH_G*a.depth)))/BREACH_G
    s.launch=-PREPARE
    s.last_launch=s.launch
    s.surface_time=wet_time
    s.entry=a.pos+a.direction*(runout+surge*wet_time)
    s.fall=a.pos+a.direction*(runout+surge*(flight-wet_time))
    s.surge=surge
    s.flight=flight
    s.flank=1. if sin(a.seed+flight)>0. else -1.
    s.glint=-1
    s.nibble=.0
    return true

func launch_step(s:School,dt:float):
    if s.launch< -PREPARE:
        s.next_leap-=dt
        if s.next_leap<=.0:
            s.next_leap=s.random.randf_range(28.,61.) if try_breach(s) else s.random.randf_range(2.1,5.2)
        return
    s.last_launch=s.launch
    s.launch+=dt
    if s.last_launch<s.surface_time and s.launch>=s.surface_time:w.sound("splash",1.24,.414,s.entry)
    var landed=s.flight-s.surface_time
    if s.last_launch<landed and s.launch>=landed:
        w.sound("splash",.817,.762,s.fall)
        s.alarm=maxf(s.alarm,.349)
    if s.launch>=s.flight+1.58:s.launch=-1.

func glide(s:School,a:Swimmer,dt:float):
    a.previous=a.pos
    a.old_speed=a.speed
    a.old_course=a.course
    a.old_pitch=a.pitch
    a.old_turn=a.turn
    a.old_depth=a.depth
    a.last_beat=a.beat
    var accel=clampf(dt/maxf(.001,-s.last_launch),.0,1.)
    a.speed=lerpf(a.speed,s.surge,accel)
    a.turn*=exp(-dt*9.)
    a.pitch*=exp(-dt*12.)
    var t=clampf(s.launch/s.flight,.0,1.)
    a.beat+=dt*TAU*(1.08-.744*sin(PI*t))
    var endpoint=a.pos+a.direction*(.5*(a.old_speed+a.speed)*dt)
    if room(endpoint)>=a.clearance:a.pos=endpoint

func school_step(s:School,dt:float):
    s.time+=dt
    s.transit-=dt
    s.feeding=maxf(.0,s.feeding-dt)
    s.alarm=maxf(.0,s.alarm-.711*dt)
    var invited=s==w.coldlight.guest
    if s.rays and not invited:launch_step(s,dt)
    var mean=Vector2.ZERO
    var velocity=Vector2.ZERO
    for i in s.count:
        var a=s.members[i]
        a.impulse=Vector2.ZERO
        a.slip=Vector2.ZERO
        a.brake=.0
        if not a.ray:
            mean+=a.pos
            velocity+=a.direction*a.speed
    s.center=mean/float(s.count-s.rays)
    if s.transit<=0. or s.aim.distance_squared_to(s.center)<1.03:choose_ground(s)
    var to_goal=(s.aim-s.center).normalized()
    var heading=velocity.normalized()
    var target=(to_goal+.534*heading).normalized()
    s.direction=s.direction.rotated(clampf(s.direction.angle_to(target),-dt*2.44,dt*2.44)).normalized()
    # Predict short crossings and separate both fish before their fins touch.
    for i in s.count-1:
        var a=s.members[i]
        for j in range(i+1,s.count):
            var b=s.members[j]
            var delta=a.pos-b.pos
            if delta.length_squared()>7.84:continue
            var space=(1.11 if a.ray else .442)*a.size+(1.11 if b.ray else .442)*b.size
            var relative=a.direction*a.speed-b.direction*b.speed
            var eta=clampf(-delta.dot(relative)/maxf(.001,relative.length_squared()),.0,.289)
            var lead=delta+relative*eta
            var close=lead.length()
            if close>=space*1.37:continue
            var avoid=(lead+.409*delta).normalized()*(1.37-close/space)
            var brake=1.-smoothstep(space*.412,space*.937,close)
            # Paired fins can push water sideways during a tight crossing,
            # even when the bank prevents a full turn. A ray has priority.
            if delta.length_squared()<space*space*.69:
                var gap=delta.length()
                var normal=delta/gap if gap>.001 else a.direction.orthogonal()
                var shift=normal*(.831*space-gap)*.467
                var priority=a.ray and not b.ray
                a.slip+=shift*(.44 if priority else 1.)
                b.slip-=shift*(1.56 if priority else 1.)
            if not a.ray or b.ray:
                a.impulse+=avoid
                if a.direction.dot(delta)<.0:a.brake=maxf(a.brake,brake)
            elif a.direction.dot(delta)<.0:a.brake=maxf(a.brake,brake*.53)
            b.impulse-=avoid
            if b.direction.dot(delta)>.0:b.brake=maxf(b.brake,brake)
    # Follow the player's wake along the whole torso. Anticipate the head
    # when swimming so a fish ahead can peel off to the nearest side.
    var threat:Vector2=w.player.pos
    var facing=Wild.dir(w.player.yaw)
    var extent=(w.form.length+.291)*w.scale*(1. if w.b.swim else .317)
    var ahead=extent+(1.17 if w.b.swim else .371)*w.b.moving
    var range_alert=(2.96+1.78*w.b.moving+.64*w.b.run) if w.b.swim else 2.57+.447*w.b.moving
    if w.b.jump>.56:range_alert*=.47
    var sweep=s.center
    if s.rays:sweep=s.members[0].pos-s.members[0].direction*1.48
    var span=.0
    var circle=smoothstep(.0,.71,s.feeding)*(1.-s.alarm)
    var roundness=1. if s.index%2 else -1.
    for i in s.count:
        var a=s.members[i]
        if i==0 and s.launch>=-PREPARE and s.last_launch<s.flight:
            glide(s,a,dt)
            span=maxf(span,a.pos.distance_squared_to(s.center))
            continue
        var delta=a.pos-threat
        var away=delta-facing*clampf(delta.dot(facing),-extent,ahead)
        var fear=1.-smoothstep(.76,range_alert,away.length())
        if invited:
            # Calling calms the school. Keep the same clearance around
            # the creature's sides and tail as fish pass underneath.
            fear*=1.-smoothstep(.0,.91,w.coldlight.elapsed)
            if i==0:fear=1.-smoothstep(.5,1.291,away.length())
        if away.length_squared()<.016:away=facing.orthogonal()*(1. if i%2 else -1.)
        if fear>.19:s.alarm=maxf(s.alarm,fear)
        a.alert=maxf(maxf(fear,s.alarm*.46),a.alert-dt*(.52 if a.ray else .71))
        var drift=sin(s.time*(.781 if a.ray else 1.327)+a.seed)
        var interest=(s.aim-a.pos).normalized() if a.ray else s.direction
        var cohesion=(s.center-a.pos)*.346
        var food=(sweep-a.pos)*(.207 if s.rays else .0)
        var desired=interest+.152*drift*a.direction.orthogonal()
        if not a.ray:
            desired+=cohesion.limit_length(1.17)+food.limit_length(.7)
            # A bait ball turns around the displaced food behind the ray.
            # A threat breaks the orbit immediately, leaving room to flee.
            if circle>.0:
                var to_food=s.center.lerp(sweep,.49)-a.pos
                var orbit=to_food.orthogonal().normalized()*roundness
                var gap=to_food.length()-(.76+.29*a.size)
                var curl=orbit+to_food.normalized()*clampf(gap,-.88,1.32)
                desired=desired.lerp(curl,.864*circle)
        var visiting=invited and i==0 and w.coldlight.elapsed>=w.coldlight.first
        if visiting or (invited and i==0 and w.coldlight.answered):
            # Approach from the free side, then wheel around the swimmer.
            # A call has no authority over the fin/shore collision solver.
            var toward=(threat-a.pos).normalized()
            var side=toward.orthogonal()*roundness
            var gap=delta.length()-(2.677+w.scale*.217)
            var tangent=smoothstep(.14,2.97,gap)
            desired=side*(1.04-.979*tangent)+toward*clampf(gap*.826,-1.11,1.67)
            desired+=.417*away.normalized()*(1.-smoothstep(1.11,1.788,away.length()))
            a.alert=minf(a.alert,fear)
        if a.alert>.01:
            desired=desired*(1.-.79*a.alert)+away.normalized()*3.7*a.alert
        desired+=a.impulse*2.44
        var home=s.home-a.pos
        var return_weight=smoothstep(6.2,9.33,home.length()) if invited and i==0 else smoothstep(5.9,9.16,home.length())
        desired=desired.lerp(home.normalized()*5.1,return_weight)
        swim(a,dt,s.time,desired,s.feeding,invited and i==0)
        span=maxf(span,a.pos.distance_squared_to(s.center))
    s.bound=sqrt(span)+(2.24 if s.rays else 1.48)

func swim(a:Swimmer,dt:float,time:float,desired:Vector2,feeding:float,visiting=false):
    # Look ahead in the actual direction of travel. If the channel ends,
    # brake, bank and curve into the deeper branch before reaching shore.
    var look=.87+a.speed*.61
    var future=a.pos+a.direction*look
    var margin=room(future)-a.clearance
    if margin<.86:
        var drift=a.direction.orthogonal()
        var left=room(a.pos+drift*look)
        var right=room(a.pos-drift*look)
        var side=1. if left>right else -1.
        var inward=drift*side
        if maxf(left,right)<a.clearance+.67:inward-=a.direction
        desired=desired.lerp(inward,1.-smoothstep(-.183,.86,margin))
    var angle=angle_difference(a.course,atan2(desired.x,desired.y))
    var rate=(2.21 if a.ray else 3.418)+a.alert*1.418
    var steer=clampf(angle*4.818,-rate,rate)
    a.old_turn=a.turn
    a.turn=lerpf(a.turn,steer/rate,1.-exp(-dt*7.71))
    a.old_course=a.course
    a.course=wrapf(a.course+steer*dt,-PI,PI)
    a.direction=Vector2(sin(a.course),cos(a.course))
    var cruise=(.698 if a.ray else 1.041)+.091*sin(time*1.38+a.seed)
    cruise*=1.+(.186 if a.ray else -.193)*stage.night
    if visiting:cruise=1.12+.563*smoothstep(2.95,5.32,a.pos.distance_to(w.player.pos))
    elif feeding>0.:cruise*=.492 if a.ray else .656
    var goal=(cruise+a.alert*(1.87 if a.ray else 2.86))*(.744+.32*a.size)
    goal*=1.-.58*a.brake
    goal*=1.-.842*smoothstep(.38,2.47,absf(angle))
    var accel=5.183 if goal<a.speed else 3.18 if a.alert>.11 else 1.271
    a.old_speed=a.speed
    a.speed=move_toward(a.speed,goal,accel*dt)
    a.previous=a.pos
    var next=a.pos+a.direction*(a.speed*dt)
    if a.slip!=Vector2.ZERO:
        var slip=a.slip.limit_length(dt*(1.24 if a.ray else 1.51+a.alert))
        if room(next+slip)>=a.clearance:next+=slip
        elif room(a.pos+slip)>=a.clearance:next=a.pos+slip
    var clearance=room(next)-a.clearance
    if clearance>=.0:a.pos=next
    else:a.speed*=.15
    # A startled school dives, but shallow runs cap that response. The
    # bedding margin includes a banked pectoral fin and the changing tide.
    var dive=.076+.043*sin(time*1.273+a.seed)+.349*a.alert+.084*stage.rain
    if visiting:dive=.014+.06*cos(time*2.79)*cos(time*2.79)
    elif feeding>0.:dive+=.137 if a.ray else .044
    var floor_depth=-Wild.soil(a.pos)-.315
    var safe=maxf(a.surface,minf(floor_depth,.43+.168*maxf(0.,clearance)))
    a.old_depth=a.depth
    a.depth=move_toward(a.depth,minf(a.surface+dive,safe),dt*.32)
    var incline=atan2(a.depth-a.old_depth,maxf(.01,dt*a.speed))
    a.old_pitch=a.pitch
    a.pitch=lerpf(a.pitch,clampf(incline,-.166,.166),1.-exp(-dt*6.2))
    a.last_beat=a.beat
    var frequency=(.351+.423*a.speed) if a.ray else (.783+.964*a.speed/a.size)
    a.beat+=dt*TAU*frequency

# Bin by feeding ground rather than individual fish. Use the same index
# for camera culling and for casts, even a cast behind the camera.
func grounds(at:Vector2,radius:float)->Array[School]:
    var found:Array[School]=[]
    var radius_sq=radius*radius
    for z in range(floori((at.y-radius)/CELL),floori((at.y+radius)/CELL)+1):
        for x in range(floori((at.x-radius)/CELL),floori((at.x+radius)/CELL)+1):
            var cell=Vector2i(x,z)
            if cell not in home_cells:continue
            for s:School in home_cells[cell]:
                if s.home.distance_squared_to(at)<=radius_sq:found.append(s)
    return found

# Sound can cross a narrow channel, but never a sandbar. Resolve the
# closest actual ray, not its home marker nor the visual quality setting.
func calling_distance(reach:float):
    var found=null
    var best=reach*reach
    var here=w.player.pos
    for s in grounds(here,reach+7.11):
        if not s.members:spawn(s)
        if not s.rays or s.launch>=-PREPARE or s.resting:continue
        var ray=s.members[0]
        var d=here.distance_squared_to(ray.pos)
        if d>best or room(here)<.21:continue
        var clear=true
        for j in range(1,14):
            if room(here.lerp(ray.pos,float(j)/14.))<.553:
                clear=false
                break
        if clear:
            best=d
            found=s
    return found

func update_candidates():
    for s in nearby:s.active=false
    nearby.clear()
    last_camera=camera.global_position
    timer=.236
    for i in batches.size():
        var radius=(range_close*1.22 if i%2==0 else range_far)+4.
        var origin=Vector3(last_camera.x-radius,-2.,last_camera.z-radius)
        batches[i].multimesh.custom_aabb=AABB(origin,Vector3(2.*radius,3.72,2.*radius))
    # Include excursions away from the feeding ground and two metres of
    # camera movement before the next candidate refresh.
    var r=range_far+14.5
    for s in grounds(Wild.pos(last_camera),r):
        var center=Vector3(s.home.x,-.44,s.home.y)
        if last_camera.distance_squared_to(center)<r*r:nearby.append(s)

func in_frame(p:Vector3,r:float)->bool:
    for plane:Plane in planes:
        if plane.distance_to(p)>r:return false
    return true

func fish_point(s:School,i:int)->Vector3:
    var a=s.members[i]
    var blend=s.progress
    var point=a.previous.lerp(a.pos,blend)
    var y=-lerpf(a.old_depth,a.depth,blend)
    if i==0 and s.launch>=.0:
        var t=clampf(lerpf(s.last_launch,s.launch,blend),.0,s.flight)
        y+=.5*BREACH_G*t*(s.flight-t)
    elif s.glint==i:y=lerpf(y,spray.surface(point).y-.087,s.rise)
    return Vector3(point.x,y,point.y)

# An Opalfin noses up to take a surface insect. Both the little dimple
# and the larger run of rings mark real, currently fishable schools.
func feeding(s:School,dt:float):
    if s.launch>=.0 and s.active:
        var elapsed=lerpf(s.last_launch,s.launch,s.progress)
        var wing=(s.entry-s.fall).orthogonal().normalized()
        spray.breach(s.entry,elapsed-s.surface_time,false,wing)
        spray.breach(s.fall,elapsed-s.flight+s.surface_time,true,wing)
    if s.resting or s.center.distance_squared_to(w.player.pos)>196. or s.launch>=-PREPARE:
        s.glint=-1
        return
    s.nibble+=dt
    if dt>.0 and s.nibble>s.bite_delay:
        s.bite_delay=s.random.randf_range(2.23,4.77)+stage.rain*1.53
        s.nibble=.0
        s.glint=-1
        var best=144.
        for i in range(s.rays,s.count):
            var a=s.members[i]
            var d=a.pos.distance_squared_to(w.player.pos)
            if d>=best or a.alert>.58:continue
            s.glint=i
            best=d
    if s.glint<0:return
    s.rise=smoothstep(.0,.45,s.nibble)*(1.-smoothstep(.463,1.05,s.nibble))
    if s.nibble<.392 and dt>.0:
        var at=s.members[s.glint]
        s.eddy=at.pos+at.direction*.294*at.size
    if s.active:spray.feed(s.eddy,s.nibble-.392)

func mouth()->Vector3:
    var player=w.player
    if fisher and fisher.r and Wild.pos(fisher.position).distance_squared_to(player.pos)<1.:
        var r=fisher.r
        var organ=w.form.mouth
        var pose=fisher.pose
        if not TIPS.has(organ):
            # A Shear beak on the face carries the fish itself. If mounted
            # elsewhere it still grants Scoop, but food goes to the mouth.
            for graft in r.living:
                if graft.part.type!="beaklet" or graft.part.zone!="head":continue
                var tip=graft.base*(graft.size*Vector3(.0,.472,-.048))
                var beak=(pose[graft.index]*tip).lerp(pose[graft.index+1]*tip,.43)
                return fisher.transform*beak
        var local=TIPS.get(organ,Vector3(0,-.151,.578))
        if organ=="pick":local.z+=.287*(fisher.g.fangLength-1.)
        var upper=r.head+r.snout_point(local,r.custom_jaw)*r.size
        if organ=="sip":return fisher.transform*(pose[44]*upper)
        var lower=r.head+r.snout_point(local,r.custom_jaw,true)*r.size
        upper=pose[Beast.HEAD]*upper
        lower=pose[Beast.JAW]*lower
        return fisher.transform*upper.lerp(lower,.43)
    # Headless simulation and the first frame after fast travel.
    var at=Vector3(player.pos.x,w.b.y,player.pos.y)
    return at+Basis(Vector3.UP,player.yaw)*w.special.form_end*w.scale

func clear_cast(from:Vector3,to:Vector3)->bool:
    var n=ceili(from.distance_to(to)/.188)
    var wet=false
    for j in range(1,n):
        var test=from.lerp(to,float(j)/n)
        var at=Wild.pos(test)
        var bottom=Wild.soil(at)
        if bottom>test.y-.026 or (wet and bottom>.018):return false
        if bottom<-.084:wet=true
        if Wild.resolve(at,.035,test.y).distance_squared_to(at)>.0001:return false
    return true

func try_scoop()->bool:
    if w.down or observe or spray.age<Scoop.SWALLOW:return false
    if w.b.glide or w.b.jump>.08:
        w.toast("Land or settle in the water to scoop","fish",w.ICE)
        return false
    var head=mouth()
    var best=REACH*REACH
    var chosen:School
    var slot=-1
    var waiting=INF
    var blocked=false
    # Search the simulation, independent of camera, frustum or draw budget.
    for s in grounds(Wild.pos(head),16.):
        if not s.members:spawn(s)
        var delay=w.p.shoal_rest.get(str(s.index),.0)-w.p.elapsed
        if s.resting and delay<=.0:adjust_count(s)
        if delay>.0:
            if s.center.distance_squared_to(Wild.pos(head))<100.:waiting=minf(waiting,delay)
            continue
        for i in range(s.rays,s.count):
            var at=fish_point(s,i)
            var d=head.distance_squared_to(at)
            if d>best:continue
            if not clear_cast(head,at):
                blocked=true
                continue
            best=d
            chosen=s
            slot=i
    if not chosen:
        var hint="Look for Opalfin ripples near the water’s edge"
        if blocked:hint="Move to a clear stretch of water"
        elif is_finite(waiting):hint="This school is regrouping   ·   %d s"%ceili(waiting)
        w.toast(hint,"fish",w.ICE)
        return false
    var fish=chosen.members[slot]
    var at=fish_point(chosen,slot)
    spray.take(at,fish,chosen.progress,w.player.pos)
    chosen.members.remove_at(slot)
    chosen.members.append(fish)
    w.p.shoal_rest[str(chosen.index)]=w.p.elapsed+RECOVERY
    adjust_count(chosen)
    chosen.alarm=1.
    for i in range(chosen.rays,chosen.count):chosen.members[i].alert=1.
    w.p.catches+=1
    var before=roundi(w.player.food)
    w.player.food=minf(100.,w.player.food+(30. if w.has("leviathan") else 22.))
    var added=roundi(w.player.food)-before
    w.gain(3)
    w.b.eat=.615
    w.toast("Opalfin   ·   +%d food"%added if added else "Caught an Opalfin","fish",w.ICE)
    w.save()
    return true

func plankton(s:School,i:int,point:Vector3,course:float,turn:float,pulse:float,speed:float):
    var a=s.members[i]
    if current_count==LIMIT_FINS or point.y>.073:return
    var p=Wild.pos(point)
    if current_count==0:fin_box=Rect2(p,Vector2.ZERO)
    else:fin_box=fin_box.expand(p)
    var light=.589 if a.ray else .279
    if w.coldlight.guest==s:
        light+=.28 if a.ray else .086
        light+=w.coldlight.shine*(.801 if a.ray else .331)
    light*=smoothstep(-1.6,-.293,point.y)*smoothstep(.119,.85,speed)
    var size=a.size if a.ray else -.49*a.size
    fin_positions[current_count]=Vector4(p.x,p.y,sin(course),cos(course))
    fin_curves[current_count]=Vector4(size,turn,sin(pulse),light)
    current_count+=1

func publish():
    if not water or not (last_count or current_count):return
    if last_count!=current_count:water.set_shader_parameter("plankton_count",current_count)
    if current_count:
        var b=fin_box.grow(3.619)
        water.set_shader_parameter("plankton_bounds",Vector4(b.position.x,b.position.y,b.end.x,b.end.y))
        water.set_shader_parameter("plankton_trace",fin_positions)
        water.set_shader_parameter("plankton_bend",fin_curves)
    last_count=current_count
    current_count=0

func submit(s:School,i:int):
    var a=s.members[i]
    var blend=s.progress
    var p=fish_point(s,i)
    var dist_sq=camera.global_position.distance_squared_to(p)
    if dist_sq>range_far*range_far or not in_frame(p,a.radius):return
    var detail=range_close*(1.22 if a.ray else .938)
    var index=(2 if a.ray else 0)+int(dist_sq>detail*detail)
    var slot=occupied[index]
    if slot>=CAPACITY[index]:return
    var course=lerp_angle(a.old_course,a.course,blend)
    var turn=lerpf(a.old_turn,a.turn,blend)
    var roll=-turn*(.092 if a.ray else .282)
    var pitch=lerpf(a.old_pitch,a.pitch,blend)
    if i==s.glint:
        var dip=sin(clampf(s.nibble/1.05,.0,1.)*TAU)
        pitch-=.46*dip
    if i==0 and s.launch>=-PREPARE and s.launch<s.flight+.31:
        var t=lerpf(s.last_launch,s.launch,blend)
        var tilt=smoothstep(-PREPARE,.0,t)*(1.-smoothstep(s.flight,s.flight+.31,t))
        pitch=lerpf(pitch,atan2(BREACH_G*(t-.5*s.flight),s.surge)*.867,tilt)
        roll+=.41*s.flank*sin(PI*clampf(t/s.flight,.0,1.))
    var axes=Basis.from_euler(Vector3(pitch,course,roll)).scaled(Vector3.ONE*a.size)
    var pulse=lerpf(a.last_beat,a.beat,blend)
    var custom=Color(fposmod(pulse,TAU),lerpf(a.old_speed,a.speed,blend),turn,a.style)
    if stage.night>.19 and water and dist_sq<660. and current_count<LIMIT_FINS:
        plankton(s,i,p,course,turn,pulse,custom.g)
    var m=batches[index].multimesh
    m.set_instance_transform(slot,Transform3D(axes,p))
    m.set_instance_custom_data(slot,custom)
    if observe:
        if a.ray:veilrays.append(p)
        else:opalfins.append(p)
    occupied[index]+=1
    submitted_triangles+=triangles[index]
    visible_count+=1

func step(dt:float,force=false):
    if observe:dt=.0
    opalfins.clear()
    veilrays.clear()
    if batches.is_empty():return
    spray.begin(stage,camera)
    if spray.age<Scoop.END:spray.advance(w,.0 if observe else dt,mouth())
    timer-=dt
    if force or timer<=0. or camera.global_position.distance_squared_to(last_camera)>4.:
        update_candidates()
    if nearby.is_empty() and visible_count==0:
        active_count=0
        spray.finish()
        return
    active_count=0
    visible_count=0
    submitted_triangles=0
    occupied.fill(0)
    planes=camera.get_frustum()
    var close=maxf(8.,range_close+2.)
    for s in nearby:
        var at=Vector3(s.center.x,-.51,s.center.y)
        var d=camera.global_position.distance_squared_to(at)
        s.active=d<(range_far+s.bound)*(range_far+s.bound) and in_frame(at,s.bound)
        # Keep swimmers near a shoreline fisher moving even behind the lens.
        if not s.active and s.home.distance_squared_to(w.player.pos)>289.:continue
        if not s.members:spawn(s)
        if s.resting and w.p.shoal_rest.get(str(s.index),.0)<=w.p.elapsed:adjust_count(s)
        # Stagger updates across schools. Distant schools steer less often,
        # while the pose and travelling wave still interpolate every frame.
        var interval=minf(.077,tick*(1.+.94*smoothstep(close*close,range_far*range_far*.73,d)))
        if s==w.coldlight.guest:interval=1./30.
        s.progress+=minf(dt,.114)/interval
        var passes=floori(s.progress)
        s.progress-=passes
        for j in passes:school_step(s,interval)
        feeding(s,dt)
        if not s.active:continue
        active_count+=s.count
        for i in s.count:submit(s,i)
    publish()
    spray.finish()
    for i in batches.size():
        batches[i].visible=occupied[i]>0
        batches[i].multimesh.visible_instance_count=occupied[i]
        if occupied[i]==0:continue
        skins[i].set_shader_parameter("clock",stage.clock)
        skins[i].set_shader_parameter("night",stage.night)
