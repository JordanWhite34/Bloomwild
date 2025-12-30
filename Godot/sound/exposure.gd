extends RefCounted
## The wind that bends grass and blows whitewater spray passes the ear.
## The individual gust and wet leaves are 3D sources. The distant stereo
## beds cover a wider space, and the player can outrun a local squall.
const WIND=Vector2(.891,.454)
const HIGHLANDS=["summit","basalt","ridge"]
var next_gust=5.71
var next_drop=1.77
var wet=.0
var shelter=.0
var exposed=1.
var gust={}
var passing={}
var flutter=.0
var beats=0
var recent={}

func reset():
    next_gust=5.71
    next_drop=1.77
    wet=.0
    shelter=.0
    exposed=1.
    gust={}
    passing={}
    flutter=.0
    beats=0
    recent.clear()

func survey(pos:Vector2):
    # A high lip of rock on the upwind side protects a lee slope.
    var ground=Wild.soil(pos)
    var height=maxf(Wild.soil(pos-WIND*5.87)-ground,
        (Wild.soil(pos-WIND*13.43)-ground)*.714)
    shelter=smoothstep(.51,3.43,height)

static func drift(voice,velocity:Vector2)->Dictionary:
    if not voice:return {}
    return {"sender":voice,"sequence":voice.get_meta("sequence"),"start":voice.global_position,
        "move":Vector3(velocity.x,.0,velocity.y),"age":.0}

# Do not move a later animal or cue after the player has been reassigned.
static func advance(p:Dictionary,dt:float)->bool:
    if not p:return false
    var voice=p.sender
    if not is_instance_valid(voice) or voice.get_meta("sequence")!=p.sequence or not voice.playing:
        p.clear()
        return false
    p.age+=dt
    voice.global_position=p.start+p.move*p.age
    return true

func flyby(m,sender):
    var travel=m.field.player.pos-Wild.pos(sender.global_position)
    if travel.length_squared()<1.:return
    var across=travel.normalized().rotated(m.rng.randf_range(-.61,.61))
    var speed=m.rng.randf_range(5.31,8.86)
    passing=drift(sender,across*speed)
    beats=m.rng.randi_range(1,3)
    flutter=m.rng.randf_range(.237,.553)

func wind(m,climate,bed:float):
    var w=m.field
    var speed=clampf(w.b.speed,.0,13.6)
    var direction=WIND.rotated(m.rng.randf_range(-.245,.233))
    var velocity=direction*(8.76+1.33*climate.breeze+climate.rain*3.741)
    var center=w.player.pos+Wild.dir(w.player.yaw)*speed*1.36
    var start=center-velocity*m.rng.randf_range(1.031,1.417)
    var ground=maxf(maxf(Wild.soil(start),Wild.soil(center)),w.b.y)
    var altitude=ground+m.rng.randf_range(2.84,4.97)
    var volume=bed*(.861+climate.rain*.301)*(.34+.631*exposed)
    var id=m.bank.variant("crosswind",2)
    if m.timer-recent.get(id,-36.)<17.07:return
    var pitch=m.rng.randf_range(.736,1.083)
    var voice=m.play_clip(id,pitch,volume,start,"Chorus",1,altitude)
    if not voice:return
    recent[id]=m.timer
    gust=drift(voice,velocity)

func drip(m,climate,bed:float):
    var h=m.habitat
    var w=m.field
    var point=w.player.pos
    var amount=m.rng.randf_range(.371,.591)*wet*bed
    var eaves=h.woodland.is_finite() and h.woodland.distance_squared_to(point)<8.6*8.6
    var overhead=eaves and (climate.rain>.21 or m.rng.randf()<.5)
    var location=point+Wild.dir(m.rng.randf_range(-PI,PI))*m.rng.randf_range(3.13,6.92)
    if overhead:location=h.woodland
    var y=Wild.floor_at(location)+(m.rng.randf_range(3.58,6.43) if overhead else .12)
    if absf(y-w.b.y)>9.1:return
    var pitch=m.rng.randf_range(.796,1.179)
    var clip=m.bank.variant("eaves" if overhead else "pools",2)
    # Heavy squalls can deliver several drops between two breaths.
    # Leave silence instead of repeating a recognizable pair of drops.
    if m.timer-recent.get(clip,-36.)<17.07:return
    if m.play_clip(clip,pitch,amount,location,"Chorus",1,y):recent[clip]=m.timer

func step(m,dt:float,climate,bed:float,active:bool):
    var w=m.field
    var h=m.habitat
    # Ground cover and pools still drip for a while after the rain passes.
    var cover=(1.-smoothstep(1.63,8.,w.b.jump))*clampf(shelter+.586*h.canopy,.0,.83)
    exposed=lerpf(exposed,1.-cover,1.-exp(-dt*1.33))
    if active:wet=move_toward(wet,climate.rain,dt*(.451 if wet<climate.rain else .0164))
    advance(gust,dt)
    var flying=advance(passing,dt)
    if not active or not w.started or w.down or w.duet or w.nacre.active or w.epic.music or w.battle or w.trial:return
    if w.ranges.job.get("type") in ["hush","pace"] or w.clock<w.contact_call.quiet_until or h.submerged>.14:return
    if flying and beats>0:
        flutter-=dt
        if flutter<=.0:
            beats-=1
            flutter=m.rng.randf_range(.426,.537)
            var p=passing.sender.global_position
            var level=bed*(.543+.068*beats)
            m.play_clip(m.bank.variant("wing"),m.rng.randf_range(1.34,1.564),level,Wild.pos(p),"Chorus",1,p.y-.61)
    if wet>.167 and (h.canopy>.238 or climate.rain>.291 or h.shore>.171):
        next_drop-=dt*(.43+.86*wet)
        if next_drop<=.0:
            drip(m,climate,bed)
            next_drop=m.rng.randf_range(5.72,12.18)
    if w.region not in HIGHLANDS and climate.rain<.371 and not w.b.glide:return
    next_gust-=dt*(.721+.434*climate.breeze+.318*climate.rain)
    if next_gust<=.0:
        if not gust and exposed>.291:wind(m,climate,bed)
        next_gust=m.rng.randf_range(11.219,22.873)
