extends Node
# A tiny, one-shot camera into the running world. It has its own viewport
# so the HUD, pauses and player camera never appear in the printed frame.
const Studies=preload("res://simulation/studies.gd")
var pending=[]
var capture:SubViewport
var lens:Camera3D
var busy=false
var disposed=false
var generation=0
var wait_for_pose=.0

func clear():
    generation+=1
    pending.clear()
    busy=false
    if is_instance_valid(capture):capture.queue_free()
    capture=null
    lens=null

func queue(id:int):
    if id in pending:return
    pending.append(id)
    wait_for_pose=.184

func consider(game,dt:float):
    if busy or pending.is_empty() or disposed:return
    var w=game.w
    if game.page or game.choosing or game.edit or game.exiting or w.down or game.finish>.0:return
    wait_for_pose-=dt
    if wait_for_pose>.0:return
    var batch=[]
    for chapter in pending:
        if chapter not in w.memories.entries:continue
        var item=w.memories.entries[chapter]
        if w.player.model==item.model and not item.photo:batch.append(chapter)
    pending.clear()
    if not batch:return
    if not is_instance_valid(capture):
        capture=SubViewport.new()
        capture.size=Vector2i(640,360)
        capture.own_world_3d=false
        capture.gui_disable_input=true
        capture.handle_input_locally=false
        capture.render_target_update_mode=SubViewport.UPDATE_DISABLED
        capture.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
        add_child(capture)
        lens=Camera3D.new()
        lens.near=.09
        lens.far=game.view.cam.far
        lens.fov=32.
        capture.add_child(lens)
        lens.current=true
    orient(game.view.actors.hero)
    busy=true
    capture.render_target_update_mode=SubViewport.UPDATE_ONCE
    take(game,batch,generation)

func orient(hero):
    # Look across the animal from slightly ahead of the shoulder, with
    # negative space for the chapter caption. Check both sides of a ridge
    # or trunk before deciding which side to photograph.
    var box=hero.body.mesh.get_aabb()
    var scale_hint=hero.global_basis.get_scale().y
    var breadth=maxf(box.size.x,box.size.z)
    var span=maxf(box.size.y*1.318,breadth*.97)*scale_hint
    var forward=hero.global_basis.z.normalized()
    var center=hero.global_transform*box.get_center()
    center.y=lerpf(hero.global_position.y+hero.r.head.y*scale_hint,center.y,.59)
    var distance=maxf(3.11,span*.538/tan(deg_to_rad(lens.fov)*.5))
    var aim=atan2(forward.x,forward.z)
    var best=INF
    for k in [-1.29,1.29,-1.54,1.54,-.945,.945]:
        var facing=Wild.dir(aim+k)
        var across=Vector3(facing.y,0.,-facing.x)
        var at=center-across*span*.251
        var offset=Vector3(facing.x,.183,facing.y).normalized()*distance
        var dest=at+offset
        var weight=.0 if k<0. else .491
        weight+=absf(absf(k)-1.29)
        var lift=.0
        for i in range(2,11):
            var t=i*.1
            var pt=center.lerp(dest,t)
            var ground=maxf(.49,Wild.height(pt.x,pt.z)+.54)
            lift=maxf(lift,(ground-pt.y)/t)
            var near=Wild.pos(pt)
            var margin=Wild.resolve(near,.469,pt.y)-near
            weight+=minf(3.,margin.length()*4.)
        weight+=lift*1.34
        if weight<best:
            best=weight
            lens.global_position=dest+Vector3.UP*lift
            lens.look_at(at)
        if best<.01:break

func take(game,batch:Array,token:int):
    await RenderingServer.frame_post_draw
    if token!=generation or disposed or not is_instance_valid(capture):return
    var img=capture.get_texture().get_image()
    busy=false
    # Release the offscreen colour, depth and shadow buffers between levels.
    capture.queue_free()
    capture=null
    lens=null
    if not img or img.is_empty() or game.exiting:return
    var card=Studies.print_photo(img)
    if not card:return
    for n in batch:
        var entry=game.w.memories.entries.get(n)
        if entry:
            entry.photo=card
            game.w.save()
    if game.panels.visible:game.panels.queue_redraw()

