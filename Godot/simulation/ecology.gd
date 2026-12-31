extends "res://simulation/encounters.gd"

# A herd shares threat information over a short distance. Individuals keep
# their own space, pick grazing grounds and sleep on individual schedules.
const Gait=preload("res://actors/stride.gd")
const Soaring=preload("res://simulation/soaring.gd")
const Streams=preload("res://simulation/streams.gd")
const Broods=preload("res://simulation/broods.gd")
var broods=Broods.new()
var reactions=preload("res://simulation/approach.gd").new()
var awake:Array=[]
const CELL_WIDTH=8.
var cells={}
var observation=0.
var wildlife_time=0.

# Only a settled, inactive resident can sleep through a tick. The guard
# band is wider than the distance allowed before rebuilding, so walking,
# fast travel and flight never leave the 141 m simulation disk uncovered.
const ACTIVE_RADIUS=141.
const PATCH_RADIUS=159.
const PATCH_GUARD=PATCH_RADIUS-ACTIVE_RADIUS
var territory:Array[Dictionary]=[]
var territory_center=Vector2.INF
var territory_revision=-1
var territory_time=.0
const DECAYING=[&"tame",&"pain",&"bite",&"sing",&"alert",&"hit_cd",&"stagger",&"delay",&"scout"]

func residents(dt:float):
    territory_time-=dt
    var focus_pos:Vector2=player.pos
    if territory_revision==flock_revision and territory_time>0. and territory_center.distance_squared_to(focus_pos)<PATCH_GUARD*PATCH_GUARD:return
    territory_time=.481
    territory_revision=flock_revision
    territory_center=focus_pos
    territory.clear()
    # Preserve the population order used by threat sharing, collision and
    # seed-based AI. Keep checking everyone who can move outside the disk.
    for a:Dictionary in animals:
        var point:Vector2=a.pos
        if point.distance_squared_to(focus_pos)>PATCH_RADIUS*PATCH_RADIUS and (a.role=="wild" or a.role=="young"):
            if not a.ally and not a.boss and a.mode!="dead" and not a.has(&"flight") and not a.has(&"crossing") and not a.has(&"homebound") and not (a.pace or a.weight or a.aggro or a.prey or a.tame>0.):continue
        territory.append(a)

