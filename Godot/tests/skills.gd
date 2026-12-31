extends Node
# Skills, Charm and Might, DNA income and the part prices behind them.
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const S=preload("res://simulation/skills.gd")
var checks=0

func check(test:bool,tag:String):
    checks+=1
    if not test:push_error("Failed "+tag)

func creature(w,kind:String)->Dictionary:
    for a in w.animals:
        if a.kind==kind and S.measured(w,a) and a.mode!="dead":return a
    return {}

func _ready():
    var w=World.new()
    check(S.available(w.p)==0 and not S.ready(w.p),"starts without points")
    check(not w.learn_skill("hide"),"needs a point")
    w.gain(S.price_of(1)-1)
    check(S.earned(w.p)==0,"just short of a point")
    w.gain(1)
    check(S.available(w.p)==1 and S.ready(w.p),"first point")
    check(not w.learn_skill("stride") and not w.learn_skill("unknown"),"root first")
    var life=w.health_max
    check(w.learn_skill("hide") and w.health_max==life+15,"thick hide")
    check(not w.learn_skill("hide") and S.available(w.p)==0,"point is spent once")
    w.player.dna=0
    check(S.earned(w.p)==1,"spending DNA keeps points")
    w.p.earned=S.price_of(S.total())
    var charm=S.charm(w)
    var might=S.might(w)
    for id in S.INDEX:check(id=="hide" or w.learn_skill(id),"learn "+id)
    check(S.available(w.p)==0,"whole tree")
    check(S.charm(w)==charm+1 and S.might(w)==might+1,"skills raise limits")
    var again=Archive.unpack(Archive.pack(w))
    check(again.p.skills.size()==S.INDEX.size(),"skills are saved")
    w.settle(w.nest.pos+Vector2(30.,0.))
    check(not w.forget_skills(),"relearn at home only")
    w.settle(w.nest.pos)
    check(w.forget_skills() and not w.p.skills and S.available(w.p)==S.total() and w.health_max==life,"relearn")
    # An edited save cannot hold more than it earned or skip a root.
    check(S.sanitize(["stride","apex"],{"earned":9999})==[],"missing roots")
    check(S.sanitize(["hide","jaws","voice"],{"earned":S.price_of(2)})==["hide","jaws"],"overspent save")
    check(S.sanitize("hide",{"earned":100})==[],"damaged save")

    # A newborn can win over small animals and nothing larger.
    w=World.new()
    var small=creature(w,"puffle")
    var large=creature(w,"grazer")
    check(small and large,"both species live here")
    check(S.level(w.fauna.puffle)==1 and S.level(w.fauna.grazer)==5,"species levels")
    check(not w.refuses(small) and w.refuses(large),"charm limit")
    check(S.charm_gap(w,large)>0 and S.might_gap(w,large)>0,"out of reach")
    var hp=small.hp
    w.strike(small,10.)
    var easy=hp-small.hp
    hp=large.hp
    w.strike(large,10.)
    check(hp-large.hp<easy*.3,"bites barely hurt a strong animal")
    var fruit=w.player.fruits
    w.player.fruits=3
    w.offer(large)
    check(w.player.fruits==3 and large.tame==0,"refusal costs nothing")
    w.p.level=6
    w.p.stage=5
    w.refresh_stats()
    check(S.charm_gap(w,large)==0 and S.might_gap(w,large)==0,"within reach later")

    # Food stops paying once the animal is full, so grazing cannot be farmed.
    w=World.new()
    w.p.eaten=10
    w.player.food=100.
    var row=w.foods.filter(func(f):return f.type=="sunfruit").slice(0,6)
    var before=w.player.dna
    for f in row:w.consume(f)
    check(w.player.dna==before,"no DNA on a full stomach")
    w.player.food=30.
    w.consume(w.foods.filter(func(f):return f.type=="sunfruit" and f.timer<=0.)[0])
    check(w.player.dna>before,"DNA when hungry")
    var first=w.credit_hunt(small,false)
    var second=w.credit_hunt(small,false)
    check(second*3<=first,"repeat hunts pay little")
    check(w.ranges.payment(w,"defend",false)<w.ranges.payment(w,"defend",true),"repeat favors pay less")

    # Better parts arrive later and cost more.
    var sums={}
    for id in Wild.book.parts:
        var part=Wild.book.parts[id]
        check(part.level>=1 and part.level<=5,"level of "+id)
        if part.price:sums[int(part.level)]=sums.get(int(part.level),[])+[part.price]
    var last=0.
    for tier in range(1,6):
        check(sums.has(tier),"parts at level %d"%tier)
        var mean=sums[tier].reduce(func(a,b):return a+b)/float(sums[tier].size())
        check(mean>last,"price at level %d"%tier)
        last=mean
    print("Skill tests done ",checks," checks")
    get_tree().quit()
