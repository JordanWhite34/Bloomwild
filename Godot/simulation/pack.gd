extends RefCounted

# One forager, even in a pack of three. The plant belongs to the island
# throughout the trip. Holding a fruit makes that exact plant unavailable
# until delivery or cancellation, without creating another pickup.
const REACH=15.
const BREATHER=9.
const CATCH_UP=23.
const FETCH_LEASH=31.
const PICK_TIME=.68
# A scout can follow the scent of one actual fruit bush over a longer
# distance. It never harvests a plant until its companion comes along.
const SCENT_RANGE=154.
const LEAD_DISTANCE=9.1
const PATIENCE=34.
const LONG_TRIP=127.
var scouting=false
var turns=[]
var looking_back=false
var lingering=.0
var last_call=-26.
var retrace=.0
var progress_at=Vector2.ZERO
var route_stuck=.0
var runner:Dictionary={}
var plant:Dictionary={}
var picked=false
var target=Vector3.ZERO
var reach=.0
var dip=.0
var trip=.0
var handoff=.0
var ready=.0
var shelter=false
var recovering={}
var trail=[]
var bearing=.0
var formed=false

func option(w)->String:
    if not w.party or w.tailwind.active or w.down or w.duet:return ""
    if w.trial and (w.trial.site in ["tide","grove"] or w.trial.peace):return ""
    if w.ranges.job and w.ranges.job.type!="defend" and not (w.ranges.job.type=="passage" and w.battle>0.):return ""
    if recovering.size()==w.party.size():return "healing"
    if w.battle>0. or w.trial or w.ranges.job:return "attack" if shelter else "cover"
    if runner:return "bringing" if picked else "recall"
    return "resting" if w.p.elapsed<ready else "fetch"

func action(w):
    var cmd=option(w)
    match cmd:
        "cover","attack":
            shelter=cmd=="cover"
            for a in w.party:
                a.turn=.0
                if shelter:a.sing=.38
        "recall":cancel()
        "fetch":
            if not search(w):
                if w.closest_food(1.82,"sunfruit"):
                    w.toast("You can reach this sunfruit yourself","fruit",w.GOLD)
                    return
                if not scent(w):
                    w.toast("No scent here. Try another clearing.","fruit",w.GOLD)
                    return
                w.cancel_route()
                w.toast("Follow "+w.fauna[runner.kind].name+" to the fruit","paw",w.GOLD)
            runner.turn=.0
            runner.sing=.42
            w.ring(runner.pos,w.SAGE,1.12,.58)
        _:return
    w.b.sing=.513
    w.sound("whistle",1.18 if cmd in ["attack","recall"] else .94,.76,w.player.pos)
    w.save()

func bush(f:Dictionary)->bool:
    return f.type=="sunfruit" and f.timer<=0. and not f.temporary and not f.has("source")

func search(w)->bool:
    # Only run on a fresh whistle. Never commandeer a plant the player
    # has clicked, or try to take a fossil, delivery or a giant's find.
    var candidates=[]
    var out=Wild.dir(w.camera_yaw)
    for f in w.food_near(w.player.pos,REACH):
        if not bush(f) or f.id==w.destination.get("id",""):continue
        var d=f.pos.distance_to(w.player.pos)
        if d>REACH or d<1.82:continue
        # Prefer a patch off the shoulder where the player can watch
        # the pickup, instead of one hidden behind their own body.
        var delta=f.pos-w.player.pos
        var behind=delta.dot(out)
        var across=absf(delta.dot(out.orthogonal()))
        var cost=.52*d+1.81*maxf(.0,5.84-d)+1.86*maxf(.0,behind)
        cost+=2.94*maxf(.0,2.8-across)+1.49*maxf(.0,across-.68*(7.9-behind))
        for a in w.party:
            if not w.live(a) or recovering.has(a.kind):continue
            var run=a.pos.distance_to(f.pos)
            if run>REACH+5.:continue
            candidates.append([cost+.81*run,a,f])
    candidates.sort_custom(func(a,b):return a[0]<b[0])
    for c in candidates:
        var a=c[1]
        var f=c[2]
        if not w.broods.clear_path(a.pos,f.pos,.43*a.size):continue
        measure(w,a,f)
        if a.pos.distance_to(Wild.pos(target))<reach-.19:continue
        runner=a
        plant=f
        return true
    return false

