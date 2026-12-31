extends "res://tests/pilot.gd"
func flight():
    await entered_world
    manual_mode=true
    var feature=OS.get_cmdline_user_args()
    if not choosing:offer_founders(1,true)
    tick(.05)
    await snap("ancestors")
    check("preview beside the river",w.player.pos.distance_to(Hatching.PREVIEW_BANK)<.01)
    check("portrait lighting",choosing.key_light.visible and view.actors.hero.body.layers&Hatching.PORTRAIT_BIT)
    check("founder instead of HUD",choosing.visible and not hud.visible and not page)
    check("no initial progress",w.p.elapsed==0 and not w.started and not first_saved)
    var actual=choosing
    var pick=actual.Kin.keys()
    for j in pick.size():
        var id=pick[j]
        if j%2:hit_key(choosing,id)
        else:key(KEY_1+j)
        tick(.09)
        check("switch "+id,choosing.current==id and w.player.model.foundation==id)
        check("uncommitted "+id,w.player.dna==30 and w.p.mutations==0 and not w.save_pending)
        var g=w.player.model
        var cost=Hatching.Catalog.cost(id)
        var work=preload("res://simulation/atelier.gd").new(w.player,1)
        check("affordable "+id,work.price==cost and cost<=30 and not work.restriction)
        check("primary body "+id,view.actors.hero.g.form.mouth==g.form.mouth)
        var a=World.new()
        check("can purchase "+id,Hatching.Catalog.hatch(a,id,g,actual.names[id]) and a.player.dna==30-cost)
        check("preset leaves builder goal open "+id,a.p.mutations==0 and Archive.unpack(Archive.pack(a)).p.mutations==0)
        a.p.stage=1
        a.p.level=2
        a.p.friends=1
        a.checkpoint()
        check("builder action needed "+id,a.p.stage==1 and not a.guide.is_empty() and a.guide.kind=="adapt")
        var shape=preload("res://simulation/atelier.gd").new(a.player,2)
        shape.add("feather",true)
        check("mutation advances "+id,a.evolve(shape.draft,a.player.name) and a.p.stage==2 and a.player.dna==26-cost+int(Wild.book.chapters[1].reward))
        check("purchase persists "+id,Archive.unpack(Archive.pack(a)).form.mouth==g.form.mouth)
        if not "--brief" in feature:await snap("new-"+id)
    var turn=choosing.turn
    motion(choosing.size*Vector2(.7,.5))
    down(true)
    motion(choosing.size*Vector2(.88,.57),true)
    down(false)
    check("turn with drag",absf(turn-choosing.turn)>.6)
    key(KEY_C)
    key(KEY_SPACE)
    tick(.12)
    check("call without charging",choosing.voice_at>.24 and w.player.dna==30)
    key(KEY_2)
    key(KEY_DOWN)
    check("direction keys",choosing.current=="dust")
    key(KEY_LEFT)
    check("viper",choosing.current=="littoral")
    key(KEY_RIGHT)
    key(KEY_3)
    check("name reset",actual.editor.text=="Ysil")
    mouse(actual.editor.get_global_rect().get_center())
    await get_tree().process_frame
    check("name active",actual.editor.has_focus())
    actual.editor.text="Sava"
    actual.editor.text_changed.emit("Sava")
    key(KEY_ESCAPE)
    check("rename",not actual.editor.has_focus() and actual.names.veil=="Sava")
    key(KEY_5)
    key(KEY_3)
    check("rename kept",actual.editor.text=="Sava")
    hit_key(actual,"edit")
    await get_tree().process_frame
    check("builder from preview",edit and edit.w.moniker=="Sava" and edit.w.price==16 and edit.w.draft.form.mouth=="shears")
    if edit:
        edit.act("back")
        await get_tree().process_frame
    check("builder cancel returns",not edit and choosing and choosing.visible and not first_saved)
    if not choosing:
        await shutdown_test()
        return
    hit_key(choosing,"edit")
    if edit:
        edit.w.add("horns",true)
        check("founder plus attachment",edit.w.price==22)
        edit.act("apply")
        await get_tree().process_frame
    check("introduction first",page=="intro")
    panels.activate("tutorial_skip")
    tick(.2)
    await snap("first-hatch")
    check("enter from editor",not choosing and not edit and not page and hud.visible and w.player.name=="Sava")
    check("lighting restored",(view.actors.hero.body.layers&Hatching.PORTRAIT_BIT)==0)
    check("moves to field bank",w.player.pos.distance_to(Wild.Continent.ENTRY)<.01)
    check("only spend on chosen parts",w.player.dna==8 and w.form.mouth=="shears" and w.p.mutations==2 and w.fitted("horns"))
    check("new slot",first_saved and Archive.resume(1) and Archive.resume(1).player.name=="Sava")
    check("normal field camera",view.cam.portrait_margin==0. and not modal and not w.started)
    var watch=w
    open_page("saves")
    offer_founders(1)
    key(KEY_6)
    check("trial does not overwrite",earlier_world==watch and Archive.resume(1).player.name=="Sava")
    key(KEY_ESCAPE)
    check("escape restores previous world",not choosing and w==watch and page=="saves" and w.player.dna==8)
    offer_founders(1)
    key(KEY_2)
    key(KEY_ENTER)
    check("keyboard selects piper",not choosing and w.form.mouth=="beak" and w.player.dna==18 and w.player.health==w.health_max)
    check("preset in actual save",Archive.resume(1).p.mutations==0 and "beak" in Archive.resume(1).player.owned)
    check("previous save recoverable",Archive.resume(1,true).player.name=="Sava" and Archive.resume(1).player.name=="Cala")
    await shutdown_test()

