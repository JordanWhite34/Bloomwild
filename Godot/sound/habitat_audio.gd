extends RefCounted
## Ambient details are tied to authored features, including specific steam
## vents, close trees, channels, coasts and wildlife. Bed intensity changes
## without a hard cut on biome boundaries. Each emitter stays in world space.
const Streams=preload("res://simulation/streams.gd")
const BED_KEYS=["surf","boughs","slipstream","submerged","wake"]
const PALETTES={
    "meadow":["meadow","insects","brush","meadow"],
    "glade":["forest","creak","meadow","brush"],
    "coast":["gull","marsh","gull","drops"],
    "ridge":["scree","howl","gull","brush"],
    "fen":["marsh","insects","drops","marsh"],
    "basalt":["howl","scree","scree","gull"],
    "summit":["howl","scree","howl","gull"]}
const ANCHORS=["brush","creak","forest","meadow"]
const LIGHT_VOLUME={"gull":.212,"meadow":.214,"marsh":.222,"insects":.146,
    "drops":.251,"howl":.309,"scree":.223,"creak":.24,"forest":.287,"brush":.201}
const DISTANCE={"gull":19.3,"meadow":13.9,"marsh":11.1,"insects":9.1,
    "drops":8.3,"howl":18.1,"scree":13.1,"creak":11.3,"forest":13.8,"brush":7.3}
var wood=preload("res://sound/highwood.gd").new()
var exposure=preload("res://sound/exposure.gd").new()
var vents:AudioStreamPlayer3D
var vent_position=Vector3.INF
var vent_gain=.0
var survey=.0
var focus=Vector2.INF
var woodland=Vector2.INF
var giant=Vector2.INF
var canopy=.0
var nearby=0.
var shore=.0
var next=3.41
var last=""
var source=Vector3.INF
var layers={}
var levels={}
var air=.0
var air_pitch=.784
var last_vent=Vector3.INF
var submerged=.0
var water=.0
var pace=.0
var current=.0
var next_water=.0
var below=false
var floated=-5.

func setup(m):
    wood.setup()
    for k in BED_KEYS:
        var voice=AudioStreamPlayer.new()
        voice.name="Field_"+k
        voice.volume_db=-80.
        voice.bus="Chorus"
        m.add_child(voice)
        layers[k]=voice
        levels[k]=.0
    vents=AudioStreamPlayer3D.new()
    vents.name="Steam"
    vents.unit_size=6.09
    vents.max_distance=36.
    vents.attenuation_filter_cutoff_hz=5621.
    vents.attenuation_filter_db=-17.
    vents.max_db=-6.
    vents.volume_db=-80.
    vents.bus="Chorus"
    m.add_child(vents)

func reset():
    exposure.reset()
    wood.reset()
    survey=.0
    submerged=.0
    water=.0
    pace=.0
    current=.0
    next_water=.0
    below=false
    floated=-5.
    focus=Vector2.INF
    woodland=Vector2.INF
    giant=Vector2.INF
    canopy=.0
    nearby=.0
    shore=.0
    next=3.41
    last=""
    source=Vector3.INF
    vent_position=Vector3.INF
    last_vent=Vector3.INF
    vent_gain=.0
    if vents:vents.stop()
    for k in layers:
        layers[k].stop()
        layers[k].volume_db=-80.
        levels[k]=.0
    air=.0
    air_pitch=.784

func close():
    reset()
    wood.close()
    for voice in layers.values():voice.stream=null
    layers.clear()
    if vents:vents.stream=null

# This is the same deterministic artist's choice used by Foliage.landmark.
static func is_vent(prop:Dictionary)->bool:
    if prop.kind!="spire":return false
    var index=absi(int(prop.angle*13.997+prop.x*4.146+prop.z*8.157))
    return index%3==0 and Wild.habitat(Wild.at(prop))=="basalt"

