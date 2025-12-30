extends Node
## Reef soundscape and Deepbell family. See Audio/deepsound.py.
## The players and PCM are lazy, the surface filter runs only on dives.
const PATH="res://sound/landscape/downcurrent.dat"
const CUES=["plunge","surface","exhale","ping","fry","reef_chime","wash",
    "shoal","lost_fin","pressure","surge_chord"]
const RANGE={"breaker":88.,"deepbell":200.,"bellwake":83.,"bellrise":55.,"belldive":55.,"bellclear":55.}
const LOOPS=["soundings","coral","forests"]
# Snapping shells, swaying fronds, and a pitch multiplier for the reef.
# Each place has a different density and register, with open water between.
const GARDENS={
    "amber":Vector3(.61,.26,1.07), "pipes":Vector3(.21,.71,.77),
    "fans":Vector3(.22,.92,1.12), "fold":Vector3(.63,.43,.84),
    "lantern":Vector3(.51,.31,1.21), "wall":Vector3(.83,.12,.81),
    "cloisters":Vector3(.33,.67,1.01), "needle":Vector3(.78,.41,1.14),
    "gate":Vector3(.71,.62,.73)}
const OVERHEAD="Above the waterline"

var bank=preload("res://sound/foley_bank.gd").new()
var layers={}
var levels={}
var near=[]
var far=[]
var lowpass:AudioEffectLowPassFilter
var filtered=[]
var rng=RandomNumberGenerator.new()
var weight=.0
var entered=false
var next_phrase=.0
var next_call=.0
var next_fins=.0
var hush=.0
var fish_index=0
var broken=false
var last_oar=0
var recent={}
var held=false
var bells={}
var answer=.0

func prepare()->bool:
    if broken:return false
    if bank.source:return true
    if not bank.open(PATH):
        push_error("Bloomwild's reef recording bank could not be read.")
        broken=true
        return false
    rng.seed=371129
    for k in LOOPS:
        var node=AudioStreamPlayer.new()
        node.bus="Chorus"
        node.name=k
        node.volume_db=-80.
        add_child(node)
        layers[k]=node
        levels[k]=.0
    for i in 8:
        var node=AudioStreamPlayer.new()
        node.name="Current_"+str(i)
        add_child(node)
        near.append(node)
    for i in 7:
        var node=AudioStreamPlayer3D.new()
        node.name="Returning_"+str(i)
        # An echo from 46 m is gameplay information. Keep the bearing
        # and lower it by only three decibels across the entire basin.
        node.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
        node.attenuation_filter_db=-8.
        node.attenuation_filter_cutoff_hz=6493.
        node.panning_strength=1.18
        add_child(node)
        far.append(node)
    return true

func enter(m):
    if entered:return
    entered=true
    next_phrase=rng.randf_range(1.74,3.21)
    next_call=rng.randf_range(7.84,11.6)
    next_fins=1.64
    fish_index=0
    last_oar=int(m.field.b.stride>=PI)
    recent.clear()
    # Only the outdoor sources travel through this filter. The shoals,
    # UI, slider previews, photo controls and album stay on their own bus.
    if lowpass:return
    var idx=m.bus(OVERHEAD)
    AudioServer.set_bus_send(idx,"Chorus")
    if not AudioServer.get_bus_effect_count(idx):
        var fx=AudioEffectLowPassFilter.new()
        fx.resonance=.17
        AudioServer.add_bus_effect(idx,fx)
    lowpass=AudioServer.get_bus_effect(idx,0)
    lowpass.cutoff_hz=17500.
    AudioServer.set_bus_effect_enabled(idx,0,true)
    filtered=m.layers.values()+m.habitat.layers.values()+[m.cataract,m.habitat.vents]
    for voice in filtered:voice.bus=OVERHEAD

func open_air():
    if not lowpass:return
    for voice in filtered:voice.bus="Chorus"
    filtered.clear()
    AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(OVERHEAD),0,false)
    lowpass=null
    weight=.0
    for k in layers:
        layers[k].stop()
        levels[k]=.0
    for v in near+far:
        if v.has_meta("fish"):v.remove_meta("fish")
        if v.get_meta("deep_only",false):
            if v.stream_paused:v.stream_paused=false
            v.stop()

