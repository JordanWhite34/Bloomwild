extends RefCounted
## Physical sound. All positions, strides and attacks come from the live
## simulation. None of the timers below take part in hit detection or AI.
const Soaring=preload("res://simulation/soaring.gd")
const Escort=preload("res://simulation/escort.gd")
const Feet=preload("res://simulation/appendages.gd")
const Streams=preload("res://simulation/streams.gd")
const Calls=preload("res://sound/call.gd")
const SOLE_WEIGHT={"hoof":.4,"nail":.16,"pad":.22,"quill":.14,"scute":.32}
const BILLS=["pick","beak","nut"]
const FILTERS=["raker","sieve","sip"]
const SHEARS=["shears","borer"]
const QUIET={"death":.79,"grow":.61,"win":.39,"duet":.54,"saved":.22,"welcome":.58,
    "lost":.54,"call":.33,"sense":.51,"chime":.25}
# Use the real output path so a muted channel gives accurate feedback.
# Key repeat moves its existing sound. It does not stack copies.
const PREVIEWS={"sample_music":["Orchestra",.547,.711],
    "sample_ambience":["Chorus",.547,.986],
    "sample_effects":["Effects",.662,.372]}
const CLICKS=["tap","focus","back","toggle_on","toggle_off","blocked","attach","shutter","success","saved"]
var rain=.0
var last_step=""
var last_sole=""
var right=false
var local_contact=-13.
var global_contact=-13.
var last_foot=-12.
var last_armor=-11.
var travel_load=.0
var last_alert=-11.
var last_ui=-11.
var feedback={}
var preview={}
var focus_streak=0
var last_land=-11.
var last_song=""
var enemy_steps=0
var last_epic=""
var last_motion=""
var last_actor=""
var breath=.0
var stamina=.0
var pulse=.0
var scan_wait=.0
var point=Vector2.INF
var radius=.0
var scan_source={}
var echo_count=0
var seen={}
var window=-1.
var circle=[]
var last_center=Vector2.INF
var live_calls=[]
var prior_off=false
var voices=preload("res://sound/reactions.gd").new()

func reset():
    voices.reset()
    last_step=""
    last_sole=""
    right=false
    local_contact=-13.
    global_contact=-13.
    last_foot=-12.
    last_armor=-11.
    travel_load=.0
    last_alert=-11.
    last_ui=-11.
    feedback.clear()
    stop_feedback(preview)
    preview.clear()
    focus_streak=0
    last_land=-11.
    last_song=""
    enemy_steps=0
    last_epic=""
    last_motion=""
    last_actor=""
    breath=.0
    stamina=.0
    pulse=.0
    scan_source={}
    point=Vector2.INF
    scan_wait=.0
    echo_count=0
    seen.clear()
    circle.clear()
    window=-1.
    last_center=Vector2.INF
    articulate(null,false)
    prior_off=false

# Match the shore, snowline and stream-margin rules of ground.gdshader.
# Keep steep stone instead of reporting grass on a steep ridge.
static func terrain(p:Vector2,region:String,rainfall:float,vicinity:float)->String:
    var h=Wild.soil(p)
    var margin=Streams.margin(p)
    if h<-.249:return "swim"
    if h<.0 or margin<0.:return "wade"
    var grade=Vector2(Wild.soil(p+Vector2(.51,.0))-Wild.soil(p-Vector2(.51,.0)),
        Wild.soil(p+Vector2(.0,.51))-Wild.soil(p-Vector2(.0,.51))).length()
    if grade>.536 or region=="basalt" and margin>1.6:return "stone"
    var high=h>108. or p.y+.412*absf(p.x)<-617.
    if high or region=="summit" and h>65.:return "frost"
    if margin<1.6:return "silt"
    if h<.53 or (region=="coast" and h<1.67):return "sand"
    if region=="fen" or rainfall>.58 and grade<.26:return "silt"
    if region=="ridge" or grade>.386 or region=="summit":return "stone"
    if region=="glade" or vicinity>.473:return "leaf"
    return "grass"