func inspect(pos:Vector2):
    exposure.survey(pos)
    var sum=.0
    var nearest=INF
    var tallest=INF
    var steam=INF
    vent_position=Vector3.INF
    woodland=Vector2.INF
    giant=Vector2.INF
    focus=pos
    var cell=Vector2i((pos/Wild.TREE_CELL).floor())
    for x in 3:
        for y in 3:
            var key=cell+Vector2i(x-1,y-1)
            if key not in Wild.tree_cells:continue
            for tree in Wild.tree_cells[key]:
                var t=Wild.at(tree)
                var d=pos.distance_squared_to(t)
                if d>36.*36.:continue
                if tree.kind in ["crags","arch"]:continue
                if tree.kind=="spire":
                    if d<steam and is_vent(tree):
                        steam=d
                        vent_position=Wild.point(t,3.179*tree.scale)
                    continue
                var broad=tree.radius>2.32 or tree.get("giant",false) or tree.kind=="starTree"
                if broad and d<tallest:tallest=d;giant=t
                if d<nearest:nearest=d;woodland=t
                var radius=tree.radius+(14.36 if broad else 9.19)
                if d<radius*radius:sum+=.45*(1.-d/(radius*radius))*(1.84 if broad else 1.)
    nearby=clampf(sum,.0,1.)
    survey=.347

func loop(m,key:String,goal:float,dt:float,time_scale=1.67):
    var voice=layers[key]
    var level=lerpf(levels[key],goal,1.-exp(-dt*time_scale))
    levels[key]=level
    if maxf(level,goal)<.0014:
        if voice.playing:voice.stop()
        return
    if not voice.playing:
        if not voice.stream:voice.stream=m.bank.sample(key)
        if not voice.stream:return
        voice.volume_db=linear_to_db(maxf(level,.0001))
        voice.play(m.rng.randf_range(.0,voice.stream.get_length()*.947))
    m.fade(voice,level)

func hydraulic(m,dt:float,bed:float):
    var goal=bed*.713
    if not vent_position.is_finite():goal=.0
    elif last_vent.is_finite() and last_vent.distance_squared_to(vent_position)>3.:
        # Fade out the old vent before moving the source. This also keeps
        # the emitter from sliding through the listener during fast travel.
        goal=.0
        if vent_gain<.001:last_vent=Vector3.INF
    elif not vents.playing or not last_vent.is_finite():
        vents.global_position=vent_position
        last_vent=vent_position
        if not vents.stream:vents.stream=m.bank.sample("vent")
        if not vents.stream:return
        if not vents.playing:vents.play()
    vent_gain=lerpf(vent_gain,goal,1.-exp(-5.33*dt))
    if vent_gain<.001 and goal<=.0:
        if vents.playing:vents.stop()
        last_vent=Vector3.INF
        return
    m.fade(vents,vent_gain)

