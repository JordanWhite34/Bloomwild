extends RefCounted

# Normal and Wild use attack sequences. Story uses the simpler
# predator routine, with the same committed lane and timing prompts.
# Keep both in sync with the lane and ring drawn by world/signs.gd.
const LANE_LENGTH=7.2
const JAW_REACH=1.9
const CHARGE_SPEED=11.6
const CHARGE_RANGE=5.6
const WAVE_RANGE=10.5
const LOCK_TIME=.62
const GIANT_LOCK=.86
const RING_SPEED=7.718
const RING_START=.72
const RING_WIDTH=.479
const HALF_HEALTH=.5
const FIRST=[["wave"],["charge"],["charge"]]
const CROWNFANG=[["charge","charge"],["wave"]]
const AURALIS=[["wave","wave"],["charge","wave"],["charge"],["wave","charge"]]
var pattern=FIRST
var wild=false
var phase=1
var changing=false
var index=0
var part=1
var count=1
var exposed=false
var last_deflection=-1.
var active_ring:Dictionary={}

func _init(is_wild:bool):
    wild=is_wild

# On Normal the first attacks let players feel the armor turn a bite.
# In the second phase (or from the start on Wild) it takes a dodge,
# a brace or Thunder to expose a gap in the armor.
func guarded()->bool:
    return not exposed and (wild or phase==2)

func wave()->bool:
    return pattern[index][part-1]=="wave"

func in_range(w,a:Dictionary)->bool:
    var reach=WAVE_RANGE if wave() else CHARGE_RANGE
    return a.pos.distance_to(w.player.pos)<=reach

func prepare(w,a:Dictionary,first=false):
    # Return to striking distance before showing the next warning.
    exposed=false
    a.telegraph=""
    var shock=wave()
    if not in_range(w,a):
        a.mode="run"
        return
    a.yaw=Wild.aim(w.player.pos-a.pos)
    a.mode="roar" if shock else "windup"
    a.telegraph=pattern[index][part-1]
    if not first:
        a.timer=1.01 if part==2 else 1.24 if shock else 1.09
        if not wild:a.timer+=.13
    a.tell_total=a.timer
    a.tell_left=a.timer
    if shock:a.sing=a.timer*.8
    if not first:w.sound("warn",.79 if shock else .95,.81,a.pos)

func next(w,a:Dictionary):
    if changing:
        changing=false
        pattern=CROWNFANG if a.kind=="warden" else AURALIS
        index=0
    else:index=(index+1)%pattern.size()
    part=1
    count=pattern[index].size()
    prepare(w,a)

func second_phase(w,a:Dictionary):
    # Crossing half health never clips the blow, cuts off a counter
    # window or replaces an attack the player has already seen. The
    # roar announces the new sequence while the current one plays out.
    phase=2
    changing=true
    w.pop(a.pos,"fire" if a.kind=="warden" else "stars",22,1.43)
    w.sound("roar",.77,.92,a.pos)
    w.toast("Next   ·   Two charges" if a.kind=="warden" else "Next   ·   Two waves","alert",w.GOLD)
    if a.mode=="run":next(w,a)

func damage_scale(source:String)->float:
    if exposed:
        if source=="ally":return .36
        if source=="venom":return 1.
        return 1.17
    if source=="ally":return .0 if phase==2 else .15
    if guarded():return .0
    return .25 if source=="venom" else .19

func impact(w,a:Dictionary):
    # Only direct blows ring against the armor. A large attacking pack
    # or a spray of projectiles should never obscure the next cue.
    if w.clock-last_deflection<.32:return
    last_deflection=w.clock
    var sealed=guarded()
    w.sound("rock3",.96 if sealed else 1.08,1.07 if sealed else .72,a.pos)
    w.pop(a.pos,"spark",5 if sealed else 3,.79*a.size)
    if sealed:w.float_text(a.pos,"Guarded",w.GOLD,a.size*1.83)

func opening(w,a:Dictionary,avoided:bool,staggered=false):
    a.mode="rest"
    a.telegraph=""
    a.tell_left=.0
    a.timer=1.94 if wild else 2.23
    if not avoided:a.timer=.88
    if staggered:a.timer=a.stagger
    a.pace=.0
    exposed=avoided
    if avoided:
        w.ring(a.pos,w.SAGE,2.74,.58)
        w.sound("chime",1.18,.65,a.pos)
        w.cooldown.bite=minf(w.cooldown.bite,.12)

func finish_attack(w,a:Dictionary,avoided:bool):
    if part<count:
        part+=1
        prepare(w,a)
    else:opening(w,a,avoided)

func interrupt(w,a:Dictionary):
    if not active_ring.is_empty():
        w.shocks.erase(active_ring)
        active_ring={}
    opening(w,a,true,true)

static func half_width(a:Dictionary)->float:
    return .61+.337*a.size

