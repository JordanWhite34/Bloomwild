extends Node3D
# Nearby flocks borrow the exact same streamed rigs as animals on land.
# No active AI across the island. A distant flock's pose is recoverable
# from world time and its clearing. Only a pair answering a call pursues.
const Animal=preload("res://actors/beast.gd")
var groups={}
var models={}
var airborne=[]
var phase=0
var last_world=0

func retire():
    for row in models.values():row.beast.queue_free()
    models.clear()
    airborne.clear()
    groups.clear()

func body(actors,a:Dictionary,lod:int,urgency:float,sync:bool)->Dictionary:
    var cache=actors.scheduler
    var index=cache.key(a.kind,lod,a.build)
    var src={}
    if not sync:
        cache.request(actors.stock,a.kind,lod,a.build,urgency)
        cache.hot[index]=true
        src=cache.cache.get(index,{})
        if not src and lod!=2:
            index=cache.key(a.kind,2,a.build)
            cache.request(actors.stock,a.kind,2,a.build,urgency+9.3)
            cache.hot[index]=true
            src=cache.cache.get(index,{})
        if not src:return {}
        cache.accessed(index)
    else:
        cache.hot[index]=true
        src=actors.model(a.kind,lod,a.build)
    if not models.has(a.id):
        var animal=Animal.new()
        add_child(animal)
        animal.name="Rider_%s"%a.id
        models[a.id]={"id":a.id,"kind":a.kind,"beast":animal,"rev":-1,"generation":-1,"mesh":"","next":.0}
    var row=models[a.id]
    if row.mesh!=index or row.rev!=a.rev:
        var b=row.beast
        b.install(src)
        b.body.set_instance_shader_parameter("variety",a.seed*2.-1.)
        row.mesh=index
        row.rev=a.rev
        row.next=.0
    return row

func place(a,w,cam,weather,actors,force:bool,escort:bool):
    var at=Vector3(a.pos.x,a.y,a.pos.y)
    var away=at-cam.position
    var distance=away.length()
    var close=cam.photo or distance<38.
    var low=not weather.advanced
    var high=weather.high_quality
    var max_angle=.04 if distance>48. else -.18
    var onscreen=close or away.dot(-cam.basis.z)>max_angle*distance
    if not onscreen and not escort:return
    var sync=not actors.streaming or cam.photo
    var lod=0 if cam.photo and distance<13. else 1 if distance<24. or escort or cam.photo and distance<65. else 2
    var row=body(actors,a,lod,distance+(5. if escort else 31.),sync)
    if not row:return
    row.generation=phase
    var b=row.beast
    if not b.visible:row.next=.0
    b.visible=true
    b.position=at
    b.rotation=Vector3(.0,a.yaw,.0)
    b.scale=Vector3.ONE*a.size
    b.body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if high or close else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if force or close or w.clock>=row.next or escort:
        var interval=.0 if distance<45. else 3./60. if distance<92. else 5./60. if not low else 8./60.
        row.next=actors.scheduler.next_pose(w.clock,interval,a.seed)
        b.darkness=actors.hero.darkness
        b.body.set_instance_shader_parameter("moonwash",weather.night*.917+weather.dusk*.197)
        b.aim_offset=Vector2.ZERO
        b.walking=.0
        b.run=.0
        b.air=1.
        b.glide=true
        b.call_amt=w.Calls.motion(a,w.clock)
        b.glance=sin(a.flight.phase*.076)*.16
        b.lean=.12
        a.flight.animate(b,w.p.elapsed,.0)
        row.basis=Transform3D(Basis(Vector3.UP,-a.yaw),Vector3.ZERO)*Transform3D(b.transform.basis,b.position-at)
    else:
        b.transform=Transform3D(Basis(Vector3.UP,a.yaw),at)*row.basis
    airborne.append(row)

func step(w,cam,weather,actors,dt:float,force=false):
    if last_world!=w.get_instance_id():
        retire()
        last_world=w.get_instance_id()
    phase+=1
    airborne.clear()
    var pos=cam.frame_point if cam.photo else actors.hero.position
    var radius=151. if weather.high_quality else 123. if weather.advanced else 83.
    var centers=[]
    var touring=w.tailwind.active
    if not touring and not w.epic.music:
        for q in w.wind.sites:
            var d=Wild.pos(pos).distance_squared_to(q.point)
            if d>radius*radius:continue
            centers.append([q,d])
        for q in w.wind.canopy.sites.values():
            var vertical=pos.y-q.top
            if absf(vertical)>radius:continue
            var d=absf(Wild.pos(pos).distance_to(q.center)-q.radius)
            var dist2=d*d+vertical*vertical
            if dist2<radius*radius:centers.append([q,dist2])
    if centers.size()>2:centers.sort_custom(func(a,b):return a[1]<b[1])
    var count=3 if weather.high_quality else 2
    var nearby={}
    for pair in centers:
        if nearby.size()>=count:break
        var q=pair[0]
        var i=q.id
        var kind=w.sky.native(i)
        var rev=w.stock.turn(kind)
        if not groups.has(i) or groups[i].rev!=rev:
            groups[i]={"members":w.sky.flock(w,q),"rev":rev}
        nearby[i]=groups[i]
        for a in groups[i].members:
            if w.sky.lift_id==i and a.id in [w.sky.company[0].id,w.sky.company[1].id]:continue
            w.sky.circle(a,q,w.p.elapsed)
            place(a,w,cam,weather,actors,force,false)
    groups=nearby
    for a in w.sky.company:
        place(a,w,cam,weather,actors,force,true)
    for id in models.keys():
        var row=models[id]
        if row.generation!=phase:
            row.beast.visible=false
            if phase-row.generation>38:
                row.beast.queue_free()
                models.erase(id)

