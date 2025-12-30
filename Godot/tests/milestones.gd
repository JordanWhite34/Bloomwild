extends "res://tests/rest_stops.gd"

# No game history, restored genome, save file or screenshot is allowed
# to claim a part, level or point on its own.
func advance():
    for i in 6:tick(.045)
    await get_tree().process_frame
    if visual:await RenderingServer.frame_post_draw
    await get_tree().process_frame

func settle_brush():
    await get_tree().process_frame
    var n=0
    while (edit.s.pending or edit.s.adjusting()) and n<3600:
        await get_tree().process_frame
        n+=1
    check("mesh settled",not edit.s.pending and not edit.s.adjusting())

func flight():
    await entered_world
    manual_mode=true
    var book=w.memories
    var founder=w.player.model.duplicate(true)
    w.started=true
    book.mark(w,-1)
    await advance()
    check("founder",book.frames().size()==1 and book.entries[-1].name=="Veyr")
    if visual:check("founder portrait",not book.entries[-1].photo.is_empty())
    w.nacre.apply(w.player.model,"chestnut")
    w.player.name="Copper"
    var copper=w.player.model.duplicate(true)
    w.emit("morph")
    w.p.eaten=2
    w.p.met=1
    w.checkpoint()
    check("chapter one",w.p.stage==1 and book.entries.has(0))
    check("founder preserved",book.entries[-1].model==founder and book.entries[0].model==copper and copper!=founder)
    await advance()
    if visual:check("second portrait",book.entries[0].photo and book.entries[0].photo!=book.entries[-1].photo)
    var first=book.entries[0].duplicate(true)
    w.nacre.apply(w.player.model,"fox")
    var fox=w.player.model.duplicate(true)
    w.player.name="Amber"
    w.emit("morph")
    w.days=3
    w.settle(w.nacre.fans.fox.pos+Vector2(3.,1.3))
    w.p.mutations=1
    w.p.friends=1
    w.checkpoint()
    book.mark(w,0)
    check("left once",book.entries[0]==first)
    check("chapter two",w.p.stage==2 and book.entries.has(1))
    await advance()
    check("chapter order",book.frames().size()==3 and book.frames()[2].subject=="Amber")
    var dna=w.player.dna
    var owned=w.player.owned.duplicate()
    var saved=Archive.pack(w)
    var back=Archive.unpack(JSON.parse_string(JSON.stringify(saved)))
    check("data survives save",back and back.memories.entries.size()==3 and back.memories.entries[0].name=="Copper" and back.memories.entries[0].photo==first.photo and back.memories.entries[1].day==3)
    var broken=saved.duplicate(true)
    broken.memories["0"].photo="UklGR"+("x".repeat(89000))
    broken.memories["0"].name=["invalid"]
    broken.memories["0"].region=9
    broken.memories["0"].day=INF
    broken.memories["1"]="bad"
    broken.memories["5"]=first
    broken.memories["50"]=first
    broken.memories.family=first.photo
    var untrusted=Archive.unpack(broken)
    var fixed=untrusted.memories.entries[0]
    check("reject broken fields",fixed.photo=="" and fixed.name=="Veyr" and fixed.day==1 and fixed.region=="meadow")
    check("immutable rank",untrusted.p.stage==2 and untrusted.memories.entries.size()==2 and not untrusted.memories.family)
    broken.erase("memories")
    check("legacy",not Archive.unpack(broken).memories.entries)
    untrusted=null
    if visual:
        var print_image=book.print_texture(first.photo)
        check("field thumbnail",print_image and print_image.get_size()==Vector2(640,360))
    var started_dna=w.player.dna
    key(KEY_L)
    await get_tree().process_frame
    check("live chapter",page=="goals" and panels.chapter==2 and not live("milestone:2"))
    await button("chapter:0")
    await photo("chapter-one")
    await button("milestone:0")
    check("open in builder",edit and edit.modal=="lineage" and edit.lineage_view.keepsake_tab)
    if edit and edit.modal=="lineage":
        var lab=edit.lineage_view
        await settle_brush()
        check("actual animal",lab.chosen().chapter==0 and lab.chosen().model==copper and edit.w.draft==fox)
        await photo("journey")
        edit.act("lineage:prior")
        check("founder in builder",lab.chosen().chapter==-1 and lab.chosen().model==founder)
        edit.act("lineage:history")
        check("history separate",not lab.keepsake_tab and lab.undo_tab)
        edit.act("lineage:journey")
        check("return to hatching",lab.keepsake_tab and not lab.undo_tab and lab.chosen().chapter==-1)
        edit.act("lineage:next")
        edit.act("lineage:keep")
        check("draft only",edit.w.draft.form.coat==copper.form.coat and w.player.model==fox and w.player.name=="Amber" and w.player.dna==started_dna)
        edit.act("undo")
        check("try and undo",edit.w.draft==fox)
        await settle_brush()
        exit_editor(false,{},"")
        await get_tree().process_frame
    check("keeps rewards",w.player.dna==dna and w.player.owned==owned and w.p.stage==2 and w.player.model==fox)
    if not edit:
        load_world(back)
        tick(.02)
        key(KEY_L)
        await get_tree().process_frame
        await button("chapter:1")
        await photo("chapter-two")
        check("after restart",live("milestone:1") and (not visual or panels.cards.has(1)))
        check("private pictures",not panels.cards.has(0) and not panels.legacy_photo)
    print("Milestones ",checks," checks, ",errors," failures")
    await shutdown_test()

