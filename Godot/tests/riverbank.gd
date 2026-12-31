extends "res://tests/rest_stops.gd"

# Cover the actual first-game loop, including play pausing at the chart
# and a shop opening from a mapped shortcut. No debug navigation hotkeys.
const FirstKin=preload("res://simulation/founders.gd")
const Field=preload("res://ui/field_hud.gd")
const Workshop=preload("res://simulation/atelier.gd")
const DT=.04

func pace():
    for frame in 620:
        if not w.route or w.duet:break
        w.update(DT)
    w.update(.23)
    tick(DT)

func map_meals():
    if not choosing:offer_founders(1,true)
    choosing.choose("stalker")
    tick(.24)
    key(KEY_ENTER)
    panels.activate("tutorial_skip")
    tick(.285)
    await get_tree().process_frame
    check("start at river",not choosing and not w.started and w.player.pos.distance_to(Wild.Continent.ENTRY)<.02)
    await snap("bank-open")
    var initial=w.marker()
    key(KEY_L)
    await get_tree().process_frame
    check("journey at birth",page=="goals" and live("track:0"))
    await button("track:0")
    check("selected first plant",page=="map" and panels.selected_point.get("id")==initial.id)
    for turn in 2:
        if turn==1:
            key(KEY_M)
            await get_tree().process_frame
            check("no dead fruit stays selected",page=="map" and not panels.selected_point and not w.waypoint and not panels.route)
            check("current fruit",panels.glance.get("id")==w.marker().get("id") and panels.glance.get("id")!=initial.id)
        await button("travel")
        check("static route",not page and w.route and not w.destination)
        tick(.093)
        await get_tree().process_frame
        check("stop walking visible",hud.tips.has("cancel"))
        pace()
        check("arrived at fruit",not w.route and w.near.get("tag")=="food")
        key(KEY_E)
        tick(.26)
        check("ate fruit "+str(turn),w.p.eaten==turn+1)
        w.update(.33)
    key(KEY_M)
    await get_tree().process_frame
    check("map now follows live animal",panels.glance.has("actor_id") and panels.glance.get("actor_id")==w.marker().get("actor_id"))
    await snap("bank-next")
    key(KEY_ESCAPE)
    tick(.16)
    if not w.p.met:
        key(KEY_Y)
        for f in 97:
            w.update(DT)
            if w.contact_call.speaker:break
        check("heard a nearby voice",w.contact_call.speaker!="")
    key(KEY_2)
    pace()
    check("first greeting",w.duet and w.p.stage==1)
    for i in 520:
        if not w.duet:break
        if w.duet.phase=="echo":w.answer(w.duet.notes[w.duet.reply])
        w.update(DT)
    tick(.16)
    check("builder goal",not w.duet and w.guide.get("kind")=="adapt")
    hud.headlines.clear()
    hud.messages.clear()
    tick(.21)
    await snap("bank-adapt")
    key(KEY_V)
    await get_tree().process_frame
    await get_tree().process_frame
    check("parts opens at Shop",is_instance_valid(edit) and edit.page=="Details" and edit.part_page=="Shop")
    if not edit:return
    await snap("bank-shop")
    edit.act("category:Sense")
    for i in 3:await get_tree().process_frame
    edit.bar.ensure_control_visible(find_ui("detail:eyes"))
    for i in 3:await get_tree().process_frame
    var dna=w.player.dna
    await press_ui("detail:eyes")
    check("single click equips a part",edit.w.price==4 and not edit.w.ornaments.is_empty())
    edit.act("apply")
    await get_tree().process_frame
    check("one purchase completes the chapter",not edit and w.p.stage==2 and w.fitted("eyes") and w.player.dna==dna-4+int(Wild.book.chapters[1].reward))
    tick(.15)

func routes():
    var first=w.sites.grove.pos
    var next=w.ranges.dens.den0.pos
    for choice in ["mark","keyboard","pad","manual"]:
        w.chart_point({"pos":first,"title":"Echo Bloom","color":w.GOLD,"icon":"bloom"},true)
        check("walk started "+choice,w.route and not w.destination)
        match choice:
            "mark":
                w.mark_location(next,"Rushbank","nest")
                check("new marker",w.waypoint.pos.is_equal_approx(next))
            "keyboard":key(KEY_ESCAPE)
            "pad":controller.press(self,JOY_BUTTON_B)
            "manual":w.update(.04,Vector2.RIGHT)
        check("stop old route "+choice,not w.route and not w.destination and not page)
    w.waypoint={}

