extends RefCounted
# A single, optional wild encounter. Tracking the scar in the bank opens
# a crossing. A herd can retreat across its old home ground afterwards.
# No separate combat scene and no edits to the player's list of species.
const Pose=preload("res://simulation/epic_pose.gd")
const WAVE_SPEED=17.618
const WAVE_START=1.53
const WAVE_EDGE=.541
const STONE_RADIUS=4.427
const ID="ridgeback"
const BANK=Vector2(-15.2,8.4)
const FORD=Vector2(-18.07,30.95)
const ARRIVAL=Vector2(-19.41,47.35)
const LEAVE=Vector2(-64.,112.)
const SIZE=4.32
const CALLS=3
const PAYOUT=64
const TITLE="Ridgeback Colossus"
const LENGTHS={"rumble":2.1,"emerge":4.11,"bellow":3.73,"track":3.36,
    "rear":1.85,"slam":1.89,"rest":4.97,"inhale":1.677,"sweep":1.49,
    "answer":2.61,"calm":5.938,"retreat":16.5,"fall":9.11,"wake":2.41}
const OLD="The earth under Longwater is shaking"
var anatomy=Pose.new()
var counter=.0
var evaded=false
var urgent=false
var evasion=""
var active=false
var present=false
var title=TITLE
var warning=""
var max_hp=462.
var hp=462.
var known=false
var found=false
var victory=""
var reward=0
var notes=0
var visits=0
var stage="sleep"
var elapsed=.0
var since=.0
var clock=.0
var remaining=.0
var event_id=0
var body=FORD
var yaw=PI
var stride=.0
var weight=.0
var injured=.0
var roared=false
var low=false
var hit=false
var shocked=false
var cycle=0
var revealed=false
var threat=Vector2.ZERO
var pulse=.0
var cooling=.0
var afterglow=.0
var clue_echo_until=-1.
var noise=.0
var talked=false
var slow=.0
var music:bool:
    get:return active or stage=="rumble" or (stage in ["fall","retreat","calm"] and elapsed<3.)
var visible_clue:bool:
    get:return not present and stage=="sleep" and cooling<=.0
var settled:bool:
    get:return not victory.is_empty()
var wound:float:
    get:return 1.-hp/max_hp
var time:float:
    get:return clampf(elapsed/maxf(.001,elapsed+remaining),.0,1.)

func scar()->Dictionary:
    return {"tag":"trace","id":"scar","pos":BANK,"title":TITLE if known else "Splintered scutes","icon":"claw"}

func marker()->Dictionary:
    var item=scar()
    item.type="Longwater   ·   Epic" if known else "Something crossed the river"
    item.color=Color("e8ad69")
    return item

func eligible(w)->bool:
    return w.rank>=2 and not w.down and not w.trial and not w.ranges.job and not w.duet

func reveal(w,force=false):
    if not eligible(w) or not visible_clue:return
    if not force and w.player.pos.distance_to(BANK)>w.sense_range+14.:return
    var initial=not found
    if initial:
        found=true
        w.record("A huge track in the shallows at Longwater","claw")
        w.save()
    w.ring(BANK,w.GOLD,2.193,.97)
    # A sensory cue is temporary. A route or a pin belongs to the player.
    if not initial and not force and w.p.elapsed<clue_echo_until:return
    clue_echo_until=w.p.elapsed+42.
    w.sound("rumble",.832,.828 if initial else .46)
    if initial or force:
        w.toast("Huge tracks at Longwater   ·   Inspect the scutes   [E]","claw",w.GOLD)

func investigate(w)->bool:
    if not eligible(w) or not visible_clue or w.battle>0.:
        if cooling>.0:w.toast("The crossing is quiet   ·   Return in %d s"%ceili(cooling),"claw")
        elif w.rank<2:w.toast("Return at level 2 to read the tracks","paw",w.GOLD)
        else:w.toast("Leave the other encounter first","alert")
        return false
    if w.player.pos.distance_to(BANK)>3.36:return false
    if w.waypoint and w.waypoint.pos.distance_to(BANK)<.65:w.waypoint={}
    w.cancel_route()
    w.focus={}
    w.selected={}
    w.near={}
    found=true
    visits+=1
    event_id+=1
    clock=.0
    afterglow=.0
    body=ARRIVAL
    yaw=Wild.aim(FORD-ARRIVAL)
    max_hp=410.+22.*w.rank
    hp=max_hp
    cycle=0
    notes=0
    low=false
    injured=.0
    slow=.0
    hit=false
    shocked=false
    talked=false
    roared=false
    weight=.0
    stride=.0
    counter=.0
    evaded=false
    urgent=false
    evasion=""
    anatomy.sync(w,self)
    pulse=.0
    noise=.0
    active=false
    present=true
    w.player.yaw=Wild.aim(FORD-w.player.pos)+.149
    if Wild.settings.follow:
        w.camera_pitch=.0
        w.camera_zoom=clampf(w.camera_zoom,.96,1.37)
    w.sound("herd",.837,.824)
    w.emit("face",{"at":FORD,"duration":2.71,"duo":false})
    w.emit("shake",{"force":.113})
    w.toast(OLD,"claw",w.GOLD)
    begin("rumble")
    scatter(w)
    return true

