extends Node3D
const Sculpt=preload("res://actors/sculpt.gd")
const Founders=preload("res://simulation/founders.gd")
const Population=preload("res://world/population.gd")
const World=preload("res://simulation/simulation.gd")
const Beast=preload("res://actors/beast.gd")
var checks=0
var failed=0
var compile_time=0
var load_time=0
var sample_time=0

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    failed+=1
    push_error("Hatch • "+label)

func compare(a,b,id:String):
    var p=a.body.mesh.surface_get_arrays(0)
    var q=b.body.mesh.surface_get_arrays(0)
    for idx in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,
            Mesh.ARRAY_COLOR,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1]:
        check(p[idx]==q[idx],id+" mesh channel "+str(idx))
    # The baked founders come from another processor. Normalizing can
    # round the last few bits of a normal differently.
    var n0=p[Mesh.ARRAY_NORMAL]
    var n1=q[Mesh.ARRAY_NORMAL]
    var bend=.0 if n0.size()==n1.size() else INF
    for i in mini(n0.size(),n1.size()):bend=maxf(bend,n0[i].distance_to(n1[i]))
    check(bend<.00015,id+" normals "+str(bend))
    for j in 5:
        for actor in [a,b]:
            actor.phase=.417+TAU/5.*j
            actor.walking=.938
            actor.run=.471
            actor.bite=sin(.771*j)
            actor.glance=.337*cos(1.72*j)
            actor.ground_enabled=false
            actor.animate(1.751*j)
        check(a.pose.size()==b.pose.size(),id+" bone count")
        var error=.0
        for i in range(0,p[Mesh.ARRAY_VERTEX].size(),127):
            var bind=Vector3(p[Mesh.ARRAY_BONES][i*4],p[Mesh.ARRAY_BONES][i*4+1],p[Mesh.ARRAY_WEIGHTS][i*4+1])
            var pt=p[Mesh.ARRAY_VERTEX][i]
            error=maxf(error,a.bound(pt,bind).distance_to(b.bound(pt,bind)))
        check(error<.000031,id+" skinned error "+str(error))

func _ready():
    var w=World.new()
    var herd=Population.new()
    add_child(herd)
    herd.setup(w)
    var studio=Beast.new()
    add_child(studio)
    var hero=herd.hero
    var founder=hero.body.mesh
    var animals=0
    for id in Founders.KIN:
        var form=Founders.design(id)
        var t=Time.get_ticks_usec()
        studio.rebuild(form.duplicate(true),0)
        compile_time+=Time.get_ticks_usec()-t
        w.player.model=form.duplicate(true)
        t=Time.get_ticks_usec()
        herd.grow(w)
        load_time+=Time.get_ticks_usec()-t
        check(herd.field_source in ["preview","founder"],id+" matches cache "+herd.field_source)
        check(hero.r!=studio.r,id+" independent pose")
        check(hero.body.mesh.get_meta("blueprint")==Wild.recipe_key(form),id+" immutable blueprint")
        compare(hero,studio,id)
        w.player.model=Founders.Design.clean(form)
        t=Time.get_ticks_usec()
        herd.grow(w)
        sample_time+=Time.get_ticks_usec()-t
        check(herd.field_source=="preview",id+" preview after sanitize")
        herd.prepare_player(studio.sculpt)
        herd.grow(w)
        check(herd.field_source=="studio" and hero.body.mesh==studio.body.mesh,id+" workshop transfer")
        check(hero.r!=studio.r and hero.sculpt!=studio.sculpt,id+" no shared rig state")
        animals+=1
    # Dirty paint or shape edits must not sneak through by mutating the
    # dictionary in place. A coarse slider preview must never ship.
    w.player.model=Founders.design("stalker")
    w.player.model.sensorCurl=.758
    studio.rebuild(w.player.model,0)
    studio.g.sensorCurl=.396
    herd.prepare_player(studio.sculpt)
    herd.grow(w)
    check(herd.field_source=="sculpt" and hero.body.mesh!=studio.body.mesh,"stale editor")
    check(hero.body.mesh!=founder and hero.g.sensorCurl==.396,"distinct form on same foundation")
    studio.rebuild(w.player.model.duplicate(true),1)
    herd.prepare_player(studio.sculpt)
    herd.grow(w)
    check(herd.field_source=="preview" and hero.sculpt.lod==0,"coarse rejected")
    check(herd.studio_mesh==null,"candidate released")
    print(animals," ancestors, reconstruct ",compile_time," us, assets ",load_time," us, same preview ",sample_time," us")
    print("Founder transfer ",checks," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)

