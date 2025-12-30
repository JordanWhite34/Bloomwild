extends RefCounted
# These rewards read the lineage itself. Reopening the game never rolls a
# different gift, and a save cannot claim an ability by forging a flag.
const GIFTS={
    "bells":["Deepbell","Inherit every part of the great ocean traveller."],
    "reefs":["Water breathing","Reunite all nine shoals to stay underwater as long as you like."],
    "discover":["Wild welcome","Meet all species to call curious visitors closer with Y."],
    "voices":["Keen hearing","Learn six calls to hear replies from 40 m farther away with Y."],
    "events":["Far calls","Help 5 nests to hear calls for help across a wider area."],
    "bonds":["Truce call","After 10 friends, Y calms nearby wild hunters for 15 s."],
    "practice":["Quick recovery","3 moves shorten recovery by 10%, all 6 by 20%."],
    "passage":["Homeward run","After 6 crossings, sprint freely near the settled families."],
    "shelters":["A warm welcome","Link 5 shelters to arrive with full health and food."],
    "glide":["Second ascent","Glide 80 m to gain one rising Dash per flight."],
    "visits":["Familiar ground","Visit every nest to change instincts at your shelters."],
    "studies":["Complete album","Finish all 8 studies to earn an extra 20 DNA."],
    "epic":["Colossus traits","Calm or beat the Colossus to learn scutes and six limbs."]
}
const INHERITED={
    "sentinel":["Mossback’s gift","Meet all 4 to keep Mossback’s faster healing."],
    "leviathan":["Breakwater’s gift","Meet all 4 to keep Breakwater’s +8 food per meal."],
    "drifter":["Ravel’s gift","Meet all 4 to keep Ravel’s 15% faster Dash recovery."],
    "redwind":["Sirocco’s gift","Meet all 4 to keep Sirocco’s +6 stamina on each hit."]
}
const WANDERER=["First encounter","Meet all 4 to keep the first wanderer’s gift permanently."]
const MASTERY=["Tide mastery","Run in 11 s during free roam for a one-time 40 DNA bonus."]

static func describe(p:Dictionary,row:Dictionary):
    var info=GIFTS.get(row.kind,[])
    if row.kind=="special":
        info=INHERITED.get(p.trophies.front(),WANDERER) if p.trophies else WANDERER
    elif row.kind=="time" and row.label=="Master Tide Run":info=MASTERY
    if info:
        row.gift=info[0]
        row.perk=info[1]
        row.unlocked=row.have>=row.total

static func learned(w,previous:Array):
    if previous.size()!=w.journal.size():return
    for i in w.journal.size():
        var row=w.journal[i]
        if not row.unlocked or previous[i].unlocked:continue
        # These challenges already have their own payout or celebration.
        if row.kind in ["practice","epic","studies","time","reefs","bells"]:continue
        if row.kind=="special":w.refresh_stats()
        w.toast("Learned "+row.gift,row.icon,w.GOLD)
        w.record("Learned "+row.gift,row.icon)
        w.sound("grow",1.08,.56)

static func near_settlers(w)->bool:
    var arrived=w.ranges.passage.settlers
    if not w.p.finished or arrived.size()<w.ranges.passage.TRAILS.size():return false
    var position=w.player.pos
    for route in arrived:
        var host=w.ranges.passage.TRAILS[route][0]
        if position.distance_squared_to(w.ranges.dens[host].pos)<100.*100.:return true
    return false

static func lift(w):
    if not w.p.finished or w.p.longestGlide<80. or not w.b.glide or w.b.has("lifted"):return
    w.b.lifted=true
    w.b.vy=8.4
    w.ring(w.player.pos,w.ICE,1.72,.51)
    w.sound("flap",1.15,.61)

static func truce(w)->bool:
    # This short call only interrupts free-ranging hunters. A family raid,
    # organised trial, giant, rogue or the Colossus still needs its own tactic.
    if not w.p.finished or w.Journal.bonds(w.p)<10 or w.contact_call.ready>w.clock:return false
    if w.trial or w.ranges.job or w.epic.active:return false
    var reached=false
    for a in w.animals:
        if a.ally or a.boss or a.role!="wild" or a.aggro<=0. or w.fauna[a.kind].temper!="hunter":continue
        if a.pos.distance_squared_to(w.player.pos)>12.*12. or not w.live(a):continue
        w.calm(a)
        a.tame=maxf(a.tame,15.)
        a.timer=2.4
        w.ring(a.pos,w.SAGE,1.2)
        reached=true
    if not reached:return false
    w.contact_call.clear()
    w.contact_call.ready=w.clock+21.
    w.contact_call.quiet_until=w.clock+2.
    w.Calls.utter(w,w.player,.86)
    w.b.sing=.73
    w.ring(w.player.pos,w.SAGE,12.,1.2)
    w.toast("Truce call   ·   15 s","heart",w.SAGE)
    return true

