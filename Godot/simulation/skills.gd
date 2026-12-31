extends RefCounted
# Four branches of small, permanent improvements. Points come from the DNA
# a lineage has ever earned, so an older save starts with what it deserves
# and spending DNA on parts never costs a skill.
#
# The same file decides how a lineage measures up to other animals. Each
# species has a level from its strength. Charm decides whom you can befriend
# and Might whom you can bring down. Both grow with your level, with the parts
# you fit and with one skill each.
const BRANCHES=[
    ["Body","heart",Color("e59e8c")],
    ["Hunt","jaws",Color("eeb568")],
    ["Kinship","sing",Color("d3a9e2")],
    ["Senses","eye",Color("83d1c7")]
]
# id: name, icon, branch, column, row, cost, needs any of, what it does
const INDEX={
    "hide":["Thick hide","shield",0,.5,0,1,[],"15 more maximum health."],
    "stride":["Easy stride","run",0,0.,1,1,["hide"],"Stamina recovers 20% faster."],
    "mend":["Quick healing","heart",0,1.,1,1,["hide"],"Heal 40% faster when well fed and out of danger."],
    "scutes":["Hardened scales","shield",0,.5,2,2,["stride","mend"],"Take 6% less damage from attacks."],
    "stand":["Last stand","crown",0,.5,3,3,["scutes"],"Below a third of your health, take 25% less damage."],
    "jaws":["Strong jaws","jaws",1,.5,0,1,[],"Bites deal 3 more damage."],
    "snap":["Quick bite","bite",1,0.,1,1,["jaws"],"Bite again 15% sooner."],
    "stalk":["Ambusher","moon",1,1.,1,1,["jaws"],"Ambush bites deal 25% more damage. Hold Q behind an animal to creep up on it."],
    "apex":["Apex","claw",1,.5,2,2,["snap","stalk"],"Might +1. Bring down stronger animals."],
    "finish":["Finishing bite","target",1,.5,3,3,["apex"],"Bite 40% harder when a wild animal is below a third of its health."],
    "voice":["Carrying voice","voice",2,.5,0,1,[],"Sing to an animal from 1.5 m farther away."],
    "ear":["Patient ear","music",2,0.,1,1,["voice"],"One extra chance in each duet."],
    "welcome":["Open heart","heart",2,1.,1,1,["voice"],"Each new friendship earns 3 more DNA."],
    "kindred":["Kindred spirit","sing",2,.5,2,2,["ear","welcome"],"Charm +1. Befriend stronger animals."],
    "chorus":["Healing song","paw",2,.5,3,3,["kindred"],"Finishing a duet heals you and your pack completely."],
    "scent":["Keen senses","eye",3,.5,0,1,[],"Sense reaches 6 m farther."],
    "forage":["Forager","fruit",3,0.,1,1,["scent"],"Fruit and berries give 6 more food."],
    "linger":["Long sense","timer",3,1.,1,1,["scent"],"Sense lasts 2 seconds longer."],
    "trails":["Pathfinder","compass",3,.5,2,2,["forage","linger"],"Walk, run and swim 5% faster."],
    "scholar":["Naturalist","book",3,.5,3,3,["trails"],"New species and fossils each earn 3 more DNA."]
}
const RANKS=[60.,85.,120.,150.,230.]
const BODY_LIMIT=2

# The first point arrives with the first level. Later ones take longer.
static func price_of(points:int)->int:
    return 13*points+points*points

static func total()->int:
    var n=0
    for id in INDEX:n+=INDEX[id][5]
    return n

static func earned(p:Dictionary)->int:
    var n=0
    var most=total()
    while n<most and price_of(n+1)<=p.earned:n+=1
    return n

static func spent(p:Dictionary)->int:
    var n=0
    for id in p.skills:n+=INDEX[id][5]
    return n

static func available(p:Dictionary)->int:
    return maxi(0,earned(p)-spent(p))

static func open(p:Dictionary,id:String)->bool:
    var needs=INDEX[id][6]
    if not needs:return true
    for other in needs:
        if other in p.skills:return true
    return false

# Something to buy right now, not only a point saved for a dearer skill.
static func ready(p:Dictionary)->bool:
    var n=available(p)
    if not n:return false
    for id in INDEX:
        if id not in p.skills and INDEX[id][5]<=n and open(p,id):return true
    return false

static func error(w,id:String)->String:
    if id not in INDEX:return "Unknown skill"
    if id in w.p.skills:return "Already learned"
    if not open(w.p,id):return "Learn "+" or ".join(INDEX[id][6].map(func(k):return INDEX[k][0]))+" first."
    if INDEX[id][5]>available(w.p):return "You need %d more skill point%s."%[INDEX[id][5]-available(w.p),"" if INDEX[id][5]-available(w.p)==1 else "s"]
    if not w.can_edit:return "Finish the encounter and reach safety first."
    return ""

# Saves can be edited by hand. Rebuild the tree in order and stop paying
# once the lineage runs out of points.
static func sanitize(value,p:Dictionary)->Array:
    var out=[]
    if not value is Array:return out
    var budget=earned(p)
    var trial={"skills":out}
    for id in INDEX:
        if id in value and open(trial,id) and INDEX[id][5]<=budget:
            budget-=INDEX[id][5]
            out.append(id)
    return out

# How strong a species is, from 1 to 6.
static func level(info:Dictionary)->int:
    var n=1
    for limit in RANKS:n+=int(info.health>limit)
    return n

static func body_charm(w)->int:
    return clampi(int(w.stats.voice-1)/3,0,BODY_LIMIT)

static func body_might(w)->int:
    return clampi(int(w.stats.power-15-2*(w.rank-1))/8,0,BODY_LIMIT)

static func charm(w)->int:
    return w.rank+body_charm(w)+int("kindred" in w.p.skills)+int(Wild.settings.difficulty=="Story")

static func might(w)->int:
    return w.rank+body_might(w)+int("apex" in w.p.skills)+int(Wild.settings.difficulty=="Story")

# Guardians, nest raids and escorts are paced by their own chapters.
static func measured(w,a:Dictionary)->bool:
    return not (a.get("boss",false) or a.get("role","") in ["young","raider"] or a.get("ally",false) or a.has("ambush") or a.has("crossing") or a.has("meeting") or is_same(w.broods.patrol.get("hunter"),a) or w.trial or w.ranges.job)

# Hearing an animal's own call from cover, or a gift it already took, helps.
static func charm_gap(w,a:Dictionary)->int:
    if not measured(w,a) or a.kind in w.p.friendships or a.tame>0.:return 0
    return maxi(0,level(w.fauna[a.kind])-charm(w)-int(w.prowl.match_call(w,a)))

static func might_gap(w,a:Dictionary)->int:
    if not measured(w,a):return 0
    return maxi(0,level(w.fauna[a.kind])-might(w))

static func bite_scale(gap:int)->float:
    return [1.,.55,.3,.16][mini(gap,3)]

static func wound_scale(gap:int)->float:
    return 1.+.2*mini(gap,4)
