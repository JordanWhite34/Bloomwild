extends "res://tests/pilot.gd"

# Use the same input events, player camera, world and save representation
# as the game. No file slots are touched.
const DT=1./30.

func replay(game):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(game))))

func rectangle(key_name:String)->Rect2:
    for row in hud.hits:
        if row[0]==key_name:return row[1]
    return Rect2()

# Canvas positions use logical units. Captures use physical pixels, even
# when the game is running in a smaller window or on a Retina display.
func pixel_ratio(image:Image)->Vector2:
    return Vector2(image.get_size())/get_viewport().get_visible_rect().size

func pack_frame(tag:String,cmd:String):
    handle_events()
    view.move(DT,true)
    hud.tick(DT)
    await snap("pack-"+tag)
    var button=rectangle("pack")
    check(tag+" order",cmd==w.orders.option(w))
    if not cmd:
        check(tag+" hidden",not button.has_area())
        return
    check(tag+" visible",button.has_area() and Rect2(Vector2.ZERO,hud.dims).encloses(button))
    check(tag+" hit",hud.key_at(button.get_center()*hud.unit)=="pack")
    for a in w.party:
        check(tag+" clear of "+a.kind,not button.intersects(rectangle("pack-"+a.kind)))
    check(tag+" clear of goals",not button.intersects(rectangle("goals")))
    if not visual:return
    var image=get_viewport().get_texture().get_image()
    var ink=0
    var dark=0
    var unit=pixel_ratio(image)*hud.unit
    for x in range(ceili(button.position.x*unit.x),floori(button.end.x*unit.x)):
        for y in range(ceili(button.position.y*unit.y),floori(button.end.y*unit.y)):
            var pixel=image.get_pixel(x,y).get_luminance()
            if pixel>.52:ink+=1
            if pixel<.28:dark+=1
    check(tag+" drew a readable command",ink>32 and dark>393)

