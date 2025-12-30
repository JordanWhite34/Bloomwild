extends "res://tests/wings.gd"

const PAT=preload("res://actors/patagium.gd")

func anatomy():
    var stable={}
    var g=Wild.book.base.duplicate(true)
    g.form.back="wings"
    for profile in PAT.RADII:
        g.flightSurface=profile
        for limit in [0,1,2]:
            for k in PAT.CONTROLS.keys()+["backSize","wingChord","wingSweep"]:
                g[k]=Wild.book.limits[k][limit] if limit else Wild.book.base[k]
            for lod in 3:
                var rows=Beast.Sculpt.new()
                var r=rows.rig_only(g,lod)
                var id=Wild.BONE_NAMES.size()
                var label="%s e%d l%d: "%[profile,limit,lod]
                check(r.patagia.size()==2 and r.joint_count==PAT.JOINTS*2,label+"rig")
                for wing in r.patagia:wing.draw(rows,Vector3(.471,.336,.091))
                var count=rows.verts.size()/2
                var aligned=count>0 and rows.indices.size()%3==0
                if not stable.has(lod):stable[lod]=count
                aligned=aligned and count==stable[lod]
                var twin=true
                var sane=true
                for i in range(0,count,3):
                    var j=i*4
                    var k=j+count*4
                    var at=rows.verts[i]
                    var n=rows.normals[i]
                    sane=sane and at.is_finite() and n.is_normalized()
                    sane=sane and rows.bones[j]>=id and rows.bones[j+1]<id+PAT.JOINTS
                    sane=sane and absf(rows.weights[j]+rows.weights[j+1]-1.)<.0001 and rows.weights[j]>=0.
                    twin=twin and at.distance_to(rows.verts[i+count]*Vector3(-1,1,1))<.003
                    twin=twin and rows.bones[k]-rows.bones[j]==PAT.JOINTS
                check(aligned,label+"fixed topology")
                check(twin,label+"mirrored skeleton")
                check(sane,label+"finite surface, normals and weights")
                if limit==0:print(label,count," verts, ",rows.indices.size()/6," tris per wing")

func display(label:String):
    await preview("membrane-"+label)
    var b=e.s.actor
    print(label," ",b.r.joint_count," joints, ",b.sculpt.verts," verts, ",b.sculpt.polys," tris, reach ",reach(b))