func hold(value:bool):
    if not bank.source or (not held and not value):return
    # A new 3D stream starts on the next physics tick. Check again
    # while held to catch a reply queued just as the photo menu opened.
    held=value
    for v in near+far:
        if v.stream_paused!=value and (v.playing or v.stream_paused):v.stream_paused=value

func reset():
    if not bank.source:return
    open_air()
    hold(false)
    for v in near+far:
        v.stop()
        v.stream=null
        if v.has_meta("fish"):v.remove_meta("fish")
    entered=false
    bells.clear()
    answer=.0
    hush=.0
    recent.clear()

func close():
    reset()
    for node in layers.values():node.stream=null
    bank.close()

func start(m,key:String,channel:String,gain:float,pitch:float,at=Vector3.INF,rank=2,fish=null):
    var spatial=at.is_finite()
    var voice=m.acquire(far if spatial else near,rank,channel)
    if not voice:return null
    var tape=bank.sample(key)
    if not tape:return null
    if voice.playing:voice.stop()
    if voice.bus!=channel:voice.bus=channel
    voice.stream=tape
    if spatial:
        voice.global_position=at
        voice.attenuation_filter_cutoff_hz=lerpf(6920.,2810.,
            smoothstep(7.,47.,m.field.dive.body.distance_to(at)))
    voice.pitch_scale=clampf(pitch,.54,1.61)
    voice.set_meta("strength",rank)
    voice.set_meta("sequence",m.event_count)
    voice.set_meta("since",m.timer)
    voice.set_meta("clip",key)
    voice.set_meta("nominal",gain)
    voice.set_meta("deep_only",channel!="Effects")
    if fish:voice.set_meta("fish",fish)
    elif voice.has_meta("fish"):voice.remove_meta("fish")
    voice.volume_db=linear_to_db(maxf(gain,.0001))
    voice.play()
    if held:voice.stream_paused=true
    m.event_count+=1
    return voice

# The sensor returns a horizontal point. Resolve to the closest actual
# school, even when another group is already the next objective.
static func school(d,point:Vector2):
    var source=null
    var best=INF
    for fish in d.groups:
        var delta=Wild.pos(fish.center).distance_squared_to(point)
        if delta<best:
            best=delta
            source=fish
    return source if best<4. else null

func cue(m,id:String,pitch:float,gain:float,at:Vector2):
    if m.player_mode or not m.field:return
    if id in RANGE:
        bell(m,id,pitch,gain,at)
        return
    if not m.field.dive.active and not entered:return
    if not prepare():return
    var d=m.field.dive
    var key=id
    var rank=6
    var fish=null
    var p=Vector3.INF
    if at.is_finite():
        if id in ["fry","lost_fin","shoal"]:fish=school(d,at)
        p=fish.center if fish else Vector3(at.x,d.target.y,at.y)
        gain*=1.-.29*smoothstep(6.,46.,d.body.distance_to(p))
    match id:
        "plunge":
            # A restart in the practice pool replaces the previous
            # audition, including any reply still travelling with it.
            if entered and d.practice:reset()
            enter(m)
            gain*=.757
        "surface":
            m.habitat.below=false
            m.habitat.floated=m.timer
            gain*=.719
        "exhale":
            key=bank.variant(id,5)
            gain*=.373 if hush<=.0 else .196
            rank=1
        "wash":
            key=bank.variant(id,3)
            gain*=.607
            rank=4
        "ping":
            key=bank.variant(id,3)
            gain*=.37 if m.timer-recent.get("shoal",-8.)<.296 else .641
        "fry":
            key="fry"+str(fish.index if fish else 0)
            gain*=1.057
        "reef_chime":gain*=.971
        "shoal":
            key=bank.variant("harbor",3) if at.is_finite() else bank.variant("shoal",2)
            if at.is_finite():
                # Several schools may arrive together. Keep a voice at each
                # location, without covering the single reunion chord.
                gain*=.336 if m.timer-recent.get("safe",-8.)<.237 else .587
                recent.safe=m.timer
            else:
                gain*=.689
                recent.shoal=m.timer
        "surge_chord":
            gain*=.731
            hush=2.14
        "lost_fin":
            gain*=.627 if m.timer-recent.get(id,-8.)<.257 else 1.131
            recent[id]=m.timer
        "pressure":
            rank=8
            gain*=.936
            hush=1.257
    if rank>=6:
        hush=maxf(hush,.725)
        m.foreground(.412 if rank>6 else .224,.54)
    start(m,key,"Effects",gain,pitch,p,rank,fish)

