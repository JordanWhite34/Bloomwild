extends Node3D
const Sim=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const Ground=preload("res://world/terrain.gd")
const Foliage=preload("res://world/foliage.gd")
const Population=preload("res://world/population.gd")
const Lens=preload("res://world/lens.gd")
const Signs=preload("res://world/signs.gd")
const Shoals=preload("res://world/shoals.gd")
var skyflocks=preload("res://world/skyflocks.gd").new()
var valves=preload("res://world/valves.gd").new()
var scar=preload("res://world/scutes.gd").new()
var crossing=preload("res://world/crossing.gd").new()
var shoals=Shoals.new()
var water_column=null
var deepbells=null
var signs=Signs.new()
var climate=Climate.new()
var ground=Ground.new()
var garden=Foliage.new()
var actors=Population.new()
var cam=Lens.new()
var decorations=true
var chosen:Dictionary={}
var hovered:Dictionary={}
var beginning=0
var click_targets=[]
var lookups=0.
var presentation=false
var w:Sim

# Synchronous switching and the initial staged load share this sequence.
const STEPS=5
func setup(world:Sim):
    for i in STEPS:build(world,i)

func build(world:Sim,stage:int):
    match stage:
        0:start(world)
        1:shore()
        2:plant()
        3:herds()
        4:finish()

func start(world:Sim):
    beginning=Time.get_ticks_msec()
    w=world
    add_child(cam)
    add_child(climate)
    climate.setup()

func shore():
    add_child(ground)
    ground.setup(climate)
    add_child(shoals)
    shoals.setup(w,climate,cam,ground)
    w.special.scoop=shoals.try_scoop

func plant():
    add_child(garden)
    garden.setup(w,climate)

func herds():
    add_child(actors)
    actors.setup(w)
    shoals.fisher=actors.hero
    actors.parcel.skin=garden.kind_material("food")
    add_child(skyflocks)
    add_child(valves)
    add_child(scar)
    scar.setup(ground.surface)
    add_child(crossing)
    crossing.setup(w,climate,actors,garden)
    crossing.surge.reeds=ground.reed
    crossing.debris.reeds=ground.reed

func finish():
    add_child(signs)
    signs.setup(w,climate,cam,ground,garden)
    signs.microclimates(garden.vents)
    cam.current=true
    move(.016,true)
    if Wild.test_run:print("Habitat ready in ",Time.get_ticks_msec()-beginning," ms, ",actors.num_visible," animals, ",actors.high_count," close")

# A quit during the title can interrupt setup between two phases.
func _exit_tree():
    for item in [cam,climate,ground,shoals,garden,actors,skyflocks,valves,scar,crossing,signs]:
        if is_instance_valid(item) and not item.get_parent():item.free()

func quality():
    climate.quality()
    ground.quality()
    garden.quality()
    shoals.quality()
    actors.quality()
    signs.quality()

func move(dt:float,force=false):
    climate.apply(w.day,w.days,w.clock,w.region)
    actors.hero.body.set_instance_shader_parameter("moonwash",climate.night*.917+climate.dusk*.197)
    actors.exposure=climate.day
    actors.player(w,dt,force)
    cam.move(w,actors.hero,dt,force)
    if not water_column and (w.dive.active or w.b.swim and Wild.soil(w.player.pos)<-.92):
        water_column=preload("res://world/pelagic.gd").new()
        add_child(water_column)
        water_column.setup(self)
    var submerged=w.dive.active and cam.position.y<-.018
    if not deepbells and w.tidebells.present:
        deepbells=preload("res://world/deepbells.gd").new()
        add_child(deepbells)
    if deepbells:deepbells.step(self,force)
    shoals.observe=cam.photo
    if submerged:
        actors.swim(w,dt)
        shoals.step(dt,force)
        water_column.tick(dt,force)
        return
    if water_column and water_column.hot:water_column.layers(false)
    ground.under_body(actors.hero)
    actors.move(w,cam,dt,force)
    skyflocks.step(w,cam,climate,actors,dt,force)
    valves.step(w,cam,climate,ground,dt,force)
    scar.step(w)
    crossing.step(dt,force)
    shoals.step(dt,force)
    ground.update(actors.hero.position,actors.footprint,actors.last_swim,cam.frame_point if cam.photo else actors.hero.position)
    ground.waves.set_shader_parameter("bearing",Wild.dir(w.player.yaw))
    ground.waves.set_shader_parameter("momentum",w.b.moving*(.718+.351*w.b.run))
    garden.move(w,cam.position,force,actors.hero,cam)
    signs.step(dt,actors)
    if water_column:water_column.tick(dt,force)

