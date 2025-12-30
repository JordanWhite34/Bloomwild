extends Node3D
# The scene exercises the actual garden, mesh channels and player rig in memory.
const Sim=preload("res://simulation/simulation.gd")
const Habitat=preload("res://world/habitat.gd")
const Bugs=preload("res://world/pollinators.gd")
const DT=1./30.
var w:Sim
var view=Habitat.new()
var swarm:Bugs
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Pollinator check failed: "+label)

func meshes():
    check(swarm.batches.size()==4,"two species and two detail levels")
    for i in Bugs.SPECIMENS.size():
        var key=Bugs.SPECIMENS[i]
        var data=Wild.mesh_data("pollinators",key)
        var field=i%2==1
        var finite=true
        var parts={}
        var tip=Vector3.ZERO
        var ring=0
        var end=.0
        for j in data.count:
            var p:Vector3=data.xyz[j]
            var tag:Vector4=data.joints[j]
            if not (p.is_finite() and tag.is_finite() and data.norm[j].is_normalized()):finite=false
            var tissue=int(tag.z)
            parts[tissue]=true
            if tissue==7 and tag.x>.999:
                tip+=p
                ring+=1
            if tissue==9:end=minf(end,p.z)
        for k in data.indices:
            if k<0 or k>=data.count:finite=false
        check(finite and data.indices.size()%3==0,key+" has valid triangles")
        check(parts.has_all([0,1,2,3,5,6,7,8,9]),key+" has separate wings, eyes, antennae, legs and mouth")
        check(field or parts.has_all([4,10,11,12]),key+" includes catchlights, raised veins and hair scales")
        check((end<-.13)==(i>=2),key+" has the correct hindwing outline")
        check(ring>=3 and (tip/ring).distance_to(Bugs.TIP)<.0001,key+" mouth reaches the feeding point")
        var batch=swarm.batches[i].multimesh
        check(batch.mesh.get_surface_count()==1 and batch.use_custom_data,key+" animates as one batch")
        check(swarm.faces[i]<= (700 if field else 9500),key+" triangle limit")

func flowers():
    check(swarm.anchors.size()==Bugs.CENTERS.size(),"nine flower families supply feeding positions")
    for kind in Bugs.CENTERS:
        var data=Wild.mesh_data("botany","flora_"+kind)
        var aligned=kind in swarm.anchors
        for p in swarm.anchors.get(kind,[]):
            if p[0] not in data.xyz or not p[1].is_normalized() or p[2]<=.0:aligned=false
        check(aligned,kind+" uses the wind-weighted disc or anther")
    var resolved=true
    var landing=true
    for f in swarm.flowers:
        var pos=Wild.pos(f.plant.origin)
        var cell=Vector2i((pos*.1).floor())
        if not [f.type,f.plant] in view.garden.cell_map[cell] or f.pos!=f.plant*f.local:resolved=false
        var spot=Wild.pos(f.pos)
        if Wild.resolve(spot,.46,f.pos.y).distance_squared_to(spot)>.0001:landing=false
    check(resolved and swarm.flowers.size()>=swarm.moths.size(),"only placed, regional plants may host moths")
    check(landing,"wings clear roots and stones on approach")

func budget():
    var count=0
    for batch in swarm.batches:
        var n=batch.multimesh.visible_instance_count
        check(n<=swarm.capacity and n>=0 and batch.visible==(n>0),batch.name+" bounded and culled")
        count+=n
    check(count==swarm.rendered and count<=swarm.moths.size() and count==swarm.framed.size(),"drawn slots")
    check(swarm.moths.size()<=swarm.capacity and swarm.occupied.size()==swarm.moths.size(),"one individual per flower")
    check(swarm.counts[0]+swarm.counts[2]<=swarm.close_cap,"limited detailed models")
    check(swarm.triangles<=swarm.capacity*700+swarm.close_cap*9500,"triangle ceiling")
    check(swarm.patches.size()<=81 and swarm.canopy.size()<=81,"nearby plant cache is bounded")
    var sorted=true
    var fits=true
    for m in swarm.framed:
        var k=(2 if m.comet else 0)+int(m not in swarm.closest)
        var area=swarm.batches[k].multimesh.custom_aabb
        if not area.grow(-.31).has_point(m.pos):fits=false
        if m in swarm.closest:continue
        for n in swarm.closest:
            if n.distance>m.distance:sorted=false
    check(sorted,"the nearest subjects receive detail first")
    check(fits,"moths and their full wingspans are inside current draw bounds")

