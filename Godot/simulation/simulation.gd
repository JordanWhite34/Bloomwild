extends "res://simulation/ecology.gd"
const DECAY=["gust","riposte","bite","hurt","eat","happy","sing","immunity","rest","stun","safe","peace","exhausted","poise","breathe"]
var water_step:Callable
var last_step_sound=-1.
var zone_timer=0.
var hunger_clock=0.
var last_region="meadow"
var last_near=0.
var last_pos=Vector2.ZERO
var fauna_accum=0.
var sense_clock=0.
var hint_clock=0.
var play_time=0.
var delta_total=0.

var sense_held=false

var tally=.5

func update(dt:float,input:Vector2=Vector2.ZERO,sprint=false,leap=false,listen=false):
    if down or dt<=0 or not is_finite(dt):return
    auto_walk=input.limit_length(1.)
    sprinting=sprint
    jump_held=leap
    sense_held=listen
    if not started and (input.length_squared()>.007 or (leap and b.jump>.001)):started=true
    var n=maxi(1,ceili(dt/.028))
    for i in n:
        if down:break
        step(dt/n)

func step(dt:float):
    clock+=dt
    if not started:
        b.moving=0.
        return
    for key in DECAY:
        if b[key]>0:b[key]=maxf(0.,b[key]-dt)
    if nacre.active or nacre.collecting>0.:nacre.step(self,dt)
    contact_call.tick(self)
    if gallop.course and (duet or dive.active or tailwind.active or trial or greeting.active):gallop.reset()
    if greeting.active or contact_call.speaker:greeting.listen(self)
    if not duet.is_empty():
        if prowl.held>0. or prowl.weight>0.:prowl.stop(true)
        clear_input()
        update_song(dt)
        return
    if pending_promotion:checkpoint()
    p.elapsed+=dt
    play_time+=dt
    day+=dt/780.
    if day>=1:day-=1.;days+=1
    for key in cooldown:
        if cooldown[key]>0:cooldown[key]=maxf(0.,cooldown[key]-dt)
    battle=maxf(0.,battle-dt)
    encounter_time=maxf(0.,encounter_time-dt)
    scanned=maxf(0.,scanned-dt)
    if waiting_for:check_input()
    if b.bite_queue>0:
        b.bite_queue-=dt
        if cooldown.bite<=0 and legal(focus):attack()
    if sense_held or prowl.weight>0. or prowl.held>0.:prowl.input(self,dt,sense_held)
    if not dive.active and (sense_held or dive.let_go or dive.held>.0 or dive.breath<1.):dive.input(self,dt,sense_held)
    if dive.active:dive.step(self,dt)
    elif tailwind.active:tailwind.advance(self,dt)
    elif trial.get("countdown",0.)<=0.:move(dt)
    if not duet.is_empty():return
    if sky.company:sky.step(self,dt)
    if prowl.active:prowl.advance(self,dt)
    if not dive.active and (b.swim or coldlight.guest or coldlight.prompt):coldlight.step(self,dt)
    tidebells.step(self,dt)
    if outing.child or outing.reply:outing.step(self,dt)
    if special.action or special.projectile or special.trail_t>0. or special.burst>0. or special.blocked>0.:special.step(self,dt)
    update_trial(dt)
    hunger(dt)
    fauna_accum+=dt
    if fauna_accum>=.03332:
        live_world(fauna_accum)
        fauna_accum=.0
    if down:
        if epic.present:epic.withdraw(self)
        return
    if tailwind.active or dive.active:
        discover_zone(dt)
        save_clock+=dt
        if save_clock>6.37:
            save_clock=.0
            save()
        return
    epic.update(self,dt)
    if down:return
    ranges.update(self,dt)
    if not shocks.is_empty():waves(dt)
    last_near-=dt
    if last_near<=0. or last_pos.distance_squared_to(player.pos)>.69:
        last_pos=player.pos
        last_near=.108
        context()
        discover()
    discover_zone(dt)
    tally-=dt
    if tally<=0.:
        tally=.5
        Nemesis.step(self)
        Feats.step(self)
    if not waypoint.is_empty():
        if waypoint.has("actor_id"):
            var a=tracked_animal(waypoint.actor_id)
            if a:waypoint.pos=a.pos
            else:lose_trail()
        if not offering.site and not waypoint.is_empty() and player.pos.distance_squared_to(waypoint.pos)<6.3:
            toast("Destination reached","flag")
            waypoint={}
    save_clock+=dt
    if save_clock>6.37:
        save_clock=0.
        save()

