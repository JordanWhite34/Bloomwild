extends RefCounted
## Short, dry reactions from the same anatomy used for long contact calls.
## Action cues run on the player's simulation clock. They never start a
## contact call, change a pose, or consume the wildlife random stream.
const Calls=preload("res://sound/call.gd")
const Streams=preload("res://simulation/streams.gd")
var last_voice=""
var last_time=-9.
var guard_cue=""
var prior_action=""
var prior_age=.0
var last_lock=-9.
var last_lift=-9.
var airborne=false
var approaching=false
var partner_steps=0
var received=0
var rare_calls={}
var treaded={}
var rare_count=0

func reset():
    last_voice=""
    last_time=-9.
    guard_cue=""
    prior_action=""
    prior_age=.0
    last_lock=-9.
    last_lift=-9.
    airborne=false
    approaching=false
    partner_steps=0
    received=0
    rare_calls.clear()
    treaded.clear()
    rare_count=0

static func speaker(w,at:Vector2)->Dictionary:
    if not at.is_finite():return {}
    var source={}
    var distance=2.6
    for key in w.neighbors(at,2.1):
        if key<0 or key>=w.awake.size():continue
        var a=w.awake[key]
        if not a or a.asleep or a.mode=="dead":continue
        var d=at.distance_squared_to(a.pos)
        if d>=distance:continue
        distance=d
        source=a
    return source

func react(m,id:String,position:Vector2,gain:float,actor:Dictionary={})->bool:
    var w=m.field
    var near=not position.is_finite()
    if not near:
        if position.distance_squared_to(w.player.pos)>37.*37.:return false
        if not actor:actor=speaker(w,position)
        if not actor or actor.kind not in w.fauna:return false
    var profile=Calls.character(w.player.model,w.scale) if near else Calls.animal(w,actor)
    var key=id+"_"+profile.type
    # The player can be hurt during a threat call. Do not silence either,
    # but avoid re-triggering reactions when the same attack hits a group.
    if last_voice==key and m.timer-last_time<.217:return true
    var pitch=profile.pitch*m.rng.randf_range(.943,1.051)
    pitch*=1.071 if id=="wince" else .947 if id=="alert" else 1.
    var bus="Effects" if near else "Habitat"
    var at=INF if near else actor.y+actor.size*1.16
    var sender=m.play_clip(key,pitch,gain,position,bus,5 if near else 4,at)
    if not sender:return false
    var owner="" if near else actor.id
    m.motion.track(sender,owner)
    last_voice=key
    last_time=m.timer
    received+=1
    if profile.color>.416 and id!="wince":
        var under=id+"_"+profile.second
        m.motion.track(m.play_clip(under,profile.layer_pitch,gain*.259*profile.color,position,bus,2,at),owner)
    return true

func special_call(m,a:Dictionary,level:float):
    var w=m.field
    if m.timer-rare_calls.get(a.id,-99.)<2.43:return
    rare_calls[a.id]=m.timer
    var voice=Calls.animal(w,a)
    voice.owner_id=a.id
    a.vocal_at=w.clock
    a.vocal=voice
    rare_count+=1
    m.vocal(voice,level,a.pos,a.y+a.size*1.241)
    m.foliage_timer=maxf(m.foliage_timer,voice.duration+2.614)