func spot(m,climate,at:Vector2):
    var w=m.field
    var biome=w.region
    if biome not in PALETTES:return
    var types=PALETTES[biome]
    var dark=climate.night>.621
    if dark:
        if biome in ["basalt","summit","ridge"]:types=["scree","howl","brush","gull"]
        elif biome=="coast":types=["drops","gull","insects"]
        elif biome=="fen":types=["marsh","insects"]
        else:types=["insects","creak","forest","brush"]
    if climate.rain>.516:
        types=["creak","drops","drops","brush"] if canopy>.32 else ["howl","drops"]
    elif giant.is_finite() and m.rng.randf()<.318:types=["creak"]
    var key=types[m.rng.randi_range(0,types.size()-1)]
    if key==last and types.size()>1:
        var cursor=m.rng.randi_range(0,types.size()-1)
        for t in types.size():
            var alternative=types[(cursor+t)%types.size()]
            if alternative!=last:
                key=alternative
                break
    if not woodland.is_finite() and key=="creak":key="brush"
    var distance=DISTANCE[key]
    var theta=m.rng.randf_range(-PI,PI)
    var p=at+Wild.dir(theta)*distance*m.rng.randf_range(.633,1.12)
    var height=1.17
    if key in ANCHORS and woodland.is_finite():
        var target=giant if key=="creak" and giant.is_finite() else woodland
        var skew=Vector2.ZERO if key=="creak" else Wild.dir(theta)*3.37
        p=target+skew
        if p.distance_squared_to(at)>566.:return
        height=m.rng.randf_range(.53,1.73) if key=="brush" else m.rng.randf_range(3.11,8.63)
    elif key=="gull":height=m.rng.randf_range(6.3,11.7)
    elif key=="howl":height=m.rng.randf_range(4.2,8.8)
    elif key in ["drops","marsh","scree","insects"]:height=.49
    source=Wild.point(p,height)
    var amplitude=m.rng.randf_range(.773,1.08)*LIGHT_VOLUME[key]*(.73 if dark else 1.)
    if key=="gull":amplitude*=1.36 if biome!="coast" else 1.06
    var pitch=m.rng.randf_range(.788,1.193)
    var voice=m.play_clip(m.bank.variant(key),pitch,amplitude,p,"Chorus",0,source.y)
    if voice:
        last=key
        if key=="gull" and not exposure.passing and m.rng.randf()<(.82 if biome!="coast" else .497):
            exposure.flyby(m,voice)

# A swimmer hears both air and the movement of the body in the water.
# A low camera near a wave or a stream gets closer to the bubbles.
# Suppress the airborne layers only if the listener actually goes under.
func waterline(m,dt:float,bed:float,active:bool):
    var w=m.field
    var pos=w.player.pos
    var swim=w.b.swim
    var liquid=swim or w.b.wet>.68 and Streams.wet(pos)
    var pressure=.0
    var scale=.0
    if swim:scale=.361+.171*smoothstep(.36,3.1,-Wild.soil(pos))
    elif liquid:scale=.087
    var ear=m.get_viewport().get_camera_3d() if m.is_inside_tree() else null
    if ear and (swim or liquid or ear.global_position.y<.56):
        var q=Wild.pos(ear.global_position)
        if q.distance_squared_to(pos)<34.*34.:
            var line=maxf(.0,Streams.waterline(q))
            if Wild.soil(q)<line-.021:
                var depth=line-ear.global_position.y
                pressure=smoothstep(-.029,.31,depth)
                scale=maxf(scale,.361*smoothstep(-.81,-.11,depth)+.728*pressure)
    submerged=lerpf(submerged,pressure,1.-exp(-dt*8.47))
    water=lerpf(water,scale,1.-exp(-dt*(3.98 if scale>water else 2.09)))
    var push=1. if active and swim and w.ranges.inlets.pull>.0 else .0
    var moving=.0
    if active and liquid and not w.down and not w.duet:
        moving=smoothstep(.39,5.26,w.b.speed)*(.811 if swim else .261)
        if w.b.dash>.0:moving=maxf(moving,.824)
    pace=lerpf(pace,moving,1.-exp(-dt*(6.79 if moving>pace else 3.24)))
    current=lerpf(current,push,1.-exp(-dt*(4.47 if push>current else 2.11)))
    var wake=.491*pace+.287*current+.067*water
    loop(m,"submerged",water*bed*(1.+.361*submerged),dt,5.67)
    loop(m,"wake",wake*bed*(1.-.71*submerged),dt,6.38)
    layers.wake.pitch_scale=.837+.241*pace+.193*current
    layers.submerged.pitch_scale=.939-.171*submerged+.019*pace
    if active:
        if below and pressure<.11 and m.timer-floated>2.7:
            m.play_clip("surface",1.,.521*bed,Vector2.INF,"Chorus",3)
            floated=m.timer
        if pressure<.11 or pressure>.514:below=pressure>.514
        if current>.2:next_water-=dt
        else:next_water=.38
        if next_water<=.0 and current>.38 and not w.down and not w.duet:
            next_water=m.rng.randf_range(.861,1.663)
            var p=pos+Wild.dir(w.player.yaw)*m.rng.randf_range(.87,2.12)
            p+=Wild.dir(w.player.yaw+PI*.5)*(1.31 if m.rng.randf()>.5 else -1.31)
            m.play_clip(m.bank.variant("eddy"),m.rng.randf_range(.837,1.11),bed*current*.584,p,"Chorus",2,.18)

