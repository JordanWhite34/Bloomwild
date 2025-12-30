extends "res://tests/editor.gd"

# The save tests are in-memory JSON round trips. Only an explicit
# --qa --frames request on a graphical display writes the preview photos.
const Design=preload("res://simulation/designs.gd")
const Beast=preload("res://actors/beast.gd")
const World=preload("res://simulation/simulation.gd")
const Population=preload("res://world/population.gd")
const STEP=1./60.
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Wings check failed: "+label)

func preview(tag:String):
    e.s.stopped=true
    e.s.initial=true
    e.s.dirty=true
    e.s.t=1.23
    await capture("wing-"+tag)

func point(actor,data:Dictionary,i:int)->Vector3:
    var k=i*4
    return actor.bound(data.verts[i],Vector3(data.bones[k],data.bones[k+1],data.weights[k+1]))

func reach(actor)->float:
    var d=actor.sculpt.data
    var w=.0
    for s in actor.sculpt.surfaces:
        if s.get("organ",{}).get("surface")!="wings":continue
        for i in range(s.organ.base,s.organ.base+s.organ.count):
            w=maxf(w,absf(point(actor,d,i).x))
    return w

# Anchor a child using the same material-space interpolation as the editor.
func attachment(actor,web:bool)->Dictionary:
    var d=actor.sculpt.data
    var first=-1
    var count=0
    var surface={}
    if web:
        surface=actor.sculpt.handles[0]
        first=surface.begin
        count=surface.end-first
    else:
        for piece in actor.sculpt.surfaces:
            if piece.get("organ",{}).get("surface")=="wings":
                surface=piece.organ
                first=piece.first
                count=piece.triangles
                break
    if first<0:return {}
    var best=-INF
    var index=-1
    var sample=Vector3.ZERO
    for i in range(first,first+count,3):
        var p=(d.verts[d.indices[i]]+d.verts[d.indices[i+1]]+d.verts[d.indices[i+2]])/3.
        if p.x-.53*p.z>best:
            best=p.x-.53*p.z
            index=i
            sample=p
    var mix=Vector3.ONE/3.
    var site=Design.Grafts.hit(actor.r.carriers[0][0],surface,index,d,mix,actor.g.decorations[0]) if web else Design.Grafts.native_hit(surface,-1,index,d,mix,actor.r)
    return {"socket":site,"position":sample}

func grafts(g:Dictionary,web:bool):
    var b=Beast.new()
    add_child(b)
    b.rebuild(g)
    var hit=attachment(b,web)
    check(not hit.is_empty(),"graft target")
    if not hit:
        b.queue_free()
        return
    var id=g.decorations.size()
    var item=Design.ornament("feather",true,id)
    item.merge(hit.socket,true)
    item.size=.337
    g.decorations.append(item)
    var saved=Design.clean(JSON.parse_string(JSON.stringify(g)))
    check(saved.decorations[id].has("site"),"socket survives export")
    var origin=hit.position
    for lod in 3:
        b.rebuild(saved,lod)
        var r=b.r
        var at=r.mounts[id][0].origin
        var other=r.mounts[id][1].origin
        check(origin.distance_to(at)<.003,"socket position at LOD "+str(lod))
        check(at.distance_to(other*Vector3(-1,1,1))<.003,"paired socket")
        var fixed=r.anchors[id][0]
        var valid=true
        var moved=.0
        var start=Vector3.ZERO
        for i in 48:
            b.glide=i>4 and i<29
            b.air=1. if b.glide else 0.
            b.animate(STEP*i)
            var p=b.bound(at,fixed)
            if i==0:start=p
            valid=valid and p.is_finite() and b.pose.all(func(t):return t.is_finite())
            moved=maxf(moved,p.distance_to(start))
        check(valid and moved>.2,"moving feather")
        if web:
            var slot=r.carriers[0][0]
            check(slot.count==2 and fixed.x in [float(slot.start),float(slot.start+1)],"wrist skin")
        else:check(fixed.x in [26.,27.,38.,39.],"wing skin")
    if not web:
        saved.wingProfile="broad"
        saved.wingSweep=.34
        saved.backSize=1.56
        b.rebuild(saved,1)
        check(b.r.mounts[id][0].origin.distance_to(origin)>.117,"graft follows a changed profile")
    b.queue_free()