func gift():
    await pack_frame("solo","")
    var guide="puffle"
    w.p.seen=[guide]
    w.p.friendships=[guide]
    w.player.food=35.
    key(KEY_J)
    await get_tree().process_frame
    check("J opens field guide",page=="journal" and panels.species==guide)
    hit_key(panels,"recruit")
    check("guide recruits",w.has(guide))
    key(KEY_ESCAPE)
    await pack_frame("ready","fetch")
    if not w.party:return
    hit_key(hud,"pack-"+guide)
    check("portrait still opens guide",page=="journal" and panels.species==guide)
    key(KEY_G)
    check("G stays in the guide",page=="journal" and not w.orders.runner)
    key(KEY_ESCAPE)
    await get_tree().process_frame
    key(KEY_G)
    check("G sends a forager",not w.orders.runner.is_empty())
    if not w.orders.runner:return
    var original=w.orders.plant
    w.update(.13)
    await pack_frame("sent","recall")
    hit_key(hud,"pack")
    check("click calls it back",not w.orders.runner and w.live(original) and not w.p.eaten)
    hit_key(hud,"pack")
    check("click sends a forager",not w.orders.runner.is_empty())
    if not w.orders.runner:return
    var bush=w.orders.plant
    var a=w.orders.runner
    var dna=w.player.dna
    var saved=replay(w)
    check("restore selected plant",saved.orders.plant.get("id")==bush.id and not saved.orders.picked)
    for i in 245:
        if w.orders.picked:break
        w.update(DT)
    check("plucked real sunfruit",w.orders.picked and not w.live(bush) and not w.p.eaten)
    if not w.orders.picked:return
    await pack_frame("pick","bringing")
    var fruit=view.actors.parcel.fruit
    check("held fruit exists",fruit!=null and fruit.visible)
    if fruit:
        var center=fruit.transform*Vector3(0.,.414,0.)
        check("fruit meets the jaws",center.distance_to(w.orders.target)<.37)
    var after=replay(w)
    check("restore held fruit",after.orders.picked and after.orders.plant.get("id")==bush.id)
    after.update(DT,Vector2.RIGHT*.19)
    for i in 130:after.update(DT)
    check("restore pays once",not after.orders.runner and after.player.fruits==1 and after.p.eaten==1)
    for i in 12:w.update(DT)
    await pack_frame("return","bringing")
    if fruit:
        var held=fruit.transform
        key(KEY_P)
        tick(.1)
        check("suspended for photograph",page=="photo" and fruit.transform.is_equal_approx(held))
        key(KEY_G)
        check("G belongs to the camera in photo mode",page=="photo" and w.orders.picked)
        var beast=view.actors.models[a.id].beast
        var jaw=held*Vector3(0.,.414,0.)
        var body=beast.transform*beast.r.core
        var lens=view.cam
        lens.frame_point=body.lerp(jaw,.37)+Vector3.UP*.189
        lens.photo_yaw=Wild.aim(Wild.pos(jaw-body))-.92
        lens.photo_pitch=.115
        lens.photo_dist=4.32
        panels.photo_mods.photo_fov=37.
        panels.photo_mods.aperture=.32
        key(KEY_TAB)
        update_photo()
        await snap("pack-photo")
        var in_frame=lens.is_position_in_frustum(jaw) and lens.is_position_in_frustum(body)
        check("carrier and gift in frame",not panels.photo_controls and in_frame)
        if visual and in_frame:
            var image=get_viewport().get_texture().get_image()
            var location=lens.unproject_position(jaw)*pixel_ratio(image)
            var pixel=image.get_pixelv(Vector2i(location))
            check("ripe sunfruit visible",pixel.r>.43 and pixel.r>pixel.g*1.18 and pixel.g>pixel.b*1.23)
        key(KEY_ESCAPE)
    for i in 135:
        if not w.orders.runner:break
        w.update(DT)
    await pack_frame("shared","resting")
    check("paid on arrival",w.p.eaten==1 and w.player.fruits==1 and w.player.dna>=dna+3)
    check("Reedhare gift",w.player.food>70. and w.has(guide))
    check("normal regrowth",bush.timer>47.6 and bush.timer<=48.)
    check("no stray prop",not fruit or not fruit.visible)
    w.act("pack")
    check("cooldown holds",not w.orders.runner)
    var again=replay(w)
    check("cooldown survives save",again.orders.option(again)=="resting")
    check("carrier returns",a.mode=="follow" and a.ally)
    hit_key(hud,"pack-"+guide)
    await get_tree().process_frame
    hit_key(panels,"recruit")
    key(KEY_ESCAPE)
    check("voluntary rest",not w.has(guide))
    check("rest closes the trail",not w.orders.formed and not w.orders.trail)
    check("rest keeps the wait",w.orders.ready>w.p.elapsed)

