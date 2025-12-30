extends "res://tests/rest_stops.gd"

func collapse_from(at:Vector2,kind:String):
    w.settle(at)
    w.b.safe=.0
    w.b.peace=.0
    w.b.immunity=.0
    w.b.stun=.0
    w.player.health=1.
    w.damage(750.,kind)
    handle_events()
    await get_tree().process_frame
    check("fall opens rescue",page=="faint" and w.down and unsafe_save)
    check("injury retained",w.rescue_note.get("kind")==kind)
    check("home option",live("rescue"))
    var count=w.p.rescued
    w.damage(100.,"hunger")
    check("only one payment",count==w.p.rescued)
    tick(.16)

func flight():
    await entered_world
    manual_mode=true
    var home=w.nest.pos
    var den=w.ranges.dens.den0
    var target=den.pos+Vector2(1.,0.)
    var animal=w.closest_beast(85.,"wild")
    check("adult",not animal.is_empty())
    w.p.stage=1
    w.p.level=2
    w.p.friendships=[animal.kind]
    w.join(animal)
    check("companion",w.party.size()==1)
    w.player.dna=129
    w.player.fruits=0
    w.refresh_stats()
    w.refresh_goals()
    var original=w.player.dna
    await collapse_from(target,"hunger")
    check("unclaimed refuge hidden",not live("refuge"))
    key(KEY_ENTER)
    tick(.04)
    check("empty pockets can recover",not page and not w.down and w.player.fruits==0 and w.player.pos.distance_to(home)<3.2)
    w.player.fruits=2
    w.p.shelters=["den0","den1"]
    w.p.visits=["den0","den1"]
    w.epic.active=true
    w.epic.present=true
    w.b.swim=true
    await collapse_from(target,"colossus")
    check("closer paid refuge",live("refuge") and w.shelter_rescue().id==den.id)
    await photo("colossus")
    await button("refuge")
    check("dismissal clears stale combat",not w.down and not page and not unsafe_save and not w.epic.present and not w.epic.active)
    check("local recovery",w.player.pos.distance_to(den.pos)<3.12)
    check("pack travels",w.party.size()==1 and w.party[0].pos.distance_to(den.pos)<8.)
    check("full strength",w.player.health==w.health_max and w.player.stamina==100. and w.b.safe>0)
    check("one sunfruit",w.player.fruits==1 and w.player.dna==original)
    var saved=Archive.resume(1)
    check("save recovery",saved and saved.p.rescued==2 and saved.player.fruits==1 and saved.player.pos.distance_to(den.pos)<3.12)
    dispatch("refuge")
    check("no doubled cost",w.player.fruits==1)
    await collapse_from(home,"hunger")
    check("nearest is home",not live("refuge"))
    await button("rescue")
    check("fully paid",w.player.fruits==0 and w.player.pos.distance_to(home)<3.23)
    await collapse_from(target,animal.kind)
    w.p.shelters=[]
    dispatch("refuge")
    check("retired shelter safe",not page and not w.down and w.player.pos.distance_to(home)<3.23)
    w.p.stage=5
    w.p.level=6
    w.p.first_route="events"
    w.p.nursery=2
    w.refresh_goals()
    w.refresh_stats()
    w.b.rest=0.
    w.settle(home)
    key(KEY_E)
    tick(.04)
    check("family ending",finish>7. and w.p.finished and w.family_count==3 and not hud.visible)
    for frame in 77:tick(.049)
    await photo("young")
    for frame in 7:tick(.049)
    if visual:
        check("snapshot shows current family",panels.legacy_photo and panels.family_plate()==panels.legacy_photo and panels.legacy_photo.get_width()<=1160)
    else:check("headless legacy illustration",not panels.legacy_photo and panels.family_plate()!=null)
    key(KEY_SPACE)
    tick(.04)
    await photo("legacy")
    check("ending dismissible",page=="complete" and finish<=0 and live("after_story") and live("continue"))
    var completed=Archive.resume(1)
    check("ending recorded",completed and completed.p.stage==6 and completed.p.finished and completed.p.rescued==4)
    if visual and completed:
        check("family picture persists",completed.memories.print_texture(completed.memories.family)!=null and completed.memories.entries[5].photo==w.memories.family)
    var dna=w.player.dna
    w.complete()
    check("first finish only",dna==w.player.dna)
    await button("after_story")
    check("what next",page=="goals" and not w.track_goal(-42))
    await photo("epilogue")
    key(KEY_ESCAPE)
    tick(.05)
    check("back to game",not page and not unsafe_save and w.player.health>0)
    open_page("complete")
    await get_tree().process_frame
    await button("continue")
    check("free roam",not page and w.p.stage==6 and w.p.finished)
    await shutdown_test()