func player_glide(g:Dictionary):
    var w=World.new()
    w.player.model=g
    w.refresh_stats()
    var pop=Population.new()
    add_child(pop)
    pop.hero=Beast.new()
    pop.add_child(pop.hero)
    pop.footprint.resize(6)
    pop.grow(w)
    w.act("jump")
    var unfolded=false
    var between=false
    var safe=true
    for i in 152:
        w.update(STEP,Vector2(.0,1.),false,i<83)
        pop.player(w,STEP)
        var v=pop.hero.spread
        between=between or v>.05 and v<.96
        unfolded=unfolded or w.b.glide and v>.998
        safe=safe and pop.hero.pose.all(func(t):return t.is_finite())
    check(w.has_wings() and unfolded and between,"opens through a real jump")
    check(safe and not w.b.glide and pop.hero.spread==.0 and w.b.jump==.0,"settles after touchdown")
    pop.queue_free()

func recovered_mount(g:Dictionary):
    var sculpt=Beast.Sculpt.new()
    sculpt.run(g,0,false,true)
    var section=sculpt.organs.wings
    var half=section.count>>1
    var previous=Wild.Wings.FIRST_WING
    check(half>previous and half<previous*2,"underwing vertex range")
    var old_item=Design.ornament("feather",true,0)
    for j in 2:
        var shift=j*previous
        # Save data from a primary, an elbow and the tip of its covert.
        for id in [18,284,1764,previous-3]:
            old_item.site={"parent":-1,"surface":"wings","key":"wing_feathers","ids":[id+shift,id+shift+1,id+shift+2],"mix":[.31,.54,.15],"flip":false}
            var point=Vector3.ZERO
            for k in 3:
                point+=sculpt.verts[section.base+j*half+id+k]*old_item.site.mix[k]

            var frame=Design.Grafts.native_frame(sculpt,old_item,0)
            check(not frame.is_empty() and point.distance_to(frame[0].origin)<.0001,"restored feather socket "+str(j)+" "+str(id))
            check(old_item.site.key=="wing_feathers","legacy recipe unchanged")
        var i=section.base+half*j+previous+41
        var reference=sculpt.verts[i]
        old_item.site={"parent":-1,"surface":"wings","key":Wild.Wings.ORGAN,"ids":[i-section.base,i-section.base,i-section.base],"mix":[1.,0.,0.],"flip":false}
        var frame=Design.Grafts.native_frame(sculpt,old_item,0)
        check(not frame.is_empty() and reference.distance_to(frame[0].origin)<.0001,"new underside socket")
        var other=Design.Grafts.native_frame(sculpt,old_item,1)
        check(not other.is_empty() and sculpt.verts[i+half*(1-2*j)].distance_to(other[0].origin)<.0001,"underside opposite")
    old_item.site.key="wing_feathers"
    old_item.site.ids=[previous*2,previous+31,0]
    check(Design.Grafts.native_frame(sculpt,old_item,0).is_empty(),"invalid legacy feather socket")

func extremes():
    var g=Wild.book.base.duplicate(true)
    g.form.back="wings"
    recovered_mount(g)
    var order={}
    for profile in Wild.Wings.PROFILES:
        g.wingProfile=profile
        for which in [1,2]:
            for key in ["backSize","wingChord","wingSweep","primaries"]:
                g[key]=Wild.book.limits[key][which]
            for lod in 3:
                g.wingTips=Wild.Wings.TIPS.keys()[lod]
                var rows=Beast.Sculpt.new()
                rows.rig_only(g,lod)
                Wild.Wings.new(g).feathers(rows)
                var n=rows.verts.size()
                var stable=n>0 and rows.indices.size()%3==0
                if not order.has(lod):order[lod]=n
                stable=stable and n==order[lod]
                var root=rows.r.wings[0]+rows.r.wings[1]
                for i in range(0,n/2,7):
                    var q=rows.verts[i+n/2]*Vector3(-1,1,1)
                    q.x+=root.x
                    var j=4*i
                    stable=stable and rows.verts[i].is_finite() and rows.normals[i].is_normalized()
                    stable=stable and q.distance_to(rows.verts[i])<.001
                    stable=stable and rows.bones[j]==26 and rows.bones[j+1]==38
                    stable=stable and absf(rows.weights[j]+rows.weights[j+1]-1.)<.0001
                check(stable,profile+" skin at LOD "+str(lod))