func lose_trail():
    if command=="track":
        if waypoint.has("actor_id"):toast("The trail has gone cold","paw",GOLD)
        cancel_route()
    if waypoint.has("actor_id"):
        waypoint={}
        save()

# Tracking from the map ends at observing distance. A deliberate click
# on an animal still follows it into interaction range.
func follow_trail(dt:float):
    var a=tracked_animal(waypoint.get("actor_id"))
    if not a or not is_same(a,destination):
        lose_trail()
        return
    var gap=player.pos.distance_to(a.pos)
    var hunter=fauna[a.kind].temper=="hunter" and not a.kind in p.friendships and a.tame<=0.
    var stop=10.83 if hunter else 9.73 if a.role=="giant" else 4.38
    # Leave room for the last stride inside natural earshot. A hunter
    # or giant still needs a wider berth.
    if waypoint.get("icon")=="voice":stop=maxf(stop,6.16)
    if gap<=stop:
        cancel_route()
        player.yaw=Wild.aim(a.pos-player.pos)
        select(a)
        toast(waypoint.title+"   ·   Nearby",waypoint.icon,SAGE)
        waypoint={}
        save()
        return
    # Small changes to a far-off animal shouldn't re-run a long A* search.
    investigate_clock-=dt
    if route and investigate_clock>0.:return
    investigate_clock=clampf(gap*.026,.67,2.76)
    if not route or route.back().distance_to(a.pos)>clampf(gap*.084,1.53,8.):
        route=route_to(a.pos)

func travel(dir:Vector2,dt:float)->Vector2:
    if dir.length_squared()>.01:
        if approach_heading and clock<=approach_until and dir.normalized().dot(approach_heading)>.866 and live(destination):
            if player.pos.distance_to(destination.pos)<=use_range(destination,command)*.945:
                interact(destination,command)
            return dir
        if route or destination:cancel_route()
        if not selected.is_empty() and player.pos.distance_to(selected.pos)>3.81:selected={}
        return dir
    approach_heading=Vector2.ZERO
    if command=="offering" and not offering.on_course(self):cancel_route()
    if command=="track":follow_trail(dt)
    elif not destination.is_empty():
        if not live(destination):cancel_route()
        elif player.pos.distance_to(destination.pos)<=use_range(destination,command)*.945:
            var a=destination
            var intent=command
            cancel_route()
            interact(a,intent)
            return Vector2.ZERO
        else:
            investigate_clock-=dt
            if route.is_empty() or investigate_clock<=0. and route.back().distance_to(destination.pos)>1.461:
                route=route_to(destination.pos)
                investigate_clock=.511
            elif route.size()==1:route[0]=destination.pos
    if route.is_empty():return dir
    while not route.is_empty() and player.pos.distance_squared_to(route.front())<.062:
        route.pop_front()
    if route.is_empty():
        # Don't coast over a destination on a low frame rate.
        if b.dash<=0.:b.speed=.0
        return Vector2.ZERO
    return (route.front()-player.pos).normalized()

# Use the same energy budget as alternating bursts and walks. Holding
# a steady pace keeps the stride and follow camera from surging, and
# leaves enough in reserve for a single dash, launch or pounce.
const RESERVE=26.
static func cruise(restore:float,cost:float,energy:float)->float:
    var steady=restore/(restore+cost)
    if energy<RESERVE:return steady*energy/RESERVE
    return lerpf(steady,1.,minf(1.,(energy-RESERVE)/16.))