# The same "giant" event labels both a first sighting and a planting
# foot. Only the former should call. Location, gait and release events
# come from the simulation, including events for a custom replacement.
func foraging(m,e:Dictionary)->bool:
    var w=m.field
    var treats=w.ranges.tracks
    var at=e.at
    var g=e.gain
    var id=e.id
    if id in ["tap","step3","rock2"]:
        for k in treats.finds:
            var f=treats.finds[k]
            if at.distance_squared_to(f.pos)>.0025:continue
            var impact={"sentinel":"windfall","leviathan":"scallop","drifter":"cache","redwind":"quill1"}.get(k,"")
            if not impact:return false
            m.play_clip(impact,m.rng.randf_range(.967,1.041),g*1.212,at,"Habitat",5,Wild.floor_at(at)+.163)
            return true
    elif id in ["giant","warn"]:
        if at.distance_squared_to(w.player.pos)>38.*38.:return true if id=="giant" else false
        for k in w.ranges.rares:
            var a=w.ranges.rares[k]
            if a.mode=="dead" or a.ally:continue
            var giant=a.role=="giant"
            if (id=="giant")!=giant:continue
            var d=at.distance_squared_to(a.pos)
            if d>.461 and not giant or d>10.:continue
            if d<.461:
                special_call(m,a,.938 if giant else .757)
                m.foreground(.374,.731)
                if giant:m.play_clip("rush",.541,.277,at,"Habitat",4,a.y+.384)
                return true
            if m.timer-treaded.get(k,-9.)<.181:return true
            treaded[k]=m.timer
            var wet=Wild.soil(at)<.0 or Streams.wet(at)
            var rate=e.pitch*m.rng.randf_range(.942,1.046)
            var strength=.292+.557*g
            m.play_clip(m.bank.variant("tread"),rate,strength,at,"Habitat",5,Wild.floor_at(at)+.194)
            if wet:
                m.play_clip(m.bank.variant("rake"),rate*.937,strength*.791,at,"Habitat",4)
            return true
    elif id in ["breath","flap","dig","whistle","splash","chomp","bellow"]:
        for k in treats.active:
            var beat=treats.active[k]
            var a=w.ranges.rares[k]
            var reach=beat.site.get("from",Vector3.INF)
            var close=at.distance_squared_to(a.pos)<.439
            var release=reach.is_finite() and at.distance_squared_to(Wild.pos(reach))<.14
            if not close and not release:continue
            if id=="breath":
                m.play_clip(m.bank.variant("exhale"),e.pitch,g*.723,at,"Habitat",4,a.y+a.size)
                return true
            if k=="sentinel" and id=="chomp":
                if release:
                    m.play_clip("browse",.983,g*.945,at,"Habitat",5,reach.y)
                else:
                    m.play_clip(m.bank.variant("tear"),.633,g*.81,at,"Habitat",4,a.y+4.07)
                return true
            if k=="drifter" and id=="dig":
                m.play_clip("unearth",e.pitch,g*.888,at,"Habitat",5,Wild.floor_at(at)+.24)
                return true
            if k=="leviathan":
                if id=="splash":
                    m.play_clip("sift" if beat.released else m.bank.variant("rake"),.914,g*.698,at,"Habitat",5,.13)
                    return true
                if id=="bellow":
                    special_call(m,a,.711)
                    return true
            if k=="redwind":
                if id=="flap":
                    m.play_clip("mantle",e.pitch*1.17,g*.714,at,"Habitat",5,a.y+2.57)
                    return true
                if id=="whistle":
                    special_call(m,a,.783)
                    return true
    return false

func action(m,id:String,pitch:float,gain:float,at:Vector2)->bool:
    var w=m.field
    var move=w.special
    var remote=at.is_finite()
    var bus="Habitat" if remote else "Effects"
    match id:
        "hurt":
            m.play_clip(m.bank.variant("strike"),pitch*.827,.586*gain,at,bus,6)
            m.foreground(.433,.347)
            return react(m,"wince",at,gain*.526)
        "warn","growl":
            m.foreground(.247,.319)
            if remote:
                var a=speaker(w,at)
                if a:
                    var k=1.12 if a.prey=="player" or a.role=="raider" else .891
                    return react(m,"alert",at,k*gain,a)
        "friendly","peep":
            if remote:
                if react(m,"agree",at,gain*.95):return true
        "trill":
            if not remote and move.action=="dance":
                react(m,"agree",at,gain*.39)
        "chime":
            if remote and w.guardian and w.guardian.exposed:
                m.play_clip("counter",1.09,.551,Vector2.INF,"Effects",6)
                m.foreground(.414,.492)
                return true
        "eat":
            if move.action=="scoop":
                var jaw=m.motion.mouth(w.form.mouth)
                m.play_clip(m.bank.variant(jaw),pitch*.883,.561,at,bus,5)
                m.play_clip(m.bank.variant("slurp"),pitch*.739,.333,at,bus,4)
                return true
        "splash1":
            if not remote and move.action=="spit":
                m.play_clip(m.bank.variant("venom",3),pitch*.857,gain,at,bus,5)
                return true
        "splash2":
            if remote and move.burst>.0:
                m.play_clip(m.bank.variant("venom",3),pitch*.638,gain*.663,at,bus,4)
                m.play_clip(m.bank.variant("strike"),pitch, .41*gain,at,bus,4)
                return true
        "rock2":
            if not remote and move.action=="brace":
                m.play_clip(m.bank.variant("scute"),.714,.249,at,bus,4)
        "rock3":
            # The guardian impact event carries the result at the instant
            # of contact. The target may already have turned or stumbled
            # by the time the render thread drains this event.
            if remote and w.guardian and w.trial.has("target"):
                var height=w.trial.target.y+.97*w.trial.target.size
                var sealed=gain>1.
                var voice="brace" if sealed else "strike"
                var strength=.79 if sealed else .67
                var velocity=m.rng.randf_range(.942,1.053)*pitch
                m.play_clip(m.bank.variant(voice,3 if sealed else 4),velocity*(1.19 if sealed else .861),
                    strength*gain,at,bus,6,height)
                m.play_clip(m.bank.variant("scute"),velocity*(1.17 if sealed else .911),
                    .593*gain,at,bus,5,height)
                if sealed:
                    # A small high stone ring. The walker's own counter
                    # has an ascending chord and stays at the listener.
                    m.play_clip(m.bank.variant("stone",6),velocity*1.63,.319*gain,at,bus,4,height)
                m.foreground(.337 if sealed else .193,.227)
                return true
            if not remote and move.blocked>.0:
                m.play_clip(m.bank.variant("brace",3),.981,gain*.837,at,bus,7)
                m.play_clip("counter",1.142,.471,at,bus,6)
                m.foreground(.566,.413)
                return true
        "hop":
            if not remote and move.action=="pounce":
                m.play_clip("rush",.939,.541,at,bus,5)
        "chomp":
            if not remote and move.blocked>.0:
                m.play_clip(m.bank.variant("strike"),.714,.379,at,bus,6)
                return true
            if not remote and move.action=="pounce":
                m.play_clip(m.bank.variant("strike"),pitch*.817,.624,at,bus,5)
                m.play_clip(m.bank.variant("clamp"),pitch*.844,.491,at,bus,5)
                m.foreground(.417,.29)
                return true
        "thermal","homewind":
            if not remote:
                var i=clampi(w.tailwind.index-1,0,8)
                var landing=id=="homewind"
                var velocity=m.rng.randf_range(.839,1.093)*pitch
                # A distinct gust enters at shoulder height. The air lifts
                # the outer feathers before a soft harmonic confirms it.
                # The ninth thermal and the final approach can land on
                # the same frame. Avoid doubling the wind and the high D.
                var joint=landing and m.timer-m.last.get("thermal",-11.)<.256
                if not joint:
                    var azimuth="RightFoot" if w.tailwind.crosswind>=.0 else "LeftFoot"
                    var key="mantle" if i in [2,5,8] else m.bank.variant("lift",2)
                    m.play_clip(key,velocity*(.84 if landing else 1.048),.403*gain,at,azimuth,5)
                    m.play_clip(m.bank.variant("quill"),velocity*.852,.264*gain,at,bus,3)
                    last_lift=m.timer
                if landing:m.play_clip("travel",1.,(.411 if joint else .567)*gain,at,bus,6)
                else:m.play_clip("gate"+str(i),1.,.469*gain,at,bus,6)
                return true
        "flap":
            if not remote and move.action=="rise":
                m.play_clip("rush",pitch*1.151,.326,at,bus,3)
                m.play_clip(m.bank.variant("quill"),pitch*.981,.264,at,bus,2)
        "roar":
            if not remote and w.guardian and w.guardian.active_ring:
                m.play_clip("wave",1.02,.654,at,bus,7)
                m.foreground(.389,.378)
                return true
    return false

