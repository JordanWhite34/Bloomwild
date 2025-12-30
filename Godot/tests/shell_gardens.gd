extends "res://tests/rest_stops.gd"
# All sites through the real simulation, ledger, controls and studio.
func await_beats(until:float):
    var n=w.nacre
    var start=w.clock
    while n.active and (n.at<until or n.remaining>0.) and w.clock<start+4.:
        w.update(.016)
        if visual:view.cam.move(w,view.actors.hero,.016)

func enter(id:String):
    var f=w.nacre.fans[id]
    w.settle(f.pos+Vector2(2.51,1.76))
    w.player.yaw=Wild.aim(f.pos-w.player.pos)
    w.camera_yaw=w.player.yaw+2.25
    w.camera_pitch=.221
    w.camera_zoom=1.07
    w.context()
    if visual:view.move(.01,true)
    tick(.018)
    check("garden selected "+id,w.near.get("id")==id)
    key(KEY_E)
    check("opens by key",w.nacre.active.get("id")==id)
    if not w.nacre.active:return
    if visual:view.move(.016,true)

func flight():
    await entered_world
    manual_mode=true
    w.started=true
    w.p.stage=6
    w.p.finished=true
    w.p.level=6
    w.p.seen=Wild.book.species.duplicate()
    w.p.instincts=["trail","pack","spring","tide","tracker"]
    w.p.zones=Wild.regions.duplicate()
    w.refresh_stats()
    w.refresh_goals()
    var n=w.nacre
    var golden=Wild.settings.difficulty
    var silk=Wild.settings.reduce_motion
    var sound=Wild.settings.sound
    Wild.settings.difficulty="Normal"
    var track=-1
    for i in w.journal.size():
        if w.journal[i].kind=="shells":track=i
    check("journal map",track>=0 and w.track_goal(track) and w.marker().icon=="shell")
    check("eight active sites",n.fans.size()==8 and w.marker().id in n.fans)
    var old=Archive.pack(w).duplicate(true)
    old.progress.erase("shells")
    old.progress.erase("voices")
    old.progress.tracked_goal=15
    var legacy=Archive.unpack(old)
    check("old PB track id",legacy.p.tracked_goal==w.journal.size()-1 and legacy.guide.kind=="time")
    enter("oyster")
    await await_beats(.13)
    key(KEY_E)
    check("miss recorded",n.mistakes==1 and n.index==0)
    key(KEY_ESCAPE)
    check("leave",not n.active and not page)
    controller.press(self,JOY_BUTTON_X)
    check("pad opens",not n.active.is_empty())
    controller.press(self,JOY_BUTTON_B)
    check("pad cancels",not n.active)
    enter("oyster")
    w.settle(n.fans.oyster.pos+Vector2(-11.,-6.))
    tick(.06)
    check("walk away",not n.active and not w.p.shells)
    # A click on a living neighbour can start a duet between input
    # frames. The old rhythm must release both keyboard and pad first.
    enter("oyster")
    var neighbour=w.actors[n.fans.oyster.group[0]]
    var perch=neighbour.pos
    neighbour.pos=w.player.pos+Vector2(.85,-1.)
    w.select(neighbour)
    w.interact(neighbour)
    check("pick a singer in the middle of a beat",not n.active and w.duet.get("animal",{}).get("id")==neighbour.id)
    controller.press(self,JOY_BUTTON_B)
    check("cancel reaches duet",not w.duet and not n.active)
    neighbour.pos=perch
    enter("oyster")
    w.approach(w.player.pos+Vector2(1.,0.))
    check("click to walk releases rhythm",not n.active)
    w.cancel_route()
    w.b.swim=true
    check("no invitation while swimming",not n.live(w,n.fans.oyster))
    w.b.swim=false
    Wild.settings.difficulty="Story"
    enter("oyster")
    for i in 319:w.update(1./30.)
    check("patient",n.open and n.index==0)
    n.cancel()
    var start=w.player.dna
    var number=0
    for id in n.SITES:
        var d=n.SITES[id]
        check("life in the group",n.fans[id].group.size()==3 and n.fans[id].group.all(func(tag):return w.actors[tag].kind==d[1] and w.actors[tag].garden==id))
        Wild.settings.difficulty=["Story","Normal","Wild"][number%3]
        Wild.settings.sound=number!=2
        Wild.settings.reduce_motion=number==4
        enter(id)
        var tries=n.total
        for j in tries:
            await await_beats(.479)
            check("timing cue",n.open and n.active.id==id and n.index==j)
            tick(.01)
            if j==0 and number in [0,2,4,5]:
                await photo("shell-"+id)
                hit_key(hud,"use")
            elif j%2:controller.press(self,JOY_BUTTON_X)
            else:key(KEY_E)
        number+=1
        check("paid once "+id,not n.active and id in w.p.shells and w.player.dna==start+number*n.PRIZE)
        n.attempt(w,n.fans[id])
        check("sealed",not n.active and not w.live(n.fans[id]))
        var raw=JSON.parse_string(JSON.stringify(Archive.pack(w)))
        raw.progress.shells.append_array([id,14,null,"unknown"])
        var again=Archive.unpack(raw)
        check("saved and checked",again.p.shells==w.p.shells and again.player.dna==w.player.dna and not again.nacre.active and not again.live(again.nacre.fans[id]))
        if number==1:
            tick(.41)
            await photo("shell-win")
        w.p.zones=Wild.regions.duplicate()
    check("all found",w.p.tracked_goal<0 and not n.marker(w))
    w.player.dna=start
    Wild.settings.difficulty=golden
    Wild.settings.reduce_motion=silk
    Wild.settings.sound=sound
    enter_editor("Paint")
    for i in 5:await get_tree().process_frame
    check("shell palettes",edit and edit.shell_colors==w.p.shells and find_ui("valve:oyster"))
    if edit:
        var before=edit.w.draft.duplicate(true)
        for id in n.SITES:
            edit.act("valve:"+id)
            var g=edit.w.draft
            var row=n.SITES[id]
            check("wear "+id,g.form.coat==row[3][0] and g.form.motif==row[4] and g.markings==n.Mark.clean(row[6]) and g.form.mouth==before.form.mouth)
        var i=0
        while edit.s.pending and i<3600:
            await get_tree().process_frame
            i+=1
        check("settled",not edit.s.pending)
        await photo("shell-paints")
        edit.act("undo")
        check("palette undo",edit.w.draft.form.coat==n.SITES.chestnut[3][0])
        edit.queue_free()
        edit=null
    print("Shell gardens ",checks," checks, ",errors," failures")
    await shutdown_test()