static func sole(g:Dictionary,alternate:bool)->String:
    var six=g.form.feet=="six"
    var pair=0
    if alternate and Feet.kind(g,2 if six else 1)=="walk":pair=2 if six else 1
    if Feet.kind(g,pair)!="walk":
        for j in (3 if six else 2):
            if Feet.kind(g,j)=="walk":
                pair=j
                break
    var kind=Feet.sole(g,pair)
    var nails=Feet.limb(g,pair).get("nails","natural")
    return footwear(kind,nails)

static func footwear(kind:String,nails:String)->String:
    if kind=="hoof":return "hoof"
    if kind in ["bird","rake","grip"] and nails!="bare" or nails=="hook":return "nail"
    if kind=="web":return "quill"
    return "pad"

static func mouth(id:String)->String:
    if id in BILLS:return "beak"
    if id in FILTERS:return "slurp"
    if id in SHEARS:return "clamp"
    if id in ["fangs","croc","tusks"]:return "slice"
    return "tear"

static func heft(g:Dictionary,scale:float)->float:
    return clampf((.53*g.form.bulk+.23*g.form.length+.24*g.mass)*sqrt(maxf(.03,scale)),.539,2.129)

func foot(m,pitch:float,gain:float,at:Vector2,wet:bool,hero_step=false):
    var w=m.field
    var spatial=at.is_finite()
    if not w:return
    var actor=w.player
    var p=w.player.pos if not spatial else at
    var remote=spatial and not hero_step
    var now=m.timer
    # Immersion and landing are handled together with the simulation's
    # step events. A nearby creature must never eat a player footfall.
    if not remote:
        if now-local_contact<.066:return
        if now-local_contact>.86:travel_load=.0
        local_contact=now
        if not wet and now-last_land<.148:return
    else:
        if now-global_contact<.093:return
        global_contact=now
    var mat="swim" if wet and (w.b.swim if not remote else Wild.soil(p)<-.249) else "wade" if wet else terrain(p,w.region,rain,m.habitat.canopy)
    var build=heft(actor.model,w.scale) if not remote else 1.
    # Six takes already differ. A dry step only needs a breath of tuning,
    # or the same foot seems to change size from one stride to the next.
    var tuning=pitch if wet else lerpf(1.,pitch,.24)
    var base=clampf(tuning,.6,1.32) * pow(build,-.258)
    if not remote:
        right=not right
        last_step=mat
        last_foot=now
    var landed=not remote and gain>.59
    var dry=mat not in ["swim","wade"]
    var key=m.bank.variant(mat,6,"" if remote else "@hero")
    var position=at if remote else Vector2.INF
    var side="RightFoot" if right else "LeftFoot"
    var level=gain*(.718 if dry else .818)*clampf(.985+.199*(build-1.),.87,1.27)
    if not remote and not landed:
        # The first footfall is distinct. Ease a continuous rhythm back
        # into the landscape, keeping downhill weight and softer upstrokes.
        travel_load=minf(travel_load+1.,41.)
        var cadence=1.-.278*smoothstep(4.,36.,travel_load)
        var pulse=.059*sin(w.b.stride+.483)+.069*sin(w.clock*1.341+1.16*travel_load)
        # A trot lands in pairs. Lean on one side, as a real gait does.
        if dry and not right:level*=.76
        level*=cadence*clampf(1.+pulse+.147*w.b.lean,.791,1.19)
        if w.b.run>.63:level*=1.072
    # Hear the deeper movement through the body when the camera dips.
    # Use the same stereo side as the visible stroke at the surface.
    if wet and not remote and m.habitat.submerged>.047:
        var depth=m.habitat.submerged
        m.play_clip(m.bank.variant("eddy"),base*.929,level*.764*depth,Vector2.INF,side,3)
        level*=1.-.864*depth
    m.play_clip(key,base,level,position,"Habitat" if remote else side,2 if remote else 4)
    if remote:return
    if wet and landed:
        # A crossing may involve several close contacts. Only breaking
        # through the waterline itself gets the full stereo surfacing cue.
        var entry=m.bank.variant("rake") if mat=="swim" else m.bank.variant("eddy")
        m.play_clip(entry,clampf(base,.764,1.331),level*.379,position,"Chorus",3)
    if landed:
        last_land=now
        m.play_clip(m.bank.variant("pad"),clampf(base*.786,.46,1.),level*.521,position,"Effects",4)
    if not dry:
        last_sole=""
        return
    var shoe=sole(actor.model,right)
    last_sole=shoe
    var strength=SOLE_WEIGHT[shoe] * (1.123 if mat=="stone" else .74 if mat in ["silt","sand"] else 1.)
    m.play_clip(m.bank.variant(shoe,4,"@hero"),base*.973,level*strength,position,side,3)
    var back=w.form.back
    if dry and now-last_armor>.571 and w.b.moving>.38 and gain<.48:
        # On ledges loose pieces tumble after a loaded step. A moving
        # through-grass contact is shorter and muffled by soft ground.
        var grade=absf(w.b.lean)
        var stone=mat=="stone" and grade>.283
        var soft=mat in ["grass","leaf"] and m.habitat.canopy>.34
        if (stone or soft) and m.rng.randf()<(.047 if stone else .037):
            var grain=m.bank.variant("scree" if stone else "brush",4,"@hero")
            m.play_clip(grain,base*1.076,level*.239,position,side,1)
    if now-last_armor>.373 and (back in ["plates","wings"] or actor.model.coatType=="plumage"):
        last_armor=now
        var material="scute" if back=="plates" else "quill"
        m.play_clip(m.bank.variant(material),base*.874,level*(.173+.164*w.b.run),position,"Effects",2)

