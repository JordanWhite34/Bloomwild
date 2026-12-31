extends "res://tests/pilot.gd"
# A new lineage walks through every lesson with real input or real events.
func lesson()->String:return hud.coach.Tutorial.id(w)

func flight():
    await entered_world
    manual_mode=true
    if not choosing:offer_founders(1,true)
    choosing.action.emit("enter")
    await get_tree().process_frame
    check("introduction opens",page=="intro" and w.p.lesson==0)
    await snap("intro")
    key(KEY_ESCAPE)
    await get_tree().process_frame
    check("escape starts the walkthrough",not page and w.p.lesson==0)
    for i in 12:tick(.05)
    hud.queue_redraw()
    await get_tree().process_frame
    check("card is visible",hud.coach.shown>.9)
    check("starts with walking",lesson()=="walk")
    for i in 10:tick(.05)
    check("waits for the player",lesson()=="walk")
    w.p.distance+=9.
    for i in 12:
        w.camera_yaw+=.1
        view.cam.heading+=.1
        tick(.05)
    for i in 40:tick(.05)
    check("walking done",lesson()=="run")
    hud.coach.lesson.sprinted=2.
    hud.coach.lesson.jumped=true
    for i in 40:tick(.05)
    check("running done",lesson()=="sense")
    key(KEY_Q)
    for i in 40:tick(.05)
    check("sense done",lesson()=="eat")
    w.p.eaten=2
    for i in 40:tick(.05)
    check("eating done",lesson()=="meet")
    await snap("meet")
    var copy=Archive.unpack(Archive.pack(w))
    check("progress is saved",copy.p.lesson==4)
    w.p.met=1
    w.checkpoint()
    for i in 40:tick(.05)
    check("meeting done",lesson()=="instinct" and w.p.level==2)
    w.learn("fruit")
    for i in 40:tick(.05)
    check("instinct done",lesson()=="skill")
    check("a skill point is ready",w.Skills.ready(w.p))
    key(KEY_6)
    await get_tree().process_frame
    check("skill page",page=="skills")
    await snap("skills")
    hit_key(panels,"learn_skill")
    check("skill learned by button","hide" in w.p.skills)
    key(KEY_ESCAPE)
    for i in 40:tick(.05)
    check("skill done",lesson()=="friend")
    w.p.friends=1
    for i in 40:tick(.05)
    check("friend done",lesson()=="evolve")
    w.p.mutations=1
    for i in 40:tick(.05)
    check("evolution done",lesson()=="plan")
    for k in [KEY_M,KEY_L]:
        key(k)
        await get_tree().process_frame
        key(KEY_ESCAPE)
    for i in 40:tick(.05)
    check("tutorial finished",w.p.lesson==-1 and hud.coach.lesson.farewell>0.)
    for i in 8:tick(.05)
    hud.queue_redraw()
    await snap("done")
    hit_key(hud,"skip_tutorial")
    for i in 12:tick(.05)
    check("closing card goes away",hud.coach.shown<.05)
    open_page("help")
    await get_tree().process_frame
    hit_key(panels,"tutorial_again")
    await get_tree().process_frame
    check("replay from help",page=="intro" and w.p.lesson==0)
    hit_key(panels,"tutorial_skip")
    check("skip from the introduction",not page and w.p.lesson==-1)
    check("choices are saved",commit_save(false))
    await shutdown_test()
