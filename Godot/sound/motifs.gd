extends RefCounted
## The same action can complete a trial, earn a reward and advance a rank.
## Keep one clear result, never three competing melodies on the same frame.
const RANKS=["","","rank2","rank3","rank4","rank5","rank6"]
const EVENTS=["reveal","grow","win","chime","duet","ring","welcome","lost","nacre","highwood"]
var pending={}
var rank=1
var shelters=0
var travelled=.0
var dens=0
var stamps=0
var practice=0
var studies=0
var recent=""
var importance=0
var last_signal=-9.
var rewards=0
var gate_index=0
var gliding=.0
var anchor=Vector2.INF
var pattern="vale"
var keeper=.0
var trail=0.

func attach(w):
    pending.clear()
    rank=w.rank if w else 1
    shelters=w.p.shelters.size() if w else 0
    travelled=w.p.travelTime if w else .0
    dens=w.p.visits.size() if w else 0
    stamps=w.p.events if w else 0
    practice=w.p.practiced.size() if w else 0
    studies=w.p.studies.size()+w.p.moments.size() if w else 0
    gate_index=0
    recent=""
    last_signal=-9.
    importance=0
    rewards=0
    gliding=.0
    keeper=.0
    trail=.0
    anchor=w.player.pos if w else Vector2.INF
    pattern=route(w) if w else "vale"

func propose(name:String,level:int,volume:float,pitch=1.):
    if level<=pending.get("level",-1):return
    pending={"name":name,"level":level,"volume":volume,"pitch":pitch}

func tick(m):
    var w=m.w
    if not w:return
    var p=w.p
    if w.rank>rank and w.rank<RANKS.size():propose(RANKS[w.rank],11,.813)
    if p.shelters.size()>shelters:propose("nest",7,.654)
    if p.travelTime>travelled:propose("travel",7,.665)
    if p.events>stamps:propose("clear",8,.689)
    if p.practiced.size()>practice:propose("learn",4,.437)
    if p.studies.size()+p.moments.size()>studies:propose("marker",4,.517)
    if p.visits.size()>dens:propose("burrow",4,.563)
    rank=w.rank
    travelled=p.travelTime
    shelters=p.shelters.size()
    stamps=p.events
    practice=p.practiced.size()
    studies=p.studies.size()+p.moments.size()
    dens=p.visits.size()
    if not pending:return
    var x=pending
    pending={}
    # A second high-priority event may replace a cue on the following
    # frame. Short rewards are allowed to decay naturally.
    var delta=m.timer-last_signal
    if x.level<importance and delta<(.832 if importance>=8 else .234):return
    if x.name==recent and delta<(.098 if recent.begins_with("gate") else .381):return
    if delta<.256 and x.level>=importance:
        for v in m.local_pool:
            if v.playing and v.get_meta("clip","")==recent:v.stop()
    if m.play_clip(x.name,x.pitch,x.volume,Vector2.INF,"Effects",6):
        recent=x.name
        importance=x.level
        last_signal=m.timer
        rewards+=1
        if x.level>5:m.foreground(.364,.579 if x.level<9 else 1.036)

func signal_for(m,e:Dictionary)->bool:
    if not m.w or e.at.is_finite():return false
    var w=m.w
    var race=w.trial.get("site","")=="tide"
    var volume=clampf(e.gain,.0,1.137)
    if e.id not in EVENTS:return false
    match e.id:
        "highwood":
            var count=w.p.canopies.size()
            var bank=m.habitat.wood
            var cue="wood_air3" if count==w.wind.canopy.sites.size() else bank.CUES[(count+2)%3]
            propose(cue,8,.796)
        "grow":
            if w.rank>rank and w.rank<RANKS.size():propose(RANKS[w.rank],11,.813)
            else:propose("adapt",5,.727*volume,clampf(e.pitch,.967,1.084))
        "win":
            # Physics can advance multiple substeps between the countdown
            # reaching zero and this frame's audio queue being drained.
            # The victory frame itself has already cleared the trial.
            if race and w.trial.get("gate",0)==0 and w.trial.get("countdown",.0)<=.0:
                propose("go",8,.751)
            elif w.epic.stage in ["calm","fall"]:propose("reward",9,.719)
            elif e.gain<.817:propose("hunt",4,.671*volume)
            else:propose("win",7,.592*volume)
        "ring":
            # Race packets may be dequeued after trial_success clears the
            # trial. Preserve a clean finish by preferring its higher cue.
            var step=clampi(roundi((e.pitch-.824)/.071),0,8)
            gate_index=step
            propose("gate"+str(step),5,.651*volume)
        "reveal":propose("discover",3,.718*volume)
        "nacre":propose(m.bank.variant("nacre",3),10,.796*volume,clampf(e.pitch,.962,1.041))
        "duet":propose("kin",6,.801*volume)
        "lost":
            propose("lost",4,.552)
            m.foreground(.39,.373)
        "chime":
            if not race:
                if w.p.practiced.size()>practice:
                    propose("learn",5,.664)
                    return true
                return false
            var step=clampi(2-floori(w.trial.get("countdown",.0)),0,2)
            propose("count"+str(step),5,.661*volume)
        "welcome":propose("travel",4,.632*volume)
    return true

static func route(w)->String:
    if not w or w.rank<=1:return "vale"
    if w.region in ["coast","fen"]:return "crossing"
    if w.region=="glade" or w.p.get("first_route","")=="practice":return "expanse"
    return ["vale","crossing","expanse"][(w.rank-1)%3]

# Use a few seconds of hysteresis. A single hop, short paddle or a step
# over a biome boundary shouldn't switch a complete orchestral performance.
func journey(m,dt:float,active:bool):
    var w=m.w
    if not w or not active or not w.started or w.duet or w.down:return
    var d=w.player.pos.distance_to(anchor)
    anchor=w.player.pos
    if d<11.:trail+=d
    else:
        trail=.0
        keeper=.0
        gliding=.0
    var job=w.ranges.job
    var passage=job.get("type")=="passage"
    var at_risk=passage and job.get("phase") in ["lead","guard"]
    var soaring=w.b.glide and w.b.air>.38
    gliding=maxf(0.,gliding+dt*(1. if soaring else -1.76))
    keeper=maxf(.0,keeper-dt)
    if at_risk:m.tension=maxf(2.359,m.tension)
    var target=""
    if passage and not at_risk:target="crossing"
    elif gliding>3.21:target="expanse"
    elif keeper<=0. and trail>193. and m.region_stay>8.2:
        if w.region in ["coast","fen"]:target="crossing"
        elif w.region=="glade":target="expanse"
        elif w.player.pos.distance_squared_to(w.nest.pos)<66.*66.:target="vale"
    if target and target!=m.MELODIES[m.index] and (keeper<=.0 or passage):
        m.index=m.MELODIES.find(target)
        pattern=target
        keeper=47.
        trail=.0