func begin(next:String,span:float=.0):
    stage=next
    elapsed=.0
    remaining=LENGTHS.get(next,.0) if span<=.0 else span
    warning=""
    since=.0
    hit=false
    shocked=false
    pulse=.0

func scatter(w):
    # Herd animals flee along the bank in their own simulation. They
    # remain fully interactive when the crossing quiets.
    for a in w.animals:
        if a.ally or a.boss or a.mode=="dead" or a.role in ["rogue","giant","raider"] or a.has("crossing") or a.has("flight"):continue
        if a.pos.distance_squared_to(body)>41.*41. and a.pos.distance_squared_to(w.player.pos)>11.*11.:continue
        if a.mode=="bolt" and a.timer>1.21:continue
        a.mode="bolt"
        a.timer=3.47+1.96*a.seed
        a.goal=body+Vector2(1.46*sin(a.seed*69.432),.0)
        a.aggro=.0
        a.prey=""
        a.stagger=.0
        a.bite=.0
        a.telegraph=""
        a.charging=.0

func contact(w)->Vector2:
    return anatomy.target(w,self).at

func bite(w):
    if not active or w.cooldown.bite>0.:return
    w.cancel_route()
    w.b.bite=.419
    w.cooldown.bite=w.recovery.bite
    w.sound("bite",.819,.761)
    var target=anatomy.target(w,self)
    var q=target.at
    var reach=Pose.bite_range(w)
    if target.score>reach*reach:
        var part="foot" if anatomy.has_feet else "flank"
        w.toast("Move closer to the "+part,"target",w.GOLD)
        return
    if w.player.pos.distance_squared_to(q)>.0004:w.player.yaw=Wild.aim(q-w.player.pos)
    var open=stage=="rest"
    var timing=counter>.0
    var guarded=not open and not timing and w.b.riposte<=0.
    var factor=.344 if guarded else 1.543 if open else 1.116
    if timing:
        counter=.0
        factor+=.462
        w.ring(q,w.GOLD,1.74,.38)
    if w.b.riposte>0.:
        w.b.riposte=.0
        factor+=1.072
    w.b.combo+=1
    if w.feeding("shears") and w.b.combo%3==0:factor*=1.561
    if w.fitted("fang") or w.feeding("fangs"):factor+=.266
    var followers=0
    for a in w.party:
        if a.pos.distance_squared_to(q)<16.*16.:
            followers+=1
            a.bite=.417
            a.yaw=Wild.aim(q-a.pos)
    var amount=maxi(1,roundi((w.power+3.62*followers)*factor))
    hp=maxf(.0,hp-amount)
    injured=.426
    var height=clampf(target.height-Wild.floor_at(q),.351,4.79)
    var label="Counter   −" if timing else "Armor   −" if guarded else "−"
    w.float_text(q,label+str(amount),w.GOLD if guarded or timing else w.RED,height+1.137)
    w.pop(q,"dust" if guarded else "hit",7,height)
    w.sound("rock1" if guarded else "chomp",.729,.743,q)
    if open and w.fitted("fang"):w.heal(3.)
    if open:opening_cue(w)
    if hp<=.0:complete(w,"hunt")

func echo(w,gift:bool):
    if not active:return
    var vocal=stage=="rest" and not talked
    if not vocal:
        w.toast("Wait for the returning call after an attack","sing",w.GOLD)
        return
    if w.player.pos.distance_to(body)>28.+w.stats.voice:
        w.toast("Move within 28 m to answer the call","sing",w.GOLD)
        return
    if gift and w.player.fruits<=0:
        w.toast("Find sunfruit or answer with 2","fruit",w.GOLD)
        return
    if gift:
        w.player.fruits-=1
        w.sound("friendly",.614,.89)
        w.pop(w.player.pos,"hearts",7,1.131)
    else:w.free_song()
    w.player.yaw=Wild.aim(body-w.player.pos)
    talked=true
    counter=.0
    notes=mini(CALLS,notes+(2 if gift else 1))
    w.ring(body,w.SAGE,12.47,.921)
    w.sound("bellow",.74,1.271)
    if notes>=CALLS:complete(w,"calm")
    else:
        begin("answer")
        warning="Call returned   ·   %d / %d"%( [notes,CALLS] )
        w.heal(8.+w.stats.voice,true)

