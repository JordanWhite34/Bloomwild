extends "res://tests/pilot.gd"

func visit():
    w.settle(w.epic.BANK)
    w.act("sense")
    w.act("use")
    for i in 124:
        if w.epic.active:break
        w.update(1./30.)
    check("Ridgeback emerged",w.epic.active and w.epic.known)
    view.crossing.step(.033,true)

func return_home():
    w.settle(w.nest.pos)
    for i in 364:
        w.update(1./30.)
        if w.can_edit and not w.epic.present:break
    view.crossing.step(.033,true)
    check("Returned to safety",w.can_edit and not w.epic.present)

func flight():
    await entered_world
    manual_mode=true
    tick(.04)
    var id=w.epic.ID
    var birth=w.player.model.duplicate(true)
    var before_trip=w.player.dna
    var earned=w.p.earned
    var known=w.stock.entry(id)
    check("Epic requires discovery",not w.epic.known and not w.stock.document(w,id))
    w.p.level=2
    w.p.stage=1
    visit()
    check("No editing during an encounter",not w.can_edit)
    if not view.crossing.beast:
        check("Epic is in the field",false)
        await shutdown_test()
        return
    var initial=view.crossing.beast.body.mesh
    return_home()
    var balance=w.player.dna
    check("Only earned DNA on discovery",balance==before_trip+w.p.earned-earned and w.epic.reward==0)
    open_page("journal",id)
    await snap("epic-book")
    check("Epic in Species",panels.species==id and panels.listing=="Species")
    hit_key(panels,"sculpt_wild")
    if not edit:panels.guide_input("sculpt_wild")
    if not edit:
        check("Wildlife studio for giant",false)
        await shutdown_test()
        return
    var g=edit.w.draft
    check("Same builder",edit.wild_kind==id and edit.w.price==0 and not edit.w.restriction)
    check("Entire rig",g.colossus and g.bracers and g.ridgeBill and edit.s.actor.r.legs.size()==6)
    check("Original untouched",g.recursive_equal(Design.clean(known.look),32))
    edit.act("group:Frame")
    await snap("epic-workshop")
    edit.act("ridge_style:bracers")
    check("Unarmoured shins",not edit.w.draft.get("bracers",false))
    edit.act("ridge_style:ridgeBill")
    check("Soft beak",not edit.w.draft.get("ridgeBill",false))
    edit.w.start()
    edit.w.draft.haunch=1.238
    edit.w.draft.liftHead=.089
    edit.w.draft.reachHead=.115
    edit.w.add("feather",true)
    edit.changed()
    edit.act("palette:5")
    edit.s.resolve_surface()
    edit.s.preview("Walk")
    var reference=edit.s.actor.body.mesh.surface_get_arrays(0)
    var draft=edit.w.draft.duplicate(true)
    check("Six walking legs",edit.s.actor.r.legs.size()==6)
    await snap("epic-rebuilt")
    await press_ui("apply")
    for i in 12:
        if not edit:break
        await get_tree().process_frame
    check("Back to Journal",not edit and page=="journal" and panels.species==id)
    check("One recorded edit",w.stock.turn(id)==1 and w.stock.drawings.has(id))
    var restored=Archive.resume(save_slot)
    check("Save keeps encounter and custom species",restored and restored.epic.known and restored.stock.drawings.has(id))
    check("Player economy unchanged",balance==w.player.dna and birth.recursive_equal(w.player.model,32))
    check("Saved measurements",is_equal_approx(restored.stock.appearance(id).haunch,draft.haunch) and is_equal_approx(restored.stock.appearance(id).reachHead,draft.reachHead))
    if visual:check("Epic journal portraits",restored.stock.plate(id).get_width()==376 and restored.stock.face(id).get_width()==192)
    recover_view()
    w.epic.cooling=.0
    visit()
    var new_mesh=view.crossing.beast.body.mesh
    check("New field mesh",new_mesh!=initial)
    var actual=new_mesh.surface_get_arrays(0)
    for n in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_WEIGHTS]:
        check("Matches the editor "+str(n),reference[n]==actual[n])
    return_home()
    open_page("journal",id)
    await snap("epic-book-changed")
    panels.guide_input("sculpt_wild")
    check("Reopened the giant",edit and is_equal_approx(edit.w.draft.reachHead,draft.reachHead))
    if edit:
        edit.act("restore_species")
        edit.act("apply")
        await get_tree().process_frame
        check("Restored original",not w.stock.drawings.has(id) and w.stock.turn(id)==2)
        check("Restored on disk",not Archive.resume(save_slot).stock.drawings.has(id))
    await shutdown_test()

