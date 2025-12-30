extends RefCounted

# A stop on a rare animal's ordinary route. Nothing is attracted to the player,
# and the patrol goal survives the stop. One loose find per species at most.
const Motion=preload("res://simulation/rare_motion.gd")
const DELAY={"sentinel":84., "leviathan":98., "drifter":108., "redwind":97.}
const FOOD={"sentinel":"sunfruit","leviathan":"meat","drifter":"meat","redwind":"quill"}
const SIZE={"sentinel":.94,"leviathan":.96,"drifter":.84,"redwind":1.}
const CROWNS={"honey":6.21,"rosewood":6.37,"fan":4.79,"amber":7.12}
const LIFETIME=57.
var active={}
var falling={}
var finds={}
var ready={}
var poll={}

static func dry(p:Vector2,clearance:float=.46)->bool:
    var y=Wild.soil(p)
    return y>.025 and Wild.resolve(p,clearance,y+.09).distance_squared_to(p)<.004

# A canopy must be within reach of the head. For a cache the stalker can
# follow a scent for a few paces, but won't cut through a trunk or a pool.
func tree_stop(w,a:Dictionary,giant:bool)->Dictionary:
    # Query the same small set of cells used by the soaring birds. Avoid
    # walking the entire forest on the first approach to a rare animal.
    var reach=Vector2.ONE*(12.24 if giant else 9.6)
    var lower=Vector2i(((a.pos-reach)/Wild.TREE_CELL).floor())
    var upper=Vector2i(((a.pos+reach)/Wild.TREE_CELL).floor())
    var best=INF
    var site={}
    for x in range(lower.x,upper.x+1):
        for y in range(lower.y,upper.y+1):
            for tree in Wild.tree_cells.get(Vector2i(x,y),[]):
                if tree.kind not in CROWNS and tree.kind!="mooncap":continue
                if giant==(tree.kind=="mooncap"):continue
                var stem=Wild.at(tree)
                var delta=stem-a.pos
                var dist=delta.length()
                if dist<(6.67 if giant else 3.83) or dist>(12.24 if giant else 9.6):continue
                var axis=delta/dist
                var turn=absf(angle_difference(a.yaw,Wild.aim(axis)))
                if turn>(1.28 if giant else 1.74):continue
                var stop=a.pos
                var at=stem
                var lift=.1
                if giant:
                    var top=tree.y+CROWNS[tree.kind]*tree.scale
                    if top-a.ground<3.1 or top-a.ground>10.62:continue
                    at=a.pos+axis*clampf(dist-.63,7.05,8.81)
                    if at.distance_to(stem)>2.22*tree.scale:continue
                    lift=top-Wild.floor_at(at)
                else:
                    at=stem-axis*(tree.radius+.83)
                    # The mooncap stalk bows into the cache. Allow room
                    # for the muzzle ahead of the digging forepaw.
                    stop=at-axis*(2.81+.216*tree.scale)
                    if not dry(at) or not w.broods.clear_path(a.pos,stop,.63):continue
                    if stop.distance_squared_to(w.player.pos)<99.:continue
                var score=turn*2.44+absf(dist-(9.4 if giant else 4.35))
                if score>=best:continue
                var landing=ground_near(at,axis,stop,giant,w.player.pos)
                if not landing.is_finite():continue
                site={"approach":stop,"dir":axis,"from":Wild.point(at,lift),"land":landing,"tree":tree}
                best=score
    return site

func ground_near(at:Vector2,axis:Vector2,body:Vector2,giant:bool,viewer:Vector2)->Vector2:
    var side=axis.orthogonal()
    var best=INF
    var result=Vector2.INF
    for i in 16:
        var p=at+side.rotated(i*TAU/16.)*(1.96 if giant else 1.47)
        if not dry(p) or p.distance_to(body)<(5.64 if giant else 2.36):continue
        var height=Wild.soil(p)
        var across=(p-at).dot(axis)
        if across>.73:continue
        # Where either side is clear, favor the visible side of the paw.
        var score=absf(height-Wild.soil(at))+.68*absf(across)-.233*(p-at).dot((viewer-at).normalized())
        if score<best:
            best=score
            result=p
    return result