func tick(m):
    var w=m.field
    var move=w.special
    var f=w.tailwind
    if approaching and not f.active and w.b.jump<.061 and w.at_nest():
        # The landing sequence bypasses the ordinary paw solver.
        m.motion.foot(m,.806,.651,Vector2.INF,false,true)
        m.play_clip(m.bank.variant("quill"),.702,.187,Vector2.INF,"Effects",3)
    approaching=f.active and f.incoming
    # The visible wrists switch from gliding to a loaded downstroke.
    # Leave the thermal itself and the first flap room to speak.
    var loaded=f.active and cos(f.phase)<-.631
    if loaded and not airborne and f.lift>.426 and f.age>.75 and m.timer-last_lift>.552:
        var pitch=m.rng.randf_range(.771,1.122)*pow(w.scale,-.19)
        m.play_clip(m.bank.variant("wing"),pitch,.237*f.lift,Vector2.INF,"Effects",3)
        last_lift=m.timer
    airborne=loaded
    if move.action and (move.action!=prior_action or move.age<prior_age):
        if move.action=="scoop":
            m.play_clip(m.bank.variant("strike"),1.117,.313,Vector2.INF,"Effects",3)
            m.play_clip("rush",1.143,.381,Vector2.INF,"Effects",4)
    prior_action=move.action
    prior_age=move.age
    # Match the guardian's actual, range-dependent on-screen dodge prompt.
    # The direction changes once the charge line locks, or at jump time.
    var guardian=w.guardian
    var a=w.trial.get("target")
    var next=""
    if guardian and a:
        if a.mode=="windup" and a.timer<=guardian.LOCK_TIME:next="evade"
        elif a.mode=="roar" or a.mode=="pulse" and guardian.active_ring:
            if guardian.jump_now(w,a):next="wing"
    if next!=guard_cue and next and m.timer-last_lock>.219:
        last_lock=m.timer
        if next=="evade":
            m.play_clip("evade",1.129,.599,Vector2.INF,"Effects",7)
        else:
            m.play_clip("ready",1.171,.453,Vector2.INF,"Effects",7)
        m.foreground(.381,.273)
    guard_cue=next

func running_mate(m,a:Dictionary,pitch:float):
    var w=m.field
    var life=m.motion
    var terrain=life.terrain(a.pos,Wild.habitat(a.pos),m.motion.rain,m.habitat.canopy)
    var body=w.stock.animal(a)
    var shoe=life.sole(body,a.stride>=PI)
    var at=a.pos
    var level=(.219+.149*a.run)*clampf(.76+.241*a.size,.72,1.17)
    if m.play_clip(m.bank.variant(terrain,6),pitch,level,at,"Habitat",4,a.y+.147):
        m.play_clip(m.bank.variant(shoe),pitch*.931,level*life.SOLE_WEIGHT[shoe],at,"Habitat",2,a.y+.147)
        partner_steps+=1