func subscribe(m):
    # Echoes can only reveal the nearest find inside the actual sense ring.
    # No passive discovery, no looking through the map, no inventory writes.
    scan_source={}
    point=Vector2.INF
    var w=m.field
    if not w or not w.started or w.scanned<=.0:return
    radius=w.sense_range
    var origin=w.player.pos
    var distance=radius*radius
    for f in w.orchard.nearby(w.foods,origin,radius):
        if f.type!="fossil" or f.timer>0. or f.id in w.p.fossils:continue
        var d=origin.distance_squared_to(f.pos)
        if d>=distance:continue
        scan_source=f
        distance=d
    if not scan_source:return
    point=scan_source.pos
    scan_wait=.268+1.194*sqrt(distance)/radius

func echo(m,dt:float):
    if not scan_source:return
    var w=m.field
    if w.scanned<=.0 or scan_source.timer>0. or scan_source.id in w.p.fossils:
        scan_source={}
        return
    scan_wait-=dt
    if scan_wait>.0:return
    scan_source={}
    var d=point.distance_to(w.player.pos)
    if d>radius:return
    # Just like contact calls, preserve direction at the edge of hearing.
    var at=w.player.pos+(point-w.player.pos).limit_length(11.6)
    var gain=.636-.21*clampf(d/radius,.0,1.)
    if m.play_clip("echo",1.189-.297*d/radius,gain,at,"Habitat",6,Wild.floor_at(at)+1.31):
        m.foreground(.25,.613)
        echo_count+=1

# Local and spatial players are pooled. Track a playback generation so a
# late pause or death cannot reach a new sound on a recycled player.
func track(sender,owner="",duet=false,note=false,cry=false,contact=false):
    if not sender:return
    live_calls.append({"sender":sender,"sequence":sender.get_meta("sequence"),
        "owner":owner,"duet":duet,"note":note,"cry":cry,"contact":contact})

# Two registers of a cry can overlap. A second cry from the same
# animal replaces both of them, keeping its mouth on the new take.
func release_cry(owner:String):
    for i in range(live_calls.size()-1,-1,-1):
        var row=live_calls[i]
        if not row.cry or owner!=row.owner:continue
        var v=row.sender
        if is_instance_valid(v) and row.sequence==v.get_meta("sequence"):
            v.stop()
            if v.stream_paused:v.stream_paused=false
        live_calls.remove_at(i)

