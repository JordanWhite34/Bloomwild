extends Node3D
const Simulator=preload("res://simulation/simulation.gd")
const Wind=preload("res://simulation/prowl.gd")
const Shelter=preload("res://simulation/shelters.gd")
const Climate=preload("res://world/climate.gd")
const Habitat=preload("res://world/habitat.gd")
var checks=0
var failed=0
func test(ok:bool,label:String):
    checks+=1
    if not ok:
        failed+=1
        if failed<16:push_error(label)
func snapshot(c:Climate)->Array:
    return [c.air,c.velocity,c.air_phase]
func stable(c:Climate):
    var p=Vector2(-485.059,112.315)
    c.apply(.417,4,106.418,"meadow")
    c.wind_at(p)
    var frozen=snapshot(c)
    for k in ["Auto","Clear","Rain","Mist"]:
        c.photo_time=.861
        c.preset=k
        c.apply(.417,4,106.418,"meadow")
        c.wind_at(p)
        test(snapshot(c)==frozen,"photo redraw")
    c.photo_time=-1.
    c.preset="Auto"
    c.apply(.6135,11,3845.672,"coast")
    c.wind_at(Vector2(84.,1341.))
    c.apply(.417,4,106.418,"meadow")
    c.wind_at(p)
    test(snapshot(c)==frozen,"jump then rewind")
    var fresh=Climate.new()
    add_child(fresh)
    fresh.setup()
    fresh.apply(.417,4,106.418,"meadow")
    fresh.wind_at(p)
    test(snapshot(fresh)==frozen,"fresh scene")
    var lower=c.air.z
    Wild.settings.reduce_motion=true
    c.apply(.417,4,106.418,"meadow")
    c.wind_at(p)
    test(absf(c.air.z/lower-.427)<.0001,"reduce motion")
    Wild.settings.reduce_motion=false
    fresh.queue_free()
func gust(at:Vector2,t:float,weight:float,lag:float)->float:
    var a=sin(.484*at.x+.1255*at.y-50.*t)
    var b=sin(.041*at.x+.631*at.y-64.*t+1.27)
    var ripple=cos(.713*at.x+.862*at.y-133.*t+lag)
    return .781+.652*lerpf(a,b,weight)+.233*ripple
func inspect(c:Climate):
    var sites=[Vector2(73.,748.),Vector2(-1200.,-714.),Vector2(-45.,1192.),Vector2(-13.12,1.61)]
    var aligned=0
    var coverage=0
    var worst_flow=.0
    var max_gap=.0
    var worst_turn=.0
    var at_rest=.0
    var samples=0
    var active=0
    var shift=.0
    var rng=RandomNumberGenerator.new()
    rng.seed=321000080
    for i in 521:
        var p:Vector2=sites[i%sites.size()]
        var day=fposmod(.619*i,1.)
        var year=3+i/17
        var t=i*1.216
        var dt=.016
        c.apply(day,year,t,"coast")
        c.wind_at(p)
        var start=snapshot(c)
        var axis=Wind.drift(day,year,p)
        test(Vector2(c.air.x,c.air.y)==axis and c.air.z==float(Vector4(0.,0.,c.breeze,0.).z),"aligned")
        var pulse=(Vector2(.484,.1255).normalized().lerp(Vector2(.041,.631).normalized(),c.air.w)).normalized()
        worst_turn=maxf(worst_turn,absf(pulse.angle_to(axis)))
        test(pulse.dot(axis)>.9999,"front propagation")
        if c.rain>.3:active+=1
        for k in 18:
            var s=gust(p+Vector2.from_angle(k)*4.138,c.air_phase,c.air.w,rng.randf())
            coverage+=1
            if s>.0:aligned+=1
            worst_flow=minf(s,worst_flow)
            at_rest+=s
            var x=gust(p,TAU-.000002,c.air.w,k*.241)
            var y=gust(p,.000002,c.air.w,k*.241)
            max_gap=maxf(max_gap,absf(x-y))
            test(absf(x-y)<.00046,"phase continuity")
        c.apply(fposmod(day+dt/780.,1.),year+int(day+dt/780.>=1.),t+dt,"coast")
        c.wind_at(p)
        for age in [.194,1.118,6.,11.41]:
            var before=Vector2(start[1].x,start[1].y)+age*Vector2(start[1].z,start[1].w)
            var after=Vector2(c.velocity.x,c.velocity.y)+(age+dt)*Vector2(c.velocity.z,c.velocity.w)
            var speed=((age+dt)*after-age*before)/dt
            samples+=1
            shift=maxf(shift,speed.length())
            test(speed.length()<4.4,"bounded on advancing clock")
        c.apply(day,year,12000000.+t,"coast")
        c.wind_at(p)
        var long_start=snapshot(c)
        c.apply(day+dt/780.,year,12000000.+t+dt,"coast")
        c.wind_at(p)
        for age in [.194,1.118,6.,11.41]:
            var before=Vector2(long_start[1].x,long_start[1].y)+age*Vector2(long_start[1].z,long_start[1].w)
            var after=Vector2(c.velocity.x,c.velocity.y)+(age+dt)*Vector2(c.velocity.z,c.velocity.w)
            var speed=((age+dt)*after-age*before)/dt
            samples+=1
            shift=maxf(shift,speed.length())
            test(speed.length()<4.4,"bounded on old save")
    print("Alignment ",aligned," of ",coverage," mean ",at_rest/coverage," worst ",worst_flow," peak wet ",active," wrap ",max_gap," pulse degrees ",rad_to_deg(worst_turn)," max speed ",shift," / ",samples)
