extends Node
const World=preload("res://simulation/simulation.gd")
const Design=preload("res://simulation/designs.gd")
const Parts=preload("res://simulation/parts.gd")
const Archive=preload("res://simulation/archive.gd")
const Store=preload("res://simulation/atelier.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Beast=preload("res://actors/beast.gd")

func _ready():
    var w=World.new()
    var g=w.player.model.duplicate(true)
    g.cranium="insect"
    g.vision="six"
    g.nose="none"
    g.form.mouth="shears"
    var m=Design.ornament("shears",true,0)
    m.zone="body"
    g.decorations=[m]
    var a=Store.new(w.player,1)
    a.state.model=g
    assert(a.price==16 and a.locked.is_empty())
    assert(w.evolve(g,"Shards") and w.player.dna==14 and w.power==19)
    g.form.mouth="snout"
    assert(w.evolve(g,"Shards") and w.power==19 and w.player.dna==14)
    var again=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    assert(again.feeding("shears") and again.player.dna==14 and again.power==19)
    var b=again.player.model
    assert(b.vision=="six" and b.nose=="none" and b.cranium=="insect" and b.decorations[0].mirrored)
    var hit=again.closest_beast(120.,"wild")
    assert(not hit.is_empty())
    hit.hp=500
    hit.pos=again.player.pos+Vector2.ONE
    hit.asleep=false
    hit.mode="idle"
    for j in 3:
        again.cooldown.bite=0.
        again.attack(hit)
    assert(hit.hp==500-19*2-33)
    w.player.food=34.
    w.b.swim=true
    w.b.idling=0.
    var reach=w.reach
    var d=w.player.dna
    var voice=w.voice_range
    for k in Wild.Faces.DIETS:
        w.form.mouth=k
        w.refresh_stats()
        assert(w.feeding(k))
        match k:
            "sieve":
                w.hunger(1.)
                assert(w.player.food>37.)
            "sip":
                assert(w.use_range({"tag":"food","type":"sunfruit"})>3.7)
                assert(w.use_range({"tag":"food","type":"fossil"})<2.)
            "pick":assert(absf(w.reach-reach-.65)<.0001)
            "borer":
                w.player.stamina=10.
                w.meat_at(w.animals[0])
                w.consume(w.foods.back())
                assert(w.player.stamina==100.)
            "croc":
                w.attack()
                if w.cooldown.bite==0.:
                    var another=w.closest_beast(120.,"wild")
                    another.pos=w.player.pos+Vector2.ONE
                    w.attack(another)
                assert(w.cooldown.bite==.49)
            "nut":
                d=w.player.dna
                w.consume(w.closest_food(120.,"fossil"))
                assert(w.player.dna==d+20)
            "raker":assert(w.voice_range>voice+3.)
    print("Shared purchases, persisted shape, feeding and combat passed")
    var beast=Beast.new()
    add_child(beast)
    var count=0
    for k in Wild.Faces.FORMS:
        var idx=Wild.Faces.FORMS.keys().find(k)
        var c=Wild.book.base.duplicate(true)
        c.cranium=k
        c.form.mouth=Wild.book.partNames.mouth[idx]
        c.nose=Wild.Faces.NOSTRILS.keys()[idx%10]
        c.vision=Wild.Faces.VISION.keys()[idx%5]
        for limit in [1,2]:
            for key in Wild.Faces.CONTROLS:
                c[key]=Wild.Faces.CONTROLS[key][limit]
            var model=Sculpt.new().run(Design.clean(c),1)
            beast.install(model)
            beast.bite=1.
            beast.animate(3.56)
            for mat in beast.pose:assert(mat.is_finite())
            for v in model.mesh.surface_get_arrays(0)[0]:assert(v.is_finite())
            count+=1
    print(count," extreme anatomy profiles OK")
    get_tree().quit()