func squad():
    w.p.level=6
    w.p.stage=6
    w.p.finished=true
    w.p.nursery=2
    w.p.blooms=["grove","tide","ember","star"]
    w.p.instincts=["trail","pack","spring","slip","alpha"]
    w.p.friendships=["brist","mippit","puffle"]
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.refresh_stats()
    w.refresh_goals()
    w.player.health=w.health_max
    for k in w.p.friendships:w.call_ally(k)
    w.recall()
    w.events.clear()
    hud.messages.clear()
    hud.headlines.clear()
    hud.numbers.clear()
    w.orders.ready=.0
    for i in 33:w.update(DT)
    await pack_frame("nest","fetch")
    check("three companions",w.party.size()==3)
    var clear=true
    for a in w.party:
        if a.pos.distance_to(w.nest.pos)<3.42:clear=false
    check("clutch is clear",clear)
    var den=w.ranges.dens.den0
    w.approach(den.pos)
    var route=w.route.duplicate()
    key(KEY_G)
    check("fetch keeps click route",w.route==route and not route.is_empty() and not w.orders.runner.is_empty())
    var delivered=w.player.fruits
    var reached=false
    for i in 360:
        w.update(DT)
        if w.route.is_empty():reached=true
        if reached and not w.orders.runner:break
    check("pack delivers en route",w.player.fruits==delivered+1 and reached and w.player.pos.distance_to(den.pos)<.7)
    for i in 51:w.update(DT)
    var near=0
    for a in w.party:
        var d=a.pos.distance_to(den.pos)
        if d>2.72 and d<7.1:near+=1
    check("leave room for the brood",near==3)
    check("begin stray",w.ranges.begin(w,den.id,"stray"))
    await pack_frame("stray","")
    key(KEY_G)
    check("stay out of job",not w.orders.runner)
    w.ranges.finish(w,false,false)
    check("start a raid",w.ranges.begin(w,den.id,"defend"))
    await pack_frame("raid","cover")
    hit_key(hud,"pack")
    check("hold for a peaceful defense",w.orders.shelter)
    w.ranges.finish(w,false,false)
    w.approach(w.sites.tide.pos)
    var together=true
    var ticks=ceili((w.player.pos.distance_to(w.sites.tide.pos)/2.61+24.)/DT)
    for i in ticks:
        if not w.route:break
        var old=w.party.map(func(a):return a.pos)
        w.update(DT,Vector2.ZERO,true)
        for j in w.party.size():
            if old[j].distance_to(w.party[j].pos)>1.6:together=false
    check("sprint to the coast",not w.route and w.player.pos.distance_to(w.sites.tide.pos)<1.)
    check("no warping",together and not w.orders.shelter)
    check("Tide Run",w.begin_trial("tide"))
    await pack_frame("tide","")
    w.stop_trial(false)

func battle_controls():
    w.p.stage=3
    w.p.level=4
    w.p.blooms=["grove"]
    w.p.finished=false
    w.p.instincts=["trail","pack","spring","",""]
    w.refresh_stats()
    w.refresh_goals()
    w.recall()
    while w.party.size()>2:w.join(w.party.back(),true)
    w.settle(w.sites.ember.pos+Vector2(.35,1.52))
    for i in w.party.size():w.orders.regroup(w,w.party[i],i)
    check("start battle",w.begin_trial("ember"))
    for i in 3:w.update(DT)
    hud.messages.clear()
    hud.headlines.clear()
    await pack_frame("battle","cover")
    key(KEY_G)
    check("G whistles a retreat",w.orders.shelter)
    var before=w.trial.target.hp
    for i in 30:w.update(DT)
    check("pack holds fire",w.trial.target.hp==before)
    await pack_frame("fall-back","attack")
    hit_key(hud,"pack")
    check("mouse rejoins fight",not w.orders.shelter)
    for i in 99:
        w.update(DT)
        if w.trial.target.hp<before:break
    check("pack can still attack",w.trial.target.hp<before)
    w.stop_trial(false)
    w.recall()
    check("bring everyone home",w.battle<=0. and not w.orders.shelter and not w.orders.runner)

func prepare(kind:String)->World:
    var game=World.new()
    game.p.friendships=[kind]
    game.p.seen=Wild.book.species.duplicate()
    game.p.zones=Wild.regions.duplicate()
    game.call_ally(kind)
    return game

