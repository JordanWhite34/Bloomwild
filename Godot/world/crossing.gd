extends Node3D
# The common population cache supplies the field and studio anatomy.
# Only its gait, gaze, foley and encounter animation are special here.
const Beast=preload("res://actors/beast.gd")
const Pose=preload("res://simulation/epic_pose.gd")
const Stampede=preload("res://world/stampede.gd")
var beast:Beast
var surge=Stampede.new()
var debris=preload("res://world/shatter.gd").new()
var stone:MeshInstance3D
var last=""
var press_cycle=-1
var revision=-1
var sky
var camp
var state
var mouth=Vector3.ZERO
var hit=false
var voice=.0

func _init():
    add_child(debris)
    add_child(surge)

func setup(w,stage,actors,garden):
    name="Longwater"
    sky=stage
    camp=actors
    state=w
    surge.setup(stage)
    surge.strike.connect(sound)
    stone=MeshInstance3D.new()
    add_child(stone)
    stone.name="River cobble"
    stone.visible=false

func sound(at:Vector3,force:float,wet:bool):
    if voice>.0:return
    voice=.21
    var where=Wild.pos(at)
    var gain=clampf(1.734-state.player.pos.distance_to(where)*.021,.2,1.26)*minf(force,1.)
    state.sound("splash" if wet else "stomp2",.646,gain,where)
    if wet:state.sound("stomp2",.616,gain*.719,where)

func mount(e):
    if not debris.cobble and debris.is_inside_tree():
        debris.setup()
        stone.mesh=debris.cobble
    if not beast:
        beast=Beast.new()
        beast.name=e.TITLE
        add_child(beast)
        beast.body.set_instance_shader_parameter("outdoor",.936)
    if revision!=state.stock.turn(e.ID):
        beast.install(camp.model(e.ID,0))
        revision=state.stock.turn(e.ID)
    beast.visible=true

func cast(e):
    var t=e.time
    var progress=clampf(t/Pose.STONE_TIME,.0,1.)
    if e.stage!="sweep" or progress>=1.:
        stone.visible=false
        return
    var destination=Wild.point(e.threat)
    destination.y=maxf(destination.y,surge.shoreline(e.threat))+debris.START
    # Release from the moving jaw socket then follow a single arc.
    if last!="sweep":
        mouth=Pose.mouth(beast)
        debris.bearing=Wild.aim(Wild.pos(mouth)-e.threat)
        stone.set_instance_shader_parameter("wetness",.23)
    stone.visible=true
    # Solve the launch velocity for the telegraphed impact time.
    # Gravity is shared with the player and the Chert fracture bake.
    var flight=Pose.STONE_TIME*e.LENGTHS.sweep
    stone.position=mouth.lerp(destination,progress)+Vector3.UP*(.5*17.47*flight*flight)*progress*(1.-progress)
    var spin=Vector3(-4.251,-2.116,-.829)*(1.-progress)
    stone.basis=Basis(Vector3.UP,debris.bearing)*Basis.from_euler(spin)

func shape(e):
    Pose.shape(state,e,beast)
    beast.darkness=sky.night
    beast.body.set_instance_shader_parameter("moonwash",sky.night*.86+sky.dusk*.21)
    beast.animate(state.clock*.707)
    cast(e)

func step(dt:float,force=false):
    var e=state.epic
    voice=maxf(.0,voice-dt)
    debris.step(state,dt,sky.get("rain") if "rain" in sky else .0)
    if not e.present:
        if beast:beast.hide()
        stone.visible=false
        if last or not surge.trail.is_empty():
            surge.step(dt,null)
            surge.front()
        last=""
        return
    mount(e)
    shape(e)
    if e.stage=="slam" and last!="slam":surge.slam(beast,1.377,e.elapsed)
    if e.stage=="sweep" and e.hit and not hit:
        var target=Wild.point(e.threat)
        var water=surge.shoreline(e.threat)
        var wet=water>Wild.soil(e.threat)+.015
        if wet:target.y=water
        var late=maxf(.0,e.elapsed-Pose.STONE_TIME*e.LENGTHS.sweep)
        if last!="sweep":debris.bearing=Wild.aim(e.body-e.threat)
        debris.scatter(state,target,wet,late)
        surge.impact(target,1.186 if wet else .775,wet,late)
    hit=e.stage=="sweep" and e.hit
    surge.step(dt,beast)
    if e.stage=="bellow" and e.elapsed>=.645 and press_cycle!=e.event_id:
        press_cycle=e.event_id
        if e.elapsed<2.42:surge.brace(beast,e.elapsed-.645)
    if e.stage=="slam":surge.front(e.threat,e.pulse,e.time)
    else:surge.front()
    last=e.stage

