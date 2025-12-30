extends "res://tests/editor.gd"
const Lineage=preload("res://simulation/lineage.gd")
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Population=preload("res://world/population.gd")
const Species="brist"
var checks=0
var failures=0

func verify(pass_value:bool,label:String):
    checks+=1
    if pass_value:return
    failures+=1
    push_error("Family: "+label)

func data(w):
    var mix={}
    var tallies=[0,0,0]
    for value in 151:
        var f=Lineage.sample(value*.0921)
        verify(Lineage.choose(mix,f)==w.stock.cohort(value*.0921),"default distribution")
        tallies[Lineage.choose(mix,f)]+=1
    for i in 3:
        for part in [1.,.36,.0,.41]:
            Lineage.set_share(mix,i,part)
            verify(is_equal_approx(mix.mix[i],part),"share")
            verify(is_equal_approx(mix.mix[0]+mix.mix[1]+mix.mix[2],1.),"sums")
            if part==1.:
                for hundred in 100:verify(Lineage.choose(mix,hundred/100.)==i,"100% means all")
    for bad in [null,3,"no",{"1":true,"2":"bad","mix":[INF,1,1]},
            {"1":{"empty":{}},"2":{"form":4},"mix":[NAN,.25,.5]},
            {"mix":[0,0,0]},{"mix":[0.5,0.5,-1]}]:
        verify(Lineage.clean(Species,bad).is_empty(),"ignores malformed inputs")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    var w=World.new()
    var population=Population.new()
    population.stock=w.stock
    if not Species in w.p.seen:w.p.seen.append(Species)
    data(w)
    var natives=w.stock.document(w,Species)
    var base_model=natives.model.duplicate(true)
    var dna=w.player.dna
    var old=[population.model(Species,2,1).mesh,population.model(Species,2,2).mesh]
    e=Editor.new()
    add_child(e)
    e.lineups.stock=w.stock
    e.setup(natives,6)
    e.s.stopped=true
    var cards=e.family_book
    e.act("herd")
    verify(e.modal=="family" and not e.s.visible,"herd opens")
    for i in 3:cards.grow_card(true)
    verify(cards.views.size()==3 and cards.completed==3,"comparison")
    var seen=[]
    for i in 3:
        var g=cards.views[i].subject.g
        var plan=w.stock.member(Species,i)
        verify(cards.views[i].subject.sculpt.lod==0,"highest detail preview "+str(i))
        verify(is_equal_approx(g.form.bulk,plan.form.bulk) and g.form.coat==plan.form.coat,"same relative "+str(i))
        seen.append(g.form.coat)
    verify(seen[1]!=seen[2],"different hides")
    await capture("herd")
    for key in ["family:choose1","family:view1","family:view3","family:view2"]:
        e.act(key)
        cards.step(.021)
    verify(cards.views[1].bust and cards.views[2].bust,"faces")
    if graphics:await capture("herd-face")
    cards.sliders[1].value=.63
    e.act("cancel_modal")
    verify(e.w.family.is_empty() and not e.w.is_dirty,"comparison cancel")
    e.act("herd")
    for i in 3:cards.grow_card(true)
    e.act("family:choose1")
    e.act("family:all1")
    verify(Lineage.prevalence(cards.working,cards.samples)[1]==cards.samples.size() and cards.samples,"census")
    e.act("family:edit")
    verify(e.w.active==1 and e.s.visible and e.w.is_dirty,"independent edit")
    e.w.start()
    e.w.draft.cranium="shield"
    e.w.draft.form.coat="#693b24"
    e.w.add("feather",true)
    e.changed()
    e.s.generate()
    verify(e.w.draft.decorations.size()>base_model.decorations.size(),"new feathers")
    verify(e.w.founder.form.coat==base_model.form.coat,"founder untouched")
    var proof=e.s.actor.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    e.act("herd")
    for i in 3:cards.grow_card(true)
    verify(cards.views[1].subject.g.cranium=="shield","custom face previewed")
    if graphics:await capture("herd-edit")
    e.act("family:link1")
    e.act("family:keep")
    verify(not e.w.active and "1" not in e.w.family,"relink")
    e.act("undo")
    verify(e.w.active==1 and e.w.draft.cranium=="shield","undo relink")
    e.act("redo")
    verify(e.w.active==0 and "1" not in e.w.family,"redo relink")
    e.act("undo")
    e.act("restore_species")
    verify(e.w.family.is_empty() and not e.w.active,"complete restore")
    e.act("undo")
    verify(e.w.active==1 and "1" in e.w.family and e.w.family.mix[1]==1.,"recover custom")
    var family=e.w.family.duplicate(true)
    var book=e.journal_model()
    verify(book.cranium=="shield" and book.form.coat=="#693b24","dominant relative for field guide")
    var pictures={"preview":"RIFF_sample","face":"RIFF_head"}
    if graphics:pictures=await e.photograph(book,true)
    verify(w.stock.assign(w,Species,{},pictures,false,family),"apply")
    verify(not w.stock.drawings and w.stock.families.has(Species),"branch only")
    verify(old[0]!=population.model(Species,2,1).mesh,"variant cache invalidated")
    var field=population.model(Species,0,1).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    verify(field==proof,"identical mesh vertices in world")
    verify(natives.samples.size()>0,"live members")
    for a in w.animals:
        if a.kind!=Species:continue
        verify(a.build==1 and w.stock.animal(a).form.coat=="#693b24","all present share branch")
        verify(is_equal_approx(a.gait,w.Frame.new(w.stock.animal(a)).length_factor),"walking stride")
    var loaded=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    verify(loaded and loaded.stock.families.has(Species),"save contains only branch")
    verify(loaded.stock.snapshots.get(Species)==pictures.preview and loaded.stock.face_images.get(Species)==pictures.face,"new portraits survive saves")
    if graphics:
        verify(loaded.stock.face(Species).get_width()==192 and loaded.stock.plate(Species).get_width()==376,"relative appears in field guide")
    for a in loaded.animals:
        if a.kind==Species:verify(a.build==1 and loaded.stock.animal(a).cranium=="shield","same restored cohort")
    verify(loaded.player.dna==dna and base_model.recursive_equal(Wild.book.bestiary[Species].look,32),"native isolated")
    verify(loaded.stock.assign(loaded,Species,{}),"reset")
    verify(not loaded.stock.snapshots.has(Species) and not loaded.stock.face_images.has(Species),"clears portraits")
    verify(loaded.stock.families.is_empty() and not Archive.pack(loaded).has("stock"),"native save")
    for a in loaded.animals:
        if a.kind==Species:verify(a.build==loaded.stock.cohort(a.seed),"exact native proportions")
    population.free()
    print("Wild relatives ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

