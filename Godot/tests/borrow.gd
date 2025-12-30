extends "res://tests/editor.gd"
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Lineage=preload("res://simulation/lineage.gd")
const Plans=preload("res://simulation/templates.gd")
const Species="brist"
var checks=0
var failures=0

func verify(ok:bool,what:String):
    checks+=1
    if ok:return
    failures+=1
    push_error("Borrowing: "+what)

func compare(cards,animated=false):
    e.act("forms:relatives")
    verify(e.modal=="family" and cards.origin==Species,"comparison")
    if animated:
        var expires=Time.get_ticks_msec()+100000
        while cards.pending and Time.get_ticks_msec()<expires:await get_tree().process_frame
    else:
        for j in 3:cards.grow_card(true)
    verify(cards.views.size()==3 and cards.completed==3 and cards.pending.is_empty(),"complete")
    verify(cards.chosen==1 and cards.printed[1]==cards.census_sample.size(),"actual counts")
    verify(cards.sliders.is_empty(),"read only")
    for i in 3:
        verify(cards.views[i].subject.sculpt.lod==0,"full detail")
        var plan=e.lineups.stock.member(Species,i)
        verify(cards.proposals[i].recursive_equal(plan,32),"same family")
        verify(cards.limits[i]==Plans.cost(plan,e.w),"quoted at current level")
    if animated and graphics:await capture("herd-borrow")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    var w=World.new()
    if Species not in w.p.seen:w.p.seen.append(Species)
    var revised=w.stock.member(Species,1).duplicate(true)
    revised.form.coat="#693b24"
    revised.cranium="shield"
    revised.decorations.append(Plans.Design.ornament("feather",true,revised.decorations.size()))
    var family={"1":revised,"mix":[.0,1.,.0]}
    verify(w.stock.assign(w,Species,{}, {},false,family),"changed relative only")
    w=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    verify(w.stock.common(Species)==1 and not w.stock.drawings,"census restored")
    e=Editor.new()
    add_child(e)
    e.lineups.discovered=[Species]
    e.lineups.stock=w.stock
    e.lineups.samples[Species]=w.stock.document(w,Species).samples
    e.setup(w.player,1)
    e.s.stopped=true
    var cards=e.family_book
    var original=e.w.draft.duplicate(true)
    var before=w.player.dna
    e.act("browse_forms")
    e.act("forms:wild")
    verify(e.lineups.selected==Species,"species")
    verify(e.lineups.model(Species).form.coat=="#693b24","usual variant")
    if graphics:await capture("herd-wild")
    await compare(cards,true)
    e.act("family:choose2")
    e.act("family:return")
    verify(e.modal=="frames" and not cards.views and not cards.mesh_job.busy(),"back to plans")
    verify(not e.w.is_dirty and e.lineups.selected==Species,"no edits")
    await compare(cards)
    e.act("family:choose2")
    var frame=cards.proposals[2].duplicate(true)
    e.act("family:shape")
    verify(e.w.draft.form.coat==original.form.coat and e.w.draft.form.mouth==original.form.mouth,"keeps parts and paint")
    verify(is_equal_approx(e.w.draft.form.bulk,frame.form.bulk),"new proportions")
    e.act("undo")
    verify(e.w.draft.recursive_equal(original,32),"undo")
    e.act("browse_forms")
    e.act("forms:wild")
    await compare(cards)
    var expected=cards.limits[1]
    e.act("family:apply")
    verify(e.w.draft.cranium=="shield" and e.w.draft.form.coat=="#693b24","full adoption")
    verify(expected[0]>0 and e.w.price==expected[0] and w.player.dna==before,"DNA pending")
    verify(w.stock.member(Species,1).form.coat=="#693b24" and w.stock.common(Species)==1,"never alters wild animals")
    if graphics:await capture("herd-try")
    e.act("undo")
    e.act("browse_forms")
    e.act("forms:wild")
    e.act("forms:relatives")
    cards.step(.01)
    e.act("cancel_modal")
    verify(not cards.mesh_job.busy() and cards.origin=="" and e.w.draft.recursive_equal(original,32),"close while building")
    print("Wild templates ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