# The lateral and forward offsets are Breakwater's two leading paws, in
# metres. Drag back through water toward an exposed patch of wet sand.
func sandbar(a:Dictionary)->Dictionary:
    # This giant still stands on the bottom in water up to its knees.
    # The raking foot itself must reach a shallow shelf beside dry sand.
    if Wild.soil(a.pos)<-1.26 or a.ground>1.36:return {}
    var best=INF
    var site={}
    for i in [0,1,-1,2,-2,3,-3,4,-4,5,-5]:
        var axis=Wild.dir(a.yaw+i*.245)
        for side in [-1.,1.]:
            var out=axis.orthogonal()*side
            var at=a.pos+axis*4.04+out*3.41
            var y=Wild.soil(at)
            if y>-.024 or y< -1.53:continue
            if Wild.resolve(at,.71,.086).distance_squared_to(at)>.01:continue
            for step in 4:
                var p=at-axis*(1.51+.674*step)+out*1.912
                if not dry(p) or Wild.soil(p)>.61:continue
                var score=absf(y+.42)+absf(Wild.soil(p)-.126)+absf(i)*.16+step*.08
                if score>=best:continue
                best=score
                site={"approach":a.pos,"dir":axis,"from":Vector3(at.x,.09,at.y),"land":p,"side":side}
    return site

# The feet need a clear path. The open wings also need room between
# trunks, above the rocks on either side of the bound.
func wing_room(at:Vector2,axis:Vector2)->bool:
    for stride in [.49,3.31]:
        var mid=at+axis*stride
        var height=Wild.floor_at(mid)+2.13
        for lateral in [-2.32,2.32]:
            var p=mid+axis.orthogonal()*lateral
            if Wild.resolve(p,1.76,height).distance_squared_to(p)>.015:return false
    return true

func ridge(w,a:Dictionary)->Dictionary:
    if a.ground<2.1 or a.swim:return {}
    var yaw=a.yaw
    for f in w.ranges.flocks:
        if f.kind=="grazer" and f.mid.distance_squared_to(a.pos)<289.:
            var herd=Wild.aim(f.mid-a.pos)
            if absf(angle_difference(a.yaw,herd))<1.43:yaw=herd
            break
    for step in [0,1,-1,2,-2,3,-3,4,-4]:
        var axis=Wild.dir(yaw+step*.3)
        if absf(angle_difference(a.yaw,Wild.aim(axis)))>1.43:continue
        var finish=a.pos+axis*5.24
        if finish.distance_squared_to(w.player.pos)<104.:continue
        if not w.broods.clear_path(a.pos,finish,.82) or not wing_room(a.pos,axis):continue
        for side in [1.,-1.]:
            var across=axis.orthogonal()*side
            var landing=a.pos+axis*2.04+across*3.84
            if not dry(landing):continue
            return {"approach":a.pos,"dir":axis,"from":Wild.point(a.pos+axis*.72+across*3.49,3.19),
                "land":landing,"side":side,"finish":finish,"hour":w.day}
    return {}

func location(w,a:Dictionary)->Dictionary:
    match a.kind:
        "sentinel":return tree_stop(w,a,true)
        "leviathan":return sandbar(a)
        "drifter":return tree_stop(w,a,false)
        "redwind":return ridge(w,a)
    return {}

func free_to_stop(w,a:Dictionary)->bool:
    return not w.down and not w.trial and not w.ranges.job and not w.duet and w.battle<=0. and not a.ally and a.mode!="dead" and a.aggro<=0. and a.tame<=0. and a.stagger<=0. and a.venom<=0. and a.pain<=0.

# During a close call a wanderer turns to the sound, then checks its
# own habitat for a feeding spot. Keep the original goal and route.
# Only one real speaker can be responding to a call at a time.
var watching={}
var answered=.0
var listen_after={}
const SEARCH=[0,1,-1,2, 1,-1,2,-2,3,-3,4,0, 1,-1,2,-2,3,-3,4,0]

