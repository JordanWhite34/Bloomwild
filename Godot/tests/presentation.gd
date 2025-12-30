extends "res://tests/pilot.gd"
func bounds(chara,manual=false):
    var eye=view.cam
    # Work from the published geometry. Freshly opened founders and
    # in-memory edits should frame identically after skinning.
    var arrays=chara.body.mesh.surface_get_arrays(0)
    var p={"verts":arrays[Mesh.ARRAY_VERTEX],"bones":arrays[Mesh.ARRAY_BONES],"weights":arrays[Mesh.ARRAY_WEIGHTS]}
    var dims=eye.get_viewport().get_visible_rect().size
    var box=Rect2()
    var ground_delta=12.
    var belly=12.
    var count=0
    for i in range(0,p.verts.size(),19):
        var at=chara.transform*chara.bound(p.verts[i],Vector3(p.bones[4*i],p.bones[4*i+1],p.weights[4*i+1]))
        var u=eye.unproject_position(at)/dims
        if not i:box=Rect2(u,Vector2.ZERO)
        else:box=box.expand(u)
        ground_delta=minf(ground_delta,at.y-Wild.height(at.x,at.z))
        if p.bones[4*i]==0:belly=minf(belly,at.y-Wild.height(at.x,at.z))
        count+=1
    print(chara.g.foundation," ",box," center ",box.get_center()," floor ",snappedf(ground_delta,.001)," belly ",snappedf(belly,.001)," bounds ",chara.body.mesh.get_aabb())
    if manual:return box
    check("right margin "+chara.g.foundation,box.end.x<.98)
    check("left margin "+chara.g.foundation,box.position.x>view.cam.portrait_margin-.011)
    check("vertical margin "+chara.g.foundation,box.position.y>.047 and box.end.y<.854)
    check("foot height "+chara.g.foundation,ground_delta<.088)
    return box

func flight():
    await entered_world
    manual_mode=true
    if not choosing:offer_founders(1,true)
    var args=OS.get_cmdline_user_args()
    tick(.05)
    await get_tree().process_frame
    for k in choosing.Kin:
        choosing.choose(k)
        tick(.121)
        bounds(view.actors.hero)
        if visual and ("--some" not in args or k in args):await snap("choose-"+k)
    if "--spin" in args:
        for k in ["dust","littoral","piper"]:
            choosing.choose(k)
            for yaw in [-1.39,.0,2.,3.14]:
                choosing.turn=yaw
                choosing.update(.06,true)
                bounds(view.actors.hero,true)
    # Give deferred playback requests from the frame that built all six
    # meshes a chance to reach the mixer before the harness closes it.
    await get_tree().process_frame
    await get_tree().process_frame
    await shutdown_test()

