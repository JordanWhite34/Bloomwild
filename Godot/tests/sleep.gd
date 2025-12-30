extends "res://tests/gamepad.gd"

func blocks(label:String):
    var clock=w.clock
    var time=w.p.travelTime
    var vigor=w.player.stamina
    check(label,w.Shelters.rest_reason(w) and not w.Shelters.rest_until(w,"night")
        and clock==w.clock and time==w.p.travelTime and vigor==w.player.stamina)

func protects_encounters():
    var away=w.nest.pos+Vector2.UP*12.
    w.settle(away)
    blocks("no roadside camping")
    w.settle(w.ranges.dens.den0.pos)
    blocks("a wild nest needs a shelter")
    w.settle(w.nest.pos)
    for state in [[w,"battle",.1],[w,"down",true],[w.epic,"present",true],[w,"duet",{"note":1}],
        [w,"trial",{"site":"tide"}],[w.tailwind,"active",true],[w,"shocks",[1]],
        [w.nacre,"active",{"id":0}],[w.nacre,"collecting",.5],[w.coldlight,"guest",{"id":1}],
        [w.orders,"runner",{"id":1}],[w.special,"action","pounce"],[w.special,"projectile",{"age":1}],
        [w.special,"partner",{"id":1}],[w.b,"swim",true],[w.b,"glide",true],[w.b,"jump",.22],
        [w.b,"vy",1.],[w.b,"dash",.1],[w.b,"bite",.1],[w.b,"bite_queue",.03],[w.b,"stun",.1],
        [w.b,"hurt",.2],[w.player,"health",.0],[w,"preview_scale",1.]]:
        var old=state[0][state[1]]
        state[0][state[1]]=state[2]
        blocks(state[1]+" in progress")
        state[0][state[1]]=old
    for kind in w.Ranges.INCIDENTS:
        w.ranges.job={"id":"den0","type":kind,"time":26.}
        blocks("active request "+kind)
        check("job stays live",w.ranges.job.type==kind and w.ranges.job.time==26.)
    w.ranges.job={}
    var enemy=w.closest_beast(85.,"wild")
    var was=enemy.pos
    enemy.pos=w.nest.pos+Vector2.LEFT*10.
    enemy.aggro=2.
    blocks("nearby threat")
    enemy.aggro=.0
    enemy.prey="player"
    blocks("targeted by a predator")
    enemy.prey=""
    enemy.pos=was
    w.approach(enemy.pos,enemy,"track")
    blocks("following an animal")
    check("tracking intact",w.command=="track")
    w.cancel_route()
    check("ready again",not w.Shelters.rest_reason(w))

func protects_gifts():
    var s=w.Shelters
    w.p.nursery=2
    w.p.gatherDay=w.days
    w.player.fruits=3
    w.day=.998
    w.ranges.status_days["den0"]=w.days
    w.ranges.available_jobs.erase("den0")
    var day=w.days
    var time=w.p.travelTime
    var xp=w.player.dna
    check("midnight",s.rest_until(w,"dawn") and w.days==day+1 and w.p.travelTime>time and w.ranges.season==day)
    check("tomorrow's local request",w.ranges.available_jobs.has("den0"))
    for i in 3:
        check("night",s.rest_until(w,"night") and w.night and w.coldlight.dark(w.day))
        check("morning",s.rest_until(w,"dawn") and not w.night and not w.coldlight.dark(w.day))
        w.rest()
        check("sleep cannot farm fruit or DNA",not w.gift_ready and w.p.gatherDay==w.days and w.player.fruits==3 and w.player.dna==xp)
    w.day=.99999
    w.update(.035)
    check("playing through midnight restores gift",w.gift_ready)
    check("unclaimed fruit waits",s.rest_until(w,"night") and s.rest_until(w,"dawn") and w.gift_ready)
    w.rest()
    check("one gift only",w.player.fruits==4 and not w.gift_ready)
    w.events.clear()