func paths():
    w.p.stage=2
    w.p.level=3
    w.p.seen=Wild.book.species.slice(0,5)
    w.p.tracked_goal=-1
    w.refresh_goals()
    w.refresh_stats()
    tick(.042)
    hud.headlines.clear()
    hud.messages.clear()
    hud.tick(.42)
    check("three path choice pending",Field.choosing_path(w))
    await snap("bank-choose")
    var mode=Wild.settings.hud
    Wild.settings.hud="Full"
    tick(.042)
    await snap("bank-choice-full")
    Wild.settings.hud=mode
    tick(.042)
    check("can pick a different path",w.track_goal(2) and not Field.choosing_path(w) and w.guide.kind=="events")
    var bench=Workshop.new(w.player,3)
    bench.add("maw",false)
    bench.equip("tail","lantern")
    bench.draft.technique="pounce"
    w.player.dna=130
    check("two techniques available",w.evolve(bench.draft,w.player.name) and w.special.active=="pounce" and w.special.choices.has("dance"))
    w.p.practiced=[]
    for id in w.special.choices:
        if id!="dance":w.p.practiced.append(id)
    if w.p.practiced.size()>1:
        w.special.choices={"pounce":"part_maw","dance":"lantern"}
        w.p.practiced=["pounce"]
    w.refresh_goals()
    check("follow practice",w.track_goal(3))
    hud.tick(.21)
    for controller_mode in [false,true]:
        hud.pad=controller_mode
        var prompt=Field.practice_cue(hud)
        check("actual switch prompt "+str(controller_mode),prompt.contains("Entice") and prompt.begins_with("Right" if controller_mode else "Z"))
    hud.pad=false
    await snap("bank-switch")
    key(KEY_Z)
    hud.tick(.042)
    check("use the active move",Field.practice_cue(hud).contains("Entice") and Field.practice_cue(hud).ends_with("X") and w.special.active=="dance")

func fresh(id="stalker"):
    var sim=World.new()
    check("new founder "+id,FirstKin.hatch(sim,id,FirstKin.design(id),id))
    sim.settle(Wild.Continent.ENTRY)
    sim.camera_yaw=-2.967
    sim.player.yaw=-.476
    sim.events.clear()
    sim.started=true
    return sim

func reach():
    var long_bill=fresh("dust")
    var first=long_bill.find_meal()
    long_bill.chart_point(long_bill.marker(),false)
    long_bill.interact(first)
    for i in 105:
        long_bill.update(DT)
        if long_bill.p.eaten:break
    check("long bill can reach a distant fruit",long_bill.p.eaten==1 and long_bill.player.pos.distance_to(first.pos)>2.52)
    check("eaten fruit drops its pin",not long_bill.waypoint and long_bill.marker().get("id")!=first.id)
    var den=long_bill.ranges.dens.den0
    long_bill.settle(den.pos+Vector2.DOWN*3.04)
    long_bill.mark_location(den.pos,den.title,"nest")
    long_bill.interact(den)
    check("nest visit from rim",not long_bill.waypoint and den.id in long_bill.p.visits)
    var other=long_bill.find_meal()
    if not other:other=long_bill.closest_food(80.,"sunfruit")
    long_bill.chart_point(long_bill.Locations.nearby(long_bill,"meet"),false)
    var id=long_bill.waypoint.get("actor_id")
    long_bill.waypoint.pos=other.pos
    long_bill.consume(other)
    check("another animal keeps its pin",id and long_bill.waypoint.get("actor_id")==id)
    for step in [1./24.,1./60.,1./120.]:
        var sim=fresh()
        var item=sim.find_meal()
        var axis=sim.player.pos.direction_to(item.pos)
        sim.update(step,axis)
        sim.interact(item)
        for i in ceili(.108/step):sim.update(step,axis)
        sim.update(1.2)
        check("moving feed at "+str(roundi(1./step)),sim.p.eaten==1 and not sim.destination)
        sim=fresh()
        item=sim.find_meal()
        axis=sim.player.pos.direction_to(item.pos)
        sim.update(step,axis)
        sim.interact(item)
        sim.update(step,axis.orthogonal())
        check("intentional turn cancels at "+str(roundi(1./step)),not sim.route and not sim.destination and not sim.p.eaten)
        sim=fresh()
        item=sim.find_meal()
        axis=sim.player.pos.direction_to(item.pos)
        sim.update(step,axis)
        sim.interact(item)
        sim.update(.22,axis)
        check("continuous steering wins",not sim.route and not sim.destination)

func flight():
    await entered_world
    manual_mode=true
    if not visual:reach()
    await map_meals()
    if not edit and not page:
        routes()
        await paths()
    await shutdown_test()