func articulate(m,paused:bool,replace_note=false):
    for i in range(live_calls.size()-1,-1,-1):
        var row=live_calls[i]
        var v=row.sender
        if not is_instance_valid(v) or row.sequence!=v.get_meta("sequence") or not (v.playing or v.stream_paused):
            live_calls.remove_at(i)
            continue
        var stop=not m or not m.field
        if not stop:
            var w=m.field
            stop=w.down or row.duet and not w.duet
            if row.cry and not row.owner and w.duet:stop=true
            if row.contact and (not w.contact_call.field(w) or row.owner and w.contact_call.speaker!=row.owner):stop=true
            if row.note and (replace_note or w.duet.get("phase")=="listen" and w.duet.get("heard",1)==0):stop=true
            if not stop and row.owner:
                var a=w.actors.get(row.owner,{})
                if not a and row.owner.begins_with("clutch_"):a=w.outing.source(row.owner)
                # Guests from an updraft are present only while flying
                # alongside. Track the answering bird until it peels away.
                if not a and row.owner.begins_with("sky"):
                    for candidate in w.sky.company:
                        if candidate.id==row.owner:
                            a=candidate
                            break
                var mode=a.get("mode","")
                stop=not a or mode=="dead" or a.get("hp",1.)<=.0 or not row.duet and mode=="bond"
                if row.cry and not stop and not paused and v is AudioStreamPlayer3D:
                    var p=Calls.response_position(w,a) if row.contact else Vector3(a.pos.x,a.y+a.size*1.271,a.pos.y)
                    if v.global_position.distance_squared_to(p)>(.00000016 if row.contact else .0009):v.global_position=p
        if stop:
            v.stop()
            if v.stream_paused:v.stream_paused=false
            live_calls.remove_at(i)
        elif paused!=v.stream_paused:v.stream_paused=paused

# Resolve the two voices in camera space. When both are directly in line
# (or in the Grove), fall back to a stable left lead and right answer.
static func position(m,reply:bool)->String:
    var left=not reply
    var a=m.field.duet.get("animal",{})
    if a and a.has("pos") and m.is_inside_tree():
        var camera=m.get_viewport().get_camera_3d()
        if camera:
            var side=camera.global_transform.basis.x
            var offset=Vector2(side.x,side.z).dot(a.pos-m.field.player.pos)
            if absf(offset)>.124:left=(offset<.0)!=reply
    return "VoiceLeft" if left else "VoiceRight"

func sing(m,e:Dictionary):
    if not m.field:return
    var w=m.field
    var singer=w.duet.get("animal",{})
    if w.down or singer.get("mode")=="dead" or singer.get("hp",1.)<=.0:return
    var seconds=e.get("seconds",.53)
    var call=e.get("voice",{})
    if not call:call=Calls.phrase(w,w.duet,e.key,e.reply,seconds)
    var key=call.song
    var pitch=call.pitch
    var bus=position(m,e.reply)
    var gain=.722 if e.reply else .786
    var owner="" if e.reply else singer.get("id","")
    articulate(m,false,true)
    track(m.play_clip(key,pitch,gain,Vector2.INF,bus,8),owner,true,true)
    # Let an in-time reply open the upper register in the same ear and
    # at the same pitch as the animal. A quick free-tempo reply stays dry.
    if e.reply and e.get("in_time",false):
        track(m.play_clip("overtone"+str(e.key),pitch,.326,Vector2.INF,bus,6),owner,true,true)
    var body=call.get("color",.0)
    if body>.1 and call.get("second") and seconds>.397:
        var second="song_"+call.second+str(e.key)
        track(m.play_clip(second,pitch*.994,gain*.253*body,Vector2.INF,bus,5),owner,true,true)
    last_song=key
    m.foliage_timer=maxf(m.foliage_timer,3.429)
    m.foreground(.71,.43)

static func stop_feedback(entry:Dictionary):
    if not entry:return
    var old=entry.voice
    if is_instance_valid(old) and old.playing and old.get_meta("sequence")==entry.sequence:
        old.stop()

func audition(m,id:String,gain:float):
    var spec=PREVIEWS[id]
    var channel=spec[0]
    var muted=AudioServer.is_bus_mute(AudioServer.get_bus_index(channel))
    if m.timer-last_ui<.097 and feedback.get("id") in ["focus","tap"]:
        stop_feedback(feedback)
    if not muted and preview.get("id")==id and m.timer-preview.start<spec[2]:return
    stop_feedback(preview)
    preview.clear()
    if muted:return
    var sender=m.play_clip(id,1.,gain*spec[1],Vector2.INF,channel,5)
    if sender:
        preview={"id":id,"voice":sender,"sequence":sender.get_meta("sequence"),"start":m.timer}
        last_ui=m.timer

