extends Node
# Rivals, parts learned from the wild and feats, without a window.
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const N=preload("res://simulation/nemesis.gd")
const F=preload("res://simulation/feats.gd")
const Parts=preload("res://simulation/parts.gd")
const Bench=preload("res://simulation/atelier.gd")
var checks=0

func check(test:bool,tag:String):
    checks+=1
    if not test:push_error("Failed "+tag)

func beast(w,kind:String,skip:Array=[])->Dictionary:
    for a in w.animals:
        if a.kind==kind and a.role=="wild" and a.mode!="dead" and a.id not in skip:return a
    return {}

func world()->World:
    var w=World.new()
    w.started=true
    w.p.lesson=-1
    w.b.safe=0.
    w.settle(w.nest.pos+Vector2(60.,20.))
    return w

func lose(w,a:Dictionary):
    w.b.immunity=0.
    w.b.safe=0.
    w.b.peace=0.
    a.pos=w.player.pos+Vector2(1.5,0.)
    w.player.health=1.
    w.damage(40.,a.kind,a.pos)

func _ready():
    Wild.settings.difficulty="Normal"
    var w=world()
    w.player.dna=100
    var a=beast(w,"brist")
    lose(w,a)
    check(w.down and w.player.dna==75,"a quarter is taken")
    check(N.same(w,a) and w.p.nemesis.dna==25 and w.p.nemesis.wins==1,"it becomes the rival")
    check(w.rescue_note.toll.name==N.title(w.p),"the fall screen names it")
    var weak=N.hide(w.p)
    w.recall(true)
    w.settle(w.nest.pos+Vector2(60.,20.))
    lose(w,a)
    check(w.p.nemesis.wins==2 and w.p.nemesis.dna==25+18 and w.player.dna==57,"losing again raises the stakes")
    check(N.hide(w.p)<weak and N.fury(w.p)>1.,"it grows tougher")
    w.recall(true)
    var again=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(again.p.nemesis.id==a.id and again.p.nemesis.dna==43 and N.title(again.p)==N.title(w.p),"the grudge is saved")
    check(N.track(again) and again.waypoint.actor_id==a.id and again.waypoint.title==N.title(again.p),"track it")
    var marked=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(again))))
    check(marked.waypoint.get("title")==N.title(marked.p),"the pin keeps its name")

    # A second bully takes over the haul.
    w.settle(w.nest.pos+Vector2(60.,20.))
    var first=N.title(w.p)
    var other=beast(w,"vesper")
    lose(w,other)
    check(N.same(w,other) and w.rescue_note.toll.drove_off==first and w.p.nemesis.dna==43+14,"a new rival keeps the haul")
    w.recall(true)
    var held=int(w.p.nemesis.dna)
    var cash=w.player.dna
    var level=w.Skills.level(w.fauna.vesper)
    w.defeat(other)
    check(w.p.nemesis.is_empty() and w.p.feuds==1,"settled")
    check(w.player.dna==cash+held+(3+3*level)+N.PRIZE+2*level,"everything comes back with a prize")

    # Making peace works as well as winning.
    var friend=beast(w,"mippit")
    w.p.nemesis={"id":friend.id,"kind":"mippit","name":3,"wins":1,"dna":9}
    w.bond(friend)
    check(w.p.nemesis.is_empty() and w.p.feuds==2,"friendship settles it")
    w.p.nemesis={"id":"gone","kind":"mippit","name":3,"wins":1,"dna":9}
    cash=w.player.dna
    N.step(w)
    check(w.p.nemesis.is_empty() and w.player.dna==cash+9,"a rival that leaves returns the DNA")

    # No tolls in Story, the tutorial, trials or from hunger.
    for mode in ["Story","lesson","hunger"]:
        var q=world()
        q.player.dna=100
        if mode=="Story":Wild.settings.difficulty="Story"
        if mode=="lesson":q.p.lesson=3
        if mode=="hunger":
            q.player.health=1.
            q.damage(9.,"hunger")
        else:lose(q,beast(q,"brist"))
        check(q.down and q.player.dna==100,"no toll in "+mode)
        Wild.settings.difficulty="Normal"
    for junk in [null,[],{"id":"nope"},{"id":a.id,"name":"x"},{"id":a.id,"name":INF,"wins":1,"dna":2}]:
        check(N.restore(junk,w).is_empty(),"bad save is ignored")

    # The animals you know teach you their parts.
    var s=world()
    check(s.player.get("taught",[]).is_empty(),"nothing learned yet")
    s.player.dna=200
    s.p.level=6
    s.refresh_stats()
    s.learn_from("vesper")
    check(s.player.taught.is_empty(),"only from animals you have won over or beaten")
    s.p.rivals.append("vesper")
    s.learn_from("vesper")
    check("shears" in s.player.taught and "wings" not in s.player.taught,"learned its teeth")
    var full=int(Wild.book.parts.shears.price)
    var half=Parts.price("shears",s.player.taught)
    check(half==ceili(full*.5) and half<full,"half price")
    s.settle(s.nest.pos)
    var body=s.player.model.duplicate(true)
    body.form.mouth="shears"
    var bench=Bench.new(s.player,6)
    bench.draft.form.mouth="shears"
    check(bench.price==half,"the builder quotes it")
    check(s.evolve(body,"Test") and s.player.dna==200-half,"and charges it")
    check("shears" in Archive.unpack(Archive.pack(s)).player.taught,"learned parts survive a reload")

    # Feats.
    var f=world()
    F.step(f)
    check(f.p.feats.is_empty(),"none to begin with")
    f.p.eaten=1
    f.events.clear()
    F.step(f)
    F.step(f)
    check(f.p.feats==["bite"] and f.events.filter(func(e):return e.event=="toast").size()==1,"announced once")
    f.p.skills=["voice","ear","welcome","kindred","chorus"]
    f.p.earned=1000
    f.p.zones=Wild.regions.duplicate()
    F.step(f)
    check("branch" in f.p.feats and "wealth" in f.p.feats and "zones" in f.p.feats,"counts")
    var old=Archive.pack(f)
    check(Archive.unpack(old).p.feats.size()==f.p.feats.size(),"feats are saved")
    old.progress.erase("feats")
    var veteran=Archive.unpack(old)
    check("bite" in veteran.p.feats and veteran.events.is_empty(),"older saves are credited quietly")
    for id in F.INDEX:check(F.goal(id)>0 and F.count(f,id)>=0,"feat "+id)
    print("Rival tests done ",checks," checks")
    get_tree().quit()