func live_world(dt:float):
    wildlife_time+=dt
    observation-=dt
    var senses=observation<=0
    if senses:observation=.281
    orchard.step(foods,dt)
    awake.clear()
    cells.clear()
    residents(dt)
    var focus_pos:Vector2=player.pos
    for a:Dictionary in territory:
        var position_now:Vector2=a.pos
        var dist2:=position_now.distance_squared_to(focus_pos)
        # Only takeoff candidates within the actual audition radius need a
        # search for wing room. An airborne animal must finish its circuit.
        if (a.has(&"flight") or ((dist2<1681. or a.ally) and a.aero)) and Soaring.step(self,a,dt):continue
        if a.mode=="dead":
            a.timer-=dt
            a.dead_time+=dt
            if a.timer<=0 and not a.boss:
                a.hp=fauna[a.kind].health
                a.mode="follow" if a.ally else "idle"
                a.timer=1.271
                if not a.ally:a.pos=a.home
                a.dead_time=0.
                a.venom=0.
                a.pain=0.
                a.telegraph=""
                a.ground=Wild.floor_at(a.pos)
                a.y=a.ground
            continue
        if a.has(&"homebound") and not a.has(&"crossing") and not a.has(&"meeting"):
            if a.pos.distance_squared_to(a.home)<36.:a.erase("homebound")
            elif dist2>orders.UNSEEN*orders.UNSEEN and a.home.distance_squared_to(focus_pos)>orders.UNSEEN*orders.UNSEEN:
                orders.reunite(a)
            elif dist2>ACTIVE_RADIUS*ACTIVE_RADIUS:
                walk(a,Wild.aim(a.home-a.pos),fauna[a.kind].speed*.89,dt)
                a.ground=Wild.floor_at(a.pos)
                a.y=a.ground
                a.tame=maxf(0.,a.tame-dt)
                continue
        if dist2>ACTIVE_RADIUS*ACTIVE_RADIUS and not a.ally and not a.boss and a.role!="giant" and a.role!="rogue" and not a.has(&"crossing"):
            if a.has(&"far_step"):
                ranges.migration.interpolate(a,dt)
                continue
            if a.has(&"garden") and a.pos.distance_squared_to(a.home)>225. and a.home.distance_squared_to(focus_pos)>ACTIVE_RADIUS*ACTIVE_RADIUS:
                a.pos=a.home
                a.ground=Wild.floor_at(a.pos)
                a.y=a.ground
                a.goal=a.pos
                a.mode="graze"
            if a.pace or a.weight or a.aggro or a.prey:
                a.pace=0.
                a.weight=0.
                a.aggro=0.
                a.prey=""
            if a.tame>0.:a.tame=maxf(0.,a.tame-dt)
            continue
        if a.role=="migrant":a.erase("far_step")
        var here:Vector2=a.pos
        var cell=Vector2i((here/CELL_WIDTH).floor())
        if not cells.has(cell):cells[cell]=[]
        cells[cell].append(awake.size())
        awake.append(a)
    broods.update(self,senses)
    if party:orders.update(self,dt)
    if senses:reactions.observe(self)
    var watching=not reactions.group.is_empty()
    if watching and not reactions.available(self):
        reactions.group.clear()
        watching=false
    var run_rate:=1.-exp(-9.7*dt)
    var weight_rate:=1.-exp(-12.81*dt)
    var graze_rate:=1.-exp(-3.47*dt)
    var ground_rate:=1.-exp(-27.*dt)
    var turn_rate:=1.-exp(-5.7*dt)
    for a:Dictionary in awake:
        if down:break
        if a.mode=="dead":continue
        for key in DECAYING:
            var remain:float=a[key]
            if remain!=.0:a[key]=maxf(.0,remain-dt)
        a.timer-=dt
        if a.venom>0.:
            a.venom=maxf(0.,a.venom-dt)
            a.venom_tick-=dt
            if a.venom_tick<=0:
                a.venom_tick+=1.
                strike(a,5,"venom")
            if a.hp<=0:continue
        if a.knock.length_squared()>.0002:
            a.pos=Wild.resolve(a.pos+a.knock*dt,.461*a.size,a.ground+.16)
            a.knock*=exp(-10.41*dt)
        var info=fauna[a.kind]
        var dist=a.pos.distance_to(player.pos)
        if a.stagger>0.:
            a.mode="rest"
            a.timer=a.stagger
            a.telegraph=""
            idle(a,dt)
        elif a.ally:
            companion(a,dt)
        elif a.has("meeting"):
            ranges.Games.stride(self,ranges.job,a,dt)
        elif special.partner and special.court(self,a,dt):
            pass
        elif greeting.active and greeting.stride(self,a,dt):
            pass
        elif a.has("crossing"):
            ranges.passage.stride(self,a,dt)
        else:
            if not a.boss:
                a.aggro=maxf(0.,a.aggro-dt)
                var safe=aloft or dive.active or b.safe>0 or b.peace>0 or at_nest() or a.tame>0 or not trial.is_empty() or a.role in ["young","raider"] or a.den in p.kin
                if not ranges.job.is_empty() and a.role!="raider":safe=true
                var disturbed=dist<(8.112 if not night else 9.41)*(.5 if instinct("slip") else 1.)
                if disturbed and prowl.active and prowl.concealed(a):disturbed=false
                if disturbed and info.temper=="hunter" and not broods.withdrawing(a) and not safe and not a.kind in p.friendships and Wild.settings.difficulty!="Story" and a.home.distance_to(a.pos)<15:
                    a.aggro=maxf(1.11,a.aggro)
                    a.prey="player"
                if dist>17.47 or player.pos.distance_to(a.home)>22.615 or aloft or dive.active or safe and a.role!="raider" and (a.aggro<=0 or b.safe>0 or not trial.is_empty()):
                    a.aggro=0.
                    if a.prey=="player":a.prey=""
                if a.aggro<=0. and a.prey=="player":a.prey=""
            if a.role=="raider" and a.retreat>0.:
                flee(a,a.goal,dt,true)
            elif a.boss or a.aggro>0:
                if info.temper=="gentle":flee(a,player.pos,dt)
                elif a.mode=="lunge" and party:
                    var start=a.pos
                    predator(a,dt)
                    orders.swept(self,a,start)
                else:predator(a,dt)
            else:
                a.hp=minf(info.health,a.hp+dt*1.42)
                var sounding=prowl.active and prowl.paused_for_call(a)
                if sounding and a.role=="migrant":
                    # Let one singer pause without holding up a run or a stampede.
                    sounding=ranges.flocks[a.band].mood=="drift"
                if senses and not sounding and a.scout<=0. and a.role=="wild" and not broods.prowling(a):observe(a,dist,info)
                if sounding:
                    # A calling animal raises its head, gathers its breath
                    # and waits briefly for a reply. Threats still interrupt.
                    a.mode="idle"
                    a.timer=maxf(a.timer,.381)
                    idle(a,dt)
                elif a.mode=="bolt":
                    if a.timer<=0:
                        a.mode="idle";a.timer=2.1
                    else:flee(a,a.goal,dt,true)
                elif a.prey!="" and a.prey!="player":pursue(a,dt)
                elif a.has(&"garden"):nacre.feed(self,a,dt)
                elif watching and a.id in reactions.group and reactions.stride(self,a,dt):pass
                elif not broods.steer(self,a,info,dt) and not ranges.steer(self,a,dist,info,dt):wander(a,dist,info,dt)
        if a.mode=="dead":continue
        a.run=lerpf(a.run,smoothstep(2.61,4.93,a.pace),run_rate)
        a.weight=lerpf(a.weight,clampf(a.pace/(2.226*a.size),0,1),weight_rate)
        a.grazing=lerpf(a.grazing,1. if a.mode=="graze" else 0.,graze_rate)
        a.asleep=a.mode=="sleep"
        var soil:=Wild.soil(a.pos)
        a.swim=soil<-.248
        a.wet=1. if a.swim else maxf(.0,a.wet-dt*.171)
        # Crossing a shallow reach darkens the coat below the flank.
        # Poll along with the routine herd perception update.
        if senses and not a.swim and not a.has("flight") and Streams.wet(a.pos):
            a.wet=maxf(a.wet,.72)
        a.ground=maxf(-.39,soil)
        a.y=lerpf(a.y,a.ground,ground_rate)
        a.view=lerpf(a.view,clampf(angle_difference(a.yaw,Wild.aim(player.pos-a.pos)),-.431,.431) if dist<5.6 and not prowl.concealed(a) else 0.,turn_rate)
    for i in awake.size():
        var a=awake[i]
        if a.mode in ["dead","lunge","windup","bond"]:continue
        if not aloft and not dive.active:separate(a,player.pos,.634+.523*a.size,dt)
        # The widest pair of giants is 4.48 m across. Leave room for this step.
        for j in neighbors(a.pos,5.3):
            if j<=i:continue
            var other=awake[j]
            if other.mode=="dead":continue
            var gap=.649*(a.size+other.size)
            if other.pos.distance_squared_to(a.pos)<gap*gap:
                separate(a,other.pos,gap,dt)
                # A companion steps aside without moving a telegraphed
                # charge off its line.
                if not a.ally or other.mode not in ["windup","lunge"]:separate(other,a.pos,gap,dt)

