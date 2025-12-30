extends "res://tests/rest_stops.gd"
func tap(k:int,backwards=false):
    if not backwards:key(k)
    else:
        var input=InputEventKey.new()
        input.pressed=true
        input.keycode=k
        input.shift_pressed=true
        post(input)
        input.pressed=false
        post(input)
    await get_tree().process_frame

func cycle_to(target:String):
    var reached=false
    for i in panels.hits.size()+1:
        if panels.nav.key==target:reached=true;break
        await tap(KEY_TAB)
    check("focus "+target,reached and live(target))

func flight():
    await entered_world
    manual_mode=true
    var before=Wild.settings.duplicate(true)
    var cues=[]
    panels.cue.connect(func(sound):cues.append(sound))
    var start=w.p.duplicate(true)
    w.p.seen=Wild.book.species.duplicate()
    w.p.stage=3
    w.p.level=4
    w.refresh_goals()
    w.refresh_stats()
    for scale_ui in [.8,1.,1.25]:
        Wild.settings.ui_scale=scale_ui
        await tap(KEY_ESCAPE)
        await get_tree().process_frame
        check("start pause",page=="pause" and not panels.nav.key)
        await tap(KEY_TAB)
        check("default to resume",panels.nav.key=="continue")
        await tap(KEY_DOWN)
        check("down from resume",panels.nav.key=="map")
        await tap(KEY_UP)
        check("up to resume",panels.nav.key=="continue")
        await tap(KEY_TAB,true)
        check("reverse wrap",panels.nav.key=="quit")
        await tap(KEY_TAB)
        check("forward wrap",panels.nav.key=="continue")
        await cycle_to("options")
        await tap(KEY_ENTER)
        await get_tree().process_frame
        check("settings",page=="options" and not panels.nav.key)
        await tap(KEY_TAB)
        check("return to selected tab",panels.nav.key=="option:"+panels.option_tab)
        if panels.option_tab=="Game":
            await tap(KEY_RIGHT)
            await tap(KEY_RIGHT)
        await tap(KEY_SPACE)
        await get_tree().process_frame
        check("sound tab",panels.option_tab=="Sound")
        await cycle_to("slider:music")
        var level=Wild.settings.music
        await tap(KEY_RIGHT)
        check("adjust music",is_equal_approx(Wild.settings.music,level+.05))
        await tap(KEY_LEFT)
        check("restore music",is_equal_approx(Wild.settings.music,level))
        check("music previews on its own channel",cues.slice(-2)==["sample_music","sample_music"])
        await tap(KEY_DOWN)
        check("next slider",panels.nav.key=="slider:ambience")
        for group in ["ambience","effects"]:
            await cycle_to("slider:"+group)
            await tap(KEY_RIGHT)
            await tap(KEY_LEFT)
            check(group+" has a preview",cues.slice(-2)==["sample_"+group,"sample_"+group])
        motion(Vector2(20.,20.))
        check("cursor takes over",not panels.nav.key)
        await tap(KEY_ESCAPE)
        await tap(KEY_ENTER)
        check("resume",page=="")
        await tap(KEY_J)
        await get_tree().process_frame
        await tap(KEY_TAB)
        check("portrait default",panels.nav.key.begins_with("specimen:"))
        await tap(KEY_LEFT)
        check("nearby portrait",panels.nav.key.begins_with("specimen:"))
        var who=panels.nav.key.get_slice(":",1)
        await tap(KEY_ENTER)
        check("choose animal",panels.species==who)
        await tap(KEY_L)
        await get_tree().process_frame
        await tap(KEY_TAB)
        check("mission default",panels.nav.key=="track:0")
        await tap(KEY_DOWN)
        check("next milestone",panels.nav.key=="track:1")
        await tap(KEY_ENTER)
        check("tide marker",page=="map" and w.guide.site=="tide" and panels.selected_point.get("id")=="tide")
        await tap(KEY_ESCAPE)
        recover_view()
        w.track_goal(-1)
        await tap(KEY_K)
        await get_tree().process_frame
        await tap(KEY_TAB)
        check("instinct default",panels.nav.key=="choice:trail")
        await tap(KEY_RIGHT)
        await tap(KEY_ENTER)
        check("instinct browse",panels.inspect_ability=="fruit")
        await cycle_to("learn")
        await tap(KEY_ESCAPE)
        check("browse never commits",not w.instinct("fruit"))
        await tap(KEY_ESCAPE)
        await get_tree().process_frame
        ask("Back home?","Leave the trail.","return")
        await get_tree().process_frame
        await tap(KEY_TAB)
        check("confirm opens on Cancel",panels.nav.key=="close")
        await tap(KEY_RIGHT)
        check("can review destructive option",panels.nav.key=="confirm")
        await tap(KEY_LEFT)
        check("back to safe option",panels.nav.key=="close")
        await tap(KEY_ENTER)
        check("cancelled",page=="pause")
        recover_view()
    w.p=start
    w.refresh_goals()
    w.refresh_stats()
    Wild.settings.merge(before,true)
    Wild.save_settings()
    await shutdown_test()