func charge(w,a:Dictionary,dt:float):
    # Include the distance swept this tick. Clip the last step to the lane.
    var axis=Wild.dir(a.yaw)
    var offset=w.player.pos-a.pos
    var before=a.pos
    w.walk(a,a.yaw,CHARGE_SPEED,clampf(dt+a.timer,0.,dt),0.)
    var along=offset.dot(axis)
    var across=absf(offset.dot(axis.orthogonal()))
    var crossed=along>=-.1 and along<=JAW_REACH+before.distance_to(a.pos)
    if crossed and across<=half_width(a) and w.b.jump<1.34:
        var avoided=w.b.immunity>0. or w.special.block(w,a.pos)
        var force=w.fauna[a.kind].power*(1.13 if phase==2 and not changing else 1.)
        w.damage(force,a.kind,a.pos)
        if w.down:return
        if not avoided and w.form.back=="plates":
            w.strike(a,5,"ally")
            if a.mode=="dead":return
        finish_attack(w,a,avoided)
    elif a.timer<=0.:finish_attack(w,a,true)

func step(w,a:Dictionary,dt:float):
    match a.mode:
        "run":
            if in_range(w,a):prepare(w,a)
            else:
                var direction=Wild.aim(w.player.pos-a.pos)
                w.walk(a,direction,5.7 if phase==2 else 4.57,dt)
        "windup":
            w.idle(a,dt)
            aim_lane(w,a,dt)
            a.tell_left=maxf(0.,a.timer)
            if a.timer<=0.:
                a.telegraph=""
                a.mode="lunge"
                a.bite=.411
                a.timer=(LANE_LENGTH-JAW_REACH)/CHARGE_SPEED
                a.pace=CHARGE_SPEED
                w.sound("bite",.712,.94,a.pos)
        "lunge":charge(w,a,dt)
        "roar":
            w.idle(a,dt)
            a.tell_left=maxf(0.,a.timer)
            if a.timer<=0.:
                var power=w.fauna[a.kind].power
                active_ring={"pos":a.pos,"radius":RING_START,"max":14.5,"speed":RING_SPEED,
                    "kind":a.kind,"hit":false,"damage":power*(.74 if part==1 else .68)}
                w.shocks.append(active_ring)
                w.sound("roar",.847)
                w.emit("shake",{"force":.115})
                w.pop(a.pos,"hit",13,.626)
                a.mode="pulse"
                a.telegraph=""
        "pulse":
            w.idle(a,dt)
            if active_ring.hit or active_ring.radius>active_ring.max:
                var avoided=active_ring.get("avoided",true)
                active_ring={}
                finish_attack(w,a,avoided)
        "rest":
            w.idle(a,dt)
            if a.timer<=0.:next(w,a)

func jump_now(w,a:Dictionary)->bool:
    # Estimate when the leading edge reaches a moving player, including
    # the ground they cover while returning from a sidestep. Showing the
    # cue only at the static distance leaves too little time on the run.
    if a.mode!="roar" and (a.mode!="pulse" or not active_ring or active_ring.hit):return false
    var lead=.46 if wild else .49
    var origin=a.pos if a.mode=="roar" else active_ring.pos
    var radius=RING_START if a.mode=="roar" else active_ring.radius
    var delay=maxf(.0,a.timer) if a.mode=="roar" else .0
    return wave_close(w,origin,radius,delay,lead)

static func wave_close(w,origin:Vector2,radius:float,delay:float,lead:float)->bool:
    if delay>lead:return false
    var offset=w.player.pos-origin
    var approach=clampf(-Wild.dir(w.player.yaw).dot(offset.normalized())*w.b.speed,-RING_SPEED,RING_SPEED)
    return offset.length()-radius-RING_WIDTH<=RING_SPEED*(lead-delay)+approach*lead

func cue(w,a:Dictionary,heading:float=INF,pad=false)->String:
    if exposed:return "Bite now [1]   ·   %.1f s"%maxf(0.,a.timer)
    if a.mode=="rest":return "Jump to expose the guardian" if wave() else "Dodge to expose the guardian"
    var shock=wave()
    var chain="%d / 2   ·   "%part if count==2 else ""
    if a.mode=="run":return chain+("Watch for the ring" if shock else "Watch for the charge")
    if shock:return chain+("Jump now [Space]" if jump_now(w,a) else "Watch for the ring")
    return chain+charge_cue(w,a,heading,pad)

# Story follows the ordinary predator's rhythm. Its ring continues to
# travel while the guardian recovers. Warn about the nearest approaching
# edge before offering a counter, even on Auralis's second wave.
static func story_cue(w,a:Dictionary,heading:float=INF,pad=false)->String:
    if a.mode=="roar":return roar_cue(w,a)
    var wave_hint=ring_cue(w,a.kind)
    if wave_hint:return wave_hint
    if a.mode in ["windup","lunge"]:return charge_cue(w,a,heading,pad)
    # Story can be attacked throughout the recovery and its brief
    # transition to alert. Do not flash a one-frame countdown after
    # the trailing ring clips the end of a recovery.
    if a.mode in ["rest","alert"]:return "Bite now [1]"
    return "Watch the guardian"