func ambient():
    weather(.425,false)
    var hidden=true
    var found=false
    for c in view.signs.air:
        if c.kind!=2 or c.get("job",false):continue
        if Wild.pos(c.pos).distance_to(w.player.pos)<9.:
            found=true
            if c.obj.visible:hidden=false
    check(hidden and found,"simple swarms withdraw from the starting meadow")
    var previous=w.ranges.job
    w.ranges.job={"type":"bloom","sites":[{"pos":w.player.pos}]}
    view.signs.atmos()
    check(view.signs.job_areas[0].obj.visible and not view.signs.job_areas[1].obj.visible,"active bloom objective remains visible")
    w.ranges.job=previous
    view.signs.atmos()

func tick():
    w.clock+=DT
    view.climate.clock=w.clock
    swarm.step(DT,view.actors.hero)

func weather(day:float,wet:bool):
    w.day=day
    view.climate.preset="Rain" if wet else "Clear"
    view.move(.0,true)

func visit(night:bool):
    weather(.846 if night else .427,false)
    var poses=true
    var contact=true
    var drinking=0
    var wrong=0
    var travel=0
    var moved=0
    var previous={}
    for i in 332:
        tick()
        for m in swarm.moths:
            if not (m.pos.is_finite() and m.basis.is_conformal() and absf(m.basis.determinant()-1.)<.001):poses=false
            if m.drive<.0 or m.drive>1. or m.reach<.0 or m.reach>1.:poses=false
            if i<125:continue
            if m.state==Bugs.TRAVEL:travel+=1
            if m.state==Bugs.DRINK and m.reach>.99999:
                if m.comet!=night:wrong+=1
                drinking+=1
                var point=m.pos+m.basis*(Bugs.TIP*m.size)
                if point.distance_to(swarm.pollen(m.flower))>.001:contact=false
                if previous.get(m,m.flower.key)!=m.flower.key:moved+=1
                previous[m]=m.flower.key
    check(poses,"finite flight and normalized rotations")
    check(drinking>0 and wrong==0,"jewel comets after dusk" if night else "copper swifts in sunlight")
    check(contact,"uncoiled proboscis follows the moving anther")
    check(travel>0 and moved>0,"visit multiple flowers")
    budget()

func shelter():
    weather(.46,true)
    for i in 214:tick()
    var resting=true
    var tracking=true
    var mobile=false
    for m in swarm.moths:
        if m.state!=Bugs.PERCH or m.drive!=.0 or m.reach!=.0:resting=false
        var feet=m.pos-m.basis*Vector3(.0,.034,-.012)*m.size
        if feet.distance_to(swarm.pollen(m.flower))>.001:tracking=false
        if feet.distance_to(m.flower.pos)>.018:mobile=true
    check(resting,"heavy rain folds the wings and coils the tongue")
    check(tracking and mobile,"feet follow the swaying blossom")
    for c in view.signs.air:
        if c.kind==2 and not c.get("job",false) and c.obj.visible:resting=false
    check(resting,"distant silhouettes also take shelter")
    var m=swarm.moths[0]
    var at=m.pos
    var phase=m.phase
    var basis=m.basis
    var age=swarm.age
    view.cam.photo_start()
    view.cam.frame_point=m.pos
    view.cam.photo_dist=1.97
    view.cam.photo_fov=15.
    view.move(.064,true)
    check(m in swarm.closest,"photographed moth uses its close model")
    check(at==m.pos and phase==m.phase and basis==m.basis and age==swarm.age,"photo mode freezes wingbeats and motion")
    view.cam.photo_end()
    budget()