func quiet(w,a:Dictionary,d:float)->bool:
    # Tracking a grazing giant ends just inside 9.73 m. It may turn
    # in place there. Hunters keep their full margin even at night.
    var close=9. if a.role=="giant" else 10.
    if d<close or d>30. or not w.contact_call.field(w) or not free_to_stop(w,a):return false
    if w.dive.active or w.outing.active or w.greeting.active or w.epic.present or w.prowl.active:return false
    if w.sky.company or w.wind.canopy.active or w.b.jump>.01 or w.b.dash>.0 or w.b.speed>=.26 or w.auto_walk.length_squared()>=.01:return false
    if w.special.action or w.command or w.route or a.prey:return false
    return a.mode in ["idle","graze","migrating"]

func listen(w,a:Dictionary,d:float):
    var c=w.contact_call
    if c.speaker!=a.id or c.after<=answered:return
    answered=c.after
    var k=a.kind
    if d<10. and a.mode=="migrating":return
    if d>25. or w.clock-c.after>.17 or c.origin.distance_squared_to(w.player.pos)>.81:return
    if not quiet(w,a,d) or w.p.elapsed<listen_after.get(k,.0):return
    # A fresh track may already have produced a find. A call can
    # still draw a look without restarting the search or the display.
    var fed=k in finds or k in falling or w.p.elapsed<ready.get(k,.0)
    var angle=Wild.aim(w.player.pos-a.pos)
    var sweep=angle_difference(angle,a.yaw)
    var hold=maxf(1.28 if a.role=="giant" else 1.13,absf(sweep)/turn_rate(a)+.26)
    watching={"kind":k,"age":.0,"facing":angle,"origin":a.pos,"target":w.player.pos,"site":{},
        "index":SEARCH.size() if fed else 0,
        "first":1. if sweep>0. else -1.,"hold":hold}
    listen_after[k]=w.p.elapsed+22.
    a.mode="idle"
    a.stuck=.0
    a.turn=.0

# Same clearance the gait planner uses for the first step. Breakwater
# alone can stand on the lagoon bed. No step may close to attack range.
func clear_route(a:Dictionary,p:Vector2,viewer:Vector2)->bool:
    var steps=maxi(1,ceili(a.pos.distance_to(p)/.59))
    var previous=Wild.soil(a.pos)
    var width=.532*a.size
    var lower=-1.77 if a.kind=="leviathan" else -.206
    if previous<lower:return false
    for i in steps:
        var at=a.pos.lerp(p,(i+1.)/steps)
        var y=Wild.soil(at)
        if y<lower or absf(y-previous)>.43:return false
        if at.distance_squared_to(viewer)<104.:return false
        if at.distance_squared_to(Wild.resolve(at,width,maxf(-.39,y)+.158))>.004:return false
        previous=y
    return true

func natural_site(w,a:Dictionary)->Dictionary:
    var site=location(w,a)
    if not site:return {}
    if a.kind=="drifter" and not clear_route(a,site.approach,w.player.pos):return {}
    if a.kind=="redwind" and not clear_route(a,site.finish,w.player.pos):return {}
    return site

# Inspect one direction per live wildlife step. No island-wide search.
func look(w,a:Dictionary):
    var q=watching
    if q.site or q.index>=SEARCH.size():return
    var i=q.index
    q.index+=1
    var p=q.origin
    var angle=q.facing+q.first*SEARCH[i]*(PI*.5 if i<4 else PI*.25)
    if i>=4:
        if q.origin.distance_squared_to(q.target)<104.:return
        p+=Wild.dir(angle)*(4.2 if a.role=="giant" else 3.1)*(.48 if i<12 else 1.)
        if not clear_route(a,p,w.player.pos):return
    var y=Wild.soil(p)
    var probe={"pos":p,"ground":maxf(-.39,y),"yaw":angle,"swim":y<-.248,"kind":a.kind,"size":a.size}
    var site=natural_site(w,probe)
    if site:q.site={"point":p,"yaw":Wild.aim(site.dir)}

func turn_rate(a:Dictionary)->float:
    return 1.48 if a.role=="giant" else 2.86