func saved_state():
    var plain=World.new()
    plain.act("pack")
    check("no pack stays quiet",not plain.started and not plain.orders.runner)
    var game=prepare("puffle")
    game.act("pack")
    var bush=game.orders.plant
    game.interact(bush)
    game.update(.11)
    check("player click takes priority",not game.orders.runner and game.destination.get("id")==bush.id)
    game.cancel_route()
    game.act("pack")
    for i in 211:
        if game.orders.picked:break
        game.update(DT)
    check("ready to swap",game.orders.picked)
    if not game.orders.picked:return
    bush=game.orders.plant
    var cargo=Archive.pack(game)
    game.call_ally("puffle")
    check("resting frees the plant",game.live(bush) and not game.orders.runner and not game.p.eaten)
    var other=Archive.unpack(cargo)
    other.started=true
    other.battle=4.
    other.update(.12)
    check("threat interrupts foraging",not other.orders.runner and not other.p.eaten)
    var wild_find=bush.duplicate()
    wild_find.source="sentinel"
    check("leave a giant's windfall for the player",not game.orders.bush(wild_find))
    cargo.erase("pack_state")
    other=Archive.unpack(cargo)
    check("legacy pack",other.has("puffle") and other.orders.option(other)=="fetch")
    var fossil=other.closest_food(220.,"fossil")
    cargo.pack_state={"fetch":["puffle",fossil.id,true,0.,0.,0.,1.],"health":{"puffle":[-5.,true]},"wait":[]}
    other=Archive.unpack(cargo)
    check("invalid save cannot harvest fossils",not other.orders.runner and other.p.fossils.is_empty())
    check("retreat at minimum health",other.party[0].hp==1. and other.orders.option(other)=="healing")
    cargo.pack_state={"fetch":["puffle","f0",true,0.,INF,0.,1.],"health":false,"wait":-1}
    other=Archive.unpack(cargo)
    check("invalid position",not other.orders.runner and other.orders.option(other)=="fetch")
    var giant=prepare("sentinel")
    var pet=giant.party[0]
    pet.hp-=66.
    var hp=pet.hp
    giant.interact(pet)
    for i in 100:
        if not giant.route:break
        giant.update(DT)
    check("walk up to pet a giant",not giant.route and pet.hp>=hp+12. and pet.sing>0.)
    giant.act("pack")
    check("a giant can forage",not giant.orders.runner.is_empty())
    var source=giant.orders.plant
    for i in 240:
        giant.update(DT)
        if giant.orders.picked:break
    check("a giant can pick fruit",giant.orders.picked)
    giant.recall()
    check("recall releases the branch",giant.live(source) and not giant.p.eaten and not giant.orders.runner)

# Replay a real charge twice. Calling the pack out of the lane saves the
# companion while the player still needs to dodge that very same attack.
func lane(cover:bool,kind:String)->float:
    var g=prepare(kind)
    g.p.level=4
    g.p.stage=3
    g.settle(g.sites.ember.pos+Vector2(.35,1.18))
    g.refresh_stats()
    g.player.health=g.health_max
    check("open clearing",g.begin_trial("ember"))
    var hunter=g.trial.target
    var a=g.party[0]
    var direction=(g.player.pos-hunter.pos).normalized()
    a.pos=hunter.pos+direction*(1.42+.943*a.size)
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.yaw=Wild.aim(-direction)
    hunter.pos-=direction*.31
    g.guardian.index=1
    g.guardian.prepare(g,hunter)
    var health=a.hp
    var player_hp=g.player.health
    for i in 120:
        if hunter.mode=="windup" and cover and not g.orders.shelter:g.act("pack")
        g.update(DT)
        if hunter.mode=="rest":break
    check(kind+" ally leaves the lane on command",a.hp==health if cover else a.hp<health)
    if not cover and kind=="puffle":
        check("hurt friend stops fighting",g.orders.recovering.has(kind) and a.hp>0.)
        g.stop_trial(false)
        var again=replay(g)
        var friend=again.party[0]
        check("ally health survives reload",absf(friend.hp-a.hp)<.01 and again.orders.recovering.has(kind))
        again.started=true
        for i in 150:again.update(DT)
        check("recovers and rejoins",not again.orders.recovering and friend.hp>health*.64)
    return player_hp-g.player.health

func flight():
    await entered_world
    manual_mode=true
    tick(.016)
    await gift()
    await squad()
    await battle_controls()
    saved_state()
    for kind in ["puffle","sentinel"]:
        var damage=lane(false,kind)
        check(kind+" cannot block the player’s hit",damage>0. and lane(true,kind)==damage)
    print("Pack ",checks," checks, ",errors," failures")
    quit_safely(true)