# The adult and juveniles are moving targets seen from either side of
# the surface. Use the same call for a far encounter and a greeting.
func bell(m,id:String,pitch:float,gain:float,at:Vector2):
    if not at.is_finite() or at.distance_to(m.field.player.pos)>=RANGE[id]:return
    if not prepare():return
    var group=m.field.tidebells
    var point=bell_position(group,id) if group.present else Vector3(at.x,.0,at.y)
    if id=="breaker":point=Vector3(at.x,.08,at.y)
    var level=gain*(.76 if id=="bellwake" else .974)
    var v=start(m,id,"Effects",level,pitch,point,4 if id=="bellwake" else 6)
    if not v:return
    bells[v]=v.get_meta("sequence")
    if id in group.VOICES:answer=.948
    track_call(m,v,id,group)
    var strength=db_to_linear(v.volume_db)
    if id!="bellwake" and strength>.093:
        var release=2.68 if id in ["deepbell","bellclear"] else .683
        m.foreground(clampf(strength*.63,.084,.482),release)
        hush=maxf(hush,release+.367)
        next_call=maxf(next_call,release+6.31)

static func bell_position(group,id:String)->Vector3:
    var index=group.VOICES.find(id)
    return group.young[index] if index>=0 else group.snout()

func track_call(m,v,id:String,group):
    var point=bell_position(group,id) if group.present and id!="breaker" else v.global_position
    if v.global_position.distance_squared_to(point)>.0001:v.global_position=point
    var fraction=clampf(m.field.player.pos.distance_to(Wild.pos(point))/RANGE[id],.0,1.)
    var amount=(1.-.68*smoothstep(.057,.967,fraction))*(1.-smoothstep(.83,1.,fraction))
    var filter_hz=lerpf(6731.,1016.,smoothstep(.11,.94,fraction))
    if id in ["bellwake","breaker"]:filter_hz*=1.-.768*weight
    elif id=="deepbell":amount*=1.-.61*smoothstep(.0,.21,answer)
    if absf(v.attenuation_filter_cutoff_hz-filter_hz)>4.:v.attenuation_filter_cutoff_hz=filter_hz
    m.fade(v,v.get_meta("nominal")*amount)

func song(m,dt:float):
    var group=m.field.tidebells
    answer=maxf(.0,answer-dt)
    for v in bells.keys():
        if v.get_meta("sequence")!=bells[v] or not v.playing:bells.erase(v)
        else:track_call(m,v,v.get_meta("clip"),group)

func layer(m,k:String,target:float,pitch:float,dt:float):
    var voice=layers[k]
    var volume=lerpf(levels[k],target,1.-exp(-dt*4.61))
    levels[k]=volume
    if maxf(volume,target)<.0013:
        if voice.playing:voice.stop()
        return
    if not voice.playing:
        if not voice.stream:voice.stream=bank.sample(k)
        if not voice.stream:return
        voice.volume_db=linear_to_db(maxf(volume,.0001))
        voice.pitch_scale=pitch
        voice.play(rng.randf_range(.0,voice.stream.get_length()*.93))
    if absf(voice.pitch_scale-pitch)>.0015:
        voice.pitch_scale=lerpf(voice.pitch_scale,pitch,1.-exp(-3.7*dt))
    m.fade(voice,volume)

