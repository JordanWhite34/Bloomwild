extends "res://tests/editor.gd"
const Sculpt=preload("res://actors/sculpt.gd")
var checks=0
var failures=0

func check(ok:bool,why:String):
    checks+=1
    if not ok:
        failures+=1
        push_error(why)

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    var seed=Wild.book.base.duplicate(true)
    e.setup({"name":"Reed","model":seed,"dna":115,"owned":Wild.book.defaultParts},5)
    var s=e.s
    var mesh=s.actor.body.mesh
    var origin=e.w.draft.duplicate(true)
    var original=s.actor.r
    e.w.start()
    var start=Time.get_ticks_usec()
    for i in 18:
        e.change_held("forearm",1.021+.021*i)
        s._process(.002)
    print("Queued 18 slider samples in ",(Time.get_ticks_usec()-start)*.001," ms")
    check(s.sizes.issued==18 and s.sizes.busy(),"Worker requests")
    check(s.sizes.waiting.is_empty() or s.sizes.waiting.lod==1,"Draft detail")
    check(s.actor.sculpt.lod!=2,"No distance proxy")
    var window=s.sizes.work_id
    check(window<18,"Repeated input was coalesced")
    var t=s.t
    s._process(.018)
    check(s.t>t,"Animation continues while fitting")
    e.finish_slide()
    s._process(.008)
    check(s.adjusting() and not s.editing,"Full solution running")
    s.resolve_surface()
    check(not s.adjusting() and not s.pending,"Final solution flushed")
    check(s.sizes.issued==19 and s.sizes.published==19,"Latest request published")
    check(s.sizes.late>0,"Older samples discarded on slider release")
    check(s.actor.sculpt.lod==0 and s.actor.body.mesh!=mesh,"New high detail mesh")
    check(s.actor.g.recursive_equal(e.w.draft,32),"Latest anatomy")
    var final=s.actor.body.mesh
    var ref=Sculpt.new().run(e.w.draft.duplicate(true)).mesh.surface_get_arrays(0)
    var latest=final.surface_get_arrays(0)
    for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_INDEX]:
        check(ref[key]==latest[key],"Production match "+str(key))
    e.act("undo")
    s._process(.012)
    check(s.actor.g.recursive_equal(origin,32),"Undo exact values")
    check(mesh==s.actor.body.mesh and s.actor.r!=original,"Private rig, reused mesh")
    e.act("redo")
    s._process(.012)
    check(s.actor.body.mesh==final and s.samples.hits>=2,"Redo through cache")
    e.w.start()
    e.change_held("frontLength",1.334)
    s._process(.006)
    e.change_held("frontLength",e.w.before.state.model.frontLength)
    e.finish_slide()
    s._process(.006)
    check(s.actor.body.mesh==final,"Back to exact start during drag")
    s.resolve_surface()
    check(s.actor.body.mesh==final and not s.adjusting(),"Old sample cannot overwrite cache")
    e.w.start()
    e.change_held("forearm",.715)
    s._process(.006)
    e.finish_slide()
    s._process(.006)
    e.act("undo")
    s._process(.006)
    check(s.actor.body.mesh==final and not s.adjusting(),"Undo while worker is active")
    e.w.add("strider",true)
    e.w.add("feather",true)
    e.changed()
    s.resolve_surface()
    var shaped=s.actor.body.mesh
    var rig=s.actor.r
    var moved=rig.mounts[0][0]
    var tips=rig.carriers[0][0].chain.points
    var city=s.samples.recall(s.model)
    check(not city.is_empty(),"Articulated preview cached")
    s.install(city)
    check(s.actor.r!=rig and s.actor.body.mesh==shaped,"Fitted limb has private rig")
    check(s.actor.r.mounts[0][0].is_equal_approx(moved),"Fitted limb keeps position")
    for pair_id in s.actor.r.carriers.size():
        for idx in s.actor.r.carriers[pair_id].size():
            var new_site=s.actor.r.carriers[pair_id][idx]
            var old_site=rig.carriers[pair_id][idx]
            if new_site.has("first"):check(new_site.first==old_site.first,"Offset for ornament picking")
            if new_site.has("chain"):check(new_site.chain.section==old_site.chain.section,"Shoe range")
    check(s.actor.r.carriers[0][0].chain.points==tips,"Fitted limb keeps geometry")
    for i in 32:
        s.actor.walking=1.
        s.actor.phase=.193*i
        s.actor.animate(.02*i)
        check(s.actor.pose.back().is_finite(),"Animating recalled limb")
    var testdata=s.samples.recall(s.model)
    testdata.rig.g.marks.append({})
    check(s.actor.g.marks.is_empty() and e.w.draft.marks.is_empty(),"No mutable paint references")
    # The canvas and shape stay independent for a reused variant.
    check(not testdata.has("coat_canvas"),"Canvas isolated")
    var cache=s.samples
    for i in 9:
        var draft=e.w.draft.duplicate(true)
        draft.thigh=.746+.04*i
        var pack=testdata.duplicate(false)
        pack.rig=Sculpt.Physique.new(draft)
        cache.remember(pack)
        check(cache.count<=cache.MAX_VERTICES and cache.lru.size()<=cache.MAX_DESIGNS,"Bounded designer cache")
    check(not cache.recall(origin),"Oldest entry evicted")
    e.change_held("thigh",1.137)
    s._process(.01)
    check(s.sizes.busy(),"Work running at close")
    e.free()
    print("Sliding anatomy ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