func click(m,id:String,pitch:float,gain:float):
    var now=m.timer
    var gap=now-last_ui
    if id=="focus" and gap<.124:return
    if id=="tap" and gap<.056:return
    if id=="saved" and gap<.204 and feedback.get("id")=="saved":return
    # A click and its result can arrive together. Give immediate feedback
    # once, and keep the more informative confirmation or refusal.
    if gap<.032 and feedback.get("id") in ["focus","tap"]:
        stop_feedback(feedback)
    var key=m.bank.variant(id,3) if id in ["focus","tap","attach"] else "seal" if id=="saved" else id
    var factor={"attach":.681,"focus":.547,"tap":.677,"shutter":.707,
        "saved":.711,"blocked":.649,"toggle_on":.762,"toggle_off":.771,
        "map_ping":.639}.get(id,.817)
    if id=="focus":
        focus_streak=mini(5,focus_streak+1) if gap<.379 else 0
        factor*=1.-.071*focus_streak
    else:focus_streak=0
    var sender=m.play_clip(key,pitch,gain*factor,Vector2.INF,"Effects",2 if id=="focus" else 6)
    if sender:
        feedback={"id":id,"voice":sender,"sequence":sender.get_meta("sequence")}
        last_ui=now

func action(m,id:String,pitch:float,gain:float,at:Vector2)->bool:
    var w=m.field
    if id in PREVIEWS and not at.is_finite():
        audition(m,id,gain)
        return true
    if id in CLICKS and not at.is_finite():
        click(m,id,pitch,gain)
        return true
    if not w:return false
    if not at.is_finite() and w.duet:
        if id=="turn":
            track(m.play_clip("turn",1.,.412*gain,Vector2.INF,position(m,true),6),"",true)
            m.foreground(.391,.203)
            return true
        # The round transition ends before the next singer comes in.
        if id=="chime":
            track(m.play_clip("phrase",1.,.452*gain,Vector2.INF,"Effects",6),"",true)
            return true
    if id in ["step","splash"]:
        foot(m,pitch,gain,at,id=="splash")
        return true
    if voices.action(m,id,pitch,gain,at):return true
    if id in QUIET:m.foreground(QUIET[id],.381 if id in ["chime","lost"] else .79)
    var remote=at.is_finite()
    var bus="Habitat" if remote else "Effects"
    match id:
        "sense":subscribe(m)
        "eat":
            var org=mouth(w.form.mouth)
            m.play_clip(m.bank.variant("fruit"),pitch,.493*gain,at,bus,5)
            m.play_clip(m.bank.variant(org),pitch*.927,.157*gain,at,bus,3)
            return true
        "bite":
            var org="slice" if remote else mouth(w.form.mouth)
            m.play_clip(m.bank.variant(org),pitch*1.06,.497*gain,at,bus,5)
            m.play_clip("rush",pitch*1.28,.372*gain,at,bus,4)
            if not remote:m.foreground(.211,.231)
            return true
        "chomp":
            m.play_clip(m.bank.variant("strike"),pitch,.474*gain,at,bus,6)
            if not remote:m.foreground(.34,.22)
        "flap":
            m.play_clip(m.bank.variant("wing"),pitch*pow(w.scale,-.121),.761*gain,at,bus,3)
            return true
        "dash","hop":
            if w.b.swim:
                m.play_clip(m.bank.variant("swim",6),pitch,.417*gain,at,bus,3)
        "rock1":
            if w.epic.stage=="sweep":
                m.play_clip("crush",1.317,.611,at,bus,5)
                if Streams.wet(at):m.play_clip("breaker",1.213,.419,at,bus,4)
        "roar","giant","bellow":
            m.foreground(.364,.934)
        "dig":
            m.play_clip("ready",pitch*1.03,.418*gain,at,bus,3)
    return false


