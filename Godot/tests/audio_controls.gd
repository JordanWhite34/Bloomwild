extends "res://tests/gamepad.gd"
## Drive the visible controls via the same joypad paths as a player.
## Restore gain, last focus and music state on exit.
const LANES={"music":["Orchestra"],"effects":["Effects","Habitat"],"ambience":["Chorus"]}
const ALL=["Orchestra","Effects","Habitat","Chorus"]

func move_to(target:String):
    for i in 24:
        if panels.nav.key==target:return true
        await press_btn(JOY_BUTTON_RIGHT_SHOULDER)
    check("reachable "+target+" from "+panels.nav.key,false)
    return false

func soundcheck(id:String):
    var index=AudioServer.get_bus_index(id)
    return not AudioServer.is_bus_mute(index)

func boost(k:String):
    if not await move_to("slider:"+k):return
    var old=Wild.settings[k]
    var signum=-1. if old>.8 else 1.
    var toward=JOY_BUTTON_DPAD_LEFT if signum<.0 else JOY_BUTTON_DPAD_RIGHT
    var away=JOY_BUTTON_DPAD_RIGHT if signum<.0 else JOY_BUTTON_DPAD_LEFT
    clocks(.972)
    await press_btn(toward)
    var wanted=snappedf(old+signum*.05,.01)
    check("D-pad "+k+" moved",is_equal_approx(Wild.settings[k],wanted))
    for bus in LANES[k]:
        var level=AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
        check(k+" bus "+bus,absf(db_to_linear(level)-wanted)<.0004 and soundcheck(bus))
    var p=audio_mix.motion.preview
    check(k+" preview",p.get("id")=="sample_"+k and p.voice.bus==LANES[k][0])
    var serial=p.get("sequence",-1)
    clocks(.09)
    await press_btn(toward)
    check("no layered samples "+k,audio_mix.motion.preview.get("sequence",-2)==serial)
    await press_btn(away)
    await press_btn(away)
    check("restore "+k,is_equal_approx(Wild.settings[k],old))

func flight():
    await entered_world
    manual_mode=true
    if choosing:
        await press_btn(JOY_BUTTON_A)
        await get_tree().process_frame
    for i in 4:clocks()
    var saved=Wild.settings.duplicate(true)
    Wild.settings.sound=true
    # Set the ambience slider one D-pad stop above silence.
    Wild.settings.music=.57
    Wild.settings.effects=.46
    Wild.settings.ambience=.05
    audio_mix.apply_settings()
    await press_btn(JOY_BUTTON_START)
    await get_tree().process_frame
    check("controller pause",controller.live and page=="pause")
    if await move_to("options"):await press_btn(JOY_BUTTON_A)
    await get_tree().process_frame
    check("options",page=="options")
    if await move_to("option:Sound"):await press_btn(JOY_BUTTON_A)
    await get_tree().process_frame
    check("sound settings",page=="options" and panels.option_tab=="Sound" and live("flip:sound"))
    if page=="options" and panels.option_tab=="Sound":
        for k in LANES:await boost(k)
        if await move_to("slider:ambience"):
            clocks(.18)
            await press_btn(JOY_BUTTON_DPAD_LEFT)
            check("zero ambience",not soundcheck("Chorus") and audio_mix.motion.preview.is_empty())
            check("other channels remain",soundcheck("Orchestra") and soundcheck("Effects") and soundcheck("Habitat"))
            clocks(.19)
            await press_btn(JOY_BUTTON_DPAD_RIGHT)
            check("raise from zero",soundcheck("Chorus") and audio_mix.motion.preview.get("id")=="sample_ambience")
        if await move_to("flip:sound"):await press_btn(JOY_BUTTON_A)
        for bus in ALL:check("mute "+bus,not soundcheck(bus))
        if await move_to("slider:music"):
            clocks(.63)
            await press_btn(JOY_BUTTON_DPAD_RIGHT)
            check("silent settings change",is_equal_approx(Wild.settings.music,.62) and audio_mix.motion.preview.is_empty())
            await press_btn(JOY_BUTTON_DPAD_LEFT)
        if await move_to("album"):await press_btn(JOY_BUTTON_A)
        await get_tree().process_frame
        check("muted player",page=="album" and audio_mix.player_mode and not soundcheck("Orchestra"))
        await press_btn(JOY_BUTTON_B)
        await get_tree().process_frame
        check("close player",page=="options" and not audio_mix.player_mode)
        if await move_to("flip:sound"):await press_btn(JOY_BUTTON_A)
        for bus in ALL:check("restore "+bus,soundcheck(bus))
    for i in 3:
        if not page:break
        await press_btn(JOY_BUTTON_B)
        await get_tree().process_frame
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.88)
    await press_btn(JOY_BUTTON_BACK)
    await get_tree().process_frame
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    clocks()
    check("enter workshop",is_instance_valid(edit) and audio_mix.main_track=="forge")
    if edit:
        for i in 32:clocks(.064)
        await press_btn(JOY_BUTTON_DPAD_RIGHT)
        check("details",edit and edit.page=="Details")
        var gain=AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Orchestra"))
        check("studio music level",absf(db_to_linear(gain)-.57)<.001)
        await press_btn(JOY_BUTTON_B)
        await get_tree().process_frame
        clocks()
        check("music returns",not is_instance_valid(edit) and not audio_mix.passages.studio)
    Wild.settings=saved
    Wild.save_settings()
    audio_mix.apply_settings()
    await shutdown_test()
