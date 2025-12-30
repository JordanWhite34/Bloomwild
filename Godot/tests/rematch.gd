extends "res://tests/rest_stops.gd"

func lose(site:String,kind:String,tell:String):
    var at=w.sites[site].pos
    w.settle(at+Vector2(.35,1.52))
    for i in w.party.size():w.orders.regroup(w,w.party[i],i)
    check("start "+site,w.begin_trial(site))
    if not w.trial:return
    check("correct guardian",w.trial.target.kind==kind)
    w.b.immunity=.0
    w.b.safe=.0
    w.b.peace=.0
    w.player.health=1.
    w.trial.target.mode="lunge" if tell=="charge" else "roar"
    w.damage(900.,kind)
    handle_events()
    await get_tree().process_frame
    await get_tree().process_frame
    check("defeat panel "+tell,w.down and page=="faint" and w.can_retry_guardian() and w.rescue_note.get("tell")==tell)
    check("home and trial actions reachable",live("rescue") and live("rematch"))
    await photo("retry-"+tell)

func flight():
    await entered_world
    manual_mode=true
    w.started=true
    w.p.stage=3
    w.p.level=4
    w.p.finished=false
    w.p.blooms=["grove"]
    w.p.instincts=["trail","pack","spring","",""]
    w.p.shelters=w.ranges.dens.keys()
    w.p.visits=w.p.shelters.duplicate()
    w.player.fruits=5
    w.p.friendships=["puffle","brist"]
    w.refresh_stats()
    w.refresh_goals()
    w.call_ally("puffle")
    w.call_ally("brist")
    var before=w.player.dna
    await lose("ember","warden","charge")
    var dna=w.player.dna
    check("first meeting rewarded",dna==before+4)
    check("guardian retreat choices",live("refuge"))
    key(KEY_ENTER)
    await get_tree().process_frame
    await get_tree().process_frame
    check("reopen ember challenge",page=="trial" and panels.selected_trial=="ember" and live("challenge:fight") and live("challenge:peace"))
    check("rematch near clearing",w.player.pos.distance_to(w.sites.ember.pos)<4. and w.player.health==w.health_max and not w.down)
    check("keep fruit and DNA",w.player.fruits==5 and w.player.dna==dna)
    check("no stale retry",not w.can_retry_guardian())
    await button("challenge:peace")
    check("can change approach",w.trial.get("peace",false))
    w.stop_trial(false)
    w.p.stage=4
    w.p.level=5
    w.p.blooms=["tide","grove","ember"]
    w.player.fruits=4
    w.refresh_goals()
    w.refresh_stats()
    await lose("star","solstice","wave")
    await button("rematch")
    check("reopen star challenge",page=="trial" and panels.selected_trial=="star" and w.player.fruits==4)
    key(KEY_ESCAPE)
    await get_tree().process_frame
    check("leave without choosing",not page and not w.trial and not w.down and w.player.fruits==4 and w.party.size()==2)
    var other=Archive.unpack(Archive.pack(w))
    check("clean reload",not other.down and not other.can_retry_guardian() and other.player.fruits==4 and other.player.pos.distance_to(w.sites.star.pos)<4.)
    await shutdown_test()

