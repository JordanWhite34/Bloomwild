extends RefCounted
# The animal that beat you becomes your rival. It takes some of the DNA you
# were carrying, earns a name and gets tougher each time it wins. Beat it or
# befriend it to take everything back. There is only ever one rival. If
# another animal beats you, that one drives the old rival off and keeps its haul.
const NAMES=["Gash","Morrow","Thorn","Old Ash","Hollow","Bracken","Flint","Dusk",
    "Splinter","Grudge","Marrow","Sable Jaw","Rook","Cutter","Burr","Longtooth"]
const SHARE={"Story":0.,"Normal":.25,"Wild":.4}
const MOST={"Story":0,"Normal":60,"Wild":120}
const PRIZE=8
const MAX_WINS=5
const NOTICE=17.

static func title(p:Dictionary)->String:
    return NAMES[int(p.nemesis.name)] if p.nemesis else ""

static func actor(w)->Dictionary:
    return w.actors.get(w.p.nemesis.id,{}) if w.p.nemesis else {}

static func same(w,a:Dictionary)->bool:
    return not w.p.nemesis.is_empty() and a.get("id")==w.p.nemesis.id

# Bites do less to it, so its health bar keeps the ordinary scale.
static func hide(p:Dictionary)->float:
    return 1./(1.15+.1*int(p.nemesis.wins))

static func fury(p:Dictionary)->float:
    return 1.05+.05*int(p.nemesis.wins)

static func attacker(w,kind:String,origin:Vector2)->Dictionary:
    if kind not in w.fauna:return {}
    var at=w.player.pos if origin==Vector2.INF else origin
    var best=14.*14.
    var found={}
    for a in w.animals:
        if a.kind!=kind or a.mode=="dead" or a.ally:continue
        var d=a.pos.distance_squared_to(at)
        if d<best:
            best=d
            found=a
    return found

# Called while the fight that ended you is still in the world. Trials, nest
# requests and the tutorial have their own stakes and never cost DNA.
static func claim(w,kind:String,origin:Vector2)->Dictionary:
    if w.p.lesson>=0:return {}
    var a=attacker(w,kind,origin)
    if not a or a.role not in ["wild","giant","rogue"] or not w.Skills.measured(w,a):return {}
    var mode=Wild.settings.difficulty
    var loss=mini(MOST[mode],floori(w.player.dna*SHARE[mode]))
    var old=w.p.nemesis
    var again=same(w,a)
    w.player.dna-=loss
    var taken=loss+int(old.get("dna",0))
    if again:
        old.wins=mini(MAX_WINS,int(old.wins)+1)
        old.dna=taken
    else:
        var pick=posmod(hash(a.id)+w.p.rescued,NAMES.size())
        if old and pick==int(old.name):pick=(pick+1)%NAMES.size()
        w.p.nemesis={"id":a.id,"kind":a.kind,"name":pick,"wins":1,"dna":taken}
    a.erase("greeted")
    w.record("Beaten by "+title(w.p),"claw")
    return {"name":title(w.p),"kind":a.kind,"loss":loss,"held":taken,"again":again,"drove_off":NAMES[int(old.name)] if old and not again else ""}

static func settle(w,a:Dictionary,how:String):
    if not same(w,a):return
    var name=title(w.p)
    var haul=int(w.p.nemesis.dna)
    w.p.nemesis={}
    w.p.feuds+=1
    # Recovered DNA was already counted when it was first earned.
    w.player.dna+=haul
    w.gain(PRIZE+2*w.Skills.level(w.fauna[a.kind]),a.pos,false)
    w.float_text(a.pos,"+%d DNA"%(haul+PRIZE+2*w.Skills.level(w.fauna[a.kind])),w.GOLD,a.size*2.4)
    w.banner(name+(" is beaten" if how=="beaten" else " walks with you"),"Rivalry settled   ·   %d DNA recovered"%haul if haul else "Rivalry settled","claw" if how=="beaten" else "heart")
    w.record("Settled the score with "+name,"claw")
    if w.waypoint.get("actor_id")==a.id:w.waypoint={}

static func step(w):
    if not w.p.nemesis:return
    var a=actor(w)
    if a.is_empty():
        # Its family has left the island for good. Nothing should be lost.
        w.player.dna+=int(w.p.nemesis.dna)
        w.toast(title(w.p)+" left the island. Your DNA is back.","dna",w.GOLD)
        w.p.nemesis={}
        w.save()
        return
    var near=w.live(a) and a.pos.distance_to(w.player.pos)<NOTICE
    if near and not a.has("greeted") and not w.duet and not w.trial and not w.b.swim:
        a.greeted=true
        a.alert=1.33
        w.sound("warn",.82,.9,a.pos)
        w.toast("%s remembers you   ·   Holding %d of your DNA"%[title(w.p),int(w.p.nemesis.dna)] if w.p.nemesis.dna else title(w.p)+" remembers you","claw",w.RED)
    elif a.has("greeted") and a.pos.distance_to(w.player.pos)>NOTICE*3.:a.erase("greeted")

static func track(w)->bool:
    var a=w.tracked_animal(w.p.nemesis.get("id"))
    if not a:return false
    w.mark_location(a.pos,title(w.p),"claw",w.RED)
    w.waypoint.actor_id=a.id
    return true

static func restore(value,w)->Dictionary:
    if not value is Dictionary:return {}
    var id=value.get("id")
    if not id is String or id not in w.actors:return {}
    var out={"id":id,"kind":w.actors[id].kind}
    for row in [["name",0,NAMES.size()-1],["wins",1,MAX_WINS],["dna",0,1000000]]:
        var n=value.get(row[0])
        if not (n is int or n is float) or not is_finite(n):return {}
        out[row[0]]=int(clampf(n,row[1],row[2]))
    return out
