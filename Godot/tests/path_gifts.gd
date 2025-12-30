extends Node
const World=preload("res://simulation/simulation.gd")
const Journal=preload("res://simulation/journey.gd")
const Archive=preload("res://simulation/archive.gd")
const Design=preload("res://simulation/designs.gd")
const Colony=preload("res://simulation/colonies.gd")
const DT=.02
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Path gift: "+label)

func load_again(w:World)->World:
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))

func field(level=3)->World:
    var w=World.new()
    w.p.stage=level-1
    w.p.level=level
    w.p.eaten=2
    w.p.met=1
    w.p.mutations=1
    w.player.dna=260
    w.refresh_stats()
    w.refresh_goals()
    w.events.clear()
    return w

func rows(w:World)->Dictionary:
    var page=w.p.duplicate()
    page.stage=2
    var result={}
    for row in Journal.goals(page,w.player.owned,w.fossil_count):
        if row.choice:result[row.kind]=row
    return result

func messages(w:World)->Array:
    return w.events.filter(func(e):return e.event=="toast" and e.label.begins_with("Learned "))

func dig(w:World):
    var f=w.closest_food(Wild.SPAN,"fossil")
    w.settle(f.pos)
    w.interact(f)

func visit(w:World,id:String,expected:bool):
    var den=w.ranges.dens[id]
    var before=w.player.fruits
    w.settle(den.pos)
    w.events.clear()
    w.interact(den)
    var visits=w.events.filter(func(e):return e.event=="den")
    check(visits.size()==1 and visits[0].nest_gift==expected and w.player.fruits==before+int(expected),"fruit at "+id)

func resolve_job(w:World,id:String):
    if not w.ranges.begin(w,id,"fall"):
        check(false,"start nest request")
        return
    for item in w.ranges.job.sites.duplicate():
        w.settle(item.pos)
        w.interact(item)
    check(not w.ranges.job and id+"_fall" in w.p.stories,"request complete")

func before_level():
    var w=field(2)
    var den=w.ranges.dens.den0
    visit(w,den.id,false)
    resolve_job(w,den.id)
    for i in 3:dig(w)
    w.p.practiced=["dance","spit"]
    w.checkpoint()
    check(not messages(w) and w.p.first_route=="events","remember early choice without premature gifts")
    check(not rows(w).values().any(func(q):return q.unlocked),"all gifts at level three or later")
    w=load_again(w)
    w.p.friends=1
    w.checkpoint()
    var old=rows(w)
    check(old.size()==3 and old.values().all(func(q):return q.unlocked and q.gift and q.perk and q.perk.length()<=64),"three gifts at level up")
    check(messages(w).size()==1 and "3" in messages(w)[0].label,"one notification for several")
    check(w.p.records.any(func(r):return Journal.PATH_GIFTS.fossil[0] in r.label and Journal.PATH_GIFTS.events[0] in r.label and Journal.PATH_GIFTS.practice[0] in r.label),"combined record")
    w=load_again(w)
    w.checkpoint()
    check(not messages(w) and rows(w).events.chosen,"no repeated award after reload")
    visit(w,"den2",true)

func shells():
    var w=field()
    var original=w.recovery.sense
    var reach=w.sense_range
    w.act("sense")
    var lifetime=w.scanned
    for i in 2:dig(w)
    check(not Journal.path_gift(w.p,"fossil") and w.recovery.sense==original,"two fossils")
    w.update(.63)
    var age=w.scan_age
    var remaining=w.cooldown.sense
    dig(w)
    check(rows(w).fossil.unlocked and messages(w).size()==1 and "Shell sense" in messages(w)[0].label,"new discovery")
    check(w.sense_range==reach and is_equal_approx(w.recovery.sense,original*.65) and is_equal_approx(w.cooldown.sense,remaining*.65),"shorter recovery, unchanged range")
    check(w.scanned>lifetime and is_equal_approx(w.scanned,Journal.SHELL_LENGTH-age),"active Sense extended")
    check(is_equal_approx(w.scan_age,.63) and is_equal_approx(age,w.scan_age),"wave in progress stays synchronized")
    w=load_again(w)
    check(is_equal_approx(w.scan_age,age) and is_equal_approx(w.cooldown.sense,remaining*.65),"reload preserves the wave")
    w.started=true
    w.update(w.cooldown.sense+.01)
    w.act("sense")
    check(w.scanned==Journal.SHELL_LENGTH and is_equal_approx(w.cooldown.sense,original*.65),"saved Sense")
    w.update(4.1)
    check(not w.cooldown.sense and w.scanned>0.,"usable while highlights are visible")
    w.act("sense")
    check(w.scanned==Journal.SHELL_LENGTH and w.cooldown.sense==w.recovery.sense,"new scan")
    var g=w.player.model.duplicate(true)
    g.decorations.append(Design.ornament("stalk",true,0))
    check(w.evolve(g,"Lookout") and is_equal_approx(w.recovery.sense,4.96*.65),"stalk eye and shell sense")
    var before=w.cooldown.sense
    dig(w)
    check(w.cooldown.sense==before and not messages(w),"fourth fossil cannot reset recovery")

