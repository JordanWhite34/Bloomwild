extends Node
const World=preload("res://simulation/simulation.gd")
func _ready():
    var game=World.new()
    print(game.marker(),game.chapter)
    var a=game.closest_food(500)
    game.approach(a.pos,a)
    for k in game.sites:
        var t=game.sites[k]
        game.approach(t.pos,t)
        print(k," ",game.route.size()," ",game.route.back().distance_to(t.pos))
    game.p.stage=6
    game.p.finished=true
    game.p.events=5
    game.p.stories=["den1_defend","den1_fall","den1_passage"]
    game.refresh_goals()
    var row=game.journal.filter(func(r):return r.kind=="events")[0]
    assert(row.have==1)
    var j=game.Journal
    var dens=game.ranges.dens
    game.player.pos=dens.den1.pos
    game.ranges.available_jobs={"den1":"defend"}
    assert(j.nearest_nest(game,true).is_empty())
    game.ranges.available_jobs={"den1":"defend","den18":"fall","den2":"defend"}
    game.player.pos=dens.den2.pos
    assert(j.nearest_nest(game,true).id=="den2")
    game.p.stories.append_array(["den18_fall","den2_defend","den11_defend","den3_defend"])
    game.refresh_goals()
    row=game.journal.filter(func(r):return r.kind=="events")[0]
    assert(row.have==5 and row.total==5)
    var arch=preload("res://simulation/archive.gd")
    var again=arch.unpack(arch.pack(game))
    assert(again and j.helped(again.p).size()==5)
    print("OK")
    get_tree().quit()