func evade(w,what:String):
    evaded=true
    # This opening belongs to this encounter. It cannot be banked for
    # the next duel, and an ordinary counter need not spend a technique.
    counter=remaining+2.18
    if w.instinct("retort") and what=="Dodged" and w.cooldown.dash>.0:w.b.riposte=maxf(w.b.riposte,4.)
    if what=="Blocked":return
    w.float_text(w.player.pos,what,w.SAGE,1.91+w.b.jump)
    w.ring(w.player.pos,w.SAGE,1.98,.361)

func harm(w,amount:float,source:Vector2):
    if w.b.dash>.0 or w.b.immunity>.0 and w.cooldown.dash>w.recovery.dash-.391:
        evade(w,"Dodged")
    elif w.b.jump>.418:
        evade(w,"Cleared")
    elif w.special.block(w,source):
        evade(w,"Blocked")
    elif w.b.immunity<=.0:w.damage(amount,"colossus",source)

func ready(w)->bool:
    return w.cooldown.dash<=.0 and w.player.stamina>=17. and w.b.stun<=.0

# Keep the instruction steady through a leap or dash. Consuming the
# requested move changes its availability on the very next physics step.
func dodge_cue(w,stone:bool)->String:
    if w.b.dash>.0 or w.b.immunity>.0 and w.cooldown.dash>w.recovery.dash-.391:
        return "Dashing"
    if w.b.jumps>0 and (w.b.vy>0. or w.b.jump>.418):return "Airborne"
    if not evasion:
        evasion="Dash now   [3]" if (stone or w.wants_landing()) and ready(w) else "Jump now   [Space]"
    return evasion

func cue(w):
    var radial=w.player.pos.distance_to(threat)
    var urgent_now=false
    if hit:
        warning="Close in for a counterbite   [1]" if counter>.0 else "Listen for the call"
        return
    if stage=="rear" or stage=="slam":
        # Test the leading edge at this player's distance, not when
        # the windup starts. The default leap clears for about 0.56 s.
        var wait=remaining if stage=="rear" else .0
        var eta=wait+maxf(.0,(radial-maxf(WAVE_START,pulse)-WAVE_EDGE)/WAVE_SPEED)
        if radial>WAVE_START+LENGTHS.slam*WAVE_SPEED+WAVE_EDGE:
            warning="Beyond the wave"
        elif eta<=.441:
            urgent_now=true
            warning=dodge_cue(w,false)
        elif stage=="rear":
            var move="Bracing for impact" if anatomy.has_feet else "Rising chest"
            warning=("Fast slam" if low else move)+"   ·   Jump the wave  [Space]"
        else:warning="Watch the wave   ·   Get ready to jump"
    elif stage=="inhale" or stage=="sweep":
        var eta=(remaining if stage=="inhale" else -elapsed)+Pose.STONE_TIME*LENGTHS.sweep
        if radial>=STONE_RADIUS:warning="Clear   ·   Stay outside the ring"
        elif eta<=.48:
            urgent_now=true
            warning=dodge_cue(w,true)
        else:warning=("Fast spit" if low else "Stone spit")+"   ·   Leave the ring"
    if urgent_now and not urgent:
        urgent=true
        if stage!="sweep":w.sound("whoosh",1.473,.601,threat)

func choose(w,first=false):
    var rapid=not first and hp<max_hp*.47
    var fury=clampf((.47-hp/max_hp)/.37,.0,1.) if rapid else .0
    cycle+=1
    evaded=false
    urgent=false
    evasion=""
    counter=.0
    if rapid and not low:
        low=true
        w.sound("roar",.592,1.37)
        w.emit("shake",{"force":.213})
        w.toast("Enraged   ·   Faster attacks","claw",w.GOLD)
    var to_target=w.player.pos-body
    var clear=to_target.dot(Wild.dir(yaw))>=anatomy.spit_range-1.47
    if not first and clear and (cycle%2==0 or to_target.length()>27.):
        begin("inhale",lerpf(1.768,1.391,fury) if rapid else 2.187)
        threat=w.player.pos
        w.sound("growl",.56+fury*.14,1.213)
        w.ring(threat,w.RED,STONE_RADIUS,.813)
    else:
        begin("rear",lerpf(1.712,1.328,fury) if rapid else 2.131)
        threat=anatomy.forecast(w,self)
        for site in anatomy.targets:w.ring(site,w.RED,2.137,remaining)
        w.sound("rumble",.693+fury*.081,.812)
    cue(w)

