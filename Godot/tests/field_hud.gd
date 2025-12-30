extends "res://tests/pilot.gd"
# Test through the same GUI events, scale conversion and page stack as the game.
const Display=preload("res://ui/field_hud.gd")

func rect_for(id:String)->Rect2:
    for row in hud.hits:
        if row[0]==id:return row[1]
    return Rect2()

func usable(id:String)->bool:
    var rect=rect_for(id)
    return rect.has_area() and Rect2(Vector2.ZERO,hud.dims).encloses(rect) and hud.key_at(rect.get_center()*hud.unit)==id

func look(where:String):
    hud.tick(.21)
    await snap("field-"+where)

func compass_checks():
    var cardinal=["N","NE","E","SE","S","SW","W","NW"]
    for i in cardinal.size():
        var yaw=wrapf(-i*PI*.25,-PI,PI)
        var ahead=-Wild.dir(yaw)
        var ix=roundi(Display.bearing(yaw)*4./PI)%8
        var exact=absf(Display.direction(yaw,ahead))<.00001
        var right=is_equal_approx(Display.direction(yaw,ahead.rotated(PI*.5)),PI*.5)
        check("bearing "+cardinal[i],Display.TAPE[ix]==cardinal[i] and exact and right)
    check("north along -Z",is_zero_approx(Display.direction(.0,Vector2.UP)))
    check("west target at north faces left",Display.direction(.0,Vector2.LEFT)<.0)
    check("no direction on arrival",is_zero_approx(Display.direction(.61,Vector2.ZERO)))

func preferences(mode:String):
    hit_key(hud,"pause")
    await get_tree().process_frame
    check("pause from menu",page=="pause" and not hud.visible)
    hit_key(panels,"options")
    await get_tree().process_frame
    hit_key(panels,"option:Display")
    await get_tree().process_frame
    check("display preferences",page=="options" and panels.option_tab=="Display")
    hit_key(panels,"choose:hud:"+mode)
    check("switch to "+mode,Wild.settings.hud==mode)
    key(KEY_ESCAPE)
    key(KEY_ESCAPE)
    tick(.12)
    await look(mode)
    check("playing in "+mode,not modal and hud.visible)

func flight():
    await entered_world
    manual_mode=true
    tick(.06)
    await look("start")
    compass_checks()
    key(KEY_Y)
    check("outbound call",w.contact_call.target!="" and w.b.has("vocal"))
    for j in 57:
        tick(.06)
        if w.contact_call.speaker:break
    check("returning voice",w.contact_call.speaker!="" and w.contact_call.until>w.clock)
    tick(.39)
    await look("answer")
    w.contact_call.clear()
    check("call has no target lock",w.selected.is_empty())
    check("starts in Field",Wild.settings.hud=="Field" and hud.visible)
    check("portrait deferred",not hud.portrait.subject)
    for id in ["map","goals","help","evolve","pause","journal","sound","vital0","vital2","bite","sing","dash","sense"]:
        check("clickable "+id,usable(id))
    for id in ["map","goals","help","vital0","journal"]:
        hit_key(hud,id)
        check("open "+id,not hud.visible and page==("pouch" if id=="vital0" else id))
        key(KEY_ESCAPE)
        tick(.12)
        await get_tree().process_frame
        check("resume after "+id,hud.visible and not modal)
    key(KEY_TAB)
    check("Tab hides all",not hud.visible)
    key(KEY_TAB)
    key(KEY_P)
    check("photo hides all",page=="photo" and not hud.visible)
    key(KEY_ESCAPE)
    tick(.11)
    await get_tree().process_frame
    check("exit photo",hud.visible and not view.cam.photo)
    await preferences("Full")
    for id in ["studio","vital1","pouch","map","sound","evolve","goals","bite"]:
        check("full control "+id,usable(id))
    check("portrait now available",is_instance_valid(hud.portrait.subject))
    await preferences("Field")
    check("large panel removed",not rect_for("studio").has_area())
    w.player.food=14.
    w.player.stamina=21.
    w.player.health=w.health_max*.24
    w.player.dna+=6
    w.special.choices={"spit":"part_bladder","rise":"wings"}
    w.special.active="spit"
    w.p.level=4
    w.p.instincts=["fleet","pack","gust","",""]
    w.cooldown.technique=2.1
    hud.event({"event":"banner","label":"Sunlit shore","detail":"Habitat discovered","icon":"leaf"})
    hud.event({"event":"toast","label":"Sunfruit collected","icon":"fruit","color":Color.WHITE})
    for size in [.80,1.,1.25]:
        Wild.settings.ui_scale=size
        await look("busy-"+str(size))
        for id in ["vital1","vital2","call","technique","cycle","evolve","sense","help"]:
            check("field at "+str(size)+" "+id,usable(id))
        check("food and DNA feedback",hud.field.nutrition>.8 and hud.field.rewards>.0)
        check("non-overlap",not rect_for("cycle").intersects(rect_for("help")) and not rect_for("technique").intersects(rect_for("cycle")))
    Wild.settings.reduce_motion=true
    hud.event({"event":"morph"})
    w.scanned=.0
    w.player.food=65.
    hud.hover=""
    hud.tick(.20)
    hud.tick(5.)
    check("instant quiet mode",is_zero_approx(hud.field.nutrition) and hud.messages.is_empty() and hud.headlines.is_empty())
    check("hidden portrait rebuild deferred",hud.portrait_dirty)
    await guardian_signals()
    await field_signals()
    print("Field display ",checks," checks, ",errors," failures")
    quit_safely(true)


