extends RefCounted

# Paths from the regular grazing circuits to permanent berry and sunfruit
# plants. Coordinates are in world metres. The last point is the plant.
# Keep the band indices stable, like the animals' migration_<band>_<n> IDs.
const Design=preload("res://simulation/designs.gd")
const LANES={
    0:[Vector2(164,90),Vector2(182.79,93.14),Vector2(188.07,92),Vector2(221.2,100.58),
        Vector2(259.94,106.04),Vector2(280.7,109.51)],
    1:[Vector2(-373,79),Vector2(-368.11,64.71),Vector2(-360.49,30.08),Vector2(-360.17,29.13),
        Vector2(-351.82,17.08),Vector2(-351.49,16.13)],
    2:[Vector2(160,-276),Vector2(163.84,-267.81),Vector2(162.34,-250.44),Vector2(172.3,-221.14),
        Vector2(180.87,-214.56)],
    3:[Vector2(-320,-352),Vector2(-320.93,-358.63),Vector2(-319.02,-361.14),Vector2(-316.46,-371.86),
        Vector2(-316.14,-372.8),Vector2(-305.97,-390.42),Vector2(-295.53,-393.21),
        Vector2(-294.57,-396.04),Vector2(-291.72,-398.24),Vector2(-292.65,-404.87),
        Vector2(-294.84,-414.02),Vector2(-289.41,-430.09),Vector2(-281.11,-457.81),
        Vector2(-278.26,-460),Vector2(-278.57,-462.21),Vector2(-279.19,-463.48),
        Vector2(-278.87,-464.42),Vector2(-279.5,-465.68),Vector2(-280.44,-469.16)],
    8:[Vector2(531,-771),Vector2(519.25,-730.22),Vector2(519.48,-726.22),Vector2(526.25,-712.56),
        Vector2(534.25,-676.9),Vector2(536.36,-675.01)],
    9:[Vector2(-498,-348),Vector2(-484.25,-340.22),Vector2(-475.11,-339.05),Vector2(-469.76,-333.12),
        Vector2(-452.36,-300.39),Vector2(-453.17,-298.31)],
    10:[Vector2(1257,211),Vector2(1264.92,207.78),Vector2(1281.01,195.7),Vector2(1285.43,191.63),
        Vector2(1304.64,172.59),Vector2(1305.61,166.26)],
    11:[Vector2(-717,838),Vector2(-751,773.05),Vector2(-765.52,756.27),Vector2(-772.15,753.43)],
    12:[Vector2(237,-543),Vector2(193.52,-541.01),Vector2(190.69,-540.06),Vector2(173.71,-531.17),
        Vector2(168.35,-531.48),Vector2(165.51,-530.52),Vector2(150.13,-516.9),
        Vector2(143.54,-511.51)],
    13:[Vector2(211,-830),Vector2(233.27,-841.62),Vector2(251.07,-844.9),Vector2(261.89,-852.26),
        Vector2(272.85,-865.46)],
    14:[Vector2(-550,454),Vector2(-580.83,422.09),Vector2(-621.12,395.34)],
    15:[Vector2(-331,89),Vector2(-341.45,60.88),Vector2(-340.03,56.09),Vector2(-351.9,32.76),
        Vector2(-350.72,30.19),Vector2(-350.48,27.97),Vector2(-354.76,13.56),Vector2(-369.66,-15.04)],
    16:[Vector2(372,-314),Vector2(348.76,-337.77),Vector2(347.36,-337.96),Vector2(329.49,-364.58),
        Vector2(324.58,-375.93)],
    17:[Vector2(40,-659),Vector2(7.1,-655.93),Vector2(-2.59,-652.72),Vector2(-5.33,-650.36),
        Vector2(-35.88,-644.56),Vector2(-45.44,-640.36),Vector2(-52.64,-641.48),
        Vector2(-61.08,-644.47),Vector2(-72.01,-643.11),Vector2(-74.24,-644.85)]
}

# A group grazes between runs. During the brief rush the feet, skin,
# alarm response and collisions are still those of the actual residents.
const REST=142.
const BROWSE=16.
const CRUISE=6.42
const NEAR=27.
var joined=-1
var welcome=.0