func scatter():
    var m=swarm.moths[0]
    var at=m.pos
    w.settle(Wild.pos(at))
    w.b.moving=1.
    w.b.y+=7.
    view.actors.player(w,.0,true)
    tick()
    check(m.state==Bugs.PERCH,"a high glider does not startle resting moths")
    w.b.y-=7.
    view.actors.player(w,.0,true)
    tick()
    check(m.state==Bugs.FLUSH and m.alert>1.,"a nearby moving creature flushes the moth")
    for i in 10:tick()
    check(m.pos.distance_to(at)>.36 and m.drive>.99 and m.reach==.0,"take off with folded proboscis and spread wings")
    var old=swarm.moths.duplicate()
    w.settle(Vector2(28.,-43.))
    view.move(DT,true)
    var clear=true
    for a in old:
        if a in swarm.moths:clear=false
    check(clear,"a distant teleport leaves no stale insects")
    flowers()
    budget()

func highlands():
    # Relocate the observer without stepping the simulation. Airborne
    # effects must follow the lens and job markers immediately, including
    # in regions a kilometre from the original meadow.
    var previous=w.ranges.job
    var camera=view.cam
    var old=camera.transform
    var seed=Vector2(817.,-933.)
    var target=Wild.point(seed,1.28)
    camera.position=Vector3(seed.x,149.,seed.y+7.)
    camera.look_at(Vector3(seed.x,149.,seed.y))
    w.ranges.job={"type":"bloom","sites":[{"pos":seed}]}
    view.signs.atmos()
    var center=camera.position-camera.basis.z*6.76
    for c in view.signs.air:
        var box=c.obj.global_transform*c.obj.multimesh.custom_aabb
        if c.kind in [0,1,4]:
            check(box.has_point(center-Vector3.ONE*24.) and box.has_point(center+Vector3.ONE*24.),"weather cells keep pace at altitude")
        elif c==view.signs.job_areas[0]:
            check(c.obj.visible and box.has_point(target),"distant bloom mission visible")
        elif c.kind==2 and not c.get("job",false):
            check(box.has_point(c.pos) and box.size.length()<8.,"swarm follows its individual den")
    camera.transform=old
    w.ranges.job=previous
    view.signs.atmos()

    # A direct jump between detail levels must not produce an empty
    # first frame. Stage a pair on opposite sides, then reuse one slot.
    var garden=view.garden
    var node=garden.batch("windthorn","wood",2,false)
    var field=node.multimesh
    var far_side=garden.transform_at(Vector3(-713.,143.,-807.),1.2,.57)
    var nearby=garden.transform_at(Vector3(113.,14.,525.),1.73,1.82)
    field.place(0,far_side)
    field.place(1,nearby)
    field.present(2)
    var shape=field.mesh.get_aabb()
    check(field.custom_aabb.encloses(far_side*shape) and field.custom_aabb.encloses(nearby*shape),"batch encloses both crowns")
    field.present(0)
    field.place(0,nearby)
    field.present(1)
    check(field.visible_instance_count==1 and field.custom_aabb.encloses(nearby*shape) and not field.custom_aabb.has_point(far_side.origin),"first new frame drops stale bounds")
    node.queue_free()

func profiles():
    w.settle(Vector2.ZERO)
    for quality in ["Performance","High","Balanced"]:
        Wild.settings.quality=quality
        view.quality()
        view.move(DT,true)
        var limit={"Performance":10,"Balanced":16,"High":22}[quality]
        check(swarm.capacity==limit and swarm.moths.size()>0,quality+" population limit")
        budget()

func _ready():
    Wild.settings.quality="Balanced"
    w=Sim.new()
    w.started=true
    w.day=.427
    add_child(view)
    view.setup(w)
    swarm=view.signs.pollinators
    meshes()
    check(swarm.moths.size()>1,"pollinators at the starting meadow")
    if swarm.moths.size()>1:
        flowers()
        ambient()
        visit(false)
        visit(true)
        shelter()
        scatter()
        profiles()
        highlands()
    print("Pollinators ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