func coast(w,dt:float,goal:Vector2,move_rate:float,facing_rate:float):
    var delta=goal-body
    if delta.length()>.061:
        var desired=Wild.aim(delta)
        var diff=angle_difference(yaw,desired)
        yaw=wrapf(yaw+clampf(diff,-1.,1.)*(1.-exp(-facing_rate*dt)),-PI,PI)
        var travel=minf(delta.length(),dt*move_rate)*maxf(.0,cos(diff))
        if travel>.0:
            body+=Wild.dir(yaw)*travel
            stride=fposmod(stride+travel*TAU/(1.947*SIZE*anatomy.length_factor),TAU)
            weight=lerpf(weight,clampf(move_rate*.267,.0,1.),1.-exp(-dt*4.31))
            return
    weight=lerpf(weight,.0,1.-exp(-dt*4.31))

func opening(w):
    begin("rest",4.786 if low else 5.567)
    talked=false
    w.sound("call",.48,1.213)
    w.ring(body,w.SAGE,11.8,1.53)
    opening_cue(w)

func opening_cue(w):
    var action="Counter [1]" if counter>.0 else "Bite foot [1]" if anatomy.has_feet else "Bite flank [1]"
    var window=counter if counter>.0 else remaining
    var reply="Answer [2]  %d/%d"%[notes,CALLS]
    if w.player.pos.distance_squared_to(body)>pow(28.+w.stats.voice,2.):
        reply="Move closer to answer"
    elif w.player.fruits>0:reply+="   ·   Fruit [R]"
    warning=reply+"   ·   "+action+"  %.1f s"%window

func impact(w):
    w.emit("epic_impact",{"origin":threat})
    w.sound("stomp2",.68,1.34)
    w.sound("rumble",.751,.78)
    w.emit("shake",{"force":.267})
    var wet=maxf(.0,w.Streams.waterline(threat))>Wild.soil(threat)+.015
    w.pop(threat,"splash" if wet else "dust",13,.49)

