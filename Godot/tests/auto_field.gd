extends "res://tests/pilot.gd"
# Run the actual field controller with production autosaving, including
# switching a lineage, joining workers and allowing a dirty world to retry.
func qa_no_auto()->bool:
    return false

func marker(slot:int,prior=false):
    var path=Archive.filename(slot)
    var raw=Design.read_json(path+(".backup" if prior else ""),Archive.MAX_BYTES)
    if raw is Dictionary and raw.has("player"):return int(raw.player.dna)
    return -1

func prepare(value:int):
    w.player.dna=value
    w.save()
    w.save_clock=6.365
    tick(.021,Vector2(0.,-1.))

func flight():
    await entered_world
    manual_mode=true
    if not qa or not Wild.save_dir.begins_with("user://playtest/"):
        push_error("Run this exercise in a --qa profile.")
        await shutdown_test()
        return
    var base=Wild.save_dir
    Wild.save_dir=base+"live/"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Wild.save_dir))
    check("start",not autosave.active() and page=="" and save_slot==1)
    w.started=true
    prepare(36)
    check("started a field save",autosave.active() and not w.save_pending)
    w.player.dna=51
    w.save()
    open_page("saves")
    check("menu joins writer",first_saved and not autosave.active() and page=="saves")
    check("write captured previous reward",marker(1)==36 and w.save_pending)
    go_back()
    check("resume after browsing slots",page=="")
    tick(.021)
    check("new activity starts second write",autosave.active())
    w.player.dna=54
    w.save()
    check("manual save during automatic",commit_save(false))
    check("manual kept most recent reward",not autosave.active() and marker(1)==54)
    check("backup was second write",marker(1,true)==51 and not w.save_pending)
    prepare(64)
    var other=World.new()
    other.player.dna=27
    other.player.name="Estuary"
    check("switch with pending reward",autosave.active())
    w.player.dna=73
    switch_world(other,2,true)
    check("new lineage bound to slot",w==other and save_slot==2 and not autosave.active())
    check("old lineage complete",marker(1,true)==64 and marker(1)==73)
    check("new lineage independent",marker(2)==27 and Archive.overview(2).name=="Estuary")
    await get_tree().process_frame
    w.started=true
    w.p.level=2
    w.p.stage=1
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.epic.BANK)
    check("follow the tracks",w.epic.investigate(w))
    for i in 410:
        if w.epic.active:break
        w.update(.036)
    check("active encounter",w.epic.active and unsafe_save)
    if w.epic.active:
        prepare(66)
        check("no save inside boss battle",w.save_pending and not autosave.active() and not commit_save(false))
        check("encounter leaves safe file in place",marker(2)==27)
        w.epic.withdraw(w)
        w.battle=0.
    prepare(88)
    check("save can resume after combat",autosave.active())
    var live=Wild.save_dir
    finish_autosave(true)
    check("banked reward",marker(2,true)==27 and marker(2)==88)
    # An ordinary file as a parent cannot accept a child save. This lets
    # the worker hit the genuine filesystem error path on any platform.
    Wild.save_dir=Archive.filename(2)+"/"
    prepare(97)
    finish_autosave(true)
    check("failed background write queued for retry",w.save_pending and retry_save>1.)
    Wild.save_dir=live
    tick(.07)
    check("failure does not spin",not autosave.active() and marker(2)==88)
    retry_save=.001
    prepare(104)
    finish_autosave(true)
    check("recovered after retry",marker(2)==104 and marker(2,true)==88 and not w.save_pending)
    var original=Archive.resume(1)
    check("first lineage readable",original and original.player.dna==73)
    if original:
        prepare(109)
        switch_world(original,1,false)
        check("switch back during final reward",not autosave.active() and w==original and save_slot==1)
        check("newest reward in second lineage",marker(2)==109)
        check("first lineage unchanged",marker(1)==73 and w.player.dna==73)
    Wild.save_dir=base
    await shutdown_test()

