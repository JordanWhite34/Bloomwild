extends "res://tests/editor.gd"
# Exercise the builder through its real controls and the current animated pose.
var checks=0
var fails=0
func verify(ok:bool,text:String):
    checks+=1
    if not ok:fails+=1;push_error(text)

func action(key:String)->Control:
    for node in e.find_children("*","Control",true,false):
        if key==node.get_meta("action_id","") and node.is_visible_in_tree() and not node.is_queued_for_deletion():return node
    return null

func usable(id:String):
    var c=action(id)
    verify(is_instance_valid(c),id+" present")
    if c:
        var box=c.get_global_rect()
        verify(box.size.x>21. and box.size.y>22.,id+" tappable")
        verify(e.get_global_rect().grow(.5).encloses(box),id+" visible "+str(box))
        if e.body.is_ancestor_of(c):verify(e.bar.get_global_rect().grow(.5).encloses(box),id+" scroll position "+str(box))

func focus_by_ray():
    var s=e.s
    e.act("group:Overview")
    s.show_angle("Side")
    s.stopped=true
    s._process(.01)
    var a=s.actor
    var torso=s.mapped(a.bound(a.r.point_on("body",.5,-1.459),a.r.binding("body",.5,-1.459)))
    var hind=s.mapped(a.pose[18]*a.r.paw_transform(0).origin)
    var skull=s.mapped(a.pose[1]*a.r.head)
    var target=Vector2.INF
    for pt in [torso,hind,skull]:
        var seen=s.hit(pt,"inspect")
        print("Hit ",pt," ",seen.get("zone")," ",seen.get("fitting"))
    s.select_at(skull)
    verify(e.group in ["Head","Jaws","Face"],"head picked")
    e.act("group:Overview")
    s.show_angle("Side")
    s._process(.01)
    s.select_at(torso)
    verify(e.group in ["Frame","Limbs"],"torso picked")
    e.act("group:Overview")
    s.show_angle("Side")
    s._process(.01)
    for dx in [0,2,5,9,13]:
        for dy in [0,-3,-6,3,6,9]:
            var p=hind+Vector2(dx,dy)
            if e.Anatomy.region(s.hit(p,"inspect"))=="Paws":target=p;break
        if target!=Vector2.INF:break
    if target!=Vector2.INF:s.select_at(target)
    verify(e.group=="Paws" and e.w.pair==0,"paw picked")
    verify(not e.w.is_dirty,"ray inspection leaves the design untouched")
    e.act("group:Overview")

func toggles():
    var s=e.s
    var before=e.w.current_record().duplicate(true)
    var dims=s.get_global_rect()
    var kind=e.group
    var old=[s.modeling,s.pulling,s.painting,s.handles,s.edit_page]
    e.act("clean_studio")
    verify(e.studio_only and not e.header.visible and not e.strip.visible and not s.overlay.visible,"tools hidden")
    verify(not s.modeling and not s.pulling and not s.painting and not s.handles,"can orbit cleanly")
    verify(s.get_global_rect().size.is_equal_approx(e.get_global_rect().size),"full canvas")
    usable("clean_studio")
    if kind=="Overview" and e.page=="Anatomy":await capture("focus")
    e.act("clean_studio")
    verify(s.get_global_rect().is_equal_approx(dims),"view restored")
    verify(not e.studio_only and e.header.visible and e.strip.visible and s.overlay.visible,"tools back")
    verify([s.modeling,s.pulling,s.painting,s.handles,s.edit_page]==old,"mode restored")
    verify(e.w.current_record()==before,"preview leaves design unchanged")

