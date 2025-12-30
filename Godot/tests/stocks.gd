extends "res://tests/pilot.gd"

const Species="brist"

func flight():
    await entered_world
    manual_mode=true
    tick(.04)
    # Unseen species can't be changed, even with a forged action or save.
    w.p.seen.erase(Species)
    check("wildlife protected until discovery",not w.stock.document(w,Species) and not w.stock.assign(w,Species,w.player.model))
    w.p.seen.append(Species)
    var start=w.player.model.duplicate(true)
    var skills=w.player.owned.duplicate()
    var dna=w.player.dna
    var stored=Wild.book.bestiary[Species].look.duplicate(true)
    var old_mesh=view.actors.model(Species,0).mesh
    var lod_mesh=view.actors.model(Species,2).mesh
    var other=view.actors.model("puffle",1).mesh
    open_page("journal",Species)
    await snap("known")
    check("known species",panels.species==Species and panels.listing=="Species" and w.can_edit)
    hit_key(panels,"sculpt_wild")
    if not edit:panels.guide_input("sculpt_wild")
    if not edit:
        check("studio opened",false)
        await shutdown_test()
        return
    await snap("stock")
    check("species studio",edit.wild_kind==Species and edit.w.price==0 and not edit.w.restriction)
    check("common model",edit.w.draft.recursive_equal(Design.clean(stored),32))
    check("every trait",edit.w.owned.size()==Wild.book.parts.size())
    edit.w.start()
    edit.w.add("feather",true)
    edit.w.draft.form.length=1.33
    edit.w.draft.cranium="shield"
    edit.changed()
    edit.act("palette:5")
    edit.s.generate()
    edit.s.preview("Run")
    var proof=edit.s.actor.body.mesh
    var model=edit.w.draft.duplicate(true)
    await snap("stock-changed")
    check("free mutation",not edit.w.restriction and edit.w.price==0)
    await press_ui("apply")
    for j in 8:
        if not edit:break
        await get_tree().process_frame
    check("journal returns",not edit and page=="journal" and panels.species==Species)
    check("variant recorded",w.stock.turn(Species)==1 and w.stock.drawings.has(Species))
    var compare=view.actors.model(Species,0).mesh
    check("variant installed",old_mesh!=compare and view.actors.model(Species,2).mesh!=lod_mesh)
    check("other types retain their meshes",other==view.actors.model("puffle",1).mesh)
    check("same rendered geometry",compare.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==proof.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
    check("same face",w.stock.appearance(Species).cranium==model.cranium)
    check("no player changes",start.recursive_equal(w.player.model,32) and w.player.owned==skills and w.player.dna==dna)
    check("native population intact",stored.recursive_equal(Wild.book.bestiary[Species].look,32))
    check("stock in lineage only",not World.new().stock.drawings)
    var restored=Archive.resume(save_slot)
    check("stock saved",restored and restored.stock.turn(Species)==1 and restored.stock.appearance(Species).cranium=="shield")
    if visual:check("portrait",restored and Species in restored.stock.snapshots and restored.stock.plate(Species).get_width()==376 and restored.stock.face(Species).get_width()==192)
    await snap("known-changed")
    panels.guide_input("sculpt_wild")
    check("reopened variant",edit.w.draft.cranium=="shield" and edit.w.draft.form.coat==model.form.coat)
    edit.act("restore_species")
    edit.act("discard")
    check("cancel",w.stock.turn(Species)==1 and w.stock.appearance(Species).cranium=="shield")
    await get_tree().process_frame
    panels.guide_input("sculpt_wild")
    edit.act("restore_species")
    edit.act("apply")
    await get_tree().process_frame
    check("restore",not w.stock.drawings and w.stock.turn(Species)==2)
    check("restore save",not Archive.resume(save_slot).stock.drawings)
    await shutdown_test()
