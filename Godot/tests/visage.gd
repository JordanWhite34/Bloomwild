extends Node
const Sculpt=preload("res://actors/sculpt.gd")
const Design=preload("res://simulation/designs.gd")
const Grafts=preload("res://simulation/grafts.gd")
const Rig=preload("res://actors/physique.gd")
const Beast=preload("res://actors/beast.gd")
var checks=0
var failures=0

func verify(ok:bool,what:String):
    checks+=1
    if ok:return
    if failures<15:push_error(what)
    failures+=1

func attachments():
    var g=Design.clean(Wild.book.base)
    g.vision="paired"
    g.form.crown="bare"
    g.nose="nares"
    g.form.mouth="tusks"
    g.quills=.0
    g.decorations=[]
    var sc=Sculpt.new()
    var original=sc.run(g)
    var parts=["nose","brows","teeth","lips","tusks","jaw","cheeks"]
    var pos=[]
    for key in parts:
        verify(sc.organs.has(key),"missing carrier "+key)
        for info in sc.surfaces:
            if not info.has("organ") or info.organ.surface!=key:continue
            var tri=info.first+3*int(info.triangles/10)
            var weights=Vector3(.29,.57,.14)
            var mark=Grafts.native_hit(info.organ,-1,tri,original.data,weights,sc.r)
            var item=Design.ornament("barbs",true,g.decorations.size())
            item.merge(mark,true)
            g.decorations.append(item)
            var point=Vector3.ZERO
            for i in 3:point+=sc.verts[sc.indices[tri+i]]*weights[i]
            pos.append(point)
    var copy=Design.clean(JSON.parse_string(JSON.stringify(g)))
    verify(copy.decorations.size()==parts.size(),"save carrier count")
    for lod in 3:
        var build=Sculpt.new().run(copy,lod)
        for i in parts.size():
            var base:Transform3D=build.rig.mounts[i][0]
            var mirror:Transform3D=build.rig.mounts[i][1]
            verify(base.origin.distance_to(pos[i])<.0005,"site drift "+parts[i])
            verify(mirror.is_finite(),"mirrored site "+parts[i])
    # Earlier saves used different vertex counts. Retarget an old point
    # to the replacement and leave the original design unmodified.
    for item in copy.decorations:
        var key:String=item.site.surface
        if key=="cheeks":continue
        var code={"teeth":"teeth_snout","nose":"nose_nares"}.get(key,key)
        var old=Wild.mesh_data("fauna",code)
        item.site.key=code
        item.site.ids=[old.indices[0],old.indices[1],old.indices[2]]
        var match_item=sc.facial_mount(item)
        verify(match_item.site.key==sc.organs[key].key,"cannot remap "+key)
        verify(item.site.key==code,"source mutated")
        var graft=Grafts.native_frame(sc,match_item,0)
        verify(not graft.is_empty() and graft[0].is_finite(),"invalid migrated "+key)

func rigs():
    var i=0
    for form in Wild.Faces.FORMS.keys():
        for extreme in [false,true]:
            var g=Design.clean(Wild.book.base)
            g.cranium=form
            g.form.mouth=Wild.book.partNames.mouth[i%Wild.book.partNames.mouth.size()]
            g.nose=Wild.book.noses[i%Wild.book.noses.size()]
            g.vision=["paired","four","six","cyclops","blind"][i%5]
            g.form.feet="six" if i%3==0 else "claws"
            g.earType="none"
            g.whiskers=.016 if extreme else 1.487
            g.quills=.0
            g.form.crown="bare"
            if i%4==1:
                for j in g.joints:j.mode="off"
            elif i%4==2:
                g.joints[0].mode="walk"
                g.joints[1].mode="off"
            for k in ["dome","jaw","eyes","gaze","cheek","skullWidth","neck","eyeCant","snout","brow","browSpace","mouthDepth"]:
                g[k]=Wild.book.limits[k][2 if extreme else 1]
            g=Design.clean(g)
            var rig=Rig.new(g)
            var expected={"paired":2,"four":4,"six":6,"cyclops":1,"blind":0}
            verify(rig.orbits.size()==expected[g.vision],"orbit count "+form)
            for eye in rig.orbits:
                verify(eye.center.is_finite() and eye.at.is_finite(),"bad socket "+form)
                verify(eye.center.distance_to(rig.head)<rig.size*1.15,"detached socket "+form)
                verify(eye.axis.determinant()>.998 and eye.axis.determinant()<1.002,"optical axis "+form)
            var source=Sculpt.new()
            var model=source.run(g,2)
            var bad_normals=0
            var bad_positions=0
            for j in source.verts.size():
                if not source.verts[j].is_finite():bad_positions+=1
                if not source.normals[j].is_normalized():bad_normals+=1
            verify(not bad_positions and not bad_normals,"mesh "+form+" invalid vertices "+str(bad_positions)+" normals "+str(bad_normals))
            for j in range(1,source.ring_config.size(),2):
                var ring=source.ring_config[j]
                if ring[2]!="head":continue
                for k in range(0,source.ring_size,2):
                    var point=source.verts[source.ring_size*j+k]
                    var surface=rig.point_on("head",(ring[3]-.088)/.912,TAU*k/source.ring_size)
                    verify(point.distance_to(surface)<.0002,"picker mismatch "+form)
            i+=1

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    rigs()
    attachments()
    print(checks," face checks, ",failures," failures")
    get_tree().quit(0 if not failures else 1)