func neighbors(at:Vector2,radius:float)->Array:
    var reach=Vector2.ONE*radius
    var low=Vector2i(((at-reach)/CELL_WIDTH).floor())
    var high=Vector2i(((at+reach)/CELL_WIDTH).floor())
    var result=[]
    for x in range(low.x,high.x+1):
        for y in range(low.y,high.y+1):
            var bucket=cells.get(Vector2i(x,y))
            if bucket:result.append_array(bucket)
    return result

func observe(a:Dictionary,d:float,info:Dictionary):
    a.scout=rng.randf_range(.814,1.567)
    if a.tame>0 or a.kind in p.friendships or a.mode in ["rest","sleep","bolt"]:return
    if info.temper=="hunter" and a.prey.is_empty() and d>7.3 and a.delay<=0 and rng.randf()<(.418 if night else .167):
        var nearest={}
        var gap=7.516
        for i in neighbors(a.pos,8.2):
            var other=awake[i]
            if other.ally or other.has("crossing") or other.has("meeting") or other.role in ["young","raider"] or other.mode=="dead" or other.kind in p.friendships:continue
            if fauna[other.kind].temper!="gentle" or other.den in p.kin or broods.protecting(other):continue
            var distance=a.pos.distance_to(other.pos)
            if distance<gap and a.home.distance_to(other.pos)<11:
                nearest=other
                gap=distance
        if nearest.is_empty():return
        if nearest.role=="migrant":ranges.scatter(self,ranges.flocks[nearest.band])
        a.prey=nearest.id
        a.mode="stalk"
        a.timer=4.161
        a.delay=49.
    elif info.temper=="gentle" and d>5.:
        for i in neighbors(a.pos,6.2):
            var peer=awake[i]
            if peer.kind!=a.kind or peer.id==a.id or peer.pos.distance_squared_to(a.pos)>31.:continue
            if peer.mode=="flee":
                a.mode="bolt"
                a.goal=player.pos
                a.timer=rng.randf_range(1.016,1.858)
                break

