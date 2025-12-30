extends "res://tests/joints.gd"
const G=preload("res://simulation/inheritance.gd")
const Frames=preload("res://simulation/templates.gd")
const Founder=preload("res://simulation/founders.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const World=preload("res://simulation/simulation.gd")
var errors=0
var total=0

func mark(ok:bool,name:String):
    total+=1
    if not ok:errors+=1;push_error("Inheritance "+name)

func inspect_shapes():
    var ids=Frames.profiles()+Wild.book.bestiary.keys()+["ridgeback"]
    var every={}
    var keys=[]
    for section in G.REGIONS:
        every[section]=1.
        for key in G.FIELDS[section]:
            mark(key not in keys and key in Wild.book.limits,"field "+key)
            keys.append(key)
    for key in Wild.book.limits:
        mark(key in keys or key in Wild.Wings.LIMITS,"missing "+key)
    for i in ids.size():
        var a=Frames.sculpt(ids[i])
        var b=Frames.sculpt(ids[(i+7)%ids.size()])
        var label=ids[i]+" + "+ids[(i+7)%ids.size()]
        var json_a=JSON.stringify(a)
        var json_b=JSON.stringify(b)
        for section in G.REGIONS:
            var selected={}
            selected[section]=1.
            var g=G.weave(a,b,selected)
            mark(not g.is_empty(),label+" "+section+" compose")
            if not g:continue
            var clean=Design.clean(g)
            mark(g.recursive_equal(clean,32),label+" "+section+" canonical")
            for key in G.FIELDS[section]:
                var from=b.form if key in b.form else b
                var to=g.form if key in g.form else g
                mark(to[key]==from[key],label+" "+section+" "+key)
            for key in G.KEYS.get(section,[]):mark(g[key]==b[key],label+" "+section+" "+key)
            if section in G.SLOTS:
                var slot=G.SLOTS[section]
                mark(g.form[slot]==b.form[slot],label+" slot "+slot)
            if section=="frame":mark(g.spine==b.spine,label+" spine")
            if section not in ["feet","limbs","extras"]:
                mark(g.decorations==a.decorations,label+" decorations")
            if section not in ["feet","limbs","back","tail","mouth","crown","extras"]:
                mark(Parts.loadout(a,Wild.book.slots)==Parts.loadout(g,Wild.book.slots),label+" no additional cost")
            var half=G.weave(a,b,selected,.54)
            mark(Design.clean(half)==half,label+" partial")
            mark(G.weave(a,b,selected,.0)==a,label+" unchanged")
        var result=G.weave(a,b,every)
        mark(result.form==b.form,label+" full form")
        mark(result.joints==b.joints,label+" full joints")
        mark(result.spine==b.spine,label+" full spine")
        mark(json_a==JSON.stringify(a) and json_b==JSON.stringify(b),label+" immutable")
        if i%3==0:
            var piece=G.weave(a,b,{"limbs":.72,"senses":1.,"back":.51,"mouth":.8,"extras":1.})
            var mesh=Sculpt.new().run(piece,2)
            mark(mesh.verts>=500 and mesh.mesh.get_aabb().size.is_finite(),label+" final mesh")
    print("Shapes evaluated ",total)

func joins():
    var a=Founder.design("stalker")
    var b=Frames.sculpt("horn")
    var c=Frames.sculpt("dust")
    var side=Design.ornament("spikes",false,0)
    side.zone="leg3"
    a.decorations=[side]
    a.marks=[{"surface":4,"brush":"scar","ink":"#abcdee","points":[.7,.2],"size":.17,"strength":.7,"mirrored":false}]
    var sheet=PackedByteArray()
    sheet.resize(G.Relief.SIZE)
    sheet.fill(G.Relief.ZERO)
    sheet[83]=201
    a.relief={"4":G.Relief.VERSION+Marshalls.raw_to_base64(sheet.compress(FileAccess.COMPRESSION_ZSTD))}
    a=Design.clean(a)
    var g=G.weave(a,b,{"limbs":1.})
    mark(g.form.feet=="six" and g.relief.get("6")==a.relief["4"],"forearm sculpt")
    mark(g.marks[0].surface==6 and g.decorations[0].zone=="leg5","forearm tattoo and mounts")
    g=G.weave(g,c,{"limbs":1.,"feet":1.})
    mark(g.form.feet!="six" and g.relief==a.relief and g.marks==a.marks and g.decorations==a.decorations,"restored surfaces")
    var branch=Design.ornament("horns",true,0)
    var d=Design.ornament("spikes",false,1)
    d.site={"parent":0,"flip":false,"at":[.0,.5,.1],"normal":[1.,.0,.0],"axis":[.0,.0,1.],"weights":[.0,.0,.0]}
    b.decorations=[branch,d,Design.ornament("lure",true,2)]
    b=Design.clean(b)
    mark(b.decorations[1].has("site") and G.branches(b).size()==2,"branch fixture")
    g=G.weave(a,b,{"extras":1.},1.,[0])
    mark(g.decorations.size()==3 and g.decorations[2].get("site",{}).get("parent")==1,"linked graft roots follow")
    var alt=G.weave(a,b,{"extras":1.},1.,[2])
    mark(alt.decorations.size()==2 and alt.decorations[1].type=="lure","single graft")
    for i in 31:a.decorations.append(Design.ornament("feather",true,i))
    mark(G.weave(a,b,{"extras":1.}).is_empty(),"capacity")
    mark(G.weave(a,b,{"head":1.}).decorations.size()==32,"keeps all parts")

func settle(tag:String):
    e.s.resolve_surface()
    await capture(tag)

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics:
        inspect_shapes()
        joins()
    e=Editor.new()
    add_child(e)
    var world=World.new()
    e.lineups.stock=world.stock
    e.lineups.discovered=["ridgeback","grazer","vesper","solstice","redwind","glint","leviathan"]
    var origin=Founder.design("stalker")
    e.testable=true
    e.setup({"model":origin,"name":"Veyr","owned":Wild.book.defaultParts,"dna":30},1)
    e.w.versions.append({"model":Frames.sculpt("jet"),"name":"Crestfin"})
    e.s.stopped=true
    var p=e.inherit_parts
    var DNA=e.w.dna
    await settle("borrow-start")
    e.act("borrow")
    mark(e.modal=="inherit" and not e.fixed.visible and e.s.visible,"studio open")
    await settle("borrow-skull")
    mark(p.draft!=origin and p.draft.cranium==p.source.cranium and e.w.draft==origin,"preview")
    mark(p.subjects.size()==Frames.profiles().size()+e.lineups.discovered.size()+1,"inventory")
    e.act("inherit:pick")
    e.act("inherit:tab_Wildlife")
    await settle("borrow-species")
    mark(p.selecting and p.listing.size()==7,"wildlife")
    var chosen=p.listing[1]
    e.act("inherit:pick"+str(chosen))
    e.act("inherit:reset")
    e.act("inherit:zone_frame")
    p.track.value=.67
    e.act("inherit:zone_crown")
    e.act("inherit:zone_tail")
    e.act("inherit:zone_senses")
    e.act("inherit:zone_coat")
    p.track.value=.46
    e.act("inherit:pose_Walk")
    await settle("borrow-combined")
    var draft=p.draft.duplicate(true)
    mark(draft==e.s.actor.g and is_equal_approx(p.zones.frame,.67) and is_equal_approx(p.zones.coat,.46),"draft measurements")
    e.act("inherit:look_source")
    await settle("borrow-source")
    mark(e.s.actor.g==p.source and e.w.draft==origin,"show source")
    e.act("inherit:look_original")
    e.s.resolve_surface()
    mark(e.s.actor.g==origin and p.draft==draft,"before")
    e.act("inherit:look_blend")
    e.s.resolve_surface()
    mark(e.s.actor.g==draft and e.s.action=="Walk","preview")
    var exact=e.s.actor.body.mesh
    e.act("inherit:keep")
    await settle("borrow-keep")
    mark(not e.modal and e.fixed.visible and e.w.draft==draft and e.w.dna==DNA and e.w.prior.size()==1,"single undo edit")
    mark(e.s.actor.body.mesh==exact,"mesh retained")
    e.act("undo")
    mark(e.w.draft==origin,"undo")
    e.act("redo")
    mark(e.w.draft==draft,"redo")
    e.act("borrow")
    e.act("inherit:pick")
    e.act("inherit:tab_Saved")
    e.act("inherit:pick"+str(p.listing[-1]))
    e.act("inherit:reset")
    e.act("inherit:zone_back")
    e.s.resolve_surface()
    mark(p.draft.form.back=="wings" and p.source_token=="Crestfin","saved anatomy")
    e.act("inherit:keep")
    mark(e.w.price>0 and e.w.restriction and e.w.dna==DNA,"locked part retained")
    e.act("undo")
    e.act("browse_forms")
    e.act("forms:wild")
    e.act("forms:ridgeback")
    await settle("borrow-epic-book")
    e.act("forms:inherit")
    e.act("inherit:reset")
    for zone in ["mouth","limbs","back"]:e.act("inherit:zone_"+zone)
    e.act("inherit:pose_Bite")
    e.s.stopped=true
    e.s.clock=.43
    await settle("borrow-bite")
    mark(p.draft.get("ridgeBill",false) and p.draft.get("colossus",false) and p.draft.get("bracers",false),"epic")
    e.act("cancel_modal")
    e.s.resolve_surface()
    mark(e.w.draft==draft and e.s.actor.g==draft and e.fixed.visible and not e.modal,"cancel")
    e.act("browse_forms")
    e.act("forms:wild")
    e.act("forms:grazer")
    await settle("borrow-relative")
    e.act("cancel_modal")
    print("Inheritance ",total," checks, ",errors," failures")
    get_tree().quit(int(errors>0))