# Keep the on-screen lane and dash advice steady after committing.
# Dash may become available during a sidestep, too late to change course.
static func aim_lane(w,a:Dictionary,dt:float):
    var lock=GIANT_LOCK if a.role=="giant" else LOCK_TIME
    if a.timer>lock:
        var facing=Wild.aim(w.player.pos-a.pos)
        a.yaw=facing if a.boss else lerp_angle(a.yaw,facing,dt*6.46)
    elif a.timer+dt>lock:commit(w,a)

static func commit(w,a:Dictionary):
    a.step_aside=w.cooldown.dash>0. or w.player.stamina<17.
    # Probe only once per charge. If one side would send the
    # player straight into a trunk, show the open side instead.
    var side=Wild.dir(a.yaw).orthogonal()
    var span=half_width(a)+.4
    var right=clearance(w,side*span)
    var left=clearance(w,-side*span)
    a.open_side=signi(right-left)

static func clearance(w,stride:Vector2)->int:
    for i in 4:
        var p=w.player.pos+stride*((i+1)*.25)
        if p.distance_squared_to(Wild.resolve(p,.478,w.b.y+.114))>.01:return i
    return 4

# The stick and movement keys follow the screen, even when the camera
# stays still. A second charge may come from the side or from behind.
static func axis_hint(a:Dictionary,heading:float,pad:bool)->String:
    if not is_finite(heading):return ""
    var axis=roundi((heading-a.yaw)/(PI*.25))
    var side=a.get("open_side",0)
    if side:
        var index=posmod(axis+(4 if side<0 else 0),8)
        if pad:return ["Right","Down-right","Down","Down-left","Left","Up-left","Up","Up-right"][index]
        return ["D","S+D","S","S+A","A","W+A","W","W+D"][index]
    match posmod(axis,4):
        1:return "Up-left or down-right" if pad else "W+A or S+D"
        2:return "Up or down" if pad else "W or S"
        3:return "Up-right or down-left" if pad else "W+D or S+A"
    return ""

static func charge_cue(w,a:Dictionary,heading:float,pad:bool)->String:
    var lock=GIANT_LOCK if a.role=="giant" and a.get("step_aside",false) else LOCK_TIME
    if a.mode=="windup" and a.timer>lock:return "Watch the lane"
    # Dash immediately enters cooldown. Never ask a player who already
    # dashed out of this charge to perform a second sidestep.
    var offset=w.player.pos-a.pos
    var axis=Wild.dir(a.yaw)
    if w.b.dash>0. or absf(offset.dot(axis.orthogonal()))>half_width(a) or offset.dot(axis)<-.1:
        return "Stay clear"
    if w.special.running("brace"):return "Bracing"
    var dash=not a.get("step_aside",false) and w.cooldown.dash<=0 and w.player.stamina>=17.
    var directions=axis_hint(a,heading,pad)
    if directions:return ("Dash [3]" if dash else "Sidestep")+"   ·   "+directions
    return "Dash sideways [3]" if dash else "Sidestep the charge"

static func roar_cue(w,a:Dictionary)->String:
    return "Jump now [Space]" if wave_close(w,a.pos,RING_START,a.timer,.50) else "Watch for the ring"

static func ring_cue(w,kind="")->String:
    var hint=""
    for ring in w.shocks:
        if ring.hit or (kind and ring.kind!=kind):continue
        var distance=w.player.pos.distance_to(ring.pos)
        if distance>ring.max+RING_WIDTH or distance<ring.radius-RING_WIDTH:continue
        if wave_close(w,ring.pos,ring.radius,.0,.50):return "Jump now [Space]"
        hint="Watch for the ring"
    return hint

# A steep uphill sprint can carry the runner into rising ground
# before the ring arrives. Use the same slope sample as the body.
static func field_jump(w,hint:String)->String:
    if w.b.sprint and w.b.lean<-.42:return "Jump in place [Space]"
    return hint

# One instruction for the nearest immediate danger. A traveling ring
# can still land after a giant turns or goes down. A hunter can
# attack from behind, beyond the camera’s view.
static func field_cue(w,heading:float,pad:bool)->String:
    if w.trial or w.duet or w.epic.active or w.down or w.aloft or w.tailwind.active or w.nacre.active or w.coldlight.guest:return ""
    var pending=ring_cue(w)
    if pending.begins_with("Jump"):return field_jump(w,pending)
    if w.battle<=.0:return pending
    var urgent=""
    var first=INF
    for a:Dictionary in w.awake:
        if a.mode!="windup" and a.mode!="roar":continue
        if a.boss or a.ally or a.aggro<=.0 or a.prey!="player":continue
        if a.mode=="roar":
            pending=roar_cue(w,a)
            if pending.begins_with("Jump"):return field_jump(w,pending)
        elif a.timer<first:
            var hint=charge_cue(w,a,heading,pad)
            if hint.begins_with("Dash") or hint.begins_with("Sidestep"):
                urgent=hint
                first=a.timer
    return urgent if urgent else pending