func pursue(a:Dictionary,dt:float):
    var target=actors.get(a.prey,{})
    if not live(target) or target.ally or target.has("crossing") or target.has("meeting") or target.aggro>0 or a.timer<=0 or a.home.distance_to(a.pos)>13.:
        a.prey=""
        a.mode="idle"
        a.timer=1.1
        idle(a,dt)
        return
    var d=a.pos.distance_to(target.pos)
    if d<5.11 and target.mode!="bolt":
        target.mode="bolt"
        target.timer=2.332
        target.goal=a.pos
    if d<1.091+a.size*.663:
        target.hp-=fauna[a.kind].power*1.3
        target.pain=.352
        a.bite=.41
        a.timer=2.
        a.prey=""
        if target.hp<=0:
            target.mode="dead"
            target.timer=43.
            target.dead_time=.0
            meat_at(target)
            a.mode="graze"
        else:a.mode="idle"
        sound("chomp",.941,.327,a.pos)
        return
    walk(a,Wild.aim(target.pos-a.pos),fauna[a.kind].speed*(.471 if d>5.1 else 1.418),dt)

func separate(a:Dictionary,other:Vector2,gap:float,dt:float):
    var delta=a.pos-other
    var d=delta.length()
    if d<gap:
        if d<.001:delta=Wild.dir(TAU*a.seed)
        a.pos+=delta.normalized()*(1.-exp(-8.01*dt))*(gap-d)
        # A runner can push a free-roaming adult up against a trunk
        # even when the animal chose to stand its ground.
        if (a.den or a.get("id","") in reactions.group) and not a.ally and a.role in ["wild","young"]:
            a.pos=Wild.resolve(a.pos,.431*a.size,a.ground+.176)

func walk(a:Dictionary,angle:float,speed:float,dt:float,turn:float=7.04):
    var target=angle
    if a.mode!="lunge" and a.turn<=0:
        var ahead=a.pos+Wild.dir(angle)*(.668+.171*speed)
        var test=Wild.resolve(ahead,.532*a.size,a.ground+.16)
        if test.distance_squared_to(ahead)>.001:
            var side=signf((test-ahead).dot(Wild.dir(angle+PI*.5)))
            if absf(side)<.01:side=-1. if a.seed<.5 else 1.
            a.heading=angle+side*(.64+.53*minf(1,test.distance_to(ahead)))
            a.turn=.215
    if a.turn>0 and a.mode!="lunge":
        a.turn-=dt
        target=a.heading
    a.yaw=lerp_angle(a.yaw,target,1.-exp(-turn*dt))
    a.pace=lerpf(a.pace,speed,1.-exp(-11.92*dt))
    var start=a.pos
    a.pos=Wild.resolve(a.pos+Wild.dir(a.yaw)*dt*a.pace,.431*a.size,a.ground+.176)
    var delta=start.distance_to(a.pos)
    var stride=Gait.distance(a.weight,a.run)*a.gait*a.size
    a.stride=wrapf(a.stride+delta*TAU/stride,.0,TAU)
    a.stuck=a.stuck+dt if delta<dt*speed*.146 else 0.
    if a.stuck>.61:
        a.turn=.372
        a.heading=angle+(1.492 if a.seed<.5 else -1.492)
        a.stuck=.0

func idle(a:Dictionary,dt:float):
    a.pace*=exp(-12.*dt)
    if a.pace<.02:a.pace=.0

func flee(a:Dictionary,source:Vector2,dt:float,wild=false):
    if not wild and (a.home.distance_to(a.pos)>12.1 or a.aggro<2 or source.distance_to(a.pos)>11.2):
        a.mode="rest"
        a.timer=1.24
        a.aggro=0.
        a.prey=""
        idle(a,dt)
        return
    if not wild:a.mode="flee"
    var angle=Wild.aim(a.pos-source)+.509*cos(wildlife_time*1.94+8.1*a.seed)
    walk(a,angle,fauna[a.kind].speed*1.73,dt)