func turn_head(w,a:Dictionary,yaw:float,dt:float):
    w.idle(a,dt)
    var d=angle_difference(a.yaw,yaw)
    var turn=turn_rate(a)*dt
    var angular=clampf(d*(1.-exp(-4.32*dt)),-turn,turn)
    a.yaw=wrapf(a.yaw+angular,-PI,PI)
    a.view=move_toward(a.view,clampf(d-angular,-.424,.424),dt*2.56)
    if absf(angular)>.004:
        var before=floori(a.stride/PI)
        a.stride=wrapf(a.stride+absf(angular)*3.18,.0,TAU)
        if a.role=="giant" and floori(a.stride/PI)!=before:
            plant(w,a,w.player.pos.distance_to(a.pos),true)
        a.weight=maxf(a.weight,smoothstep(.05,1.59,absf(angular)/dt)*.39)

# Reuse the spatial tread and water layers from the patrol. The offset
# distinguishes a footfall from the warning voice at the animal's head.
func plant(w,a:Dictionary,d:float,pivot:bool):
    var fore=Wild.dir(a.yaw)
    var side=-1. if a.stride<PI else 1.
    var at=a.pos+(fore*.46+fore.orthogonal()*side*.32)*a.size
    var level=clampf(1.-d/38.,.25,.94)
    w.sound("giant",1.-a.seed*.19,level*(.42 if pivot else .81),at)
    if not pivot:
        if Wild.soil(at)<.0:w.pop(at,"splash",5,.09-Wild.floor_at(at))
        else:w.pop(at,"dust",4,.126)

func responsive(w,a:Dictionary,d:float,info:Dictionary,dt:float)->bool:
    var q=watching
    q.age+=dt
    if not quiet(w,a,d) or q.age>8.94 or w.player.pos.distance_squared_to(q.target)>1.:
        watching={}
        return false
    a.home=a.pos
    if q.age<q.hold:
        look(w,a)
        turn_head(w,a,q.facing,dt)
        return true
    if not q.site and a.timer<=.0 and a.goal.distance_squared_to(a.pos)>4.5:
        # A giant should not pivot back to its route in a single stride.
        var heading=Wild.aim(a.goal-a.pos)
        if absf(angle_difference(a.yaw,heading))>.71:
            turn_head(w,a,heading,dt)
            return true
    if q.site:
        var offset=q.site.point-a.pos
        var walking=offset.length()>.17
        var face=Wild.aim(offset) if walking else q.site.yaw
        if absf(angle_difference(a.yaw,face))>.216:
            turn_head(w,a,face,dt)
            return true
        if walking and a.stuck<.14 and a.turn<=.0 and clear_route(a,q.site.point,w.player.pos):
            var before=floori(a.stride/PI)
            w.walk(a,face,minf(info.speed*.667,offset.length()/dt),dt,6.27)
            if a.role=="giant" and floori(a.stride/PI)!=before:plant(w,a,d,false)
            return true
        if not walking:
            # A herd may have displaced the animal since it answered.
            # Revalidate the actual pose and every surface before use.
            var site=natural_site(w,a)
            if site:
                watching={}
                begin(a,site)
                return true
    watching={}
    return false

func begin(a:Dictionary,site:Dictionary):
    var routine=Motion.new(a.kind,site)
    active[a.kind]=routine
    a.mode=routine.mode
    a.stuck=.0
    a.turn=.0

func steer(w,a:Dictionary,d:float,info:Dictionary,dt:float)->bool:
    var k=a.kind
    if not k in active:
        if w.contact_call.speaker:listen(w,a,d)
        if watching and watching.kind==k and responsive(w,a,d,info,dt):return true
        if d>(23. if a.role=="giant" else 17.7) or w.p.elapsed<poll.get(k,0.) or w.p.elapsed<ready.get(k,0.):return false
        poll[k]=w.p.elapsed+1.42
        if not free_to_stop(w,a) or k in finds or k in falling:return false
        var site=location(w,a)
        if not site:return false
        begin(a,site)
    var routine=active[k]
    if a.mode!=routine.mode or not free_to_stop(w,a) or d>35.:
        stop(w,a)
        return false
    a.home=a.pos
    var done=routine.move(w,a,info,dt)
    if routine.released and not k in falling and not k in finds and ready.get(k,0.)<=w.p.elapsed:
        falling[k]=routine
        ready[k]=w.p.elapsed+DELAY[k]
    if done:stop(w,a)
    return true