func visits():
    var w=field()
    visit(w,"den0",false)
    w.player.fruits=3
    check(w.ranges.nourish(w,"den0") and not Journal.path_gift(w.p,"events"),"only a completed request earns the gift")
    resolve_job(w,"den0")
    check(rows(w).events.unlocked and messages(w).size()==1 and "Nest gifts" in messages(w)[0].label,"gift from a request")
    visit(w,"den0",false)
    visit(w,"den1",true)
    visit(w,"den1",false)
    w.player.fruits=9
    visit(w,"den2",false)
    w=load_again(w)
    w.player.fruits=8
    visit(w,"den2",false)
    visit(w,"den3",true)
    check(w.player.fruits==9,"never overfill")
    w.player.fruits=0
    var at=Colony.propose(w,Vector2(-72.,-3.),"herd0",103.)
    for i in 2:
        var ok=w.colony.commit(w,"herd0",w.player.model,"Guests",at,Colony.DEFAULTS)
        if not ok:check(false,"create managed herd");return
        visit(w,"settlement0",false)
        check(w.colony.retire(w,"herd0"),"retire managed herd")
        w=load_again(w)
    visit(w,"den3",false)
    visit(w,"den4",true)

func archive_first_nest(before_fifth:bool):
    var w=field()
    w.p.seen=Wild.book.species.slice(0,4 if before_fifth else 5)
    var at=Colony.propose(w,Vector2(-72.,-3.),"herd0",103.)
    if not w.colony.commit(w,"herd0",w.player.model,"Guests",at,Colony.DEFAULTS):
        check(false,"found first herd")
        return
    visit(w,"settlement0",false)
    w.player.fruits=5
    check(w.ranges.nourish(w,"settlement0"),"feed first brood")
    resolve_job(w,"settlement0")
    check(w.p.level==(3 if before_fifth else 4) and w.p.first_route=="events","first path with a new family")
    var old=w.p.milestones.duplicate(true)
    w.settle(w.nest.pos)
    check(w.upgrade_home(1),"hatch first yearling")
    if before_fifth:
        check(w.upgrade_home(2),"raise second yearling after visiting a new family")
        w.rest()
        check(not w.gift_ready,"take today's gift")
    w.ranges.history=["settlement0"]
    w.ranges.last_seen="settlement0"
    check(w.colony.retire(w,"herd0"),"archive first herd")
    check(w.ranges.history.is_empty() and not w.ranges.last_seen,"no invitation to empty territory")
    w=load_again(w)
    check(w.p.visits.is_empty() and w.ranges.status_days.get("settlement0")==w.days,"unoccupied territory retains day of payment")
    if before_fifth:
        check(w.family_count==2 and not w.gift_ready,"yearlings and gift history survive a neighbor retiring")
    else:
        check(w.upgrade_home(2) and w.family_count==2,"retired neighbor still counts for nursery")
    var row=rows(w).events
    check(w.p.events==1 and not w.p.stories and row.unlocked and row.chosen,"lifetime first request retained")
    check(w.p.milestones.recursive_equal(old,16),"retirement leaves chapter history intact")
    if before_fifth:
        w.announce(Wild.book.species[4])
        check(w.p.level==4 and w.p.milestones["2"].events==1,"advance after retirement")
    visit(w,"den2",true)
    var page=w.p.duplicate()
    page.stage=6
    var free=Journal.goals(page,w.player.owned,w.fossil_count)
    check(free.filter(func(q):return q.kind=="events")[0].have==1,"a completed request counts after retirement")
    if not w.colony.commit(w,"herd0",w.player.model,"Travelers",at,Colony.DEFAULTS):
        check(false,"resettle today")
        return
    var dna=w.player.dna
    visit(w,"settlement0",false)
    check(w.ranges.nourish(w,"settlement0") and w.player.dna==dna,"new brood trusts you without paying twice")
    check(w.events.any(func(e):return e.event=="toast" and e.label=="The brood knows your scent"),"no false DNA promise")
    check("settlement0" not in w.ranges.available_jobs and not w.ranges.begin(w,"settlement0"),"no repeat job today")
    w=load_again(w)
    check(not w.ranges.begin(w,"settlement0","fall") and w.p.events==1 and w.player.dna==dna,"no same-day payment after reloading")
    w.day=.99999
    w.started=true
    w.update(.05)
    check(w.days==2 and "settlement0" in w.ranges.available_jobs,"next day's request is available")
    resolve_job(w,"settlement0")
    check(w.p.events==2 and w.player.dna>dna,"new day restores full reward")
    check(Journal.helped(w.p).size()==1,"one territory even with a new family")