func fall(world:Habitat):
    var leaves=world.signs.air.filter(func(c):return c.kind==4)
    test(leaves.size()==1,"one leaf batch")
    if leaves.is_empty():return
    var row=leaves[0]
    var mat:ShaderMaterial=row.mat
    var chart=mat.get_shader_parameter("woodland")
    test(chart!=null and chart==world.ground.waves.get_shader_parameter("shoreline"),"shared canopy")
    var mesh=row.obj.multimesh.mesh
    var data=mesh.surface_get_arrays(0)
    var p:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
    var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
    var idx:PackedInt32Array=data[Mesh.ARRAY_INDEX]
    test(p.size()==85 and uv.size()==85 and idx.size()==384,"folded blade")
    for j in range(0,idx.size(),3):
        var start=p[idx[j]]
        var normal=(p[idx[j+1]]-start).cross(p[idx[j+2]]-start)
        test(normal.length()>.00001,"leaf surface")
    for j in 17:
        var rib=uv[j*5+2]
        test(absf(rib.x-.5)<.001 and absf(rib.y-j/16.)<.001,"petiole to tip")
    var rain=world.climate.rain
    world.climate.rain=.0
    world.signs.atmos()
    test(row.obj.visible and mat.get_shader_parameter("density")==1.,"dry breeze")
    test(mat.get_shader_parameter("sun").is_equal_approx(world.climate.direction),"season light")
    world.climate.rain=.362
    world.signs.atmos()
    test(row.obj.visible and mat.get_shader_parameter("density")<.5,"leaves wet")
    world.climate.rain=.453
    world.signs.atmos()
    test(not row.obj.visible,"downpour")
    world.climate.rain=.0
    Wild.settings.reduce_motion=true
    world.signs.atmos()
    test(not row.obj.visible,"reduced motion")
    Wild.settings.reduce_motion=false
    world.climate.rain=rain
    world.signs.atmos()

func game():
    var w=Simulator.new()
    var world=Habitat.new()
    add_child(world)
    world.setup(w)
    w.started=true
    for i in 24:
        w.update(.031,Vector2(0.,.543),false,false,true)
        world.move(.031)
        var c=world.climate
        var grass=world.ground.reed
        test(grass.get_shader_parameter("wind")==c.air,"terrain binding")
        for m in world.garden.materials.values():
            test(m.get_shader_parameter("wind")==c.air,"flower binding")
            test(m.get_shader_parameter("air_phase")==c.air_phase,"flower phase")
        for batch in world.signs.air:
            if batch.kind in [0,1,4] and batch.obj.visible:
                test(batch.mat.get_shader_parameter("gale")==c.velocity,"air binding")
                test(batch.mat.get_shader_parameter("clock")==c.air_phase,"air phase")
        if i>15:
            test(w.prowl.active,"listen held")
            test(w.prowl.wind.dot(Vector2(c.air.x,c.air.y))>.9999,"matches scent")
    var c=world.climate
    var reference=snapshot(c)
    var at=world.signs.pollinators
    var blooms=at.flowers.duplicate()
    var samples=[]
    for f in blooms:samples.append(at.pollen(f))
    world.cam.photo_start()
    world.cam.photo_pan(Vector3(-.25,.25,-.923))
    c.photo_time=.9387
    c.preset="Rain"
    world.move(.0,true)
    test(snapshot(c)==reference,"frozen")
    for j in blooms.size():
        test(samples[j]==at.pollen(blooms[j]),"anchor while filtered")
    c.photo_time=-1.
    c.preset="Auto"
    world.cam.photo_end()
    world.move(.016,true)
    test(snapshot(c)==reference,"restored")
    for j in blooms.size():
        test(samples[j]==at.pollen(blooms[j]),"anchor after filter")
    fall(world)
    var skip=558.444
    Shelter.passage_of_time(w,skip)
    world.move(.0,true)
    var here=snapshot(c)
    world.move(.0,true)
    test(snapshot(c)==here and here!=reference,"shelter time skip")
    var fresh=Climate.new()
    add_child(fresh)
    fresh.setup()
    fresh.apply(w.day,w.days,w.clock,w.region)
    fresh.wind_at(w.player.pos)
    test(snapshot(fresh)==here,"same wind after reloading")
    fresh.queue_free()
    world.queue_free()
func _ready():
    Wild.settings.reduce_motion=false
    var c=Climate.new()
    add_child(c)
    c.setup()
    stable(c)
    inspect(c)
    c.queue_free()
    game()
    print("Breeze ",checks," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)