func stop(w,a:Dictionary):
    var k=a.kind
    if a.mode==active[k].mode:
        a.mode="idle"
        a.timer=.48
    active.erase(k)
    poll[k]=w.p.elapsed+8.

func place(w,k:String,point:Vector2,angle:float,life:float):
    var item={"source":k,"type":FOOD[k],"tag":"food","pos":point,"angle":angle,
        "size":SIZE[k],"timer":0.,"id":"find_"+k,"temporary":false,"expires":w.p.elapsed+life}
    finds[k]=item
    w.foods.append(item)

func update(w):
    if watching:
        var watching_animal=w.ranges.rares[watching.kind]
        if not free_to_stop(w,watching_animal) or watching_animal.prey or watching_animal.mode!="idle":
            watching={}
    if active:
        for k in active.keys():
            var a=w.ranges.rares[k]
            if a.mode!=active[k].mode or not free_to_stop(w,a):stop(w,a)
    if falling:
        for k in falling.keys():
            var motion=falling[k]
            if w.p.elapsed<motion.lands_at:continue
            place(w,k,motion.site.land,Wild.aim(motion.site.dir),LIFETIME)
            falling.erase(k)
            if motion.site.land.distance_squared_to(w.player.pos)<900.:
                w.sound("tap" if k=="sentinel" else "rock2" if k=="leviathan" else "step3",.91,.51,motion.site.land)
                w.pop(motion.site.land,"dust",4,.112)
    if finds:
        for k in finds.keys():
            var f=finds[k]
            if f.timer<=0. and w.p.elapsed<f.expires:continue
            f.timer=INF
            w.foods.erase(f)
            finds.erase(k)

func describe(f:Dictionary)->Dictionary:
    var title={"sentinel":"Fallen sunfruit","leviathan":"Lagoon scallop","drifter":"Cached meat","redwind":"Copper flight feather"}
    var icon={"sentinel":"fruit","leviathan":"shell","drifter":"meat","redwind":"feather"}
    return {"title":title[f.source],"verb":"Collect" if f.source=="redwind" else "Eat","icon":icon[f.source],"color":Color("efbc73")}

func feather(w,f:Dictionary):
    f.timer=INF
    w.gain(4,f.pos)
    w.sound("flap",1.19,.57,f.pos)
    w.checkpoint()
    w.save()

# Only loose finds and their cooldowns persist. A save during a fall resumes
# at the landing site. No transient animation or actor references are saved.
func save(elapsed:float)->Dictionary:
    var rows={}
    for k in DELAY:
        var wait=minf(ready.get(k,0.)-elapsed,DELAY[k])
        if wait<=0.:continue
        var row=[wait]
        if k in falling:
            var m=falling[k]
            row.append_array([m.site.land.x,m.site.land.y,Wild.aim(m.site.dir),LIFETIME])
        elif k in finds and finds[k].timer<=0.:
            var f=finds[k]
            row.append_array([f.pos.x,f.pos.y,f.angle,minf(LIFETIME,f.expires-elapsed)])
        rows[k]=row
    return rows

func restore(w,raw):
    if not raw is Dictionary:return
    for k in DELAY:
        var row=raw.get(k)
        if not row is Array or row.size() not in [1,5]:continue
        if not row.all(func(v):return (v is float or v is int) and is_finite(v)):continue
        if row[0]<=0. or row[0]>DELAY[k]:continue
        ready[k]=w.p.elapsed+row[0]
        if row.size()!=5 or row[4]<=0. or row[4]>minf(LIFETIME,row[0]) or absf(row[3])>TAU:continue
        var at=Vector2(row[1],row[2])
        if at.distance_to(w.CENTER)>Wild.LIMIT:continue
        if dry(at):place(w,k,at,row[3],row[4])