func fixed_controls():
    verify(e.header.get_global_rect().encloses(e.name_edit.get_global_rect()),"species name above camera")
    verify(e.footer.get_global_rect().grow(.5).encloses(e.strip.get_global_rect()),"stats below camera")
    verify(not e.tips.get_global_rect().intersects(action("hold").get_global_rect()),"hints clear of playback")
    var mouse=e.tips.text
    e.set_controller(true,true)
    verify("LT / RT" in e.tips.text and "Double-click" not in e.tips.text,"single controller guide")
    verify("Down" in action("open_moves").tooltip_text,"controller shortcut")
    e.set_controller(true,false)
    verify(e.tips.text.is_empty(),"hide guide")
    e.set_controller(false,true)
    verify(e.tips.text==mouse and "X" in action("open_moves").tooltip_text,"keyboard restored")
    e.act("page:Parts")
    for frame in 3:await get_tree().process_frame
    var pinned=action("category:Limbs").get_global_rect()
    var wheel=InputEventMouseButton.new()
    wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
    wheel.pressed=true
    wheel.position=pinned.get_center()
    e._input(wheel)
    var saved=e.bar.scroll_vertical
    verify(saved>0,"wheel over pinned filters scrolls parts")
    e.bar.scroll_vertical=100000
    await get_tree().process_frame
    for id in ["category:Limbs","part_page:Edit","part_page:Attached","part_page:Saved","pair_new"]:
        usable(id)
        verify(e.navigation.get_global_rect().encloses(action(id).get_global_rect()),id+" remains pinned")
    verify(pinned==action("category:Limbs").get_global_rect(),"fixed filters")
    verify(e.navigation.get_global_rect().end.y<=e.bar.get_global_rect().position.y,"filters clear of tiles")
    action("category:Limbs").pressed.emit()
    for frame in 3:await get_tree().process_frame
    verify(e.category=="Limbs" and e.bar.scroll_vertical==0,"filter opens at top")
    action("category:All").pressed.emit()
    for frame in 3:await get_tree().process_frame
    e.bar.scroll_vertical=saved
    action("part_page:Saved").pressed.emit()
    for frame in 3:await get_tree().process_frame
    usable("craft_source:Wildlife")
    action("part_page:Shop").pressed.emit()
    for frame in 3:await get_tree().process_frame
    verify(e.bar.scroll_vertical==saved,"return to catalog position")
    e.layout()
    for frame in 3:await get_tree().process_frame
    verify(e.bar.scroll_vertical==saved,"catalog position survives window layout")
    e.bar.scroll_vertical=0
    e.act("page:Anatomy")
    verify(not e.w.is_dirty,"navigation leaves the animal unchanged")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.testable=true
    e.setup({"name":"Veyr","model":Wild.book.base,"owned":Wild.book.defaultParts,"dna":30},1)
    e.s.stopped=true
    await capture("home")
    var home_ids=["group:Reshape","group:Sculpt","borrow","browse_forms","locomotion","calls","library",
        "save","back","apply","open_moves","origins","clean_studio","views","test_field"]
    for region in e.Anatomy.ICONS:home_ids.append("group:"+region)
    for id in home_ids:usable(id)
    await toggles()
    await fixed_controls()
    e.act("views")
    await capture("camera")
    for k in e.s.CAMERAS:usable("view:"+k)
    for id in ["zoomIn","zoomOut","home","spin"]:
        usable(id)
        if id!="home":e.act(id)
    e.act("home")
    verify(not e.show_angles and not e.s.spin,"camera closes")
    focus_by_ray()
    for id in ["Head","Face","Jaws","Frame","Limbs","Paws","Crest","Spine","Tail","Sculpt","Reshape"]:
        e.act("group:"+id)
        await capture("fresh-"+id)
        usable("group:Overview")
        if id in ["Sculpt","Reshape","Spine"]:await toggles()
        if id=="Head":
            usable("group:Face")
            usable("cranium:flat")
        if id=="Face":usable("vision:four")
        if id=="Jaws":usable("mouths")
    e.act("page:Anatomy")
    verify(e.group=="Overview","anatomy shortcut")
    for k in ["Parts","Traits","Paint"]:
        e.act("page:"+k)
        await capture("fresh-"+k)
        await toggles()
    e.act("page:Parts")
    e.act("detail:branch")
    e.s.resolve_surface()
    e.s.show_angle("Side")
    e.s.stopped=true
    e.s._process(.01)
    var site={}
    var pick=e.s.actor.sculpt.handles[0]
    var parts=e.s.actor.sculpt.data
    var chosen=Vector2.INF
    for i in range(pick.begin,pick.end,47):
        var vertex=parts.indices[i]
        var b=4*vertex
        var u=Vector3(parts.bones[b],parts.bones[b+1],parts.weights[b+1])
        var q=e.s.mapped(e.s.actor.bound(parts.verts[vertex],u))
        var hit=e.s.hit(q,"inspect")
        if hit.has("detail"):
            chosen=q
            site=hit
            break
    verify(chosen!=Vector2.INF,"pick an antler")
    if site:
        e.s.select_at(chosen)
        verify(e.page=="Details" and e.part_page=="Edit" and e.s.focus=="Attachment","fitting focused")
        verify(e.w.picked==site.detail.index and e.s.focus_side==int(site.detail.flip),"same side and index")
        await capture("fresh-selected")
    e.act("undo")
    verify(e.w.ornaments.is_empty() and not e.w.is_dirty,"one undo")
    verify(not e.s.tweak and "Drag the center" not in e.tips.text,"no ring instructions after removing last part")
    print("Workbench ",checks," checks, ",fails," failures")
    get_tree().quit(1 if fails else 0)

