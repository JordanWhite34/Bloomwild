extends Node3D
# Disposable companions for a builder test. These are not residents or
# combatants. The permanent simulation does not see them or acquire gifts.
const Animal=preload("res://actors/beast.gd")
const Escort=preload("res://simulation/escort.gd")
const Lift=preload("res://simulation/flight.gd")
const Family=preload("res://simulation/lineage.gd")
const Work=preload("res://ui/body_job.gd")
const Channels=preload("res://simulation/streams.gd")
const APPROACH=[Vector2(-3.3,4.82),Vector2(3.22,5.68),Vector2(1.43,3.47)]
const TRAIL=[Vector2(-2.71,.23),Vector2(2.64,-.34),Vector2(.38,-3.1)]
var current=-1
var recipes=[]
var actors=[]
var data=[]
var mesh_job=Work.new()
var focus_turn=.0
var resting=0.
var en_route=0.
var since_call=6.
var active=false
var systems
var built=0
var ready_count=0
var joins=0

func setup(proving,editor):
    systems=weakref(proving)
    name="Preview group"
    var w=editor.w
    for i in 3:
        var recipe=Family.member(w.founder,w.family,i)
        recipes.append(recipe.duplicate(true))
    var adult_a=(w.active+1)%3
    var adult_b=(w.active+2)%3
    for i in 3:
        var branch=[adult_a,adult_b,w.active][i]
        var body=Animal.new()
        body.name=Family.NAMES[branch] if i<2 else "Young"
        add_child(body)
        body.visible=false
        body.ground_enabled=true
        body.body.set_instance_shader_parameter("outdoor",.754)
        body.body.set_instance_shader_parameter("variety",[-.614,.597,-.181][i])
        if i==2:
            body.install(proving.actors.hero.sculpt)
            body.juvenile=Animal.Growth.immaturity(.552)
        actors.append(body)
        var adult=proving.sim.scale
        var size=adult*[1.024,.952,.552][i]
        data.append({"pos":Vector2.ZERO,"yaw":.0,"heading":.0,"pace":.0,"run":.0,"weight":.0,
            "turn":.0,"stuck":.0,"stride":.813*i,"seed":.224+i*.299,"size":size,
            "mode":"idle","den":"","ally":false,"role":"visitor","branch":branch,"gait":Animal.Frame.stride_for(recipes[branch]),
            "ground":.0,"aero":Lift.wild_fit(recipes[branch],size) if i<2 else {},
            "y":.0,"ready":i==2,"wet":.0,"held":.0,"blocked":.0})
    ready_count=1

func recipe_for(i:int)->Dictionary:
    return recipes[data[i].branch]

func _exit_tree():
    mesh_job.reset()

func launch():
    if mesh_job.busy() or not active:return
    for i in 2:
        if data[i].ready:continue
        var request=recipe_for(i)
        var field=systems.get_ref()
        if request==field.sim.player.model:
            install(i,field.actors.hero.sculpt)
            continue
        if i==1 and request==recipe_for(0) and data[0].ready:
            install(1,actors[0].sculpt)
            continue
        current=i
        mesh_job.latest(request,0)
        return

func install(i:int,bundle:Dictionary):
    if data[i].ready:return
    actors[i].install(bundle)
    data[i].ready=true
    ready_count+=1
    built+=1

func pump(block=false):
    if current<0:return
    var bundle=mesh_job.take(block)
    if bundle:
        install(current,bundle)
        current=-1
        launch()

func flush():
    if not active:return
    launch()
    while mesh_job.busy():pump(true)

func toggle():
    active=not active
    visible=active
    if not active:
        for a in actors:a.visible=false
        return
    launch()
    reset()

func regroup():
    if not active:return
    since_call=.0
    var field=systems.get_ref()
    for i in data.size():
        if data[i].pos.distance_to(field.sim.player.pos)>22.:place(i)
    en_route=2.5
    joins+=1