func _ready():
    graphics=Wild.test_run and "--frames" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
    if not graphics:
        inheritance()
        anatomy()
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Veyr","owned":Wild.book.defaultParts,"dna":118},6,"Traits")
    e.act("slot:back")
    e.act("part:wings")
    var price=e.w.price
    var stats=Wild.stats(e.w.draft,6)
    var b=e.s.actor
    for key in PAT.RADII:
        e.act("flightSurface:"+key)
        await display(key)
        check(b.r.patagia.size()==2 and e.s.action=="Glide" and e.w.price==price and stats==Wild.stats(e.w.draft,6),key+" fit and cost")
        check(e.arrows.has("webClaw") and e.arrows.has("wingChord") and not e.arrows.has("primaries"),key+" controls")
        var full=reach(b)
        check(full>2.69 and b.spread>.999,key+" opens in preview")
        e.act("action:Idle")
        if key=="noctule":e.s.yaw=-1.274;e.s.pitch=.162
        await display(key+"-rest")
        check(reach(b)<.51*full and b.spread==.0,key+" parked")
    if not graphics:
        e.act("sculpt_wings")
        await preview("membrane-grip")
        e.s.pins.clear()
        e.s.morph.landmarks(e.s,"Crest")
        for k in ["webClaw","webFingers","wingSweep","backSize"]:
            check(e.s.pins.any(func(pin):return pin.key==k),"direct "+k)
        e.w.start()
        for k in PAT.CONTROLS:e.w.adjust(k,PAT.CONTROLS[k][2])
        e.changed()
        e.act("undo")
        check(e.w.draft.webFingers==1.,"undo fingers")
        e.act("redo")
        check(e.w.draft.webFingers==PAT.CONTROLS.webFingers[2],"redo fingers")
        e.act("undo")
        e.act("page:Traits")
        e.act("slot:back")
        var saved=Design.clean(e.w.draft)
        socket_checks(saved,false)
        launch(saved)
    e.act("part:smooth")
    e.act("page:Details")
    e.act("detail:membrane")
    var cost=e.w.price
    e.act("membraneType:drake")
    await display("placed")
    check(e.w.selected.membraneType=="drake" and e.w.price==cost,"placed pair")
    check(b.r.joint_count==PAT.JOINTS*2 and b.r.carriers[0][0].has("patagium"),"live mount")
    check(e.arrows.has("d_webFingers") and e.arrows.has("d_phase"),"placed controls")
    if not graphics:
        var placed=Design.clean(e.w.draft)
        socket_checks(placed,true)
        launch(placed)
    print("Patagia ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)


func socket_checks(model:Dictionary,placed:bool):
    var b=Beast.new()
    add_child(b)
    var g=Design.clean(model)
    b.rebuild(g)
    var hit=attachment(b,placed)
    check(not hit.is_empty(),"socket targeting")
    if not hit:return
    var id=g.decorations.size()
    var child=Design.ornament("feather",true,id)
    child.merge(hit.socket,true)
    child.size=.339
    g.decorations.append(child)
    var saved=Design.clean(JSON.parse_string(JSON.stringify(g)))
    check(saved.decorations[id].has("site"),"restores material-space socket")
    if placed:
        check(saved.decorations[id].get("site",{}).get("guide",{}).get("key")==PAT.ORGAN,"graft triangle")
    for lod in 3:
        b.rebuild(saved,lod)
        var rig=b.r
        var at=rig.mounts[id][0].origin
        var other=rig.mounts[id][1].origin
        var fix=rig.anchors[id][0]
        var twin=rig.anchors[id][1]
        check(at.distance_to(hit.position)<.003 and at.distance_to(other*Vector3(-1,1,1))<.005,"mirrored anchors at LOD "+str(lod))
        check(fix.x>=Wild.BONE_NAMES.size() and absf(fix.x-twin.x)==PAT.JOINTS,"paired local joints")
        var previous=Vector3.ZERO
        var healthy=true
        var active=false
        for frame in 44:
            b.glide=frame>4 and frame<28
            b.air=1. if b.glide else .0
            b.wing_beat=1. if b.glide else .0
            b.animation_phase=TAU*2.32*STEP*frame
            b.animate(frame*STEP)
            var pos=b.bound(at,fix)
            var distance=previous.distance_to(pos)
            healthy=healthy and pos.is_finite() and b.pose.all(func(t):return t.is_finite() and absf(t.basis.determinant())>.00001)
            if frame and distance>.047:active=true
            previous=pos
        check(healthy and active,"child follows a flapping digit")
    if placed:
        saved.decorations[0].membraneType="sail"
        saved.decorations[0].webFingers=1.233
    else:
        saved.flightSurface="drake"
        saved.webFingers=1.236
        saved.wingSweep=.259
    b.rebuild(saved,1)
    var updated=b.r.mounts[id][0].origin
    check(updated.distance_to(hit.position)>.138,"child follows new profile")
    var only=Beast.Sculpt.new().rig_only(saved,2)
    check(only.mounts[id][0].origin.distance_to(updated)<.003,"skeleton-only copy")
    b.queue_free()

func launch(model:Dictionary):
    var w=World.new()
    w.p.level=4
    w.p.stage=3
    w.player.model=Design.clean(model)
    w.player.model.technique="rise"
    w.player.stamina=100.
    w.refresh_stats()
    var population=Population.new()
    add_child(population)
    population.hero=Beast.new()
    population.add_child(population.hero)
    population.footprint.resize(6)
    population.grow(w)
    w.act("technique")
    check(w.has_wings() and w.special.active=="rise" and w.b.vy>10. and w.player.stamina==78.,"Launch uses 22 stamina")
    var beat=.0
    var airborne=false
    var apex=.0
    for i in 172:
        w.update(STEP,Vector2.UP,false,i<97)
        population.player(w,STEP)
        beat=maxf(beat,population.hero.wing_beat)
        apex=maxf(apex,w.b.jump)
        airborne=airborne or w.b.glide and population.hero.spread>.99
    check(airborne and beat>.64 and apex>2.3,"launch into glide")
    check(not w.b.glide and population.hero.spread==.0 and w.b.jump==.0,"automatic landing and folding")
    population.queue_free()

func inheritance():
    var before=Wild.book.base.duplicate(true)
    before.erase("flightSurface")
    for key in PAT.CONTROLS:before.erase(key)
    before.form.back="wings"
    before.decorations=[{"type":"membrane","mirrored":true}]
    var g=Design.clean(before)
    check(g.flightSurface=="feather" and g.decorations[0].membraneType=="plain","previous designs stay unchanged")
    g.flightSurface=123
    g.decorations[0].membraneType="unknown"
    for key in PAT.CONTROLS:
        g[key]=1.e5
        g.decorations[0][key]=INF
    g=Design.clean(g)
    check(g.flightSurface=="feather" and g.decorations[0].membraneType=="plain","unknown profiles reset")
    for key in PAT.CONTROLS:
        check(g[key]==PAT.CONTROLS[key][2] and g.decorations[0][key]==PAT.CONTROLS[key][3],key+" sanitised")