func legacy_families():
    var w=field(6)
    w.p.stage=6
    w.p.finished=true
    w.p.friendships=Wild.book.species.filter(func(id):return id not in ["cinder","warden","solstice"]).slice(0,9)
    w.p.friends=9
    w.p.events=4
    w.p.stories=["den0_stray","den1_bloom","den2_defend","den3_fall"]
    var at=Colony.propose(w,Vector2(-72.,-3.),"herd0",103.)
    if not w.colony.commit(w,"herd0",w.player.model,"Hollow",at,Colony.DEFAULTS):
        check(false,"found qualifying family")
        return
    visit(w,"settlement0",false)
    resolve_job(w,"settlement0")
    w.bond(w.actors.settlement0a1)
    check(Journal.bonds(w.p)==10 and w.ranges.far_calls(w),"qualify with a custom friend and request")
    var old=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    old.progress.erase("past_bonds")
    old.progress.erase("past_requests")
    w=Archive.unpack(old)
    check(Journal.bonds(w.p)==10 and w.ranges.far_calls(w),"older saves still count live families")
    check(w.colony.retire(w,"herd0"),"retire a qualifying family")
    var retired=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    w=Archive.unpack(retired)
    check(Journal.bonds(w.p)==10 and w.ranges.far_calls(w),"both gifts persist in the imported lineage")
    check(w.journal.filter(func(q):return q.kind in ["events","bonds"] and q.unlocked).size()==2,"completed objectives after retirement")
    check(not w.has("herd0") and "herd0" not in w.p.friendships and "settlement0_fall" not in w.p.stories,"no live friends or stories from an empty plot")
    var hunter=w.closest_beast(Wild.SPAN,"wild","cinder")
    w.settle(hunter.pos+Vector2(1.,.0))
    hunter.aggro=4.
    hunter.prey="player"
    w.act("hail")
    check(hunter.tame==15. and not hunter.aggro,"ten remembered friends still calm the hunter")
    w=load_again(w)
    check(is_equal_approx(w.contact_call.ready-w.clock,21.),"the truce cooldown survives a load")
    if not w.colony.commit(w,"herd0",w.player.model,"Echo",at,Colony.DEFAULTS):
        check(false,"replace a qualifying family")
        return
    check("herd0" not in w.p.friendships and "settlement0" not in w.p.kin,"a replacement still has to meet you")
    w.settle(at)
    check(Journal.nearest_nest(w,true).id!="settlement0","directions skip a previously helped slot")
    check(w.Locations.nearby(w,"bonds").get("actor_id","").find("settlement0")==-1,"directions skip a previously befriended slot")
    w.bond(w.actors.settlement0a1)
    w.day=.99999
    w.started=true
    w.update(.05)
    resolve_job(w,"settlement0")
    w=load_again(w)
    check(Journal.bonds(w.p)==10 and Journal.helped(w.p).size()==5,"never count the same managed plot twice")
    check(w.colony.retire(w,"herd0") and w.p.past_bonds==["herd0"] and w.p.past_requests==["settlement0"],"repeated retirement stays distinct")
    retired.progress.past_bonds=["herd0","herd0",0,"puffle","herd7"]
    retired.progress.past_requests=["settlement0","settlement0","den5",true,"settlement7"]
    var guarded=Archive.unpack(retired)
    check(Journal.bonds(guarded.p)==10 and Journal.helped(guarded.p).size()==5,"reject duplicate and foreign territories")
    retired.progress.erase("past_bonds")
    retired.progress.erase("past_requests")
    retired.progress.events=120
    retired.progress.friends=180
    var older=Archive.unpack(retired)
    check(Journal.bonds(older.p)==9 and not older.ranges.far_calls(older),"repeat totals do not manufacture unique friends in older saves")