static func clear(w)->bool:
    return w.wind.unoccupied(w) and not w.epic.active and not w.nacre.active and not w.orders.scouting and not w.orders.runner and not w.greeting.active and not w.special.partner

static func running(w)->bool:
    return w.b.sprint and w.b.speed>3.4 and not w.b.swim and w.b.jump<.18 and w.b.dash<=.0 and w.b.bite<=.0 and not w.special.action and clear(w)

static func route(f,w)->Dictionary:
    var lane=LANES[f.band]
    # The herd bends in from its current grazing position, so it never
    # has to warp to the beginning of a trail or to the returning group.
    var path=[f.mid]
    var distances=[.0]
    var begin=0
    for i in range(1,lane.size()):
        if lane[i].distance_squared_to(f.mid)>27.*27.:break
        if w.broods.clear_path(f.mid,lane[i],.69):begin=i
    for i in range(begin,lane.size()):
        var p=lane[i]
        var length=p.distance_to(path.back())
        if length<.05:continue
        distances.append(distances.back()+length)
        path.append(p)
    return {"path":path,"stations":distances,"length":distances.back(),"along":.0,"back":false,"feed":.0,"speed":.0}

static func at(t:Dictionary,d:float)->Vector2:
    if d<=.0:return t.path[0]
    if d>=t.length:return t.path.back()
    for i in range(1,t.path.size()):
        if d<t.stations[i]:
            return t.path[i-1].move_toward(t.path[i],d-t.stations[i-1])
    return t.path.back()

static func bearing(t:Dictionary,d:float)->float:
    var v=at(t,d+3.8)-at(t,d-3.8)
    return Wild.aim(-v if t.back else v)

static func plant(w,band:int)->Dictionary:
    var to=LANES[band].back()
    for f in w.food_near(to,1.):
        if f.pos.distance_squared_to(to)<.1 and f.type in ["berry","sunfruit"] and not f.temporary and not f.has("source"):return f
    return {}

static func leader(w,f)->Dictionary:
    var adult={}
    var count=0
    for id in f.units:
        var a=w.actors[id]
        if a.pos.distance_squared_to(f.mid)>289. or a.swim or not w.contact_call.available(a):continue
        count+=1
        if not adult or adult.size<a.size:adult=a
    return adult if count>=2 else {}

# In open country a runner heading towards the feeding ground can set
# the herd off early. A group also travels on its own while being watched.
func leave(w,f,dt:float):
    if f.band not in LANES or f.flee_time>.0 or f.rest>.0 or w.p.stage<2:return
    if f.mid.distance_squared_to(LANES[f.band][0])>324. or w.ranges.offer:return
    if not clear(w) or w.b.jump>.36 or w.b.swim or w.b.dash>0. or w.b.bite>0. or w.clock<w.contact_call.quiet_until:return
    # Approaching with an explicit song, offer or tracking pin should
    # never make the selected animal harder to reach.
    if w.destination.get("id") in f.units or w.waypoint.get("actor_id") in f.units or w.selected.get("id") in f.units:return
    var goal=LANES[f.band].back()
    var run=running(w) and Wild.dir(w.player.yaw).dot((goal-f.mid).normalized())>.47
    if run:
        if f.mid.distance_squared_to(w.player.pos)>462.:return
        if (f.mid-w.player.pos).dot(Wild.dir(w.player.yaw))>9.:return
    elif w.night or w.b.speed>1.2:return
    var patch=plant(w,f.band)
    if not patch or patch.timer>0.:return
    var a=leader(w,f)
    if not a:return
    f.watch+=dt
    if not run and f.watch<5.5+a.seed*4.:return
    # The path from the exact grazing position may be partly blocked.
    # Prefer the first clear segment that heads into the lane.
    f.trip=route(f,w)
    f.watch=.0
    if w.clock-a.get("vocal_at",-51.)>9.4 and welcome<=0.:
        w.Calls.utter(w,a,.56)
        welcome=7.2