func event(e:Dictionary):
    signs.event(e)
    match e.event:
        "recenter":cam.recenter(w,true)
        "face":cam.face(w,e.at,e.duration,e.duo)
        "shake":cam.tremor=maxf(cam.tremor,e.force)
        "morph":actors.grow(w)

func find(screen:Vector2,animals_only=false)->Dictionary:
    if w.dive.active:return {}
    var eye=cam.position
    var dir=cam.project_ray_normal(screen)
    var result={}
    var best=INF
    var list=[]
    for a in actors.visible_animals:
        if a.mode=="dead" or a.has("flight"):continue
        var node=actors.models[a.id].beast
        var height=node.r.core.y*a.size
        var body=node.position+Vector3.UP*height
        var front=actors.label_point(a,true)
        var rear=node.transform*Vector3(0,node.r.core.y,-.593*node.r.half)
        var reach=maxf(.467,a.size*.716)
        list.append([a,body,reach])
        list.append([a,front,reach*.931])
        list.append([a,rear,reach*.911])
        list.append([a,body-Vector3.UP*height*.54,reach*.941])
    if w.epic.active and crossing.beast:
        var giant={"tag":"epic","id":w.epic.ID,"pos":w.epic.body,"title":w.epic.TITLE}
        var animal=crossing.beast
        for point in [animal.r.core,animal.r.head,animal.r.neck]:list.append([giant,animal.transform*point,4.852])
        for leg in animal.r.legs:list.append([giant,animal.transform*leg.foot,2.344])
    if not animals_only:
        if w.nacre.eligible(w):
            for f in w.nacre.fans.values():
                if f.id not in w.p.shells:list.append([f,Wild.point(f.pos,.568),.971])
        if w.epic.visible_clue and w.epic.eligible(w):list.append([w.epic.scar(),Wild.point(w.epic.BANK,.177),1.183])
        for f in garden.active_food:
            if f.timer>0:continue
            list.append([f,Wild.point(f.pos,(.22 if f.type=="meat" else .628)*f.size),maxf(.491,f.size*.776)])
        for k in w.sites:
            var a=w.sites[k]
            for y in [1.3,3.]:list.append([a,Wild.point(a.pos,y),1.674])
        for a in w.thermals:list.append([a,Wild.point(a.pos,1.05),.889])
        for a in w.ranges.dens.values():list.append([a,Wild.point(a.pos,.691),1.586])
        if not w.ranges.job.is_empty():
            for a in w.ranges.job.sites:list.append([a,Wild.point(a.pos,.85),1.259])
        list.append([w.nest,Wild.point(w.nest.pos,.742),1.933])
    for row in list:
        var delta=row[1]-eye
        var depth=delta.dot(dir)
        if depth<.361 or depth>49.:continue
        var radius=row[2]+depth*.011
        var err=(delta-depth*dir).length()/radius
        if err>1.:continue
        var score=err*1.52+depth*.029
        if score<best:
            best=score
            result=row[0]
    return result

func click(point:Vector2,attack=false):
    if w.dive.active:
        w.act("sense" if attack else "use")
        return
    var a=find(point,attack)
    if a.get("tag")=="epic":
        w.act("bite" if attack else "sing")
    elif not a.is_empty():
        w.select(a)
        if not attack and w.prowl.choose(a):
            w.cancel_route()
            return
        w.interact(a,"bite" if attack else "")
    elif attack:w.act("bite")
    else:
        var pos=cam.ground_hit(point)
        if pos.is_finite() and pos.distance_to(w.player.pos)<101.:w.approach(pos)

