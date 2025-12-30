extends "res://tests/crafted.gd"
const Stock=preload("res://simulation/stock.gd")
func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Flint","owned":Wild.book.defaultParts,"dna":37},1,"Details")
    var w=e.w
    var shelf=e.crafted
    e.s.stopped=true
    e.lineups.stock=Stock.new()
    e.act("part_page:Saved")
    e.act("craft_source:Wildlife")
    verify(shelf.source=="Wildlife" and not shelf.donors and not shelf.wild,"discovery gate")
    e.lineups.discovered=["brist","puffle"]
    shelf.build_catalog(e)
    verify(shelf.donors==["puffle"] and shelf.wild.size()==1,"collect only fitted parts")
    e.lineups.discovered=Wild.book.species.duplicate()
    e.lineups.discovered.append("ridgeback")
    var donor=Plan.sculpt("puffle").duplicate(true)
    var sample=donor.decorations[0]
    sample.size=1.16
    sample.mirrored=false
    sample.tint="#373522"
    donor.decorations[0]=sample
    e.lineups.stock.drawings.puffle=donor
    var found=Plan.sculpt("brist").duplicate(true)
    found.decorations.append(Design.ornament("membrane",true,0))
    e.lineups.stock.drawings.brist=found
    e.lineups.models.clear()
    var earlier=w.state.duplicate(true)
    e.act("craft_source:Wildlife")
    e.act("craft_donor:warden")
    await capture("fieldlibrary")
    verify(shelf.donor=="warden","choose animal")
    verify(shelf.donors.size()>=19 and shelf.wild.size()>=25,"multiple lineages")
    e.act("craft_next:1")
    verify(shelf.donor!="warden","browse next")
    e.act("craft_next:-1")
    verify(shelf.donor=="warden","browse back")
    var history=shelf.list.duplicate(true)
    var lock_price=false
    var count=0
    for id in shelf.donors:
        var animal=e.lineups.model(id)
        var index_list=shelf.origin_index[id]
        verify(id in e.lineups.discovered,"valid discovery")
        verify(index_list.size()==shelf.Mix.branches(animal).size(),"all "+id)
        var row=0
        for item in index_list:
            var record=shelf.record_at(item)
            var source=shelf.Mix.branches(animal)[row].root
            var parts=Custom.pack(animal.decorations,source)
            verify(record.origin==id and record.parts==parts,id+" preserved")
            var pack=Custom.placement(w.draft,parts)
            verify(pack.size()==record.parts.size(),id+" compatible")
            var amount=Custom.offer(w,parts)
            var old=w.price
            var length=w.ornaments.size()
            verify(Custom.install(w,parts),id+" installed")
            verify(w.price==old+amount.price,id+" charged")
            if amount.level>w.rank:
                lock_price=true
                verify(w.restriction!="",id+" locked")
            var cost=w.price
            verify(Custom.install(w,parts),id+" repeated")
            verify(cost==w.price,id+" charged once")
            w.undo()
            w.undo()
            verify(w.ornaments.size()==length and w.price==old,id+" undo")
            count+=1
            row+=1
    verify(lock_price,"tested rank locks")
    var puffle=shelf.origin_index.puffle[0]
    var original=shelf.record_at(puffle)
    verify(original.parts[0].size==1.16 and not original.parts[0].mirrored and original.parts[0].tint=="#373522","use actual wildlife edit")
    e.act("craft_donor:puffle")
    e.act("place_craft:"+str(puffle))
    await capture("fieldadapted")
    verify(e.part_page=="Edit" and w.selected.type=="tufts","fit from tile")
    w.selected.size=.5
    verify(donor.decorations[0].size==1.16 and original.parts[0].size==1.16,"no alias")
    e.act("undo")
    verify(earlier.recursive_equal(w.state,32),"undo everything")
    e.act("part_page:Saved")
    e.act("craft_source:Saved")
    verify(shelf.source=="Saved" and history==shelf.list,"personal shelf intact")
    verify(not shelf.record_at(-1) and not shelf.record_at(99000),"invalid index")
    print("Living library ",tests," checks, ",faults," failures  ",count," wild parts")
    get_tree().quit(1 if faults else 0)