func scatter(f):
    if joined==f.band:joined=-1
    f.watch=.0
    if not f.trip:return
    f.trip.back=true
    f.trip.feed=.0

func advance(w,f,dt:float,force:bool):
    if not f.trip:
        if not force:leave(w,f,dt)
        if not f.trip:return
    var t=f.trip
    if t.feed>.0:
        var patch=plant(w,f.band)
        if not patch or patch.timer>0.:t.feed=minf(t.feed,2.6)
        t.feed=maxf(.0,t.feed-dt)
        if t.feed<=.0:t.back=true
    else:
        var remaining=t.along if t.back else t.length-t.along
        var pace=4.25 if t.back else CRUISE+.34*clampf(w.fauna[f.kind].speed-2.,.0,1.)
        t.speed=move_toward(t.speed,pace,dt*9.4)
        t.along=move_toward(t.along,.0 if t.back else t.length,dt*minf(t.speed,1.74+remaining*1.23))
        if t.back and t.along<=.0:
            f.trip={}
            f.rest=REST
            return
        if not t.back and t.along>=t.length:
            t.feed=BROWSE
            t.speed=.0
    f.mid=at(t,t.along)
    f.heading=bearing(t,t.along)
    if f.flee_time<=.0:f.mood="graze" if t.feed>.0 else "return" if t.back else "run"
    if not force and f.mood=="run" and running(w) and alongside(w,f):
        # Regain your breath only beside at least two actual runners.
        # Leaving the herd, jumping or being attacked ends it immediately.
        joined=f.band

func breathe(w,dt:float):
    if joined<0:return
    var f=w.ranges.flocks[joined]
    if f.mood!="run" or not running(w) or not alongside(w,f):
        joined=-1
        return
    w.player.stamina=minf(100.,w.player.stamina+dt*18.)

static func alongside(w,f)->bool:
    if w.player.pos.distance_squared_to(f.mid)>256.:return false
    var forward=Wild.dir(w.player.yaw)
    if forward.dot(Wild.dir(f.heading))<.57:return false
    var n=0
    for id in f.units:
        var a=w.actors[id]
        if a.mode!="migrating" or a.ally or a.swim or a.pace<3. or a.aggro>0.:continue
        if forward.dot(Wild.dir(a.yaw))<.48 or a.pos.distance_squared_to(w.player.pos)>121.:continue
        n+=1
        if n>=2:return true
    return false

static func target(f,a)->Vector2:
    var t=f.trip
    if t.feed>.0:
        # Spread out to crop leaves without covering or consuming the fruit.
        var angle=TAU*(a.order+.36*a.seed)/f.size+.17*sin(a.seed*TAU)
        var nibble=.72*sin(t.feed*.63+a.seed*TAU)
        return f.mid+Wild.dir(angle)*(2.05+.96*a.seed+.08*f.size+nibble)
    # Two loose files. Give the inside animal the shorter line at a bend.
    var rank=floori(a.order/2.)*2.09+a.seed*1.64
    var d=t.along+(1. if t.back else -1.)*rank
    var drift=.19*sin(t.along*.217+a.seed*TAU)
    var side=(-1. if a.order%2 else 1.)*(.76+a.seed*.58+drift)
    # At the ends of the trail let the stragglers take a shorter step
    # along the tangent instead of stacking them on the same two points.
    var station=clampf(d,.0,t.length)
    var tangent=Wild.dir(bearing(t,station))
    return at(t,station)+tangent.orthogonal()*side-tangent*minf(4.,.58*absf(d-station))