func update(w,dt:float):
    cooling=maxf(.0,cooling-dt)
    afterglow=maxf(.0,afterglow-dt)
    if not present:
        if eligible(w) and visible_clue and not found and w.player.pos.distance_to(BANK)<35.:
            if w.scanned>1.:reveal(w,true)
            elif w.battle<=0.:
                noise+=dt
                if noise>8.217:
                    noise=-51.
                    w.sound("rumble",.646,.517)
                    w.toast("Deep tracks by Longwater   ·   Use Sense   [Q]","claw",w.GOLD)
        return
    if w.down:
        withdraw(w)
        return
    var gap=body.distance_to(w.player.pos)
    var dist=w.player.pos.distance_to(FORD)
    if active and (dist>53. or gap>51. or w.at_nest()):
        retreat(w)
        return
    if active:
        w.battle=maxf(w.battle,1.23)
        if gap<15. and w.b.jump<SIZE*.861:
            var away=(w.player.pos-body).normalized()
            if away==Vector2.ZERO:away=-Wild.dir(yaw)
            var safe=anatomy.clearance(self,away)
            if gap<safe:w.player.pos=Wild.resolve(body+away*safe,.45,w.b.y)
        since+=dt
        if since>.817:
            since=.0
            scatter(w)
    clock+=dt
    elapsed+=dt
    remaining=maxf(.0,remaining-dt)
    injured=maxf(.0,injured-dt)
    slow=maxf(.0,slow-dt)
    weight=move_toward(weight,0.,dt*.418)
    counter=maxf(.0,counter-dt)
    match stage:
        "rumble":
            if remaining<=.0:
                active=true
                if not known:
                    known=true
                    w.p.colossus=1
                    w.refresh_goals()
                    w.record("Found the "+TITLE,"claw")
                    w.save()
                begin("emerge")
                w.sound("giant",.646,1.27)
        "emerge":
            coast(w,dt,FORD,4.17,4.21)
            if remaining<=.0:
                begin("bellow")
                w.emit("shake",{"force":.149})
                w.sound("roar",.609,1.338)
        "bellow":
            # Set one forefoot in the river before squaring up to the player.
            var brace=lerpf(.7166,.162,smoothstep(1.9,3.625,elapsed))
            coast(w,dt,body+(w.player.pos-body).rotated(brace),.116,2.311)
            if elapsed>1.461:warning="Read the attack, then answer its call or bite"
            if remaining<=.0:choose(w,true)
        "track":
            var d=body.direction_to(w.player.pos)
            # A long bill can extend past a player who is already
            # in biting range. Approach only as far as the next cast
            # requires, then turn in place. Up close use a forefoot.
            var stop=anatomy.spit_range if cycle%2==1 else 10.7
            var desired=w.player.pos-d*stop
            var approach=minf(4.68,maxf(.0,(gap-stop)*1.956))
            if gap<stop+.08:
                desired=body+d
                approach=.0
            desired=FORD+(desired-FORD).limit_length(17.21)
            coast(w,dt,desired,approach,2.41)
            if remaining<=.0:choose(w)
        "rear":
            cue(w)
            if remaining<=.0:
                begin("slam")
                cue(w)
                impact(w)
        "slam":
            var prior=pulse
            pulse=WAVE_START+elapsed*WAVE_SPEED
            var radius=w.player.pos.distance_to(threat)
            if not hit and prior<=radius+WAVE_EDGE and pulse>=radius-WAVE_EDGE:
                hit=true
                harm(w,39. if low else 31.,threat)
            cue(w)
            if remaining<=.0:opening(w)
        "inhale":
            cue(w)
            if remaining<=.0:
                begin("sweep")
                cue(w)
                w.sound("whoosh",.537,1.44)
        "sweep":
            if not hit and time>=Pose.STONE_TIME:
                hit=true
                w.emit("shake",{"force":.187})
                var wet=maxf(.0,w.Streams.waterline(threat))>Wild.soil(threat)+.015
                w.pop(threat,"splash" if wet else "dust",11,.693)
                if w.player.pos.distance_to(threat)<STONE_RADIUS:harm(w,44. if low else 34.,body)
                else:evade(w,"Dodged")
                w.sound("rock1",.618,1.38,threat)
            cue(w)
            if remaining<=.0:opening(w)
        "rest":
            opening_cue(w)
            if remaining<=.0:begin("track")
        "answer":
            if remaining<=.0:begin("track",2.816)
        "calm","fall":
            if remaining<=.0:
                if stage=="calm":begin("retreat")
                else:withdraw(w)
        "retreat":
            coast(w,dt,LEAVE,5.432,1.662)
            if remaining<=.0 or gap>81.:withdraw(w)

func complete(w,choice:String):
    var first=not settled
    var label="Calmed" if choice=="calm" else "Defeated"
    victory=choice
    active=false
    afterglow=4.47
    w.battle=.0
    w.b.immunity=maxf(w.b.immunity,3.287)
    w.b.happy=1.11
    w.cancel_route()
    w.sound("win")
    w.record(label+" the "+TITLE,"claw")
    if first:
        reward=PAYOUT
        w.gain(PAYOUT)
        for k in ["part_plates","six"]:
            if k in Wild.book.parts and k not in w.player.owned:w.player.owned.append(k)
        w.refresh_stats()
        w.banner("Longwater   ·   "+label,"Six limbs and scutes   ·   +64 DNA","claw")
    else:w.banner("Longwater",label+" the "+TITLE,"claw")
    w.p.colossus=2
    w.refresh_goals()
    begin("calm" if choice=="calm" else "fall")
    w.save()

func retreat(w):
    active=false
    w.battle=.0
    w.toast("The colossus is leaving Longwater","claw",w.GOLD)
    begin("retreat")

func withdraw(w):
    present=false
    active=false
    body=FORD
    begin("sleep")
    cooling=247. if afterglow>0. or settled else 47.
    w.save()

func pack()->Dictionary:
    return {"found":found,"known":known,"victory":victory,"reward":reward,
        "visits":visits,"cooldown":cooling}

func restore(v):
    if not v is Dictionary:return
    found=v.get("found")==true
    known=v.get("known")==true
    visits=int(clampf(float(v.visits),.0,99999.)) if v.get("visits") is float or v.get("visits") is int else 0
    cooling=clampf(float(v.cooldown),.0,247.) if v.get("cooldown") is float or v.get("cooldown") is int else .0
    if v.get("victory") in ["hunt","calm"]:
        victory=v.victory
        known=true
        reward=PAYOUT
    if known:found=true