func step(m,dt:float,climate,bed:float,active:bool):
    var w=m.field
    var pos=w.player.pos
    survey-=dt
    if survey<=.0 or pos.distance_squared_to(focus)>16.:inspect(pos)
    waterline(m,dt,bed,active)
    bed*=1.-.843*submerged
    canopy=lerpf(canopy,nearby,1.-exp(-dt*2.57))
    exposure.step(m,dt,climate,bed*(.67 if w.tailwind.active else 1.),active)
    var base=1.-smoothstep(.67,8.7,w.b.ground)
    var coast=base*(.864 if w.region=="coast" else .521 if w.b.swim and w.region!="fen" else .0)
    shore=lerpf(shore,coast,1.-exp(-dt*1.97))
    var flight=1. if w.b.glide else .0
    var speed=smoothstep(5.71,10.8,w.b.speed)
    var speed_wind=.579+.117*speed if flight else .073*speed
    if w.gallop.weight>.0 and not flight:
        speed_wind+=w.gallop.weight*(.064+.209*w.gallop.surge)
    if w.b.dash>.0:speed_wind=maxf(speed_wind,.51)
    if w.tailwind.active:
        var current_wind=absf(w.tailwind.crosswind)*.031+minf(1.,w.tailwind.surge)*.13
        speed_wind=.216+.137*speed+current_wind
    # The ascent is a broad low rush. Let it slacken when the animal
    # hangs above the column, then whistle past its folded wings as it
    # dives. Use the one seamless stereo loop, even across a flare.
    var free_flight=w.b.has("windborne") and not w.tailwind.active
    var rise=.0
    var dive=.0
    if free_flight:
        var forward=smoothstep(.87,11.5,w.b.speed)
        rise=smoothstep(.55,12.8,w.b.vy)
        dive=smoothstep(1.07,16.3,-w.b.vy)
        var glide=.337+.341*forward+.327*rise
        speed_wind=maxf(.517 if w.b.dash>.0 else .0,lerpf(glide,.852,dive))
        if w.clock<w.contact_call.quiet_until:speed_wind*=.74
    if not active:speed_wind=.0
    air=lerpf(air,speed_wind,1.-exp(-dt*(7.63 if speed_wind>air else 3.61)))
    loop(m,"slipstream",air*bed,dt,7.28)
    var pitch=lerpf(.784,1.152,minf(1.,air+.33*speed))
    if active and free_flight:pitch=lerpf(pitch-.112*rise,1.278,dive)
    air_pitch=lerpf(air_pitch,pitch,1.-exp(-dt*8.96))
    layers.slipstream.pitch_scale=air_pitch
    var ground=1.-.843*smoothstep(1.83,18.9,w.b.jump)
    loop(m,"surf",shore*bed*ground,dt)
    var branches=canopy*clampf(climate.breeze,.4,1.317)*(.489+.283*climate.rain)
    wood.step(m,dt,climate,bed,active)
    loop(m,"boughs",maxf(branches*ground,.48*wood.wash)*bed,dt)
    hydraulic(m,dt,bed*ground)
    if not active or not w.started or w.down or w.battle or w.epic.music or w.trial or w.duet or w.nacre.active:return
    if w.ranges.job.get("type") in ["hush","pace"] or w.clock<w.contact_call.quiet_until or submerged>.11 or w.b.jump>14.:return
    next-=dt
    if next<=0.:
        next=m.rng.randf_range(4.338,10.924)
        if w.b.moving<.1:next*=.839
        if w.region=="summit":next*=1.043
        spot(m,climate,pos)