func exertion(m,dt:float):
    var w=m.field
    var speed=w.b.moving
    var spent=1.-w.player.stamina*.01
    var push=smoothstep(.28,.91,spent)*(.32+.68*speed)
    stamina=move_toward(stamina,push,dt*(1.361 if push>stamina else .407))
    var rest=w.clock>w.contact_call.quiet_until and w.b.sing<=0 and not w.epic.music
    if rest and stamina>.08:
        var before=breath
        # Let the intake land before the release, then leave space for the
        # foot rhythm. Higher anatomy mass lowers both breath components.
        breath=fposmod(breath+dt*lerpf(.406,.772,stamina),1.)
        var base=.983*pow(heft(w.player.model,w.scale),-.384)
        if before<.481 and breath>=.481:
            m.play_clip(m.bank.variant("inhale"),base,.12*stamina,Vector2.INF,"Effects",1)
        if breath<before:
            m.play_clip(m.bank.variant("exhale"),base,.186*stamina,Vector2.INF,"Effects",2)
    else:breath=.0
    var emergency=1.-smoothstep(.078,.301,w.player.health/maxf(1.,w.health_max))
    if rest and emergency>.0:
        pulse-=dt
        if pulse<.0:
            pulse=lerpf(1.386,.723,emergency)
            m.play_clip("pulse",1.09,.113*emergency,Vector2.INF,"Effects",2)
    else:pulse=.0

func impact(m,pos:Vector2):
    var w=m.field
    if not w:return
    var wet=maxf(.0,Streams.waterline(pos))>Wild.soil(pos)+.015
    m.play_clip("crush",.887,.683,Vector2.INF,"Effects",8)
    # Keep the low wave in front even if the player is looking away.
    # The accompanying debris and spray come from the point of impact.
    var at=w.player.pos+(pos-w.player.pos).limit_length(13.4)
    m.play_clip("breaker" if wet else "scree1",.918,.82,at,"Habitat",6)
    m.foreground(.619,.531)

func epic(m):
    var w=m.field
    var e=w.epic
    var stage=e.stage
    if stage==last_epic:return
    last_epic=stage
    match stage:
        "emerge":
            var at=w.player.pos+(e.body-w.player.pos).limit_length(14.1)
            m.play_clip("breaker",.694,.914,at,"Habitat",5)
        "bellow":m.play_clip("boss",.762,.497,Vector2.INF,"Effects",7)
        "rear":
            m.play_clip("scrape",.553,.719,Vector2.INF,"Effects",6)
            m.foreground(.461,.67)
        "inhale":
            m.play_clip("intake",.554,.883,Vector2.INF,"Effects",6)
            m.foreground(.534,.81)
        "rest":
            m.play_clip("answer",.813,.429,Vector2.INF,"Effects",6)
            m.foreground(.346,.619)
        "calm","fall":m.foreground(.518,1.09)

func downstroke(m,a:Dictionary,previous:Dictionary):
    var flight=a.flight
    var pulse=.0
    var power=.0
    if flight is Soaring:
        var age=flight.age
        var left=flight.period-age
        if minf(left,age)<.31:return
        pulse=flight.beat_rate*age+.298
        power=maxf(1.-smoothstep(1.44,2.947,age),1.-smoothstep(.743,1.74,left))
        if flight.routine!="patrol":
            var turn=age/flight.period
            power=maxf(power,.67*smoothstep(.502,.568,turn)*(1.-smoothstep(.609,.746,turn)))
    elif flight is Escort:
        if flight.age<.298 or flight.clearance<.4:return
        pulse=flight.phase-PI*.5
        power=flight.power
    else:return
    # One air pulse at peak load. Glide phases and the departure flap
    # already emitted by the simulation remain untouched.
    var loaded=sin(pulse)>.633
    var previous_load=previous.get("loaded",loaded)
    previous.loaded=loaded
    if previous_load or not loaded or power<.37 or m.timer-previous.time<.29:return
    previous.time=m.timer
    var pitch=clampf(m.rng.randf_range(.91,1.19)*pow(a.size,-.311),.688,1.36)
    m.play_clip(m.bank.variant("wing"),pitch,power*.337,a.pos,"Habitat",2,a.y+a.size)

