extends Node3D
# Run headless with res://tests/shoals.tscn -- --qa. In a rendered run,
# append --portraits to capture both species through the actual water pass.
const Sim=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const Ground=preload("res://world/terrain.gd")
const Shoals=preload("res://world/shoals.gd")
var w:Sim
var cam=Camera3D.new()
var sky=Climate.new()
var land=Ground.new()
var shoals=Shoals.new()
var tested=0
var contacts=0
var retreats=0
var braking=0

func watch(at:Vector3,target:Vector3):
    cam.look_at_from_position(at,target)
    shoals.step(.0,true)

func inspect_skins():
    assert(shoals.batches.size()==4)
    for i in shoals.batches.size():
        var m=shoals.batches[i].multimesh
        var data=Wild.mesh_data("shoals",Shoals.NAMES[i])
        assert(m.use_custom_data and m.mesh.get_surface_count()==1)
        assert(data.count==data.xyz.size() and data.count==data.joints.size())
        assert(data.indices.size()==3*shoals.triangles[i])
        if i%2:assert(shoals.triangles[i]*6<shoals.triangles[i-1])
        var seen={}
        for j in data.count:
            var a:Vector4=data.joints[j]
            assert(data.xyz[j].is_finite() and data.norm[j].is_normalized())
            assert(a.is_finite() and a.x>=0. and a.x<=1. and a.y>=0. and a.y<=1.)
            seen[roundi(a.z)]=true
        for tissue in [0,2,3,6,7,8]:assert(seen.has(tissue))
        if i%2==0:assert(seen.has(4) and seen.has(9))
    return true

func inspect_profiles():
    var camp=shoals.sites[0]
    var prev=1000
    var at=Vector3(camp.home.x,6.,camp.home.y+3.)
    var aim=Vector3(camp.home.x,-.4,camp.home.y)
    for profile in ["High","Balanced","Performance"]:
        Wild.settings.quality=profile
        sky.quality()
        shoals.quality()
        watch(at,aim)
        assert(camp.active and camp.count<prev and camp.rays>0)
        assert(shoals.visible_count>=camp.count and shoals.visible_count<=shoals.active_count)
        var drawn=0
        for i in 4:
            var batch=shoals.batches[i]
            var m=batch.multimesh
            assert(batch.visible==(m.visible_instance_count>0))
            assert(m.visible_instance_count==shoals.occupied[i])
            drawn+=m.visible_instance_count
        assert(drawn==shoals.visible_count)
        if profile=="High":assert(shoals.occupied[0]>0 and shoals.occupied[2]>0)
        if profile=="Performance":assert(shoals.occupied[1]>0 and shoals.occupied[3]>0)
        prev=camp.count
        var a=camp.members[0]
        var beat=a.beat
        var position_before=a.pos
        shoals.step(.0)
        assert(a.beat==beat and a.pos==position_before)
        shoals.step(shoals.tick)
        assert(a.beat>beat and a.previous==position_before and a.pos!=position_before)
        assert(a.direction.dot(Wild.dir(a.course))>.999)
    # Re-enabling detailed fish after the school has travelled must not
    # leave the extra fish behind or spawn them inside the current school.
    for i in 102:shoals.step(.047)
    var old_count=camp.count
    Wild.settings.quality="High"
    sky.quality()
    shoals.quality()
    for i in range(old_count,camp.count):
        var a=camp.members[i]
        assert(a.pos.distance_to(camp.center)<3. and a.previous==a.pos)
        for j in i:assert(a.pos.distance_to(camp.members[j].pos)>.32)
    watch(Vector3(-8.,19.,-13.),Vector3(-8.,23.,-12.))
    assert(not shoals.nearby.is_empty() and not camp.active)
    assert(shoals.active_count==0 and shoals.visible_count==0)
    watch(at,aim)
    assert(shoals.submitted_triangles>0)
    watch(Vector3(Wild.HALF-1.,8.,-Wild.Z0+1.),aim)
    assert(shoals.nearby.is_empty() and not camp.active and shoals.submitted_triangles==0)
    for b in shoals.batches:assert(not b.visible and b.multimesh.visible_instance_count==0)
    return true