func stroke(m,d):
    # A power stroke draws water down beside each shoulder. Both timing
    # and side follow the physical animation. Near-idle, repeated breath
    # and emergency ascent leave the low register free.
    var b=m.field.b
    var oar=int(b.stride>=PI)
    if last_oar==oar:return
    last_oar=oar
    if d.rising or d.breath<.11 or b.speed<1.17 or d.surge>.04:return
    var power=smoothstep(.81,7.16,b.speed)
    var amount=(.073+.097*power)*(.47 if hush>.0 else 1.)
    var pitch=.988*pow(maxf(.44,m.field.scale),-.38)+.173*power
    var key=bank.variant("left" if oar else "right",2)
    start(m,key,"Effects",amount,pitch,Vector3.INF,1)

func residents(m,d,dt:float):
    stroke(m,d)
    next_phrase-=dt
    next_call-=dt
    next_fins-=dt
    if d.rising or hush>.0 or d.breath<.229:return
    var family=m.field.tidebells
    if family.present and family.playing:
        next_call=maxf(next_call,6.91)
        next_phrase=maxf(next_phrase,3.87)
        return
    if next_phrase<=.0:
        start(m,bank.variant("distance",3),"Orchestra",.514,1.,Vector3.INF,2)
        next_phrase=rng.randf_range(14.81,21.57)
        next_call=maxf(5.82,next_call)
    if next_call<=.0:
        var ahead=Wild.dir(rng.randf_range(-PI,PI))*rng.randf_range(28.,43.)
        var where=d.body+Vector3(ahead.x,-1.54,ahead.y)
        start(m,bank.variant("pelagic",3),"Chorus",.519,rng.randf_range(.74,1.031),where)
        next_call=rng.randf_range(19.1,31.47)
        next_phrase=maxf(next_phrase,4.96)
    if next_fins<=.0 and d.groups:
        # Hear fins from one real shoal at a time, as it passes. The
        # same emitter follows its centre while the school turns.
        var group=d.groups[fish_index%d.groups.size()]
        fish_index+=1
        var gap=group.center.distance_to(d.body)
        next_fins=.394
        if gap<8.1:
            var volume=.256*(1.-smoothstep(1.,9.,gap))
            start(m,bank.variant("fins",3),"Chorus",volume,.828+.11*group.index,group.center,1,group)
            next_fins=rng.randf_range(1.52,3.37)

func tick(m,dt:float,paused:bool):
    var d=m.field.dive
    if m.player_mode:return
    if bank.source:
        hold(paused)
        if not paused and bells:song(m,dt)
    if d.active:
        if not entered:
            if not prepare():return
            enter(m)
    elif not lowpass:return
    else:entered=false
    var z=smoothstep(.04,5.41,d.depth)
    var submersion=.0
    if d.active:submersion=.186+.664*smoothstep(.0,1.312,d.depth)+.15*z
    weight=lerpf(weight,submersion,1.-exp(-dt*(8.47 if d.active else 5.53)))
    if not d.active and weight<.0016:
        open_air()
        return
    lowpass.cutoff_hz=17500.*exp(-3.89*weight)
    # Blend the same long current with two local materials. Pass close
    # to stone to hear its inhabitants. Motion opens the upper band.
    var palette=GARDENS.get(d.at,Vector3.ZERO)
    var garden=1.-smoothstep(6.,d.RADIUS,d.body.distance_to(d.shelter)) if d.at else .0
    var pace=smoothstep(.42,6.84,m.field.b.speed)
    var gain=weight*(.41 if paused else 1.)*(1.-.48*m.duck_now)
    layer(m,"soundings",gain*(.677+.13*pace),.925-.151*z+.107*pace,dt)
    layer(m,"coral",gain*garden*palette.x*.342,maxf(.758,palette.z),dt)
    layer(m,"forests",gain*garden*palette.y*.451,.891+.127*pace+.147*palette.z,dt)
    if paused:return
    hush=maxf(.0,hush-dt)
    for v in near+far:
        if not v.playing:
            if v.has_meta("fish"):v.remove_meta("fish")
            continue
        if v.has_meta("fish"):
            var fish=v.get_meta("fish")
            if fish in d.groups:v.global_position=fish.center
            else:v.remove_meta("fish")
        if v.get_meta("deep_only"):
            m.fade(v,v.get_meta("nominal")*weight*(1.-.831*m.duck_now))
    if d.active:residents(m,d,dt)