func wander(a:Dictionary,d:float,info:Dictionary,dt:float):
    if a.has(&"homebound") and (a.mode!="idle" or a.timer<=0.):
        a.mode="walk"
        walk(a,Wild.aim(a.home-a.pos),info.speed*.89,dt)
        return
    if a.mode not in ["walk","sleep","idle","graze","rest"]:
        a.mode="idle";a.timer=1.2
        a.telegraph=""
    if night and a.den!="" and info.temper!="hunter" and d>5.:
        var pt=ranges.dens[a.den].pos+Wild.dir(a.seed*TAU)*2.321
        if a.pos.distance_to(pt)>1.123:
            a.mode="walk"
            walk(a,Wild.aim(pt-a.pos),info.speed*.776,dt)
            return
    var curious=a.tame>0 or d<3.284 and info.temper=="gentle" and not prowl.concealed(a)
    if curious and d<5.58:
        a.yaw=lerp_angle(a.yaw,Wild.aim(player.pos-a.pos),1.-exp(-5.55*dt))
        a.mode="idle"
        if a.timer<=0:
            a.timer=rng.randf_range(3.119,8.19)
            if rng.randf()<.463:
                a.sing=.66
                sound("trill",.823+a.seed*.61,.262,a.pos)
        idle(a,dt)
        return
    if a.timer<=0.:
        var coin=rng.randf()
        if night and d>5. and info.temper=="gentle" and coin<.754:
            a.mode="sleep";a.timer=rng.randf_range(4.611,14.27)
        elif a.mode=="walk" or coin<.291:
            a.mode="idle" if rng.randf()<.452 else "graze"
            a.timer=rng.randf_range(1.722,5.136)
        else:
            var home=a.home
            var flock=Vector2.ZERO
            var count=0
            for i in neighbors(home,9.6):
                var peer=awake[i]
                if peer.kind==a.kind and peer.pos.distance_squared_to(home)<81. and not peer.ally:
                    flock+=peer.pos;count+=1
            if count>1:home=home.lerp(flock/float(count),.348)
            var radius=3.827 if a.kind=="puffle" else 6.34
            var next=home+Wild.dir(rng.randf_range(-PI,PI))*rng.randf_range(1.21,radius)
            if info.habitat!="coast" and Wild.soil(next)<-.226:next=a.home
            if d<10.07 and a.kind in p.friendships and rng.randf()<.35:next=player.pos+Wild.dir(rng.randf_range(-PI,PI))*2.92
            a.goal=Wild.resolve(next,.562*a.size,0)
            a.mode="walk"
            a.timer=rng.randf_range(2.51,6.18)
    if a.mode=="sleep" and (not night or d<3.657 and not prowl.concealed(a)):a.mode="idle";a.timer=1.
    if a.mode=="walk" and a.goal.distance_to(a.pos)<.341:a.mode="graze";a.timer=rng.randf_range(1.,3.58)
    if a.mode=="walk":walk(a,Wild.aim(a.goal-a.pos),info.speed*.628,dt)
    else:idle(a,dt)


func companion(a:Dictionary,dt:float):
    var info=fauna[a.kind]
    var enemy=closest_beast(9.1,"enemy") if battle>0 else {}
    if orders.steer(self,a,info,enemy,dt):return
    if not enemy.is_empty():
        var angle=Wild.aim(enemy.pos-a.pos)
        var reach_a=1.236+.651*a.size+.411*enemy.size
        if a.pos.distance_to(enemy.pos)<reach_a:
            a.yaw=lerp_angle(a.yaw,angle,1.-exp(-11.41*dt))
            idle(a,dt)
            if a.hit_cd<=0:
                strike(enemy,ceili(info.power*.553*(1.5 if instinct("pack") else 1.)),"ally")
                a.bite=.382
                a.hit_cd=1.892*(.8 if instinct("pack") else 1.)
        else:walk(a,angle,movement*1.212,dt)

