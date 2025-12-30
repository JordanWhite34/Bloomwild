extends "res://tests/rest_stops.gd"
# The simulated click path must reach the same rig/feed in a headless export.
const Stream=preload("res://world/field_cache.gd")
var private_stream=Stream.new()

func flight():
    await entered_world
    manual_mode=true
    var v=panels.viewer
    if not visual:panels.viewer.bind(panels,private_stream)
    var initial=Wild.settings.ui_scale
    var previous=w.p.seen.duplicate()
    var all_ids=Wild.book.species.duplicate()
    var selected="sentinel"
    var other="brist"
    w.p.seen=[]
    open_page("journal",selected)
    await photo("guide-new")
    check("conceal animal before discovery",not v.selected and not live("guide_voice") and not live("guide_head") and live("habitat"))
    w.p.seen=all_ids.duplicate()
    for scale_ui in [.8,1.,1.25]:
        Wild.settings.ui_scale=scale_ui
        panels.queue_redraw()
        await get_tree().process_frame
        await get_tree().process_frame
        for trial in all_ids:check(trial+" portrait",live("specimen:"+trial))
        for opt in ["guide_voice","guide_turn","guide_walk","guide_head","call","sculpt_wild"]:check("reachable "+opt,live(opt))
    Wild.settings.ui_scale=initial
    await button("specimen:"+selected)
    var model=v.cache.exact(w.stock,selected,0)
    for i in 4:tick(.05)
    check("stock meshes reused",v.model_shown==selected and v.stage.subject.sculpt.mesh==model.mesh)
    await photo("guide-living")
    await button("guide_voice")
    var tone=w.Calls.character(w.stock.appearance(selected),w.stock.profile(selected).size)
    check("genome voice",v.sound==tone)
    var maximum=.0
    for frame in 16:
        tick(tone.duration/16.)
        maximum=maxf(maximum,v.stage.subject.call_amt)
    check("throat articulates to voice",maximum>.02)
    for i in 4:tick(.05)
    check("returns to quiet",not v.sound and v.stage.subject.call_amt<.001)
    var remembered=w.Calls.trace(tone)
    remembered.pitch=.73
    w.p.voices[selected]=remembered
    await button("guide_voice")
    check("replay the saved individual",v.sound==w.Calls.recording(remembered) and v.sound!=tone)
    tick(v.sound.duration+.2)
    w.p.voices.erase(selected)
    await button("guide_walk")
    for i in 5:tick(.06)
    check("gait follows toggle",v.playing and v.stage.subject.walking>.93)
    await button("guide_walk")
    await button("guide_head")
    tick(.05)
    check("head close-up",v.near and v.stage.bust)
    await photo("guide-portrait")
    var angle=v.yaw
    for hit in panels.hits:
        if hit[0]=="guide_turn":
            var c=hit[1].get_center()*panels.unit
            panels.press_at(c)
            panels.pointer_motion(c+Vector2(73.,19.))
            panels.release_at(c+Vector2(99.,18.))
            tick(.05)
            break
    check("rotate by drag",absf(v.yaw-angle)>.5 and v.near)
    await button("guide_turn")
    tick(.05)
    check("tap restores",not v.near and absf(v.yaw-angle)<.01)
    await button("specimen:"+other)
    check("stale specimen hidden",v.model_shown!=selected and v.selected==other)
    var m=v.cache.exact(w.stock,other,0)
    for i in 4:tick(.05)
    check("next animal installed",v.stage.subject.sculpt.mesh==m.mesh and v.model_shown==other)
    await button("list:Nests")
    tick(.01)
    check("stopped when hidden",not v.selected and not v.model_shown)
    recover_view()
    for s in 7:
        w.p.stage=s
        w.p.level=mini(6,1+s)
        if s==2:w.p.seen=[selected]
        w.refresh_goals()
        open_page("goals")
        await get_tree().process_frame
        await get_tree().process_frame
        var total=w.journal.size()
        var rows={}
        while true:
            for row in panels.hits:
                if row[0].begins_with("track:"):
                    rows[int(row[0].get_slice(":",1))]=true
                    check("usable goal "+row[0],live(row[0]))
            if not live("down"):break
            await button("down")
        for j in total:
            var q=w.journal[j]
            check("link only unfinished "+q.kind,rows.has(j)!=w.Journal.completed(q))
        if s==2:
            panels.top=0
            panels.queue_redraw()
            await get_tree().process_frame
            await button("track:1")
            check("specific fossil",page=="map" and panels.selected_point.get("icon","")=="shell")
            check("tracked on compass",w.p.tracked_goal==1 and w.guide.kind=="fossil" and w.marker().get("icon","")=="shell")
            w.track_goal(-1)
        recover_view()
    w.p.stage=0
    w.p.level=1
    w.p.seen=previous
    w.refresh_goals()
    private_stream.stop()
    await shutdown_test()

func _notification(what):
    if what==NOTIFICATION_PREDELETE and private_stream:private_stream.stop()