func listen(m,dt:float):
    var w=m.field
    var center=w.player.pos
    var now=m.timer
    window-=dt
    if window<=.0 or center.distance_squared_to(last_center)>6.25:
        last_center=center
        window=.185
        circle.clear()
        var present={}
        # This uses the active spatial index, never a full population scan.
        # Store actor IDs because roaming animals can be released mid-frame.
        for key in w.neighbors(center,20.):
            if key<0 or key>=w.awake.size():continue
            var a=w.awake[key]
            if not a or a.pos.distance_squared_to(center)>400. or a.asleep or a.mode=="dead":continue
            present[a.id]=true
            circle.append(a.id)
        for id in seen.keys():
            if id not in present:seen.erase(id)
    var best={}
    var loudest=.0
    var job=w.ranges.job
    var warning={}
    var urgency=-INF
    var partner=job.target.id if job.get("type")=="pace" and job.get("target") else ""
    for id in circle:
        var a=w.actors.get(id)
        if not a or a.asleep or a.mode=="dead":continue
        var distance=center.distance_squared_to(a.pos)
        if distance>400.:continue
        var mid=a.stride>=PI
        if id not in seen:seen[id]={"mid":mid,"time":-12.,"mode":""}
        var previous=seen[id]
        # Simultaneous threats compete by target, imminent impact and
        # proximity. Leave the others eligible while they still telegraph.
        # Entering the listening radius late can still earn a warning.
        if a.mode!=previous.mode:
            previous.mode=a.mode
            previous.warn=not a.ally and a.mode in ["windup","roar"]
            if a.mode=="lunge" and not a.ally and distance<108.:
                m.play_clip("rush",1.138,.537,a.pos,"Habitat",4)
        if previous.get("warn",false) and distance<231. and a.timer>.0 and not a.ally:
            var directed=a.prey=="player" or a.boss or a.role=="raider"
            if now-last_alert>(.105 if directed else .144):
                var focus=4. if a.boss else 2. if directed else .0
                var score=focus-minf(1.4,a.timer)-.033*sqrt(distance)
                if score>urgency:
                    warning=a
                    urgency=score
        if a.has("flight"):
            downstroke(m,a,previous)
            continue
        if previous.mid==mid:continue
        previous.mid=mid
        if a.role=="giant" and not a.ally:continue
        if a.weight<.233 or a.swim or a.has("crossing"):continue
        if a.pace<.5:continue
        if id==partner:
            if now-previous.time<.11 or Streams.wet(a.pos) or a.ground<-.03:continue
            previous.time=now
            voices.running_mate(m,a,clampf(1.091*pow(maxf(.18,a.size),-.36),.65,1.374))
            continue
        if now-previous.time<.182 or now-global_contact<.072:continue
        var level=clampf((.097+.137*a.run)*a.weight*(.724+.269*a.size),.02,.315)
        var importance=level/(1.+.0125*distance)
        if importance<=loudest:continue
        best=a
        loudest=importance
    if warning:
        var danger=warning.prey=="player" or warning.boss or warning.role=="raider"
        var cue="intake" if warning.mode=="roar" else "scrape"
        var rate=clampf(.73/maxf(warning.timer,.28),.667,1.37)
        var voice=m.play_clip(cue,rate,.727 if danger else .351,warning.pos,
            "Habitat",6 if danger else 3,warning.y+.813*warning.size)
        if voice:
            if danger:m.foreground(.39,.57)
            last_alert=now
            last_actor=warning.id
            last_motion=warning.mode
            seen[warning.id].warn=false
    if best.is_empty() or loudest<.029:return
    if Streams.wet(best.pos) or best.ground<-.03:return # Wet contacts use the live paw solver.
    var pitch=clampf(1.09*pow(maxf(.18,best.size),-.36),.54,1.447)
    var land=terrain(best.pos,Wild.habitat(best.pos),rain,m.habitat.canopy)
    var weight=(.907 if best.ally else 1.077)*loudest
    var sample=m.bank.variant(land,6)
    if best.size>1.93 and best.run>.26:sample=m.bank.variant("pad")
    if m.play_clip(sample,pitch,weight,best.pos,"Habitat",1,best.y+.113):
        seen[best.id].time=now
        global_contact=now
        enemy_steps+=1

func tick(m,dt:float,active:bool):
    var w=m.field
    if not w or not active or w.down or not w.started or w.duet:
        if not prior_off:
            if not w or w.down or not w.started:last_epic=""
            pulse=.0
            breath=.0
            stamina=.0
            circle.clear()
            if not w or w.down or not w.started:seen.clear()
            window=-1.
            prior_off=true
        return
    prior_off=false
    voices.tick(m)
    exertion(m,dt)
    echo(m,dt)
    epic(m)
    listen(m,dt)