func inspect_index():
    var total=0
    for key in shoals.home_cells:
        for camp in shoals.home_cells[key]:
            total+=1
            assert(camp.index>=0 and shoals.sites[camp.index]==camp)
            assert(shoals.grounds(camp.home,.01)==[camp])
    assert(total==Wild.Continent.SCHOOL_COUNT)
    for i in range(0,total,77):
        var p=shoals.sites[i].home+Vector2(-8.,5.)
        for distance in [16.,45.5]:
            var results=shoals.grounds(p,distance)
            var hits=0
            for camp in shoals.sites:
                if camp.home.distance_to(p)>distance:continue
                assert(camp in results)
                hits+=1
            assert(hits==results.size())
    return true

func inspect_habitat():
    Wild.settings.quality="Balanced"
    sky.quality()
    shoals.quality()
    var small=shoals.sites[0]
    var large=small
    var pairs=0
    for s in shoals.sites:
        shoals.spawn(s)
        if s.room<small.room:small=s
        if s.room>large.room:large=s
        if s.rays>1:pairs+=1
        assert(absf(shoals.room(s.home)-s.room)<.001)
        assert(s.count>s.rays and s.members.size()>=s.count)
        for a in s.members:
            assert(shoals.room(a.pos)>=a.clearance and a.depth>=a.surface)
    assert(pairs>0 and shoals.room(Vector2.ZERO)==.0)
    # Cover sheltered pools, a narrow inlet and the exposed channels. A
    # swimming player arrives beside a school, then leaves it to regroup.
    for s in [shoals.sites[0],shoals.sites[1],shoals.sites[2],shoals.sites[4],small,large]:
        w.settle(Vector2.ZERO)
        var before=[]
        var intruder=Vector2.ZERO
        for frame in 192:
            if frame==58:
                var first=s.members[s.rays]
                intruder=first.pos-first.direction.orthogonal()*.82
                w.settle(intruder)
                w.b.moving=1.
                for i in s.count:before.append(s.members[i].pos.distance_to(intruder))
            if frame==86:
                for i in s.count:
                    if before[i]>2.1:continue
                    contacts+=1
                    if s.members[i].pos.distance_to(intruder)>before[i]+.15:retreats+=1
            if frame==123:w.settle(Vector2.ZERO)
            shoals.school_step(s,shoals.tick)
            for i in s.count:
                var a=s.members[i]
                assert(a.pos.is_finite() and is_finite(a.beat) and is_finite(a.pitch))
                assert(a.direction.is_normalized() and absf(a.turn)<=1.001)
                assert(shoals.room(a.pos)>=a.clearance and a.depth>=a.surface)
                if a.brake>.05:braking+=1
                tested+=1
                if frame%6:continue
                for j in 8:
                    var p=a.pos+Wild.dir(j*TAU/8.)*a.radius
                    assert(-Wild.soil(p)-a.depth>.19)
                for j in range(i+1,s.count):
                    var b=s.members[j]
                    var gap=(1.11 if a.ray else .442)*a.size+(1.11 if b.ray else .442)*b.size
                    assert(a.pos.distance_to(b.pos)>gap*.49)
    assert(braking>0 and contacts>5 and retreats>=contacts*.74)
    return true

