extends "res://tests/joints.gd"
const Breed=preload("res://simulation/breeding.gd")
const Templates=preload("res://simulation/templates.gd")
const Source=preload("res://actors/sculpt.gd")
var checks=0
var errors=0
func guard(ok:bool,what:String):
    checks+=1
    if not ok:
        errors+=1
        push_error(what)

func analyze():
    var profiles=Templates.profiles()+Wild.book.species
    for i in profiles.size():
        var key=profiles[i]
        var g=Templates.sculpt(key)
        var other=Templates.sculpt(profiles[(i+11)%profiles.size()])
        var frozen=JSON.stringify(g)
        var ids=Parts.loadout(g,Wild.book.slots)
        for j in 6:
            var output=Design.clean(Breed.combine(g,other,j,7193,.721))
            guard(ids==Parts.loadout(output,Wild.book.slots),key+" price "+str(j))
            guard(output.decorations==g.decorations,key+" placements "+str(j))
            guard(output.spine.size()==g.spine.size(),key+" no lost ribs")
            guard(output.joints.size()==3 and output.joints[0].mode==g.joints[0].mode,key+" keeps limbs")
            if j==0:
                var sample=Source.new().run(output,2)
                guard(sample.polys>444 and sample.mesh.get_aabb().size.y>.34,key+" renders")
        guard(frozen==JSON.stringify(g),key+" immutable parent")
        for j in 3:
            var child=Breed.relative(g,j)
            guard(ids==Parts.loadout(child,Wild.book.slots),key+" relative loadout")
            guard(Wild.recipe_key(child)==Wild.recipe_key(Breed.relative(g,j)),key+" repeatable cousin")
            var migrated=Design.clean(child)
            if not migrated.recursive_equal(child,32):
                for k in child:
                    if migrated[k]!=child[k]:print(key," ",j," ",k," ",child[k]," -> ",migrated[k])
            guard(Wild.recipe_key(migrated)==Wild.recipe_key(child),key+" relative blueprint canonical")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics:analyze()
    e=Editor.new()
    add_child(e)
    e.lineups.discovered=["grazer","glint","nautil"]
    var sample=Design.clean(Wild.book.base)
    e.setup({"model":sample,"name":"Veyr","owned":Wild.book.defaultParts,"dna":30},1)
    e.s.stopped=true
    e.act("variants")
    var panel=e.variations
    guard(panel.sources.size()>=15,"discovered species available")
    guard(not "cinder" in panel.sources,"hidden species are hidden")
    e.act("vary:donor"+str(panel.sources.find("grazer")))
    for j in 8:await get_tree().process_frame
    guard(not panel.remaining and not panel.apply_button.disabled,"generated all previews")
    if OS.get_cmdline_user_args().has("--only"):
        await capture("inherit")
        get_tree().quit()
        return
    e.act("vary:choose4")
    guard(panel.selected==4 and panel.tiles[4].get_node("Chosen").visible,"selected preview")
    await capture("inherit")
    var first=panel.members[4].duplicate(true)
    e.act("vary:walk")
    for j in 7:await get_tree().process_frame
    guard(panel.views[4].subject.walking==1.,"walk preview")
    e.act("vary:select")
    await capture("ancestors")
    e.act("vary:donor"+str(panel.sources.find("glint")))
    guard(panel.members[4].cranium!=first.cranium,"replaced parent")
    var last=JSON.stringify(panel.members[4])
    e.act("vary:more")
    guard(last!=JSON.stringify(panel.members[4]),"new generation")
    e.act("vary:head")
    e.act("vary:skin")
    e.act("vary:strength2")
    for j in 7:await get_tree().process_frame
    var choice=panel.members[4].duplicate(true)
    guard(choice.cranium==sample.cranium and choice.brow==sample.brow and choice.form.head==sample.form.head,"retained head")
    guard(choice.form.coat==sample.form.coat and choice.coatType==sample.coatType,"retained coat")
    e.act("vary:use")
    guard(not e.modal and e.w.draft.recursive_equal(choice,32),"accepted exact selected body")
    guard(e.w.price==0 and not e.w.restriction,"no purchases")
    await capture("offspring")
    e.act("undo")
    guard(e.w.draft.recursive_equal(sample,32),"single undo")
    e.act("variants")
    await get_tree().process_frame
    e.act("cancel_modal")
    guard(not panel.members and not panel.views and e.w.draft.recursive_equal(sample,32),"cancel while generating")
    print("Variation tests ",checks," checks, ",errors," failures")
    get_tree().quit(int(errors!=0))