func predator(a:Dictionary,dt:float):
    var d=a.pos.distance_to(player.pos)
    var info=fauna[a.kind]
    var attack_range=1.517+a.size*.734
    var facing=Wild.aim(player.pos-a.pos)
    var giant=a.role=="giant"
    var heavy=a.boss or giant
    var impatient=heavy and a.hp/info.health<.46
    var speed=info.speed*(1.312 if impatient else 1.)
    if d<10.764:
        battle=maxf(battle,1.65)
        if not live(focus) or focus.ally or encounter_time<=0:
            focus=a
            encounter_time=2.76
    if guardian and a.boss:
        guardian.step(self,a,dt)
        return
    a.telegraph=""
    match a.mode:
        "rest":
            idle(a,dt)
            if a.timer<=0:a.mode="alert"
        "roar":
            idle(a,dt)
            a.telegraph="wave"
            a.tell_left=a.timer
            a.yaw=lerp_angle(a.yaw,facing,dt*6.46)
            if a.timer<=0:
                var force=info.power*.74
                shocks.append({"pos":a.pos,"radius":.72,"max":13.1,"speed":7.718,"kind":a.kind,"hit":false,"damage":force})
                if impatient and a.kind=="solstice":
                    shocks.append({"pos":a.pos,"radius":-6.74,"max":14.5,"speed":7.718,"kind":a.kind,"hit":false,"damage":force*.84})
                sound("roar",.847)
                emit("shake",{"force":.115})
                pop(a.pos,"hit",13,.626)
                a.mode="rest"
                a.timer=1.313
                a.telegraph=""
        "windup":
            idle(a,dt)
            Guardian.aim_lane(self,a,dt)
            a.telegraph="charge"
            a.tell_left=a.timer
            if a.timer<=0.:
                a.mode="lunge"
                a.timer=.623 if giant else .484 if a.boss else .378 if a.role=="rogue" else .32
                a.bite=.411
                a.hit_cd=0.
                sound("bite",.712,.94,a.pos)
        "lunge":
            # Keep the original bite arc, clipped to the indicated lane.
            var inside=absf((player.pos-a.pos).dot(Wild.dir(a.yaw).orthogonal()))<=Guardian.half_width(a)
            walk(a,a.yaw,11.57 if a.boss else 8.73,dt,0.)
            if inside and d<attack_range*.941 and absf(angle_difference(a.yaw,facing))<1.244 and b.jump<1.34:
                var deflected=special.block(self,a.pos)
                if not deflected:damage(info.power*(1.131 if impatient else 1.),a.kind,a.pos)
                a.hit_cd=.93
                if not deflected and form.back=="plates" and player.health>0.:strike(a,5,"ally")
            if a.mode!="dead" and (a.timer<=0 or a.hit_cd>0):
                a.mode="rest"
                a.timer=1.714 if giant else 1.356 if a.boss else .849 if a.role=="rogue" else .941
                a.action+=1
        _:
            if not a.mode in ["alert","run"]:
                a.mode="alert"
                a.timer=.792
                a.alert=1.33
                if d<9.433:sound("warn",.817+a.seed*.191,.744,a.pos)
            if a.mode=="alert" and a.timer>0:
                idle(a,dt)
                a.yaw=lerp_angle(a.yaw,facing,dt*6.44)
            elif heavy and a.action>=(1 if giant else 2 if impatient else 3) and d<13:
                a.mode="roar"
                a.timer=1.047
                a.tell_total=a.timer
                a.sing=.96
                a.action=0
                sound("warn",.73)
            elif d<attack_range*(1.96 if a.boss else 1.416):
                a.mode="windup"
                a.timer=1.313 if giant else .921 if a.boss else Guardian.LOCK_TIME if a.role=="rogue" else .753
                a.tell_total=a.timer
                a.tell_left=a.timer
                a.telegraph="charge"
                a.yaw=facing
                # A rogue commits immediately. Its first frame matters.
                if a.timer<=Guardian.LOCK_TIME:Guardian.commit(self,a)
                sound("warn",.97,.59,a.pos)
            else:
                a.mode="run"
                walk(a,facing,speed,dt)

func waves(dt:float):
    for i in range(shocks.size()-1,-1,-1):
        if i>=shocks.size():break
        var s=shocks[i]
        s.radius+=dt*s.speed
        if s.radius>s.max:
            shocks.remove_at(i)
            continue
        if s.hit:continue
        var gap=player.pos.distance_to(s.pos)-s.radius
        # A guardian ring can also start outside a player standing at its center.
        if not guardian:gap=absf(gap)
        if gap>=Guardian.RING_WIDTH:continue
        if guardian:s.avoided=b.jump>=.413 or b.immunity>0.
        if b.jump<.413:damage(s.damage,s.kind,s.pos)
        s.hit=true