func inspect_feeding(render:bool):
    # Choose an unoccupied outward run with guaranteed depth from takeoff
    # through re-entry. No bypass of the ordinary launch or splash code.
    var camp
    var center:Vector3
    for s in shoals.sites:
        if not s.rays or s.room<4.67 or s.alarm>.0:continue
        var fish=s.members[0]
        var side=fish.direction.orthogonal()
        w.settle(s.home+side*7.)
        if not shoals.try_breach(s):continue
        camp=s
        center=Vector3(s.home.x,-.23,s.home.y)
        var mid=Vector3((s.entry.x+s.fall.x)*.5,.36,(s.entry.y+s.fall.y)*.5)
        if render:land.update(center,PackedVector3Array(),.0)
        watch(mid+Vector3(side.x*4.91,1.72,side.y*4.91),mid)
        break
    assert(camp and camp.active)
    var at=shoals.fish_point(camp,0)
    var clock=camp.launch
    var crest=-INF
    var wet=0
    var snapped=false
    var splash=false
    var dt=1./48.
    shoals.observe=true
    shoals.step(.1)
    assert(clock==camp.launch and at==shoals.fish_point(camp,0))
    assert(not shoals.veilrays.is_empty())
    shoals.observe=false
    w.events.clear()
    for k in 160:
        shoals.step(dt)
        var point=shoals.fish_point(camp,0)
        assert(point.is_finite() and point.distance_to(at)<.174)
        var ray=camp.members[0]
        assert(shoals.room(Wild.pos(point))>=ray.clearance)
        crest=maxf(crest,point.y)
        if shoals.spray.wash.visible:wet+=1
        if render and not snapped and point.y>.517:
            snapped=true
            await portrait("breach")
        if render and not splash and camp.launch>camp.flight+.123:
            splash=true
            await portrait("landing")
        at=point
    assert(crest>.416 and crest<1.18 and wet>36)
    assert(camp.launch<-.3 and at.y<-.21 and w.events.filter(func(e):return e.event=="sound" and e.id=="splash").size()==2)
    Wild.settings.reduce_motion=true
    assert(not shoals.try_breach(camp))
    Wild.settings.reduce_motion=false
    sky.rain=1.
    assert(not shoals.try_breach(camp))
    sky.rain=.0
    # Look toward a surface rise, then freeze a photograph mid-ring.
    var p=shoals.sites[0]
    var origin=Vector3(p.home.x,-.32,p.home.y)
    w.settle(p.home+Vector2.RIGHT*8.)
    if render:land.update(origin,PackedVector3Array(),.0)
    watch(origin+Vector3(2.3,5.7,3.4),origin)
    p.glint=-1
    p.nibble=7.
    p.next_leap=60.
    var reached=false
    for k in 304:
        shoals.step(dt)
        if p.glint<0 or p.rise<.74:continue
        assert(p.glint>=p.rays and shoals.fish_point(p,p.glint).y>-.344)
        if p.nibble<.57:continue
        shoals.observe=true
        var before=p.nibble
        shoals.step(.1)
        assert(p.nibble==before and shoals.spray.wash.visible)
        shoals.observe=false
        reached=true
        if render:await portrait("feeding")
        break
    assert(reached)
    return true

func portrait(label:String):
    for i in 3:await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var picture=get_viewport().get_texture().get_image()
    var status=picture.save_png(Wild.captures+"shoal-"+label+".png")
    assert(status==OK)

func render_studies():
    var camp=shoals.sites[0]
    var center=Vector3(camp.home.x,-.39,camp.home.y)
    watch(center+Vector3(2.,6.54,3.),center)
    await portrait("pond")
    for fish in [camp.members[0],camp.members[3]]:
        var at=Vector3(fish.pos.x,-fish.depth,fish.pos.y)
        var nose=Vector3(fish.direction.x,.0,fish.direction.y)
        var side=nose.cross(Vector3.UP)
        var offset=(side*.691+nose*1.113+Vector3.UP*2.118) if fish.ray else (side*1.027+nose*.34+Vector3.UP*.927)
        watch(at+offset*fish.size,at)
        await portrait("veilray" if fish.ray else "opalfin")
    sky.apply(.817,1,8.23,"meadow")
    land.update(Vector3(0.,3.,0.),PackedVector3Array(),.0)
    watch(center+Vector3(-2.,6.17,-2.3),center)
    await portrait("night")
    sky.apply(.433,1,8.23,"meadow")

func _ready():
    var render=Wild.test_run and DisplayServer.get_name()!="headless" and "--portraits" in OS.get_cmdline_user_args()
    Wild.settings.quality="Balanced"
    w=Sim.new()
    for node in [cam,sky,land,shoals]:add_child(node)
    cam.current=true
    cam.near=.03
    cam.fov=46.
    sky.setup()
    sky.preset="Clear"
    sky.apply(.433,1,8.23,"meadow")
    if render:
        land.setup(sky)
        land.update(Vector3(0.,3.,0.),PackedVector3Array(),.0)
    else:land.relief=Wild.relief_texture()
    shoals.setup(w,sky,cam,land)
    assert(shoals.sites.size()==Wild.Continent.SCHOOL_COUNT and shoals.sites[0].home.distance_to(Vector2(-8.,-13.))<2.)
    assert(shoals.sites[1].home.distance_to(Vector2(-58.,22.)+Wild.Continent.BAY)<2.)
    if not inspect_skins():
        get_tree().quit(1)
        return
    if render:await render_studies()
    if not inspect_index() or not inspect_profiles() or not inspect_habitat() or not await inspect_feeding(render):
        get_tree().quit(1)
        return
    print("Shoals OK • ",shoals.sites.size()," feeding grounds, ",tested," poses, ",retreats," of ",contacts," close encounters evaded.")
    get_tree().quit()
