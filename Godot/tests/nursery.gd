extends "res://tests/pilot.gd"
func flight():
    await entered_world
    manual_mode=true
    w.p.level=2
    w.p.stage=1
    w.player.fruits=1
    w.refresh_goals()
    w.refresh_stats()
    w.day=.336
    w.started=true
    w.settle(w.nest.pos+Vector2(-2.26,.84))
    w.camera_yaw=.419
    w.camera_pitch=.068
    w.camera_zoom=1.028
    w.player.yaw=1.474
    view.move(.02,true)
    tick(.076)
    await snap("nest-site")
    key(KEY_E)
    tick(.032)
    await snap("nursery")
    check("home panel",page=="home")
    check("no children",w.family_count==0)
    hit_key(panels,"hatch:1")
    tick(.064)
    check("first hatched",not page and w.family_count==1 and w.player.fruits==0)
    for i in 24:tick(.055)
    check("first shell",view.garden.shells[0].visible and not view.garden.eggs[0].visible)
    await snap("new-brood")
    key(KEY_E)
    tick(.06)
    await snap("brood-wait")
    check("locked second",page=="home" and not w.next_upgrade().ready)
    hit_key(panels,"close")
    w.p.level=3
    w.p.stage=2
    w.p.visits.append("den0")
    w.player.fruits=2
    w.refresh_goals()
    w.refresh_stats()
    w.b.rest=0.
    tick(.06)
    key(KEY_E)
    tick(.06)
    await snap("second")
    check("second unlocked",page=="home" and w.next_upgrade().ready)
    hit_key(panels,"hatch:2")
    for i in 30:tick(.062)
    check("second hatched",not page and w.family_count==2 and view.garden.stores.visible)
    hide_ui=true
    render_controls()
    await snap("family")
    key(KEY_E)
    tick(.06)
    check("gift",w.player.fruits==1 and not view.garden.stores.visible)
    w.p.stage=5
    w.p.level=6
    w.refresh_goals()
    w.refresh_stats()
    w.b.rest=0.
    key(KEY_E)
    tick(.03)
    check("gathered",w.p.finished and w.family_count==3 and finish>0)
    for i in 4:tick(.46)
    await snap("graduation")
    await shutdown_test()
