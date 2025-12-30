extends "res://tests/rest_stops.gd"
const Options=preload("res://ui/field_hud.gd")

func first_view():
    tick(.04)
    await snap("first-day")
    var f=hud.field
    check("one movement prompt",f.guided>.98 and f.cue_id=="move" and f.cue_rows.size()==4)
    check("wait for movement",not w.started and w.p.elapsed==0)
    Wild.settings.hints=false
    hud.tick(.3)
    check("disabled",not f.cue_rows and f.guided==0.)
    Wild.settings.hints=true
    w.guiding=false
    hud.tick(.3)
    check("directions off",not f.cue_rows)
    w.guiding=true
    w.started=true
    w.update(3.)
    hud.tick(.4)
    var food=w.find_meal()
    check("nearest edible",food.get("type")=="sunfruit")
    var decoy=food.duplicate()
    var feather=food.duplicate()
    decoy.type="berry"
    decoy.pos=w.player.pos+Vector2.RIGHT*.2
    feather.type="quill"
    feather.pos=w.player.pos
    w.foods.append(decoy)
    w.foods.append(feather)
    check("sunfruit preferred",w.find_meal()==food)
    w.p.eaten=2
    check("edible after prologue",w.find_meal()==decoy)
    w.p.eaten=0
    w.foods.pop_back()
    w.foods.pop_back()
    check("forage tip",f.cue_id=="forage" and f.guided>.92)
    await snap("first-fruit")
    key(KEY_F)
    check("no tip while auto moving",f.next_tip(hud)=="")
    for frame in 110:
        w.update(.034)
        if w.p.eaten:break
    tick(.04)
    check("ate a sunfruit",w.p.eaten==1)
    key(KEY_F)
    for frame in 160:
        w.update(.034)
        if w.p.eaten>=2:break
    tick(.04)
    hud.tick(.3)
    print("First day  ",w.p.eaten," eaten, ",w.p.met," met, stage ",w.p.stage,", goal ",w.guide.kind,", tip ",f.cue_id,", near ",w.near.get("tag"))
    var met=w.p.met>=1
    check("next task",w.p.eaten>=2 and w.guide.kind==("friend" if met else "meet"))
    if met:check("skip hail when already met",f.next_tip(hud) in ["","friend"] and w.p.stage==1)
    else:check("wildlife tip",f.cue_id=="hail")
    await snap("first-call")
    key(KEY_Y)
    for frame in 80:
        w.update(.04)
        if w.contact_call.speaker:break
    tick(.04)
    check("found a listener",w.contact_call.speaker!="")
    w.contact_call.clear()
    w.scanned=.0
    for zoom in [.8,1.,1.25]:
        Wild.settings.ui_scale=zoom
        for mode in [true,false]:
            hud.pad=mode
            for topic in ["move","forage","sense","marker","hail","friend","parts","prowl"]:
                var width=-21.
                for pair in Options.instructions(topic,mode):
                    width+=maxf(25.,hud.width(pair[0],14,hud.NUM)+18.)+8.+hud.width(pair[1],16,hud.NUM)+21.
                check("fits "+topic,width>62. and width+34.<1196.-584.)
    Wild.settings.ui_scale=1.
    hud.pad=false

func tide():
    w.p.level=4
    w.p.stage=3
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.sites.tide.pos)
    view.cam.recenter(w,true)
    view.move(.05,true)
    w.interact(w.sites.tide)
    tick(.04)
    await photo("tide-start")
    check("tide invitation",page=="trial" and not live("best_path"))
    await button("challenge:fight")
    if w.trial.get("site")!="tide":check("race begins",false);return
    hud.messages.clear()
    hud.headlines.clear()
    for i in 14:tick(.05)
    await snap("tide-countdown")
    for j in 1590:
        if w.trial.is_empty():break
        w.update(.033,(w.course[w.trial.gate]-w.player.pos).normalized(),true)
    view.cam.recenter(w,true)
    view.move(.02,true)
    check("saved record",w.p.bestTime>0. and w.replay_tide.available())
    if not w.replay_tide.available():return
    handle_events()
    await photo("tide-results")
    check("finish opens result",page=="race" and live("continue") and live("retry_tide"))
    if page=="race":
        await button("retry_tide")
        check("restart from result",page.is_empty() and w.trial.get("countdown",.0)>2.)
        key(KEY_ESCAPE)
        await get_tree().process_frame
        check("restart shortcut",page=="pause" and live("retry_tide"))
        if page=="pause":
            var best=w.p.bestTime
            w.trial.countdown=.0
            await button("retry_tide")
            check("restart from pause",not page and w.trial.countdown>2. and w.p.bestTime==best)
        w.stop_trial(false)
        handle_events()
    w.settle(w.sites.tide.pos)
    view.cam.recenter(w,true)
    view.move(.05,true)
    w.interact(w.sites.tide)
    tick(.04)
    await photo("tide-again")
    check("record prompt",page=="trial" and live("best_path"))
    var before=w.replay_tide.enabled
    await button("best_path")
    check("trail switch",w.replay_tide.enabled!=before)
    await button("best_path")
    check("trial still open",w.replay_tide.enabled and page=="trial")
    await button("challenge:fight")
    check("same trail",w.trial.get("ghost")==w.replay_tide.path)
    hud.messages.clear()
    hud.headlines.clear()
    var passed=-1
    for i in 1450:
        if w.trial.is_empty():break
        w.update(.033,(w.course[w.trial.gate]-w.player.pos).normalized(),i%8>1)
        if w.trial.is_empty() or w.trial.gate==passed:continue
        passed=w.trial.gate
        w.events.clear()
        view.cam.recenter(w,true)
        tick(.017)
        check("gate "+str(passed),view.signs.triangles>50 and (passed==0 or w.trial.has_delta))
        if passed==3:
            for k in range(8):w.update(.034,(w.course[w.trial.gate]-w.player.pos).normalized(),true)
            tick(.02)
            await snap("tide-split")
    view.cam.recenter(w,true)
    view.move(.02,true)
    check("repeat finish",not w.trial and passed==8)
    handle_events()
    await photo("tide-finish")
    check("repeat record",page=="race" and live("best_path") and w.race_result.gates==9)
    await button("continue")
    check("free play",not page and w.can_edit)
    w.settle(w.sites.tide.pos)
    if w.begin_trial("tide"):
        w.update(2.88)
        w.trial.time=57.
        w.update(.02)
        handle_events()
        await photo("tide-timeout")
        check("timeout",page=="race" and live("retry_tide") and not w.race_result.success)
        key(KEY_ESCAPE)
        await get_tree().process_frame
        check("can exit",not page)

func flight():
    await entered_world
    manual_mode=true
    if "--race-only" not in OS.get_cmdline_user_args():await first_view()
    await tide()
    await shutdown_test()