func path_to(w,a:Dictionary,f:Dictionary)->Array:
    if not w.navigation:w.navigation=w.Paths.new()
    # Match the existing navigation clearance and avoid overland searches
    # taking the long way around a mountain or into an unreachable inlet.
    var path=w.navigation.route(a.pos,f.pos)
    if path.is_empty() or path.back().distance_to(f.pos)>1.75:return []
    var distance=.0
    var last=a.pos
    for point in path:
        distance+=point.distance_to(last)
        last=point
    if distance>a.pos.distance_to(f.pos)*1.66+8.:return []
    return path

func start_trail(a:Dictionary,path:Array):
    scouting=true
    turns=path
    route_stuck=.0
    progress_at=a.pos
    last_call=-26.
    retrace=.0
    lingering=.0
    looking_back=false

func scent(w)->bool:
    var companion={}
    var nearest=FETCH_LEASH
    for a in w.party:
        if not w.live(a) or recovering.has(a.kind):continue
        var delta=a.pos.distance_to(w.player.pos)
        if delta<nearest:
            companion=a
            nearest=delta
    if not companion:return false
    var patches=[]
    var forward=Wild.dir(w.camera_yaw)
    for item in w.food_near(w.player.pos,SCENT_RANGE):
        if not bush(item) or item.id==w.destination.get("id",""):continue
        var delta=item.pos-w.player.pos
        var d=delta.length()
        if d<1.82 or d>SCENT_RANGE:continue
        # Let a whistle favor bushes along the direction of travel.
        var price=d+.36*maxf(.0,delta.dot(forward))+.24*absf(Wild.floor_at(item.pos)-companion.y)
        patches.append([price,item])
    patches.sort_custom(func(a,b):return a[0]<b[0])
    for i in mini(4,patches.size()):
        var fruit=patches[i][1]
        var path=path_to(w,companion,fruit)
        if not path:continue
        measure(w,companion,fruit)
        runner=companion
        plant=fruit
        start_trail(runner,path)
        return true
    return false

func lead(w,a:Dictionary,dt:float)->bool:
    var to=a.pos.distance_to(plant.pos)
    var gap=w.player.pos.distance_to(a.pos)
    var together=gap<6.75
    if turns.is_empty() or turns.size()==1 and to<=maxf(4.8,reach+1.12):
        if gap<9. and w.player.pos.distance_to(plant.pos)<12.:
            scouting=false
            looking_back=false
            trip=.0
            return false
    a.mode="fetch"
    # Hysteresis avoids the companion repeatedly turning around while
    # the player is keeping a steady walking pace.
    if gap>LEAD_DISTANCE:looking_back=true
    elif together:looking_back=false
    if looking_back or turns.is_empty():
        lingering+=dt
        if lingering>=PATIENCE:
            cancel()
            w.toast("Your pack has regrouped","paw")
            return true
        w.idle(a,dt)
        a.yaw=lerp_angle(a.yaw,Wild.aim(w.player.pos-a.pos),1.-exp(-5.31*dt))
        if trip-last_call>11. and lingering>.75:
            last_call=trip
            w.Calls.utter(w,a,.49)
            w.ring(a.pos,w.GOLD,1.14,.74)
        return true
    lingering=.0
    while turns.size()>1 and a.pos.distance_to(turns[0])<1.25:
        turns.pop_front()
    var next=turns[0]
    if turns.size()==1 and a.pos.distance_to(next)<1.3:
        turns.clear()
        return true
    var dir=next-a.pos
    var delta=w.player.pos-a.pos
    var ahead=-dir.normalized().dot(delta)
    var pace=clampf(w.b.speed+.84+(5.3-ahead)*.63,1.65,10.5)
    if gap>6.75 and ahead>0.:pace=lerpf(pace,minf(pace,maxf(1.57,w.b.speed+.34)),smoothstep(6.75,LEAD_DISTANCE,gap))
    w.walk(a,Wild.aim(dir),minf(pace,1.64+dir.length()*2.4),dt,11.)
    if a.pos.distance_squared_to(progress_at)>1.69:
        progress_at=a.pos
        route_stuck=.0
    else:route_stuck+=dt
    if route_stuck>3.8:
        if retrace>1.:
            w.toast("The trail ends here","paw")
            cancel()
            return true
        retrace+=1.
        turns=path_to(w,a,plant)
        if not turns:
            cancel()
            return true
        a.turn=.0
        route_stuck=.0
    return true