func earn_footing():
    var w=field()
    w.p.practiced=["scoop"]
    var original=w.player.model.duplicate(true)
    var model=original.duplicate(true)
    model.decorations.append(Design.ornament("membrane",true,0))
    model.technique="rise"
    check(w.evolve(model,"Skyray") and w.special.active=="rise","equip membrane")
    w.player.stamina=2.
    w.act("technique")
    check(not rows(w).practice.unlocked and not messages(w),"a failed move does not count")
    w.player.stamina=100.
    w.act("technique")
    check(rows(w).practice.unlocked and messages(w).size()==1 and "Sure footing" in messages(w)[0].label,"earn footing by launching")
    w=load_again(w)
    check(w.evolve(original,"Skyray") and rows(w).practice.unlocked and not messages(w),"retain footing after removing membrane")

func other_routes():
    var w=field()
    w.p.seen=Wild.book.species.slice(0,5)
    w.p.practiced=["spit","scoop"]
    w.checkpoint()
    check(w.p.stage==3 and w.p.first_route=="practice" and rows(w).practice.unlocked,"complete chapter with practice")
    var old=w.p.milestones.duplicate(true)
    for i in 3:dig(w)
    visit(w,"den1",false)
    resolve_job(w,"den1")
    w=load_again(w)
    var q=rows(w)
    check(w.p.milestones.recursive_equal(old,16) and q.practice.chosen and not q.events.chosen and not q.fossil.chosen,"history intact")
    check(q.events.have==0 and q.fossil.have==0 and q.values().all(func(row):return row.unlocked),"later rewards do not rewrite past counts")
    var raw=Archive.pack(w)
    raw.progress.erase("milestones")
    raw.progress.erase("events")
    var legacy=Archive.unpack(raw)
    check(rows(legacy).values().all(func(row):return row.unlocked),"reconstruct from older progress")
    raw.progress.stories=[]
    raw.progress.fossils=[]
    raw.progress.practiced=[]
    raw.progress.gifts=["events","fossil","practice"]
    raw.progress.announced_paths={"fossil":true}
    var clean=Archive.unpack(raw)
    check(not rows(clean).values().any(func(row):return row.unlocked),"ignore unearned flags")

func stride(w:World,origin:Vector2,dir:Vector2,practice:bool,trial:String="")->Vector2:
    w.p.practiced=["spit","scoop"] if practice else ["spit"]
    w.trial={"site":trial} if trial else {}
    w.settle(origin)
    w.player.yaw=Wild.aim(dir)
    w.player.stamina=80.
    w.auto_walk=dir
    w.sprinting=true
    w.move(DT)
    return Vector2(w.b.speed,80.-w.player.stamina)

func slope():
    var w=field(4)
    var at=Vector2.INF
    for x in range(0,410,2):
        var spot=Vector2(x,-212.)
        if Wild.soil(spot)<1.:continue
        if Wild.floor_at(spot+Vector2.RIGHT*.773)-Wild.floor_at(spot-Vector2.RIGHT*.283)>.59:
            at=spot
            break
    if not at.is_finite():check(false,"find an uphill grade");return
    var normal=stride(w,at,Vector2.RIGHT,false)
    var better=stride(w,at,Vector2.RIGHT,true)
    var level=stride(w,at,Vector2.RIGHT,false,"tide")
    level.y=13.2*DT
    var expected=normal.lerp(level,.4)
    check(normal.x<better.x and normal.y>better.y and better.distance_to(expected)<.0001,"40% less uphill speed and stamina loss")
    check(stride(w,at,Vector2.RIGHT,true,"ember")==normal,"no advantage in combat trials")
    for direction in [Vector2.LEFT,Vector2.RIGHT]:
        check(stride(w,at,direction,true,"tide")==stride(w,at,direction,false,"tide"),"same race")
    check(stride(w,at,Vector2.LEFT,true)==stride(w,at,Vector2.LEFT,false),"same descent")
    print("Climb ",at," uphill ",normal," with sure footing ",better," flat ",level)

func _ready():
    before_level()
    shells()
    visits()
    archive_first_nest(false)
    archive_first_nest(true)
    legacy_families()
    earn_footing()
    other_routes()
    slope()
    print("Path gifts ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))
