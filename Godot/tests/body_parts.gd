extends "res://tests/pilot.gd"
# Replace, move, resize and remove the parts an animal is born with, using
# the mouse the way a player does.
# Only draw while a picture is taken. Needs --fixed-fps when run with a window.
func snap(tag:String):
    if visual:
        RenderingServer.render_loop_enabled=true
        for i in 4:await get_tree().process_frame
    await super(tag)
    if visual:RenderingServer.render_loop_enabled=false

func settle():
    for i in 4:await get_tree().process_frame
    edit.s.resolve_surface()
    edit.s.actor.animate(edit.s.t)
    await get_tree().process_frame

# Search the silhouette for a pixel that belongs to an organ.
func spot(id:String)->Vector2:
    var s=edit.s
    s.hit_cache={}
    var best=Vector2.INF
    var middle=[]
    for y in range(40,int(s.size.y)-30,14):
        for x in range(20,int(s.size.x)-20,14):
            var p=Vector2(x,y)
            if edit.Body.locate(s.direct.locate(s,p))==id:middle.append(p)
    if middle:best=middle[middle.size()/2]
    return s.global_position+best

func drag(from:Vector2,to:Vector2):
    motion(from)
    down(true)
    for i in range(1,9):
        motion(from.lerp(to,i/8.),true)
        await get_tree().process_frame
    down(false)
    await settle()

func tile(id:String):
    var node=find_ui(id)
    check("tile "+id,node!=null)
    if not node:return Vector2.ZERO
    edit.bar.ensure_control_visible(node)
    for i in 3:await get_tree().process_frame
    return node.get_global_rect().get_center()

func flight():
    await entered_world
    manual_mode=true
    w.player.dna=900
    w.p.level=6
    w.p.stage=5
    w.refresh_stats()
    key(KEY_V)
    await get_tree().process_frame
    if visual:RenderingServer.render_loop_enabled=false
    var e=edit
    e.act("page:Parts")
    e.s.stopped=true
    e.s.show_angle("Head")
    for i in 30:e.s._process(.05)
    await settle()
    var g=func():return e.w.draft
    check("shop opens on mouths",e.category=="Jaws" and e.part_page=="Shop")
    await snap("shop")
    # Swap by dragging onto the face.
    var from=await tile("organ:mouth:croc")
    var face=spot("mouth")
    check("mouth can be found",face.is_finite())
    var count=g.call().decorations.size()
    await drag(from,face)
    check("mouth was replaced",g.call().form.mouth=="croc" and g.call().decorations.size()==count)
    check("mouth is selected",e.organ=="mouth" and e.w.selected.is_empty())
    await snap("mouth")
    e.act("undo")
    check("one undo step",g.call().form.mouth!="croc")
    await settle()
    # Swap by clicking a tile.
    e.act("part_page:Shop")
    await get_tree().process_frame
    mouse(await tile("organ:mouth:beak"))
    await settle()
    check("click swaps",g.call().form.mouth=="beak")
    # Click organs on the animal.
    for id in ["eyes","mouth"]:
        mouse(spot(id))
        await settle()
        check("click selects "+id,e.organ==id and e.part_page=="Edit")
    # Wheel over the selected organ changes its size.
    var size=e.w.value("muzzleWidth")
    var at=spot("mouth")
    var wheel=InputEventMouseButton.new()
    wheel.position=at
    wheel.global_position=at
    wheel.button_index=MOUSE_BUTTON_WHEEL_UP
    wheel.pressed=true
    wheel.factor=1.
    post(wheel)
    await settle()
    check("wheel resizes",e.w.value("muzzleWidth")>size)
    # Slide an eye, then pull it off the head.
    var eye=spot("eyes")
    var before=g.call().duplicate(true)
    await drag(eye,eye+Vector2(16,-10))
    check("eye slides",g.call().vision=="paired" and not before.recursive_equal(g.call(),16))
    await snap("eyes")
    eye=spot("eyes")
    var corner=e.s.global_position+Vector2(e.s.size.x-40,e.s.size.y*.34)
    await drag(eye,corner)
    check("eyes come off",g.call().vision=="blind")
    await snap("blind")
    e.act("undo")
    await settle()
    check("eyes come back",g.call().vision=="paired")
    # A fitted eye takes the place of the old pair, the next one is extra.
    e.act("part_page:Shop")
    e.act("detail:eyes")
    await settle()
    check("new eyes replace",g.call().vision=="blind" and g.call().decorations.size()==count+1)
    await snap("placed")
    e.act("detail:eyes")
    check("more eyes add",g.call().decorations.size()==count+2)
    e.act("undo")
    e.act("undo")
    check("replacement is one step",g.call().vision=="paired" and g.call().decorations.size()==count)
    e.act("swap_parts")
    e.act("detail:eyes")
    check("replace off keeps both",g.call().vision=="paired" and g.call().decorations.size()==count+1)
    e.act("swap_parts")
    # A fitted part leaves when it is dragged off the animal.
    await settle()
    var target=Vector2.INF
    for y in range(40,int(e.s.size.y)-30,8):
        for x in range(20,int(e.s.size.x)-20,8):
            e.s.nearest_pin(Vector2(x,y))
            var h=e.s.hit(Vector2(x,y),"details")
            if h.has("detail") and h.detail.index==e.w.picked:target=Vector2(x,y)
    check("fitted eye found",target.is_finite())
    e.act("handles") if e.handles else null
    await settle()
    await drag(e.s.global_position+target,corner)
    check("drag off removes a part",g.call().decorations.size()==count)
    # Everything else can be changed and removed.
    for id in ["ears","nose","crown","back","tail"]:
        var list=e.Body.options(id)
        for value in list:
            e.act("organ:"+id+":"+value)
            check(id+" "+value,e.Body.current(g.call(),id)==value)
        e.act("organ_off:"+id)
        check("remove "+id,not e.Body.present(g.call(),id))
        e.act("organ_on:"+id)
        check("restore "+id,e.Body.present(g.call(),id))
    e.act("organ:sole:hoof")
    check("hooves",e.Store.Joints.sole(g.call(),0)=="hoof")
    e.act("organ:feet:claws")
    check("new feet show",e.Store.Joints.sole(g.call(),0)=="rake")
    e.act("organ_remove")
    check("limb pair removed",e.w.joint_set.mode=="off")
    e.act("organ_restore")
    e.act("part_page:Attached")
    await settle()
    await snap("list")
    e.s.show_angle("Whole")
    e.act("organ_pick:feet")
    for i in 30:e.s._process(.05)
    await settle()
    await snap("feet")
    await shutdown_test()