func measure(w,a:Dictionary,f:Dictionary):
    # The gold lobe of the sunfruit is offset from its stalk in the mesh.
    # Allow a longer neck to reach from farther back on the slope.
    target=Wild.point(f.pos,-.023)+Vector3(.061,.957,.246).rotated(Vector3.UP,f.angle)*f.size
    var r=w.Frame.new(w.stock.animal(a))
    var tip=r.head+Vector3(.0,-.171,.95*r.head_span)*r.size+Vector3(.0,-.18,.14)
    var radius=(tip-r.core).length()*a.size
    var y=target.y-Wild.floor_at(f.pos)-r.core.y*a.size
    reach=sqrt(maxf(.71,radius*radius-y*y))

func cancel():
    if picked:plant.timer=.0
    if runner and runner.mode in ["fetch","carry"]:runner.mode="follow"
    runner={}
    plant={}
    picked=false
    scouting=false
    turns.clear()
    looking_back=false
    trip=.0
    handoff=.0
    dip=.0

func reset():
    cancel()
    trail.clear()
    shelter=false
    formed=false

func fit_companion(a:Dictionary,grown_size:float):
    # Keep the individual height, including a family edited mid-journey.
    # The pack's shoulder spacing limits how large it travels beside you.
    a.grown_size=grown_size
    a.size=minf(1.912 if a.role=="giant" else 1.431,grown_size)

func release(a:Dictionary):
    if runner.get("id")==a.id:cancel()
    if a.kind in recovering:a.healing=true
    recovering.erase(a.kind)
    a.size=a.get("grown_size",a.size)
    a.erase("grown_size")
    if a.role=="wild" and a.den:
        if a.pos.distance_squared_to(a.home)>36.:a.homebound=true
    elif not a.has("garden"):a.home=a.pos

# Dismissed parents remain in their original family. They walk back while
# visible. Across an unseen stretch of island they rejoin the brood off
# camera. The farthest adult renders at 132 * 1.43 metres on High.
const UNSEEN=192.
func reunite(a:Dictionary):
    a.erase("homebound")
    a.pos=a.home
    a.goal=a.home
    a.mode="idle"
    a.timer=1.45
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.swim=Wild.soil(a.pos)<-.248
    a.pace=.0
    a.turn=.0
    a.weight=.0
    a.stuck=.0

func reunite_after_travel(w,at:Vector2):
    if w.player.pos.distance_squared_to(at)<UNSEEN*UNSEEN:return
    for a in w.animals:
        if not a.has(&"homebound") or a.ally or a.mode=="dead" or a.has("crossing") or a.has("meeting"):continue
        if at.distance_squared_to(a.pos)>UNSEEN*UNSEEN:
            reunite(a)
            w.flock_revision+=1

# A friendship belongs to the species. Choosing a companion in the
# field belongs to the player, down to the individual family variant.
func replacement(w,kind:String)->int:
    for index in w.party.size():
        if w.party[index].kind==kind:return index
    return 0 if w.party.size()>=w.pack_limit else -1

func invite(w,a:Dictionary):
    if a.ally or a.kind not in w.p.friendships or not w.live(a) or a.hp<=0. or a.boss:return
    if a.role in ["young","raider"] or a.has("meeting") or a.has("crossing"):return
    if not w.can_edit or w.shocks or w.b.stun>0. or a.aggro>0.:
        w.toast("Reach safety before changing your pack","paw",w.GOLD)
        return
    var index=replacement(w,a.kind)
    if index<0:
        w.join(a)
        return
    var former=w.party[index]
    if runner.get("id")==former.id:
        w.toast("Let your companion deliver the fruit first" if picked else "Call your scout back before swapping","fruit",w.GOLD)
        return
    if former.kind!=a.kind:
        w.join(a)
        return
    # Use the normal release path so neither animal loses its wounds
    # or gains the other's recovery state. Keep the same place in line.
    w.join(former,true)
    w.join(a)
    if index<w.party.size()-1:w.party.insert(index,w.party.pop_back())

func update(w,dt:float):
    if w.battle<=0. and not w.trial and not w.ranges.job:shelter=false
    if runner and (w.battle>0. or w.trial or w.ranges.job or not w.live(runner) or not runner.ally):
        cancel()
    # The pair travel at the shoulders, leaving the middle of the view
    # clear. Turning the camera while still does not make them circle.
    if not formed:
        bearing=w.camera_yaw
        formed=true
    elif w.b.moving>.12:
        bearing=lerp_angle(bearing,w.camera_yaw,1.-exp(-3.46*dt))
    var p=w.player.pos
    if trail and p.distance_squared_to(trail.back())>6.*6.:trail.clear()
    if not trail or p.distance_squared_to(trail.back())>1.21:
        trail.append(p)
        if trail.size()>17:trail.pop_front()