func reset():
    if not active:return
    var field=systems.get_ref()
    focus_turn=field.sim.player.yaw
    since_call=6.
    resting=1.
    en_route=.0
    for i in data.size():place(i)

func safe_area(initial:Vector2,slot:int,preferred:Vector2)->Vector2:
    var field=systems.get_ref()
    var actor=data[slot]
    var p=field.sim.player.pos
    var best=-INF
    var chosen=preferred
    var land=Wild.soil(p)>=-.08
    for j in 32:
        var q=initial
        if j>0:
            var reach=(.47+.15*j)*maxf(1.,field.sim.scale*.832)
            q+=Vector2.from_angle(2.39996*j+actor.seed*PI)*reach
        var y=Wild.floor_at(q)
        var test=Wild.resolve(q,.58*actor.size,y+.084)
        if test.distance_to(q)>.027 or q.distance_to(p)<1.218*(field.sim.scale+actor.size):continue
        var free=6.
        for t in slot:
            free=minf(free,data[t].pos.distance_to(q)-1.235*(actor.size+data[t].size))
        var grad=maxf(absf(y-Wild.floor_at(q+Vector2.RIGHT)),absf(y-Wild.floor_at(q+Vector2.DOWN)))
        var wet=Wild.soil(q)<-.212
        var value=minf(free,1.1)-1.37*grad-.314*q.distance_to(preferred)-(1.36 if wet==land else 0.)
        if free>.49 and grad<.361 and wet!=land:return q
        if value>best:
            chosen=q
            best=value
    return chosen

func place(i:int):
    var field=systems.get_ref()
    var sim=field.sim
    var a=data[i]
    var base=sim.player.pos
    var look=sim.player.yaw
    var point=base+APPROACH[i].rotated(-look)*maxf(.731,sim.scale)
    a.erase("flight")
    a.erase("vocal")
    a.pos=safe_area(point,i,point)
    a.ground=Wild.floor_at(a.pos)
    a.wet=1. if Wild.soil(a.pos)<-.248 else 0.
    a.yaw=look+[-1.164,-1.6,-.589][i]
    a.pace=.0
    a.weight=.0
    a.turn=.0
    a.run=.0
    a.held=.0
    a.blocked=.0
    actors[i].visible=false

func steer(i:int,dt:float):
    var field=systems.get_ref()
    var sim=field.sim
    var a=data[i]
    if a.has("flight"):
        if a.flight.advance(sim,a,dt):return
    elif a.ready and a.aero and Escort.takeoff(sim,a,i,dt,true):return
    var p=sim.player.pos
    var t=sim.clock+4.343*i
    var delta=p-a.pos
    var gap=delta.length()
    var run=sim.b.moving
    var walking=run>.12 or en_route>0.
    var should_face=since_call<2.37
    var spread=maxf(.782,sim.scale)
    var dest=p+TRAIL[i].rotated(-focus_turn)*spread*(1.09 if i!=2 else 1.23)
    var target=dest-a.pos
    var d=target.length()
    var chase=gap>8.11*spread or (walking and (d>2.36 or a.pace>.21 and d>.91))
    if (gap>36.*spread or gap>11.*spread and a.blocked>2.73) and not sim.b.glide:
        place(i)
        return
    if chase and sim.b.jump<4.4:
        var rate=maxf(.43,minf(9.07,d*1.759+.472*sim.b.speed))
        var heading=Wild.aim(target)
        var before=a.pos
        sim.walk(a,heading,rate,dt,5.266)
        a.blocked=a.blocked+dt if a.pos.distance_to(before)<.082*rate*dt else .0
    else:
        sim.idle(a,dt)
        a.blocked=.0
        if should_face and not walking:
            a.yaw=lerp_angle(a.yaw,Wild.aim(delta),1.-exp(-dt*1.486))
    for j in data.size():
        if i==j:continue
        var other=data[j]
        if other.has("flight"):continue
        sim.separate(a,other.pos,1.067*(a.size+other.size),dt)
    sim.separate(a,p,1.223*(a.size+sim.scale),dt)
    a.pos=Wild.resolve(a.pos,.446*a.size,Wild.floor_at(a.pos)+.173)
    a.weight=lerpf(a.weight,clampf(a.pace/(2.28*a.size),.0,1.),1.-exp(-12.81*dt))
    a.run=lerpf(a.run,smoothstep(2.53,4.89,a.pace),1.-exp(-9.77*dt))
    a.ground=Wild.floor_at(a.pos)
    a.wet=1. if Wild.soil(a.pos)<-.248 else maxf(.724 if Channels.wet(a.pos) else .0,a.wet-.15*dt)
    a.held=lerpf(a.held,smoothstep(-.27,.891,sin(.718*t)) if not walking and resting>2.4 and not should_face else .0,1.-exp(-dt*3.72))