func guardian_signals():
    w.p.stage=3
    w.p.level=4
    w.settle(w.sites.ember.pos+Vector2(.35,1.52))
    for mode in ["Story","Normal"]:
        Wild.settings.difficulty=mode
        if not w.begin_trial("ember"):check("begin "+mode,false);return
        hud.headlines.clear()
        hud.event({"event":"banner","label":"Sunlit shore","detail":"Habitat discovered","icon":"leaf"})
        for style in ["Field","Full"]:
            Wild.settings.hud=style
            hud.tick(4.)
            await look("guardian-"+mode+"-"+style)
            check("cue has priority "+mode+" "+style,hud.guarding() and hud.headlines.size()==1 and hud.headlines[0].age==.0)
            check("protect central lane "+style,not hud.free_label(Vector2(hud.dims.x*.5,166.),55.))
        w.stop_trial(false)
        hud.tick(.42)
        check("headline resumes "+mode,not hud.guarding() and hud.headlines and hud.headlines[0].age>.0)
    for id in Wild.book.trials:
        var reward=w.bloom_label(Wild.book.trials[id])
        check("reward fits "+id,hud.width(reward,17)<458.)

func field_signals():
    var a=w.ranges.rares.sentinel
    w.awake=[a]
    w.battle=3.
    a.pos=w.player.pos+Vector2.UP*5.
    a.yaw=.0
    a.mode="roar"
    a.timer=1.047
    a.aggro=5.
    a.prey="player"
    hud.headlines.clear()
    var start=introduction(a)
    check("giant discovery carries its source",not start.is_empty())
    if start.is_empty():return
    hud.event(start)
    for style in ["Field","Full"]:
        Wild.settings.hud=style
        a.mode="roar"
        w.shocks=[]
        await look("warning-"+style)
        check("wait for the ring "+style,hud.danger=="Watch for the ring" and hud.headlines[0].age==.0)
        a.mode="rest"
        w.shocks=[{"kind":a.kind,"pos":a.pos,"radius":2.,"hit":false,"max":13.1}]
        await look("urgent-"+style)
        check("jump beats headline "+style,hud.danger=="Jump now [Space]" and not hud.headlines[0].age)
        w.shocks[0].hit=true
        hud.tick(.13)
        check("no repeat jump "+style,not hud.danger and hud.quiet_banner())
    w.battle=.0
    hud.tick(.3)
    check("resume giant discovery",not hud.quiet_banner() and hud.headlines[0].age>0.)
    hud.event({"event":"banner","label":"Mossback   ·   Defeated","detail":"Branch antler","icon":"trophy"})
    a.mode="dead"
    hud.tick(.1)
    check("reward replaces stale introduction",hud.headlines.size()==1 and hud.headlines[0].icon=="trophy")
    a.mode="idle"
    a.tame=15.
    hud.event(start)
    hud.tick(.1)
    check("no second request for fruit",hud.headlines.size()==1)
    a.tame=.0
    a.pos=w.player.pos+Vector2.UP*67.
    hud.event(start)
    hud.tick(.1)
    check("no distant warning",hud.headlines.size()==1)
    a.pos=w.player.pos+Vector2.UP*5.
    w.p.friendships.append(a.kind)
    hud.event(start)
    hud.tick(.1)
    check("no warning for an old friend",hud.headlines.size()==1)
    check("no new alert for a friend",introduction(a).is_empty())
    var rogue=w.ranges.rares.drifter
    rogue.pos=w.player.pos+Vector2.RIGHT*8.
    var crown=w.form.crown
    w.form.crown="antlers"
    check("lyre antlers replace the gift",introduction(rogue).get("detail","").begins_with("Sing"))
    w.form.crown=crown

func introduction(a:Dictionary)->Dictionary:
    w.events.clear()
    w.ranges.revealed.erase(a.kind)
    w.ranges.pulse=.0
    w.ranges.update(w,.02)
    for e in w.events:
        if e.event=="banner" and e.get("wanderer")==a.kind:return e
    return {}