func position(w,a:Dictionary,index:int)->Vector2:
    var side=-1. if index==1 else 1.
    var out=Wild.dir(bearing if formed else w.camera_yaw)
    var large=maxf(.0,a.size-1.12)
    var gap=1.94+.81*a.size+1.77*large
    var rear=(.54 if index!=2 else 3.22)-1.41*large
    var dest=w.player.pos+out*rear+out.orthogonal()*side*(gap+(1.44 if index==2 else .0))
    # Nest entrances, the clutch and the paths yearlings approach on stay
    # clear when their parent stops to rest or talk to a wild family.
    var den=w.ranges.nearest_den
    var home=w.player.pos.distance_squared_to(w.nest.pos)<24.
    if home or den and w.player.pos.distance_squared_to(den.pos)<19.:
        var place=w.nest.pos if home else den.pos
        var near=(3.62 if home else 3.14)+a.size*.66
        if dest.distance_squared_to(place)<near*near:
            dest=place+(dest-place).normalized()*near
    return Wild.resolve(dest,a.size*.46,Wild.floor_at(dest)+.16)

func regroup(w,a:Dictionary,index:int):
    if a.has("flight"):a.flight.finish(w,a,true)
    a.pos=position(w,a,index)
    a.y=Wild.floor_at(a.pos)
    a.ground=a.y
    a.swim=Wild.soil(a.pos)<-.248
    a.yaw=w.player.yaw
    a.pace=.0
    a.turn=.0
    a.stuck=.0
    a.mode="follow"

func gather(w,a:Dictionary,info:Dictionary,dt:float)->bool:
    trip+=dt
    var distance=a.pos.distance_to(w.player.pos)
    if trip>(LONG_TRIP if scouting else 16.) or not picked and (not bush(plant) or w.destination.get("id")==plant.id):
        cancel()
        return false
    if scouting and lead(w,a,dt):return true
    if not picked:
        a.mode="fetch"
        var place=Wild.pos(target)
        var gap=a.pos.distance_to(place)
        var angle=Wild.aim(place-a.pos)
        if gap>reach+.12:
            dip=.0
            w.walk(a,angle,minf(4.1+info.speed*.56,1.1+(gap-reach)*4.),dt,10.)
            return true
        w.idle(a,dt)
        a.yaw=lerp_angle(a.yaw,angle,1.-exp(-10.*dt))
        if absf(angle_difference(a.yaw,angle))<.37:dip+=dt
        if dip>=PICK_TIME:
            picked=true
            plant.timer=INF
            a.mode="carry"
            a.turn=.0
            w.sound("tap",1.23,.52,plant.pos)
            w.save()
        return true
    a.mode="carry"
    if dip>.0:
        dip=maxf(.0,dip-dt*1.71)
        w.idle(a,dt)
        return true
    # Come alongside a moving player. If they have stopped, lift the
    # fruit and turn toward them before sharing it, clear of their tail.
    var moving=w.b.moving>.27
    var close=maxf(1.96,reach+.63) if moving else maxf(2.68,reach+1.31)
    if distance>close:
        var side=Wild.dir(bearing).orthogonal()
        var offset=side*signf(side.dot(a.pos-w.player.pos))*(.58 if moving else 1.38)
        follow(w,a,w.player.pos+offset,dt,true)
        return true
    if w.b.jump>.91 or not moving and handoff<.55:
        handoff+=dt
        a.yaw=lerp_angle(a.yaw,Wild.aim(w.player.pos-a.pos),1.-exp(-5.49*dt))
        w.idle(a,dt)
        return true
    # Use the normal meal, including the selected mouth, gifts, food,
    # healing and progression. The cooldown belongs to the source plant.
    var parcel=plant.duplicate()
    var source=plant
    parcel.pos=w.player.pos
    parcel.timer=.0
    cancel()
    ready=w.p.elapsed+BREATHER
    a.sing=.59
    var before=w.player.fruits
    w.consume(parcel)
    source.timer=parcel.timer
    if before<w.player.fruits:
        w.float_text(a.pos,"+%d sunfruit"%(w.player.fruits-before),w.GOLD,a.size*1.93)
    w.idle(a,dt)
    return true

