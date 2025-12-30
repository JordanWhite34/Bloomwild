extends Control
const Folio=preload("res://ui/panels.gd")
const World=preload("res://simulation/simulation.gd")
var book=Folio.new()
var w:World
var graphics=false
func shot(tag:String):
    for i in 3:await get_tree().process_frame
    if graphics:
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(Wild.captures+tag+".png")
    print(tag," ",book.hits.size()," actions, ",book.dims)

func _ready():
    w=World.new()
    graphics=DisplayServer.get_name()!="headless"
    add_child(book)
    book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    book.setup(w,1)
    w.ranges.offer={"id":"den1","pos":w.ranges.dens.den1.pos}
    book.show_page("map")
    await shot("folio-map")
    book.activate("poi:den1")
    book.activate("layer:gifts")
    await shot("folio-map-in")
    book.activate("locate")
    await shot("folio-map-me")
    for i in 50:
        var source=Vector2(-85.+i*3,-104.+i*2.93)
        var world=book.world_coord(book.map_coord(source))
        assert(source.distance_to(world)<.0001)
    w.p.seen=Wild.book.species.duplicate()
    w.p.friendships=["brist","puffle","vesper","sentinel"]
    w.p.visits=["den1","den3","den10","den6"]
    w.p.kin=["den1"]
    w.call_ally("brist")
    w.record("Fed the brood at Hollow Reed","nest")
    w.record("Discovered Glassfen","flag")
    book.show_page("journal","sentinel")
    await shot("folio-guide")
    book.activate("specimen:tallow")
    assert(book.species=="tallow")
    await shot("folio-tallow")
    book.activate("specimen:skerry")
    await shot("folio-skerry")
    book.activate("specimen:cairn")
    await shot("folio-cairn")
    book.activate("list:Nests")
    book.activate("range:den1")
    await shot("folio-nests")
    var initial=book.top
    for i in 10:book.scroll_at(Vector2(75,329),.1)
    assert(book.top==mini(initial+1,book.row_max))
    for i in 8:book.scroll_at(Vector2(75,329),-.125)
    assert(book.top==initial)
    book.activate("list:Field notes")
    await shot("folio-notes")
    book.show_page("goals")
    await shot("folio-goals")
    for stage in [1,2,3,4,5,6]:
        w.p.stage=stage
        w.p.level=mini(6,stage+1)
        w.p.seen=(Wild.book.species.slice(0,3) if stage<3 else Wild.book.species.duplicate())
        w.refresh_stats()
        w.refresh_goals()
        book.show_page("goals")
        await shot("folio-goals-"+str(stage))
    book.activate("chapter:2")
    await shot("folio-history")
    w.p.shelters=["den1","den3"]
    book.show_page("map")
    book.activate("show_shelters:1")
    await shot("folio-travel")
    w.player.fruits=4
    for id in ["quick","instincts","pause","saves","options","help","pouch","faint","complete","photo"]:
        book.show_page(id)
        await shot("folio-"+id)
    w.race_result={"time":10.22,"delta":-1.34,"success":true,"gates":9,"record":true,"fresh":false,"earned":45,"note":"Mastery"}
    w.replay_tide.path=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT])
    w.replay_tide.splits=PackedFloat32Array([.01])
    w.p.bestTime=10.22
    w.p.blooms=["tide"]
    book.show_page("race")
    await shot("folio-race")
    book.show_page("trial","tide")
    await shot("folio-tide")
    w.down=true
    w.p.shelters=["den1"]
    w.rescue_note={"kind":"colossus","shelter":"den1"}
    book.show_page("faint")
    await shot("folio-refuge")
    w.down=false
    book.show_page("den","den1")
    await shot("folio-den")
    book.show_page("trial","ember")
    await shot("folio-trial")
    print("done")
    get_tree().quit()