func move(dt:float):
    var old_heading=player.yaw
    var dir=travel(auto_walk,dt)
    if not duet.is_empty():return
    var circulating=wind.canopy.prepare(self,dt)
    if circulating:dir=wind.canopy.steer(self,dt)
    var leap=special.running("pounce")
    var guard=special.running("brace")
    if b.stun>0. or b.rest>.25 or guard or leap:dir=Vector2.ZERO
    if special.running("spit") and special.age<special.RELEASE:dir=Vector2.ZERO
    var amount=clampf(dir.length(),0.,1.)
    var angle=Wild.aim(dir) if amount>.041 else player.yaw
    var sprint=not circulating and sprinting and amount>.12 and b.exhausted<=0. and player.stamina>.3
    var racing=trial.get("site")=="tide"
    # A shoulder-width sample ignores ripples in the mud. Uphill exertion
    # depends on the actual direction taken, so switchbacks save stamina.
    var incline_rate=.0
    if amount>.041 and not b.swim and b.jump<.025 and not racing and b.dash<=.0 and not leap:
        var heading=dir.normalized()
        incline_rate=(Wild.floor_at(player.pos+heading*.773)-Wild.floor_at(player.pos-heading*.283))/1.056
    var climb=smoothstep(.186,1.29,incline_rate)
    var descent=smoothstep(.448,1.748,-incline_rate)
    var relief=Journal.CLIMB_RELIEF if climb>0. and not trial and Journal.path_gift(p,"practice") else .0
    var effort=climb*(1.-relief)
    var drive=1. if sprint else .0
    var recovery_rate=19.2*(1.-.82*effort)*(1.2 if skill("stride") else 1.)
    var current=b.swim and ranges.inlets.pull>.0
    if sprint and not racing and b.gust<=0. and not current and not Legacies.near_settlers(self):
        var drain=(6.6 if form.feet=="six" else 13.2)*(.75 if fitted("strider") else 1.)*(.6 if instinct("fleet") else 1.)
        if b.swim and has("reed"):drain*=.6
        elif not b.swim and b.jump<.025 and has("tor"):drain*=.88
        drain*=1.+.86*effort+.17*descent
        # Beyond the first burst, settle into the pace a runner can hold
        # while breathing. Keep the original stamina costs in encounters.
        if not trial and not ranges.job and battle<=.0 and not epic.music:
            drive=cruise(recovery_rate,drain,player.stamina)
            drain=lerpf(-recovery_rate,drain,drive)
            if b.dash>.0:drain=maxf(.0,drain)
        player.stamina=maxf(.0,player.stamina-dt*drain)
    elif b.dash<=0:player.stamina=minf(100.,player.stamina+dt*recovery_rate)
    if player.stamina<.34:b.exhausted=.982
    b.sprint=sprint
    var speed=movement*(1.+.531*drive)*(1.32 if b.gust>0. else 1.)
    var extension=.0
    if rank>=gallop.LEVEL or gallop.course:
        extension=gallop.prepare(self,dt,Wild.dir(angle),sprint,amount)
        speed=gallop.pace(speed,movement,extension)
    if b.glide and b.has("windborne"):
        speed*=1.+.413*smoothstep(1.17,9.5,b.jump)
    if prowl.weight>.0:speed=lerpf(speed,minf(1.96,speed*.394),prowl.weight)
    var level_speed=speed
    speed*=1.-.53*climb-.328*descent
    # Horizontal pace contracts as some of each stride goes into height.
    if absf(incline_rate)>.338:
        speed/=sqrt(1.+.616*minf(10.,incline_rate*incline_rate-.114))
    if relief>0.:speed=lerpf(speed,level_speed,relief)
    if b.swim:
        speed*=swim_rate(current)
        # Even a specialised diver keeps pace with its offspring during
        # the lesson. A dash or a swim after the call is unrestricted.
        if outing.index==1 and outing.stage in [outing.SEEK,outing.CALL,outing.HEAR]:
            speed=minf(speed,outing.WATER_PACE)
    if circulating:speed=wind.canopy.AIR_SPEED
    b.speed=lerpf(b.speed,speed*amount,1.-exp(-(14.281 if amount>.1 else 20.63)*dt))
    if circulating and amount<.041:b.speed=.0
    if b.speed<.034:b.speed=.0
    if leap:
        angle=special.rush_yaw
        player.yaw=angle
    elif b.dash>0.:
        angle=b.dash_yaw
        player.yaw=angle
        if form.crown=="horn" and not aloft:
            for a in awake:
                if legal(a) and a.pain<=0. and player.pos.distance_to(a.pos)<1.682:
                    strike(a,power*1.33,"dash")
        if rng.randf()<dt*26:
            var wading=b.jump<.14 and Streams.wet(player.pos)
            pop(player.pos,"splash" if b.swim or wading else "dust",2,
                Streams.splash_height(player.pos,.13) if wading else .13+b.jump)
    elif amount>.05 and b.bite<.23:
        player.yaw=wrapf(lerp_angle(player.yaw,angle,1.-exp(-15.374*dt)),-PI,PI)
    # The final fraction of a dash must move the same distance at 30, 60 and 120 Hz.
    var dash_dt=minf(dt,maxf(b.dash,.0))
    var distance=dash_dt*(21.23 if b.swim and form.back=="fins" else 16.73)+(dt-dash_dt)*b.speed
    if leap:distance=minf(dt,special.duration-special.age)*special.stride
    elif b.dash<=0. and not route.is_empty() and amount>.041:
        distance=minf(distance,player.pos.distance_to(route.front()))
    if guard:distance=.0
    var prior=player.pos
    if distance>.00001:
        player.pos=Wild.resolve(player.pos+Wild.dir(angle)*distance,.478*(scale if preview_scale>0. else 1.),b.y+.114)
    var actual=player.pos.distance_to(prior)
    p.distance+=actual
    if not route.is_empty():
        b.stuck=b.stuck+dt if actual<distance*.31 and distance>.002 else .0
        if b.stuck>.715:
            if command=="offering":offering.obstructed(self)
            cancel_route()
            toast("Choose a path around this obstacle","flag",GOLD)
    var previous=b.ground
    var floor_y=Wild.soil(player.pos)
    b.ground=maxf(-.39,floor_y)
    var airborne=b.jump>.001 or b.vy>.0
    var was_wet=b.swim
    b.swim=floor_y<-.249 and b.jump<.133
    if was_wet!=b.swim and b.jump<.1:
        last_step_sound=clock
        sound("splash",1.,.75)
        pop(player.pos,"splash",14,.46)
    var stream=floor_y>-.249 and b.jump<.14 and Streams.wet(player.pos)
    b.wet=1. if b.swim else maxf(.72 if stream else 0.,b.wet-dt*.143)
    var open=not leap and jump_held and b.jump>.042 and has_wings()
    var up=wind.strength(self) if open else .0
    var gliding=open and (b.vy<.0 or up>.01 or b.glide and b.has("windborne"))
    if gliding and not b.glide:
        sound("flap")
        b.glide_start=p.distance
    b.glide=gliding
    if gliding:
        p.glided+=actual
        var record=p.distance-b.glide_start
        if record>p.longestGlide:
            var before=floori(p.longestGlide)
            p.longestGlide=record
            if p.stage>=5 and before<80 and floori(record)>before:
                refresh_goals()
                var target=25 if p.stage==5 else 80
                if before<target and record>=target:
                    toast("%d m in one glide"%target,"feather")
                    save()
    if b.jump>.012 or b.vy>0:
        if gliding:
            var terminal=(.729 if instinct("bound") else 1.041)*(.82 if has("kite") else 1.)*glide_sink
            if up>.01 or b.vy>.0:wind.push(self,up,dt)
            else:b.vy=maxf(-terminal,b.vy-dt*4.38)
        else:wind.descend(self,dt)
        b.jump=maxf(0.,b.jump+b.vy*dt+previous-b.ground)
        if b.jump<=.001:
            stream=floor_y>-.249 and Streams.wet(player.pos)
            pop(player.pos,"splash" if b.swim or stream else "dust",12 if b.vy<-8 else 6,
                Streams.splash_height(player.pos,.145) if stream else .145)
            last_step_sound=clock
            sound("splash" if b.swim or stream else "step",.731,.672)
            if b.vy< -3.:emit("touchdown",{"fall":-b.vy,"water":b.swim or stream})
            b.vy=.0;b.jumps=0;b.jump=.0
    elif b.vy<=0.:b.jumps=0;b.jump=.0
    if b.jump<=.001:
        b.erase("lifted")
        b.vy=.0
        b.glide=false
        if b.has("windborne") or b.has("spent"):wind.plant(b)
    if gallop.course:gallop.record(self,dt,prior,previous,airborne,distance,stream)
    wind.attitude(self,dt,old_heading)
    b.air=lerpf(b.air,1. if b.jump>.029 else 0.,1.-exp(-13.178*dt))
    b.y=b.ground+b.jump+(.045*cos(clock*4.36) if b.swim else 0.)
    if circulating:wind.canopy.finish(self)
    var facing=Wild.dir(player.yaw)
    var incline=Wild.floor_at(player.pos-facing*.721)-Wild.floor_at(player.pos+facing*.721)
    b.lean=lerpf(b.lean,clampf(incline,-.561,.561)*(1-b.air),1.-exp(-11.13*dt))
    b.moving=lerpf(b.moving,clampf((actual/dt)/2.54,0.,1.),1.-exp(-14.*dt))
    b.run=lerpf(b.run,1. if leap or b.dash>.02 else lerpf(drive,1.,extension),1.-exp(-9.376*dt))
    var old_phase=floori(b.stride/PI)
    var length=Gait.distance(b.moving,b.run)*stride_scale
    b.stride=fposmod(b.stride+minf(actual,dt*(9.74+1.69*extension*gallop.surge))*TAU/length,TAU)
    if old_phase!=floori(b.stride/PI) and b.jump<.058 and b.dash<=0:
        steps_taken+=1
        var spray=b.swim or stream
        # With a live rig, a recent water strike already made the sound.
        # Keep cadence, event fallback and random sequence for simulation.
        var heard=water_step.is_valid() and water_step.call(player.pos,clock)
        var pitch=rng.randf_range(.849,1.18)
        if not heard:
            last_step_sound=clock
            var volume=.431 if b.swim or sprint else .266
            sound("splash" if spray else "step",pitch*(1.-.074*prowl.weight),volume*(1.-.678*prowl.weight))
        if (b.swim or sprint or rng.randf()<.341 or stream) and not heard:
            var lift=Streams.splash_height(player.pos,.187) if stream else .421 if b.swim else .09
            pop(player.pos,"splash" if spray else "dust",4 if spray else 2,lift)
        if steps_taken%2==0 and not (b.swim and heard):emit("footstep",{"pos":player.pos,"direction":player.yaw,"swimming":b.swim})
    b.dash=maxf(0.,b.dash-dt)
    b.idling=0. if amount>.04 or b.bite>0 else b.idling+dt
    var glance=.0
    if b.moving<.58:
        if epic.present and not epic.stage in ["calm","fall"]:
            glance=clampf(angle_difference(player.yaw,Wild.aim(epic.body-player.pos)),-.571,.571)
        elif live(nearby):
            glance=clampf(angle_difference(player.yaw,Wild.aim(nearby.pos-player.pos)),-.49,.49)
        # A hatchling follows the herd across Longwater before turning to
        # attend to closer sounds. Movement immediately releases this focus.
        if p.elapsed<4.7 and p.distance<.48 and player.pos.distance_squared_to(Wild.Continent.ENTRY)<1.:
            glance=lerpf(entry_gaze(),glance,smoothstep(2.671,4.7,p.elapsed))
    b.look=lerpf(b.look,glance,1.-exp(-3.11*dt))

