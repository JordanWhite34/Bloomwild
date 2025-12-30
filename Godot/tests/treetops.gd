extends "res://tests/skyward.gd"

func flight():
    await entered_world
    manual_mode=true
    equip(w)
    var crown=w.wind.canopy
    var site=crown.sites.choir
    var clearing=site.point
    w.settle(clearing)
    w.player.yaw=Wild.aim(site.center-clearing)
    w.camera_yaw=w.player.yaw+PI
    w.camera_pitch=.026
    w.camera_zoom=1.14
    w.day=.33
    w.context()
    view.actors.grow(w)
    view.actors.streaming=false
    view.move(.04,true)
    for i in 16:tick(.061)
    check("clearing",crown.cue(w)==site)
    await photo("tree-launch")
    key(KEY_SPACE)
    var mark=0
    for i in 502:
        tick(.062,Vector2.ZERO,false,true)
        if i==13:check("takeoff",crown.active and w.b.glide and w.b.vy>6.)
        if mark==0 and w.b.y>site.roof-13.:
            await photo("tree-ascent")
            mark+=1
        if mark==1 and w.b.y>lerpf(site.roof,site.top,.52):
            await photo("tree-bank")
            mark+=1
        if crown.emerged or (i>14 and not crown.active):break
    check("reached the crown",crown.emerged and site.key in w.p.canopies)
    check("reward saved",Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w)))).p.canopies==[site.key])
    check("within earshot",w.sky.reachable(w)==site)
    await photo("tree-crown")
    key(KEY_Y)
    check("kettle",w.sky.company.size()==2)
    if w.sky.company:
        var saved=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
        check("called before save",saved.sky.company.size()==2 and saved.wind.canopy.emerged)
    for i in 73:tick(.062,Vector2.ZERO,false,true)
    await photo("tree-flight")
    var to_sea=site.center.direction_to(w.player.pos)
    for i in 86:tick(.064,to_sea,false,true)
    check("open flight",not crown.active and w.b.glide)
    await photo("tree-overlook")
    w.settle(site.point+Vector2.RIGHT*34.)
    tick(.041)
    key(KEY_M)
    await get_tree().process_frame
    await get_tree().process_frame
    if not panels.layers.breeze:await button("layer:breeze")
    var pin="poi:treetop_"+site.key
    for i in 5:
        if live(pin):break
        await button("plus")
    if live(pin):await button(pin)
    await photo("tree-map")
    check("a return trip",panels.glance.get("id")=="treetop_"+site.key and panels.route.size()>1)
    key(KEY_ESCAPE)
    if page:key(KEY_ESCAPE)
    w.settle(w.nest.pos)
    tick(.04)
    enter_editor("Paint")
    for i in 7:await get_tree().process_frame
    check("colors in studio",edit and edit.canopy_colors==[site.key])
    if edit:
        var before=edit.w.draft.duplicate(true)
        edit.act("treetop:"+site.key)
        var form=edit.w.draft.form
        check("coat changes, anatomy stays",form.coat==crown.GROVES[site.key][4][0] and form.back==before.form.back and edit.w.draft.markings==before.markings)
        var i=0
        while edit.s.pending and i<3600:
            await get_tree().process_frame
            i+=1
        check("ready",not edit.s.pending)
        await photo("tree-paint")
        edit.act("undo")
        check("undo color",edit.w.draft.form.coat==before.form.coat)
        edit.queue_free()
        edit=null
    print("Treetops ",checks," checks, ",errors," failures")
    await shutdown_test()

