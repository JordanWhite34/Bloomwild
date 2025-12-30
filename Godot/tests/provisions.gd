extends "res://tests/rest_stops.gd"

func flight():
    await entered_world
    manual_mode=true
    w.player.food=25.
    w.player.fruits=4
    var DNA=w.player.dna
    var ate=w.p.eaten
    var life=w.player.health
    w.b.eat=.0
    var meal=w.snack_size()
    key(KEY_B)
    await photo("pouch")
    check("snack offered",page=="pouch" and live("snack") and live("parts"))
    await button("snack")
    check("return to forest",not page and w.player.food==25.+meal and w.player.fruits==3)
    check("no second payout",w.p.eaten==ate and w.player.dna==DNA and w.player.health==life and w.save_pending)
    check("no double use",not w.snack())
    var other=Archive.unpack(Archive.pack(w))
    check("stored meal",other.player.fruits==3 and is_equal_approx(other.player.food,w.player.food))
    w.b.eat=.0
    w.player.food=100.
    check("already full",not w.snack() and w.player.fruits==3)
    w.player.food=94.
    w.battle=.4
    check("no in-combat pause eat",not w.snack())
    w.battle=.0
    check("caps fullness",w.snack() and w.player.food==100. and w.player.fruits==2)
    var vacant
    for f in w.foods:
        if f.type!="sunfruit" or f.timer>0.:continue
        var at=f.pos+Vector2(16.,12.)
        if Wild.soil(at)<.16 or at.distance_to(Wild.resolve(at,.91,Wild.floor_at(at)+.16))>.1:continue
        if not w.food_near(at,15.).any(func(z):return z.type in ["berry","meat","sunfruit"] and at.distance_to(z.pos)<=15.):
            vacant=at
            break
    check("bare patch",vacant!=null)
    if vacant!=null:
        w.settle(vacant)
        w.b.eat=.0
        w.player.food=19.
        var food=w.player.food
        var gifts=w.player.fruits
        key(KEY_F)
        await get_tree().process_frame
        await get_tree().process_frame
        check("confirm using food key",page=="pouch" and w.player.fruits==gifts and w.player.food==food)
        key(KEY_ESCAPE)
        check("back keeps fruit",not page and w.player.fruits==gifts)
        key(KEY_F)
        await get_tree().process_frame
        await get_tree().process_frame
        key(KEY_ENTER)
        await get_tree().process_frame
        check("confirm once",not page and w.player.fruits==gifts-1 and w.player.food>food)
        w.p.friendships=["puffle"]
        w.p.seen=Wild.book.species.duplicate()
        w.p.zones=Wild.regions.duplicate()
        w.call_ally("puffle")
        w.settle(vacant)
        w.b.eat=.0
        w.b.rest=.0
        w.b.stun=.0
        w.mark_location(w.nest.pos,"Home","nest")
        var waypoint=w.waypoint.duplicate()
        var manual=w.marker().duplicate()
        w.act("pack")
        check("pick up scent outside short reach",w.orders.scouting and w.orders.runner and w.orders.plant.pos.distance_to(w.player.pos)>15.)
        if w.orders.scouting:
            var shrub=w.orders.plant
            var start=w.orders.runner.pos
            for i in 177:w.update(1./30.)
            check("leads without leashing player",w.orders.runner and w.orders.runner.pos.distance_to(start)>2. and w.player.pos.distance_to(vacant)<.68)
            print("lead after wait ", w.orders.runner.pos.distance_to(w.player.pos)," m  waiting ",w.orders.looking_back,"  bent ",w.orders.turns.size(),"  dip ",w.orders.dip,"  harvest ",w.live(shrub))
            check("waits for player without harvesting",w.orders.looking_back and not w.orders.picked and w.live(shrub))
            check("follow cue preserves pin",w.waypoint==waypoint and w.marker()==manual)
            hud.tick(.04)
            check("trail compass",hud.pin.get("actor_id")==w.orders.runner.get("id"))
            await photo("trail")
            var saved=Archive.pack(w)
            w.act("pack")
            check("cancel with whistle",not w.orders.runner and not w.orders.scouting and w.live(shrub))
            other=Archive.unpack(saved)
            check("resume by plant id",other.orders.scouting and other.orders.plant.get("id")==shrub.id)
            if other.orders.scouting:
                var paid=other.player.fruits
                var harvested=other.p.eaten
                var target=other.orders.plant
                var elapsed=0.
                for i in 1800:
                    if not other.orders.runner:break
                    var d=other.orders.runner.pos-other.player.pos
                    other.update(1./30.,d.normalized() if d.length()>3.4 and not other.orders.picked else Vector2.ZERO,true)
                    elapsed+=1./30.
                print("scent finish ",elapsed," s  dist ",other.player.pos.distance_to(target.pos),"  runner ",other.orders.runner.get("mode"),"  battle ",other.battle)
                check("one delivered to follower",other.player.fruits==paid+1 and other.p.eaten==harvested+1 and not other.orders.runner and target.timer>0. and is_finite(target.timer))
            var reset=Archive.unpack(saved)
            reset.started=true
            reset.battle=5.
            reset.update(.22)
            check("danger interrupts",not reset.orders.runner and not reset.orders.scouting)
            var fake=saved.duplicate(true)
            fake.pack_state.fetch[1]="missing"
            var broken=Archive.unpack(fake)
            check("missing fruit cannot pay",not broken.orders.runner and broken.player.fruits==w.player.fruits)
    await shutdown_test()