func follow(w,a:Dictionary,dest:Vector2,dt:float,running:bool):
    var lag=a.pos.distance_to(dest)
    if lag<(.59 if w.b.moving>.116 else .91):
        w.idle(a,dt)
        var facing=Wild.aim(w.player.pos-a.pos)
        if a.role=="giant":facing=lerp_angle(facing,bearing+PI,.73)
        a.yaw=lerp_angle(a.yaw,facing,1.-exp(-2.16*dt))
        return
    # Trail the player's footsteps around bends instead of building a
    # second island navigation grid.
    if lag>7. and not trail.is_empty():
        var nearest=-1
        var gap=25.
        for i in trail.size():
            var d=a.pos.distance_squared_to(trail[i])
            if d<gap:
                gap=d
                nearest=i
        if nearest>=0 and nearest+4<trail.size():dest=trail[nearest+3]
    var speed=maxf(w.movement*1.89,w.b.speed*1.24)
    speed*=1.+.226*smoothstep(6.4,12.,lag)
    var pace=clampf(lag*2.49,1.53,speed)
    if running:pace=maxf(pace,minf(speed,w.b.speed+3.1))
    w.walk(a,Wild.aim(dest-a.pos),pace,dt,10.87 if running else 7.7)

# A charge can clip an exposed ally once. It never redirects a charge,
# absorbs a hit meant for the player, or causes a permanent loss.
func swept(w,hunter:Dictionary,start:Vector2):
    if w.down or Wild.settings.difficulty=="Story" or hunter.mode=="dead":return
    var axis=Wild.dir(hunter.yaw)
    var end=hunter.pos+axis*(.71+.43*hunter.size)
    for a in w.party:
        if a.fatigue>0. or not w.live(a):continue
        var spot=Geometry2D.get_closest_point_to_segment(a.pos,start,end)
        if spot.distance_to(a.pos)>.49+.29*hunter.size+.27*a.size:continue
        var damage=roundi(w.fauna[hunter.kind].power*1.14)
        a.hp=maxf(1.,a.hp-damage)
        a.pain=.346
        a.fatigue=.82
        a.hit_cd=maxf(a.hit_cd,.674)
        w.pop(a.pos,"hit",4,.74*a.size)
        if a.hp<=w.fauna[a.kind].health*.33 and not recovering.has(a.kind):
            recovering[a.kind]=true
            w.float_text(a.pos,"Recovering",w.SAGE,1.88*a.size)

func steer(w,a:Dictionary,info:Dictionary,enemy:Dictionary,dt:float)->bool:
    a.fatigue=maxf(.0,a.fatigue-dt)
    var index=w.party.find(a)
    var distance=a.pos.distance_to(w.player.pos)
    if distance>(FETCH_LEASH if a.id==runner.get("id") else CATCH_UP):
        if a.id==runner.get("id"):cancel()
        regroup(w,a,index)
    if not w.battle or shelter or recovering.has(a.kind):
        a.hp=minf(info.health,a.hp+dt*maxf(3.,info.health*.092))
    if a.hp>=info.health*.64:recovering.erase(a.kind)
    # Stop at the player's click. Keeping a constant shoulder offset as
    # they approach would leave a large companion forever out of pet range.
    if not enemy and w.destination.get("id")==a.id and (not picked or runner.get("id")!=a.id):
        if a.id==runner.get("id"):cancel()
        w.idle(a,dt)
        a.yaw=lerp_angle(a.yaw,Wild.aim(w.player.pos-a.pos),1.-exp(-3.14*dt))
        return true
    if runner.get("id")==a.id:
        if w.battle>0.:cancel()
        elif gather(w,a,info,dt):return true
    a.mode="follow"
    # Let a player run away from an encounter without leaving the pack
    # circling an attacker. Stay close enough to help if they turn back.
    var withdraw=shelter or recovering.has(a.kind)
    if enemy and not withdraw and distance<(6.8 if w.b.sprint else 11.):return false
    var dest=position(w,a,index)
    if enemy and withdraw:
        # Pull across the charge lane first, not straight back along it.
        var axis=(w.player.pos-enemy.pos).normalized()
        var side=axis.orthogonal()*(-1. if index==1 else 1.)
        dest=w.player.pos+side*(3.1+.51*a.size+(1.93 if index==2 else 0.))+axis*1.9
    follow(w,a,dest,dt,not enemy.is_empty())
    return true

# A peaceful trial leaves its guardian in the field. It has no resident
# in the island census, so recreate that specimen before restoring its
# relatives, health or position in the pack. Never load a live challenge.
const GUARDIANS={"ember":"warden","star":"solstice"}
const GUARDIAN_SEED=.501