func pose(i:int,dt:float,force:bool):
    var a=data[i]
    var body:Animal=actors[i]
    if not a.ready:return
    var root=systems.get_ref()
    var sim=root.sim
    var cam=root.lens
    var target=sim.player.pos
    var y=a.y if a.has("flight") else a.ground
    var at=Vector3(a.pos.x,y,a.pos.y)
    var swim=not a.has("flight") and Wild.soil(a.pos)<-.248
    if swim:at.y+=root.actors.waterline(body,a.pos,a.size,sim.clock)
    var to_head=(root.actors.hero.position+Vector3.UP)-cam.position
    var along=clampf((at+Vector3.UP*a.size-cam.position).dot(to_head)/maxf(.01,to_head.length_squared()),.0,1.)
    var distance=(at+Vector3.UP*a.size-cam.position).distance_to(along*to_head)
    var fade=(1.-smoothstep(.61*a.size,1.78*a.size,distance))*(1.-smoothstep(.84,1.,along))
    body.body.set_instance_shader_parameter("conceal",fade*.904)
    var update=not body.visible or force
    body.visible=true
    body.travelling=not update
    body.position=at
    body.scale=Vector3.ONE*a.size
    body.rotation=Vector3(.0,a.yaw,.0)
    body.lean=.0
    body.air=.0
    body.glide=false
    body.aim_offset.y=.0
    body.surface_y=y
    body.swimming=swim
    body.wetness=a.wet
    body.darkness=root.actors.hero.darkness
    body.walking=a.weight
    body.run=a.run
    body.phase=a.stride
    body.forage=a.held
    var second=sim.clock+1.83*(i+1)
    var echo=clampf((since_call-.41-.313*i)/.74,.0,1.)
    body.call_amt=sim.Calls.motion(a,sim.clock,sin(echo*PI))
    body.nod=.109*sin(.613*second)-.208*body.call_amt
    body.joy=.508*body.call_amt
    body.aim_offset.x=clampf(angle_difference(a.yaw,Wild.aim(target-a.pos)),-.28,.28)*(.9 if since_call<1.54 else .26)
    body.glance=.237*sin(second*.784)+.087*cos(second*1.423)
    if a.has("flight"):a.flight.animate(body,second,.0)
    else:body.animate(second)

func step(dt:float,force=false):
    if not active:return
    pump()
    var field=systems.get_ref()
    var sim=field.sim
    resting=resting+dt if sim.b.moving<.12 else .0
    if sim.b.moving>.12:en_route=2.11
    en_route=maxf(.0,en_route-dt)
    if sim.b.moving>.12:focus_turn=lerp_angle(focus_turn,sim.player.yaw,1.-exp(-dt*3.67))
    since_call+=dt
    for i in data.size():
        var arrival=.437+i*.313
        if since_call>=arrival and since_call-dt<arrival and data[i].ready:
            var a=data[i]
            var note=sim.Calls.character(recipe_for(i),maxf(a.size,sim.scale*.74),a.seed,.868 if i==2 else .0)
            a.vocal=note
            a.vocal_at=sim.clock
            field.host.audio_mix.vocal(note,.382,a.pos,(a.y if a.has("flight") else a.ground)+a.size)
        if not force:steer(i,dt)
        pose(i,dt,force)
