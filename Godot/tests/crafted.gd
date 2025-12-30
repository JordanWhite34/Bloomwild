extends "res://tests/grafts.gd"
const Custom=preload("res://simulation/crafted.gd")
const Plan=preload("res://simulation/templates.gd")
var tests=0
var faults=0

func verify(ok:bool,label:String):
    tests+=1
    if ok:return
    faults+=1
    if faults<=14:push_error("Crafted parts "+label)

func validate(a:Array):
    check_branch(a,0)
    for i in range(1,a.size()):
        verify(a[i].site.parent<i,"parent order")
        verify(a[i].site.parent>=0,"supported")
    var b=Custom.verified(JSON.parse_string(JSON.stringify(a)))
    verify(b.size()==a.size(),"read back")
    verify(a[1].type==b[1].type and a[0].type==b[0].type,"types")
    verify(is_equal_approx(b[0].size,a[0].size),"size")
    verify(b[0].limb==a[0].limb,"joint position")
    verify(b[1].tint==a[1].tint and b[1].mirrored==a[1].mirrored,"tint and pair")
    verify(b[1].site.parent==0 and b[1].site.get("guide",{}).get("key","")=="appendant_pincer","finger socket")
    var sc=Custom.verified([])
    verify(sc.is_empty(),"empty")
    var changed=a.duplicate(true)
    changed[1].site.parent=1
    verify(Custom.verified(changed).is_empty(),"loop")
    changed[1].site.parent=-1
    verify(Custom.verified(changed).is_empty(),"orphan")
    changed[1].site.parent=0
    changed[0].type="res://not-a-mesh"
    verify(Custom.verified(changed).is_empty(),"invalid key")
    var many=[]
    many.resize(33)
    many.fill(a[0])
    verify(Custom.verified(many).is_empty(),"limit")
    var d=a.duplicate(true)
    d[1].site.at=[INF,0,0]
    verify(Custom.verified(d).is_empty(),"finite mount")
    var valid=Custom.verified(a)
    valid[0].size=.431
    verify(valid[0].size!=a[0].size,"owned")
    var demo=Shop.new({"model":Plan.sculpt("stalker"),"name":"Lark","owned":Wild.book.defaultParts,"dna":6},1)
    var before=demo.price
    var offer=Custom.offer(demo,a)
    var expected=0
    for id in [a[0].type,a[1].type]:
        var key=Store.shop_name(id)
        if key not in demo.owned:expected+=Wild.book.parts[key].price
    verify(offer.price==expected and expected>6 and not offer.fits,"price")
    verify(Custom.install(demo,a),"fit")
    verify(demo.price==expected+before and not demo.restriction.is_empty(),"pending purchase")
    check_branch(demo.ornaments,demo.picked)
    verify(Custom.duplicate_tree(demo),"group copy")
    verify(demo.price==expected+before,"pay once")
    verify(demo.ornaments.size()==2*a.size(),"both groups")
    check_branch(demo.ornaments,demo.picked)
    var duplicate=demo.picked
    demo.undo()
    verify(demo.ornaments.size()==a.size() and demo.picked==0,"one undo")
    demo.undo(true)
    verify(demo.ornaments.size()==2*a.size() and demo.picked==duplicate,"redo")
    demo.ornaments[duplicate].limb.curl=.76
    verify(demo.ornaments[0].limb.curl!=.76,"copies independent")
    var blocked=Custom.pack(demo.ornaments,0)
    while demo.ornaments.size()<31:demo.add("horns",false)
    var previous=demo.prior.size()
    verify(not Custom.install(demo,a) and demo.ornaments.size()==31 and demo.prior.size()==previous,"cannot partially fit")
    verify(not Custom.offer(demo,blocked).room,"room")
    var t=Design.clean(Plan.sculpt("runner"))
    t.decorations=[]
    var arm=Design.ornament("strider",false,0)
    arm.zone="foot5"
    var valid_six=Custom.verified([arm])
    verify(valid_six[0].zone=="foot5","keep six-foot anchor")
    var paste=Custom.placement(t,valid_six)
    verify(paste[0].zone in Store.anatomy_zones(t),"match new limb count")
    for id in Plan.profiles()+Wild.book.species+["ridgeback"]:
        var animal=Plan.sculpt(id)
        var base=Shop.new({"model":animal,"name":id,"owned":Wild.book.defaultParts,"dna":30},2)
        var accepted=Custom.install(base,a,{"zone":"neck","u":.387,"angle":-2.5})
        verify(accepted,id+" transfer")
        if not accepted:continue
        check_branch(base.ornaments,base.picked)
        var g=Design.clean(base.draft)
        verify(g.decorations.size()==base.ornaments.size(),id+" save")
        var sk=Beast.Sculpt.new().run(g,1,true,false,a.size())
        verify(sk.verts>0 and sk.polys>0,id+" built")
        var r=sk.rig
        for i in range(base.picked,base.ornaments.size()):
            for m in r.mounts[i]:verify(m.is_finite(),id+" mount")
        verify(sk.handles.size()==(2 if a[0].mirrored else 1)+(2 if a[1].mirrored else 1),id+" preview parts")
        for mark in sk.handles:
            verify(mark.index>=base.picked and mark.index<base.ornaments.size() and mark.end>mark.begin,id+" preview IDs")