func restore_guardians(w):
    for site in GUARDIANS:
        var kind=GUARDIANS[site]
        if kind not in w.p.friendships:continue
        if site not in w.p.blooms:
            w.p.friendships.erase(kind)
            continue
        var id="guardian-"+site
        if id in w.actors:continue
        var origin=w.sites[site].pos
        var pt=Wild.resolve(origin+Wild.dir(.953)*2.15,.923,Wild.floor_at(origin))
        var a=w.make_animal({"kind":kind,"id":id,"x":pt.x,"z":pt.y,"seed":GUARDIAN_SEED,
            "size":w.fauna[kind].size,"yaw":Wild.aim(origin-pt),"timer":1.837})
        a.boss=false

# Membership still comes from the old pack list. Save a journey by plant
# id and species, never a live animal reference or a temporary item.
# Old saves only knew the species. Retain the actual living specimen
# where possible, including the seed, lineage variant and shell markings.
func recruit(w,kind:String,raw):
    if kind not in w.p.friendships or w.has(kind):return
    var members=raw.get("members",{}) if raw is Dictionary else {}
    var id=members.get(kind) if members is Dictionary else null
    if id is String and id.length()<96 and id in w.actors:
        var a=w.actors[id]
        if a.kind==kind and w.live(a) and not a.ally and not a.boss and a.role not in ["young","raider"] and not a.has("crossing") and not a.has("meeting"):
            w.join(a,true)
            return
    w.call_ally(kind)

func snapshot(w)->Dictionary:
    var data={}
    if w.party:
        data.members={}
        for a in w.party:data.members[a.kind]=a.id
    if ready>w.p.elapsed:data.wait=ready-w.p.elapsed
    var health={}
    for a in w.party:
        if a.hp<w.fauna[a.kind].health:health[a.kind]=[a.hp,recovering.has(a.kind)]
    if health:data.health=health
    if runner:
        data.fetch=[runner.kind,plant.id,picked,runner.pos.x,runner.pos.y,runner.yaw,trip]
        if scouting:data.scouting=true
    return data

func restore(w,raw):
    if not raw is Dictionary:return
    ready=w.p.elapsed+w.Design.number(raw.get("wait"),.0,BREATHER,.0)
    var health=raw.get("health")
    var row=raw.get("fetch")
    var members=raw.get("members")
    for a in w.party:
        # An old save knows only the species. If it does name a member
        # and we recruited someone else, their injuries and cargo stay
        # with the original specimen. The fruit is still on the plant.
        if raw.has("members") and (not members is Dictionary or not members.get(a.kind) is String or members[a.kind]!=a.id):continue
        var life=w.fauna[a.kind].health
        if health is Dictionary and health.get(a.kind) is Array:
            var pair=health[a.kind]
            if pair.size()==2:
                a.hp=w.Design.number(pair[0],1.,life,life)
                if a.hp<=life*.33 or a.hp<life*.64 and pair[1] is bool and pair[1]:recovering[a.kind]=true
        if not row is Array or row.size()!=7 or not row[0] is String or row[0]!=a.kind or ready>w.p.elapsed:continue
        if not row[1] is String or not row[2] is bool or recovering.has(a.kind):continue
        if not row.slice(3).all(func(v):return (v is int or v is float) and is_finite(v)):continue
        var p=Vector2(row[3],row[4])
        var tracking=raw.get("scouting") is bool and raw.get("scouting") and not row[2]
        if p.distance_to(w.player.pos)>FETCH_LEASH or row[6]<.0 or row[6]>(LONG_TRIP if tracking else 16.):continue
        for f in w.foods:
            if f.id!=row[1] or not bush(f):continue
            # The carrier can already be well beyond the original patch.
            if not row[2] and p.distance_to(f.pos)>(SCENT_RANGE+FETCH_LEASH if tracking else CATCH_UP):continue
            var path=[]
            if tracking:
                path=path_to(w,{"pos":p},f)
                if not path:continue
            a.pos=Wild.resolve(p,a.size*.431,Wild.floor_at(p)+.16)
            a.y=Wild.floor_at(a.pos)
            a.ground=a.y
            a.swim=Wild.soil(a.pos)<-.248
            a.yaw=wrapf(row[5],-PI,PI)
            runner=a
            plant=f
            measure(w,a,f)
            picked=row[2]
            trip=row[6]
            if tracking:start_trail(a,path)
            if picked:plant.timer=INF
            a.mode="carry" if picked else "fetch"
            break