func compatibility():
    var old=Wild.book.base.duplicate(true)
    old.form.back="wings"
    for key in ["wingProfile","wingTips","wingChord","wingSweep","primaries"]:old.erase(key)
    var migrated=Design.clean(old)
    check(migrated.wingChord==1. and migrated.wingTips=="split","legacy appearance defaults")
    old.wingProfile=99
    old.wingTips="invalid"
    old.wingSweep=INF
    old.wingChord=51.
    var clamped=Design.clean(old)
    check(clamped.wingProfile=="broad" and clamped.wingTips=="split" and clamped.wingSweep==.0 and clamped.wingChord==Wild.Wings.LIMITS.wingChord[2],"invalid appearance")
    var item=Design.ornament("feather",true,0)
    item.site={"parent":-1,"surface":"wings","key":"wing_wings","ids":[177,178,179],"mix":[.31,.54,.15],"flip":false}
    migrated.decorations.append(item)
    var actor=Beast.new()
    add_child(actor)
    actor.rebuild(migrated,1)
    check(actor.r.anchors[0][0].x in [26.,27.,38.,39.],"legacy feather mount")
    actor.queue_free()
    var pop=Population.new()
    add_child(pop)
    for species in ["zephyr","redwind","solstice"]:
        for level in [1,2]:
            var source=pop.model(species,level)
            var mesh=source.mesh
            check(mesh.get_surface_count()==1 and mesh.get_meta("wing_surface","")==Wild.Wings.ORGAN,"population "+species)
    pop.queue_free()

func _ready():
    graphics=Wild.test_run and "--frames" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
    compatibility()
    extremes()
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Veyr","owned":Wild.book.defaultParts,"dna":118},6,"Traits")
    e.act("slot:back")
    e.act("part:wings")
    await preview("spread")
    var b=e.s.actor
    var full=reach(b)
    check(b.glide and b.spread==1. and full>2.6,"live preview")
    var cost=e.w.price
    var stats=Wild.stats(e.w.draft,6)
    e.act("action:Idle")
    await preview("fold")
    check(reach(b)<.61*full and b.spread==.0,"folds along the flanks")
    e.act("wingProfile:taper")
    e.act("wingTips:finger")
    e.act("sculpt_wings")
    await preview("taper")
    if DisplayServer.get_name()=="headless":
        e.s.pins.clear()
        e.s.morph.landmarks(e.s,"Crest")
    check(e.s.pins.any(func(pin):return pin.key=="backSize"),"direct wingspan")
    check(e.s.pins.any(func(pin):return pin.key=="wingSweep"),"direct sweep")
    e.w.start()
    for key in ["backSize","wingChord","wingSweep","primaries"]:
        var lim=e.w.limit(key)
        e.change_held(key,lim[2])
    e.end_edit()
    await preview("large")
    check(reach(b)>full*1.35,"span and primaries")
    check(e.w.price==cost and Wild.stats(e.w.draft,6)==stats,"appearance never changes costs or stats")
    e.act("undo")
    check(e.w.draft.primaries==1.,"undo sliders")
    e.act("redo")
    check(e.w.draft.wingChord==Wild.Wings.LIMITS.wingChord[2],"redo sliders")
    e.act("undo")
    e.act("wingProfile:swept")
    e.act("wingTips:round")
    var g=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft)))
    check(g.wingProfile=="swept" and g.wingTips=="round","keeps profile and tips")
    player_glide(g)
    grafts(g,false)
    e.act("page:Traits")
    e.act("slot:back")
    e.act("part:smooth")
    e.act("page:Details")
    e.act("detail:membrane")
    await preview("web")
    check(e.s.action=="Glide" and b.r.living.size()==2 and b.r.joint_count==4,"mirrored glider")
    check(e.arrows.has("d_stretch") and e.arrows.has("d_bend"),"web controls")
    var glider=Design.clean(e.w.draft)
    e.act("action:Idle")
    await preview("web-fold")
    player_glide(glider)
    grafts(glider,true)
    print("Wings ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