func check_branch(items:Array,root:int):
    var group=Design.Grafts.subtree(items,root)
    verify(group.size()==2 and group.has(root+1),"tree kept together")

func _ready():
    if not Wild.test_run:get_tree().quit(1);return
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Arcwing","owned":Wild.book.defaultParts,"dna":37},3,"Details")
    var w=e.w
    e.s.stopped=true
    e.s.show_angle("Whole")
    e.place_detail("pincer",{"zone":"body","u":.68,"angle":-.873,"tilt":.51,"roll":-.181,"size":1.05})
    await capture("craft-hand")
    var placement=part_hit(0)
    if not placement[1]:
        push_error("Missing finger socket")
        get_tree().quit(1);return
    e.place_detail("talon",placement[1])
    w.selected.tint="#b88461"
    e.act("picked:0")
    await capture("craft-claw")
    var assembled=Custom.pack(w.ornaments,0)
    var previous=w.state.duplicate(true)
    if not graphics:validate(assembled)
    var first=e.crafted.list.size()
    e.act("craft")
    while e.crafted.previewing:await get_tree().process_frame
    await capture("craft-new")
    verify(e.modal=="craft" and e.crafted.items.size()==2,"open")
    e.crafted.field.text="Hooked grasp"
    e.act("keep_craft")
    await capture("craft-saved")
    verify(e.modal=="" and e.part_page=="Saved","saved")
    verify(e.crafted.list.size()==first+1 and e.crafted.list[first].name=="Hooked grasp","entry")
    verify(previous.recursive_equal(w.state,32),"no edits on save")
    var reread=Custom.load_shelf()
    verify(reread.size()==first+1 and reread[first].name=="Hooked grasp","reload")
    if graphics:verify(reread[first].preview.begins_with("RIFF_"),"image")
    e.act("craft_rename:"+str(first))
    e.crafted.field.text="Grapnel"
    e.act("keep_craft")
    verify(Custom.load_shelf()[first].name=="Grapnel","rename")
    var item
    for c in e.body.get_children():
        if c.get_meta("action_id","")=="place_craft:"+str(first):item=c
    verify(item!=null and item.assembly.size()==2,"live library")
    if item==null:get_tree().quit(1);return
    var found=Vector2.ZERO
    var site={}
    for i in range(11,56,3):
        var p=e.s.size*Vector2(i*.01,.51)
        var hit=e.s.hit(p,"stack")
        if hit and not hit.get("site"):
            found=p
            site=hit
            break
    verify(not site.is_empty(),"drop surface")
    if site:
        var global=e.s.global_position+found
        e.grab_tile(item,item.global_position)
        e.move_tile(global)
        await capture("craft-drag")
        verify(e.s.fitting and e.s.fitting.visible,"preview")
        verify(e.s.fitting.sculpt.handles.size()==4 and e.s.fitting.r.mounts.size()==4,"all four parts in preview")
        var actual=e.s.fitting.r.mounts[3][0].origin
        e.release_tile(true)
        await capture("craft-fit")
        verify(w.ornaments.size()==4 and w.picked==2,"drag and drop")
        check_branch(w.ornaments,2)
        verify(e.s.actor.r.mounts[3][0].origin.distance_to(actual)<.007,"preview matches place")
        e.act("undo")
        verify(w.ornaments.size()==2,"undo group")
    e.act("part_page:Saved")
    e.act("place_craft:"+str(first))
    await capture("craft-click")
    verify(w.ornaments.size()==4 and w.picked==2,"click to fit")
    e.act("branch_copy")
    verify(w.ornaments.size()==6 and w.picked==4,"copy group button")
    check_branch(w.ornaments,4)
    e.act("part_page:Saved")
    e.act("craft_remove:"+str(first))
    e.act("cancel_modal")
    verify(e.crafted.list.size()==first+1,"cancel delete")
    e.act("craft_remove:"+str(first))
    e.act("discard_craft")
    verify(e.crafted.list.size()==first and Custom.load_shelf().size()==first,"delete")
    verify(w.ornaments.size()==6,"existing animal unaffected")
    print("Crafted ",tests," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