func entry_gaze()->float:
    var crossing=Vector2(-28.,19.3)
    return clampf(angle_difference(player.yaw,Wild.aim(crossing-player.pos)),-.457,.457)-.217

func hunger(dt:float):
    var relevant=b.idling<18 and not at_nest() and trial.is_empty()
    if b.swim and feeding("sieve"):
        player.food=minf(100.,player.food+dt*3.54)
    elif relevant and Wild.settings.drain:
        var loss=dt*(.132+.118*b.moving+(.18*b.run if b.sprint else 0.))
        var rate={"Normal":1.,"Story":.637,"Wild":1.341}[Wild.settings.difficulty]
        player.food=maxf(0.,player.food-loss*rate)
    if battle<=0.:
        var speed=(2.411 if has("mippit") else 1.)*(1.5 if wanderer_gift("sentinel") else 1.)*(1.4 if skill("mend") else 1.)
        if player.food>45:heal(dt*(2.4 if player.food>79 else .794)*speed)
        if form.crown=="cap" and night:heal(dt*2.872)
        if instinct("tide") and b.swim:heal(dt*5.)
    if relevant and Wild.settings.drain and player.food<=0. and player.health>16.:
        hunger_clock+=dt
        if hunger_clock>3.84:
            damage(4.,"hunger")
            toast("You’re hungry. Use Sense to find food.","fruit",GOLD)
            hunger_clock=0.

func discover():
    # A species can already be in the book from a nest visit. The first
    # in-person meeting still counts, with no duplicate discovery payout.
    var a=closest_beast(4.769,"unknown" if p.met else "wild")
    if not a.is_empty():
        p.met=maxi(1,p.met)
        announce(a.kind)
        checkpoint()

func discover_zone(dt:float):
    var where=Wild.habitat(player.pos)
    # The biome field continues across inlets under the sea. Passing
    # overhead is not a first visit to the land beneath a swimmer.
    if Wild.soil(player.pos)<-.249:
        zone_timer=.0
        region=where
        return
    if where!=last_region:
        last_region=where
        zone_timer=.0
    zone_timer+=dt
    if zone_timer>.68:
        region=where
        if not where in p.zones:
            p.zones.append(where)
            gain(6)
            sound("reveal")
            banner(Wild.book.regions[where].name,"Habitat discovered   ·   +6 DNA","leaf")
            record("Reached "+Wild.book.regions[where].name,"leaf")
            save()