static func steer(w,a,f,dt:float):
    var distance=a.pos.distance_to(a.goal)
    if f.mood=="graze" and distance<.86:
        # Individuals alternate a mouthful with raising the head to
        # watch the meadow. Turn in towards the leaves between bites.
        var watch=sin(f.trip.feed*1.19+a.seed*TAU*2.)>.785
        a.mode="watch" if watch else "graze"
        var toward=Wild.aim(f.mid-a.pos)+(.95 if watch else .14)*(1. if a.seed>.5 else -1.)
        a.yaw=lerp_angle(a.yaw,toward,1.-exp(-2.67*dt))
        w.idle(a,dt)
        return
    a.mode="migrating"
    var speed=minf(3.61 if f.mood=="graze" else 8.32,distance*(1.53+.22*a.seed))
    var half=a.stride>=PI
    w.walk(a,Wild.aim(a.goal-a.pos),speed,dt)
    if not half and a.stride>=PI and a.pace>4. and a.order%3==0 and a.pos.distance_squared_to(w.player.pos)<22.*22.:
        var at=a.pos-Wild.dir(a.yaw)*.63*a.size
        var wet=w.Streams.wet(at)
        w.pop(at,"splash" if wet else "dust",3 if wet else 2,w.Streams.splash_height(at,.13) if wet else .09)

# Save progress along the authored route only. No arbitrary world position,
# waypoint array or food ID from an imported lineage is used as a target.
static func snapshot(r)->Dictionary:
    var result={}
    for f in r.flocks:
        if f.start==f.origin and not f.trip and f.rest<=.0 and f.flee_time<=.0:continue
        var row=[fposmod(f.start+r.migrate_time*f.rate,f.length),maxf(.0,f.rest),maxf(.0,f.flee_time)]
        if f.trip:row.append_array([f.trip.along,f.trip.back,f.trip.feed,f.trip.speed])
        result[str(f.band)]=row
    return result

static func restore(w,raw):
    if not raw is Dictionary:return
    var r=w.ranges
    for f in r.flocks:
        var row=raw.get(str(f.band))
        if not row is Array or row.size() not in [3,7]:continue
        var advance=r.migrate_time*f.rate
        var at_rest=Design.number(row[0],.0,f.length,fposmod(f.origin+advance,f.length))
        f.start=fposmod(at_rest-advance,f.length)
        f.rest=Design.number(row[1],.0,REST,.0)
        f.flee_time=Design.number(row[2],.0,6.138,.0)
        if row.size()!=7 or f.band not in LANES:continue
        r.locate(f,r.migrate_time*f.rate+f.start)
        if f.mid.distance_squared_to(LANES[f.band][0])>342.:continue
        var t=route(f,w)
        t.along=Design.number(row[3],.0,t.length,.0)
        t.back=(row[4] is bool and row[4]) or f.flee_time>0.
        if not t.back and t.along>=t.length-.01:t.feed=Design.number(row[5],.0,BROWSE,.0)
        t.speed=Design.number(row[6],.0,7.,.0)
        f.trip=t

# The simulation sleeps outside 141 m, while the largest migrants can
# still be seen. Test one short stride at the herd update rate, then
# interpolate just its pose until it enters or leaves the active disk.
static func far_stride(w,a,future:Vector2,f):
    var pace=7.65 if f.trip else 4.42 if f.flee_time>.0 else 1.52
    var at=a.pos.move_toward(future,pace*.25)
    at=Wild.resolve(at,.431*a.size,Wild.floor_at(at)+.16)
    var delta=at-a.pos
    var speed=delta.length()*4.
    a.pace=speed
    a.aggro=.0
    a.prey=""
    a.weight=minf(1.,speed/(2.226*a.size))
    a.run=smoothstep(2.61,4.93,speed)
    var facing=Wild.aim(delta) if speed>.1 else f.heading
    var stride=speed*TAU/(w.Gait.distance(a.weight,a.run)*a.gait*a.size)
    a.far_step={"time":.25,"velocity":delta*4.,"rise":(Wild.floor_at(at)-a.y)*4.,"facing":facing,"stride":stride}

static func interpolate(a:Dictionary,dt:float):
    var step:Dictionary=a.far_step
    var d=minf(dt,step.time)
    a.pos+=step.velocity*d
    a.y+=step.rise*d
    a.ground=a.y
    a.yaw=lerp_angle(a.yaw,step.facing,1.-exp(-7.*d))
    a.stride=fposmod(a.stride+step.stride*d,TAU)
    a.tame=maxf(.0,a.tame-dt)
    step.time-=d
    if step.time<=.0:a.erase("far_step")