func flight():
    await entered_world
    manual_mode=true
    var s=w.Shelters
    var dawn="sleep:dawn"
    var night="sleep:night"
    var start=w.player.pos
    var morning=w.day
    var dna=w.player.dna
    var time=w.p.elapsed
    var walked=w.p.distance
    var clock=w.clock
    await photo("morning")
    check("hatch clearing",s.rest_site(w)==s.HOME and not s.nearby(w))
    hit_key(hud,"rest_time")
    await photo("choices")
    check("clock at the start",page=="rest" and live(dawn) and live(night))
    key(KEY_ESCAPE)
    check("leaving is free",not page and w.day==morning and w.p.travelTime==.0 and not w.started)
    var old_hud=Wild.settings.hud
    for mode in ["Full","Field"]:
        Wild.settings.hud=mode
        hud.tick(.0)
        await photo(mode)
        hit_key(hud,"rest_time")
        await photo(mode+"-open")
        check(mode+" clock",page=="rest")
        key(KEY_ESCAPE)
    Wild.settings.hud=old_hud
    key(KEY_M)
    await photo("clock")
    check("clock and action",live("rest_time") and live("rest_time:clock"))
    await button("rest_time:clock")
    await photo("sunrise-or-night")
    var sun=s.wake_time(w,"dawn")
    var moon=s.wake_time(w,"night")
    check("exact previews",sun.time==370 and moon.time==1140 and sun.day==2 and moon.day==1)
    w.battle=2.
    dispatch("sleep","night")
    check("recheck danger on click",page=="rest" and w.day==morning)
    w.battle=.0
    dispatch("sleep",null)
    dispatch("sleep","invalid")
    check("no invalid target",page=="rest" and w.day==morning)
    key(KEY_ESCAPE)
    await photo("back")
    check("back to map",page=="map" and live("rest_time"))
    key(KEY_N)
    await photo("open")
    key(KEY_RIGHT)
    check("right selects nightfall",panels.nav.key==night)
    key(KEY_LEFT)
    check("left selects sunrise",panels.nav.key==dawn)
    key(KEY_ESCAPE)
    key(KEY_ESCAPE)
    key(KEY_N)
    await photo("keyboard-open")
    check("shortcut in play",page=="rest" and live(night))
    w.player.stamina=7.
    w.b.exhausted=1.
    w.player.health-=15.
    var health=w.player.health
    var food=w.player.food
    w.mark_location(Vector2(-18.,43.))
    var pin=w.waypoint.pos
    key(KEY_RIGHT)
    key(KEY_ENTER)
    await photo("keyboard-wake")
    check("nightfall",page=="" and w.started and w.days==1 and hud.clock_label(w.day*1440.,true)=="19:00" and w.night and w.coldlight.dark(w.day))
    check("world time",is_equal_approx(w.p.travelTime,(1140./1440.-morning)*s.DAY_LENGTH) and is_equal_approx(w.clock-clock,w.p.travelTime))
    check("no progress",w.p.elapsed==time and w.player.dna==dna and w.p.distance==walked and w.player.pos==start)
    check("only stamina",w.player.stamina==100. and w.b.exhausted==.0 and health==w.player.health and food==w.player.food)
    check("no travel",w.waypoint.pos==pin and not w.route and w.b.immunity==.0 and w.b.safe==.0)
    var evening=w.day
    dispatch("sleep","dawn")
    check("stale input",w.day==evening and w.days==1 and not s.rest_until(w,"night"))
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.94)
    await press_btn(JOY_BUTTON_DPAD_UP)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    await photo("pad-map")
    check("map by controller",page=="map" and panels.pad)
    await press_btn(JOY_BUTTON_RIGHT_STICK)
    await photo("pad-choices")
    check("one available wake time",page=="rest" and live(dawn) and not live(night))
    await press_btn(JOY_BUTTON_DPAD_RIGHT)
    check("disabled choice never selects another",not panels.nav.key)
    await press_btn(JOY_BUTTON_DPAD_LEFT)
    check("choose dawn",panels.nav.key==dawn)
    await press_btn(JOY_BUTTON_A)
    check("sunrise",page=="" and w.days==2 and hud.clock_label(w.day*1440.,true)=="06:10" and not w.night)
    var resume=Archive.resume(1)
    check("time and pin saved",resume and resume.days==2 and hud.clock_label(resume.day*1440.,true)=="06:10" and resume.waypoint.pos==pin and resume.player.stamina==100.)
    check("same minute on reload",resume and not s.rest_until(resume,"dawn"))
    protects_encounters()
    w.b.rest=.0
    w.p.level=2
    w.p.stage=1
    w.player.fruits=3
    w.player.dna=100
    w.refresh_stats()
    w.refresh_goals()
    w.interact(w.nest)
    tick(.01)
    await photo("nursery")
    check("quick healing unchanged",w.player.health==w.health_max and live("rest_time") and page=="home")
    await button("rest_time")
    key(KEY_ESCAPE)
    await photo("home-again")
    check("return to nursery",page=="home" and live("hatch:1"))
    key(KEY_ESCAPE)
    w.b.rest=.0
    var den=w.ranges.dens.den0
    w.settle(den.pos)
    w.interact(den)
    tick(.01)
    await photo("unbuilt")
    check("no rest before construction",page=="den" and not live("rest_time"))
    await button("feed")
    await button("shelter")
    await photo("build")
    await button("confirm")
    await photo("linked")
    check("two actions at a shelter",live("rest_time") and live("shelter_map"))
    await button("shelter_map")
    await photo("network")
    await button("rest_time")
    await press_btn(JOY_BUTTON_B)
    await photo("network-back")
    check("retain shelter list",page=="map" and panels.shelter_index and live("shelter_at:den0"))
    key(KEY_ESCAPE)
    await photo("den-back")
    check("retain shelter",page=="den" and panels.selected_den=="den0")
    await button("rest_time")
    await photo("from-shelter")
    await button(night)
    check("shelter rest",not page and w.player.pos==den.pos and w.night)
    var shelter_save=Archive.resume(1)
    check("shelter sleep saved",shelter_save and shelter_save.night and s.rest_site(shelter_save)=="den0")
    w.settle(w.nest.pos+Vector2.UP*13.)
    key(KEY_N)
    check("shortcut outside shelter",not page)
    key(KEY_M)
    await photo("while-away")
    check("no sleep over map when away",not live("rest_time") and not live("rest_time:clock"))
    key(KEY_ESCAPE)
    w.settle(w.nest.pos)
    protects_gifts()
    await shutdown_test()
