extends "res://tests/grafts.gd"
var desired=["organ","crown","nose","ears","wings","pads","digits","tailtip"]
var achieved={}
var stored={}
var angles={"Head":["organ","crown","nose","ears"],"Side":["wings"],"Paws":["digits","pads"],"Tail":["tailtip"]}

func surface_hit(interest:Array):
    var avatar=e.s.actor
    var data=avatar.sculpt.data
    var score={}
    for section in avatar.sculpt.surfaces:
        if not section.has("organ") or section.organ.surface not in interest:continue
        var key=section.organ.surface
        var jump=3*maxi(1,roundi(section.triangles/1200.))
        for index in range(section.first,section.first+section.triangles,jump):
            var pos=Vector3.ZERO
            for j in 3:
                var id=data.indices[index+j]
                var offset=id*4
                pos+=avatar.bound(data.verts[id],Vector3(data.bones[offset],data.bones[offset+1],data.weights[offset+1]))/3.
            var p=e.s.mapped(pos)
            var sample=e.s.hit(p,"stack")
            if sample.get("site",{}).get("surface")!=key:continue
            var rank=pos.z if key=="organ" else -pos.x if key in ["wings","ears"] else pos.y
            if score.get(key,-100.)>rank:continue
            score[key]=rank
            achieved[key]=sample
            var px=p*Vector2(e.s.viewport3.size)/e.s.size
            var camera=e.s.camera
            var ray=e.s.hit_cache.stack.mesh.intersect_ray(camera.project_ray_origin(px)-avatar.position,camera.project_ray_normal(px))
            stored[key]=[p,ray.position]
    print("Visible ",score.keys())

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    var g=Wild.book.base.duplicate(true)
    g.form.mouth="pick"
    g.form.back="wings"
    g.form.crown="horn"
    g.nose="leaf"
    g.earType="point"
    g.form.feet="claws"
    g.fanSize=1.04
    e.setup({"model":g,"name":"Spearwing","owned":Wild.book.defaultParts,"dna":231},6,"Details")
    e.s.stopped=true
    for cam in angles:
        e.s.show_angle(cam)
        await capture("socket-"+cam)
        surface_hit(angles[cam])
    var missing=desired.filter(func(a):return not achieved.has(a))
    if missing:push_error("No contact "+str(missing));get_tree().quit(1);return
    for key in desired:
        var type={"organ":"lure","crown":"horns","nose":"barbs","ears":"feather","tailtip":"feather","digits":"talon","pads":"scales","wings":"eyes"}[key]
        e.mirror=key not in ["organ","crown","tailtip"]
        e.place_detail(type,achieved[key])
        e.w.selected.size=.315 if key not in ["tailtip","organ","ears","wings"] else .537
        e.w.selected.tilt=.017
        e.changed()
        await capture("socket-"+key)
        var a=e.s.actor
        var k=e.w.picked
        var hit=a.bound(a.r.mounts[k][0].origin,a.r.anchors[k][0])
        var error=hit.distance_to(stored[key][1])
        print(key,"   delta ",error,"   ",a.r.anchors[k])
        assert(error<.0071)
    var orig=e.s.actor.r.mounts[0][0].origin
    var paw=e.s.actor.r.mounts[5][0].origin
    e.w.start()
    e.change_held("mouthDepth",1.411)
    e.change_held("pawSize",1.368)
    e.end_edit()
    e.s.show_angle("Head")
    await capture("socket-extended")
    var a=e.s.actor
    var end=a.r.mounts[0][0].origin
    var goal=a.r.mounts[5][0].origin
    print("Bill moved ",end.distance_to(orig),"   paw ",goal.distance_to(paw))
    assert(end.distance_to(orig)>.237 and goal.distance_to(paw)>.02)
    var clean=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft)))
    assert(clean.decorations.size()==desired.size() and clean.decorations.all(func(d):return d.has("site") and d.site.parent==-1))
    var performer=Beast.new()
    add_child(performer)
    for lod in 3:
        performer.rebuild(clean,lod)
        var r=performer.r
        assert(r.mounts[0][0].origin.distance_to(end)<.001)
        assert(r.mounts[5][0].origin.distance_to(goal)<.001)
        for t in 16:
            performer.phase=t*PI/8.
            performer.walking=1.
            performer.run=t/16.
            performer.glide=t>9
            performer.bite=.5-.5*cos(t*PI/8)
            performer.animate(t*.11)
            assert(performer.pose.all(func(mat):return mat.is_finite()))
            for i in desired.size():
                for j in r.mounts[i].size():
                    var p=a.r.mounts[i][j].origin
                    assert(r.mounts[i][j].origin.distance_to(p)<.001)
    clean.form.mouth="sip"
    clean.form.back="plates"
    clean.form.feet="six"
    clean.form.crown="cap"
    performer.rebuild(clean,1)
    e.act("action:Glide")
    e.s.show_angle("Whole")
    e.s.stopped=true
    await capture("socket-glide")
    print("Socket tests done ",desired.size()," regions / 3 mesh levels")
    get_tree().quit()

