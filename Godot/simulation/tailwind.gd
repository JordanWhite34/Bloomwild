extends RefCounted

# Each rise sweeps a column of seeds above the forest. Sample its centre
# at the precise crossing time, including a step spanning a narrow current.
# Course points describe an air mass. The player is free to leave it.
const Flight=preload("res://simulation/escort.gd")
const RISES=[Vector2(-7.,-650.),Vector2(-43.,-572.),Vector2(-16.,-492.),
    Vector2(19.,-416.),Vector2(56.,-339.),Vector2(31.,-259.),
    Vector2(-18.,-184.),Vector2(-46.,-116.),Vector2(-19.,-61.)]
const WIDTH=9.6
const PRICE=36
const PASS_MARK=6
const FLOOR=[Vector2(-717.,84.),Vector2(-627.,84.),Vector2(-579.,70.),
    Vector2(-498.,67.),Vector2(-315.,43.),Vector2(-190.,49.),Vector2(-113.,45.),
    Vector2(-59.,34.),Vector2(-35.,21.),Vector2(-19.,12.),Vector2(-7.,6.)]
const START_Z=-712.
var active=false
var age=.0
var index=0
var caught=0
var streak=0
var surge=.0
var stroke=.0
var brake=.0
var velocity=Vector2.ZERO
var pitch=.0
var bank=.0
var steering=.0
var lift=.0
var crosswind=.0
var previous_height=.0
var happy=.0
var miss=.0
var incoming=false
var cool=.0
var from_air=.0
var phase=.0
var hero=Flight.new()
var hits=0

func available(w):
    return w.p.stage>=5 and "star" in w.p.blooms and not active and not w.down and not w.trial and not w.duet and w.battle<=0. and not w.ranges.job and not w.epic.music

func at_launch(w)->bool:
    return available(w) and w.player.pos.distance_squared_to(w.sites.star.pos)<4.87*4.87

func begin(w)->bool:
    if not at_launch(w) or not w.has_wings():return false
    w.started=true
    w.settle(w.sites.star.pos+Vector2(.0,1.36))
    w.cancel_route()
    w.orders.reset()
    w.ranges.offer={}
    w.selected={}
    w.focus={}
    w.near={}
    w.encounter_time=.0
    for key in ["rest","stun","exhausted","bite","sing","breathe","gust","poise","eat","hurt"]:w.b[key]=.0
    w.b.sprint=false
    w.b.glide=true
    w.b.jump=.12
    w.b.vy=13.3
    w.b.y=w.b.ground+w.b.jump
    w.b.safe=2.
    w.b.jumps=1
    w.player.yaw=.0
    w.player.stamina=100.
    w.camera_pitch=.116
    w.camera_yaw=PI
    w.camera_zoom=1.
    w.last_near=1.
    for i in w.party.size():w.orders.regroup(w,w.party[i],i)
    active=true
    incoming=false
    age=.0
    index=0
    caught=0
    hits=0
    streak=0
    surge=.0
    stroke=.0
    brake=.0
    happy=.0
    miss=.0
    cool=.0
    bank=.0
    pitch=.0
    crosswind=.0
    phase=.0
    steering=.0
    velocity=Vector2(0.,.31)
    from_air=w.p.distance
    w.b.glide_start=from_air
    previous_height=w.b.y
    hero=Flight.new()
    w.pop(w.player.pos,"dust",17,.36)
    w.ring(w.player.pos,w.ICE,2.14,.72)
    w.sound("flap",.926,.877)
    w.emit("recenter")
    w.record("Launched from Starfall","feather")
    w.save()
    return true

func flap(w):
    if not active or incoming or age<1.4 or cool>.0:return
    if w.player.stamina<18.:return
    w.player.stamina-=18.
    cool=1.34
    stroke=1.27
    w.sound("flap",.97,.69)

func end(w,manual=true):
    if not active:return
    active=false
    var height=w.b.jump
    w.b.glide=height>.0
    w.b.vy=minf(w.b.vy,-.52) if height>.0 else .0
    w.b.speed=minf(w.movement*1.45,velocity.length())
    w.b.safe=2.12
    w.b.jumps=int(height>.0)
    w.b.lean=.0
    w.near={}
    w.cancel_route()
    w.clear_input()
    w.last_near=.0
    if manual:
        w.toast("Hold Jump to keep gliding","feather")
    else:
        var old=w.p.windBest
        w.p.windBest=maxi(old,caught)
        var first=old<PASS_MARK and caught>=PASS_MARK
        var message="%d / %d currents"%[caught,RISES.size()]
        if first:
            w.gain(PRICE,w.player.pos,false)
            message+="   ·   +%d DNA"%PRICE
        elif old>0 and caught>old:message+="   ·   New best"
        w.banner("Homeward flight",message,"feather")
        w.record("Flew home   ·   %d of %d currents"%[caught,RISES.size()],"feather")
        w.sound("win" if first else "flap",.88,.58)
        w.refresh_goals()
    w.save()

static func curve(rows:Array,z:float)->float:
    for i in range(1,rows.size()):
        if z>rows[i].x:continue
        return lerpf(rows[i-1].y,rows[i].y,smoothstep(rows[i-1].x,rows[i].x,z))
    return rows.back().y

static func current(n:int,time:float)->Vector2:
    var loc=RISES[n]
    loc.x+=2.12*sin(1.61*n+time*.41)+.726*sin(time*.882+.38*n)
    return loc

func marker(w)->Dictionary:
    var home=w.nest.pos
    if index<RISES.size():home=current(index,age)
    return {"title":"Home" if incoming else "Rising air","icon":"wind","color":w.ICE,"pos":home}

func cross(w,a:Vector2,b:Vector2,dt:float):
    if index>=RISES.size() or b.y<RISES[index].y:return
    var fraction=clampf((RISES[index].y-a.y)/maxf(.0001,b.y-a.y),.0,1.)
    var where=a.lerp(b,fraction)
    var there=current(index,age-dt+dt*fraction)
    var spread=WIDTH+(3.2 if Wild.settings.difficulty=="Story" else .0)
    if absf(where.x-there.x)<=spread:
        caught+=1
        hits|=(1<<index)
        streak+=1
        happy=1.54
        surge=2.181
        w.player.stamina=minf(100.,w.player.stamina+19.)
        w.sound("thermal",1.,.83)
    else:
        miss=.814
        streak=0
    index+=1
    if index==RISES.size():
        incoming=true
        w.sound("homewind",1.,.76)

func advance(w,dt:float):
    if not active:return
    var p=w.player.pos
    var b=w.b
    age+=dt
    var axis=w.auto_walk
    var calm=Wild.settings.reduce_motion
    var sail=clampf(1./maxf(.76,w.glide_sink),.78,1.22)
    var wind=(1.22*sin(.72*age+.6)+.64*sin(.36*age-1.4))
    var push=1.-smoothstep(-84.,-62.,p.y)
    var flying=smoothstep(.38,2.92,age)
    var brake_target=clampf(-axis.y,.0,1.)
    brake=lerpf(brake,brake_target,1.-exp(-5.2*dt))
    var dash=clampf(axis.y,.0,1.)
    var max_speed=10.62+2.12*sail
    var speed=9.41+.76*sail+2.84*dash-3.31*brake+2.68*minf(1.,surge)+2.23*minf(1.,stroke)
    var target=speed*clampf(flying+.05,.05,1.0)
    var thermal=0.
    var lateral=0.
    crosswind=wind*flying*push
    if index<RISES.size():
        var mark=current(index,age)
        var gap=mark-p
        var width=WIDTH+(2.5 if Wild.settings.difficulty=="Story" else .0)
        thermal=exp(-gap.x*gap.x/(width*width))*(1.-smoothstep(2.,18.,absf(gap.y)))
        var pull=1. if Wild.settings.difficulty=="Story" else .25
        if absf(axis.x)<.284 and absf(gap.x)<32. and gap.y<36.:
            lateral=clampf(gap.x*.273,-3.,3.)*pull
    var tired=clampf(sail,.88,1.16)
    var side=axis.x*max_speed*.71*tired+crosswind+lateral
    # The summit's eastern crown towers above the moving air. The lee
    # below it presses a drifting player back toward the valley.
    var lee=1.-smoothstep(-565.,-534.,p.y)
    var west=1.-smoothstep(-108.,-69.,p.y)
    var limit=lerpf(55.,72.,west)
    if p.x>.0:limit-=32.*lee
    if absf(p.x)>limit-20.:
        side=lerpf(side,-signf(p.x)*7.1,smoothstep(limit-20.,limit+2.,absf(p.x)))
    if incoming:
        var slot=clampf((w.nest.pos.x-p.x)*.636,-13.,13.)
        side=slot
        target=clampf((4.+p.y*-1.)*.558,3.,minf(10.,.76*absf(p.y)+1.12))
        if absf(w.nest.pos.x-p.x)>20.:target=minf(target,5.3)
    side*=smoothstep(1.68,3.781,age)
    var previous=velocity
    velocity.x=lerpf(velocity.x,side,1.-exp(-dt*3.923))
    velocity.y=lerpf(velocity.y,target,1.-exp(-dt*2.97))
    var delta=velocity*dt
    if incoming:delta.y=minf(delta.y,w.nest.pos.y-2.13-p.y)
    var next=p+delta
    var turn=(velocity.x-previous.x)/maxf(.00001,dt)
    var facing=Wild.aim(velocity)
    w.player.yaw=lerp_angle(w.player.yaw,facing,1.-exp(-dt*4.51))
    steering=lerpf(steering,clampf(turn*.23,-1.71,1.71),1.-exp(-dt*3.7))
    var rolling=clampf(-.048*turn-.029*velocity.x,-.745,.745)
    bank=lerpf(bank,rolling*(.52 if calm else 1.),1.-exp(-dt*4.36))
    w.player.pos=next
    w.p.distance+=delta.length()
    b.ground=Wild.floor_at(next)
    b.swim=false
    b.safe=2.09
    b.jumps=1
    b.glide=true
    b.speed=velocity.length()
    b.moving=lerpf(b.moving,.093,1.-exp(-7.7*dt))
    b.run=.0
    # Ride the ridge then float over the valley. The vertical inertia is
    # separate from steering and camera pitch. A missed lift costs height.
    var altitude=curve(FLOOR,next.y)
    var vertical=altitude+4.68*clampf(surge*.633,.0,1.)+3.76*thermal+stroke*3.72
    vertical+=(sin(age*.73)*.76+sin(age*2.067)*.18)*push
    var distance_home=next.distance_to(w.nest.pos)
    if incoming:
        var clear=maxf(.0,absf(next.x-w.nest.pos.x)-4.1)
        var near=maxf(.0,distance_home-3.21)
        vertical=lerpf(b.ground,altitude,smoothstep(.0,18.41,near))
        vertical=maxf(vertical,b.ground+smoothstep(.0,18.,clear)*19.3)
    var error=vertical-previous_height
    var desired=clampf(error*1.685,-11.13,13.86)
    b.vy=lerpf(b.vy,desired,1.-exp(-dt*5.16))
    b.y=maxf(b.ground+.062,previous_height+b.vy*dt)
    b.jump=b.y-b.ground
    b.air=lerpf(b.air,1.,1.-exp(-dt*11.9))
    previous_height=b.y
    pitch=lerpf(pitch,clampf(-b.vy*.051,-.491,.324),1.-exp(-dt*4.71))
    lift=clampf(.166+maxf(.0,b.vy)*.066+stroke*.43,.0,1.)
    phase=fposmod(phase+TAU*(1.16+.56*lift)*dt,TAU)
    if incoming:b.air=clampf(b.jump*1.32,.0,1.)
    w.p.glided+=delta.length()
    # Keep unassisted soaring records separate from this tailwind.
    b.glide_start=w.p.distance
    cross(w,p,next,dt)
    cool=maxf(0.,cool-dt)
    stroke=maxf(.0,stroke-dt)
    surge=maxf(.0,surge-dt)
    happy=maxf(.0,happy-dt)
    miss=maxf(.0,miss-dt)
    w.player.stamina=minf(100.,w.player.stamina+dt*4.61)
    if incoming and distance_home<2.76 and b.jump<.092:
        b.y=b.ground
        b.jump=.0
        b.jumps=0
        b.vy=.0
        b.air=.0
        b.glide=false
        b.speed=.0
        w.b.happy=1.67
        w.pop(next,"dust",14,.43)
        w.ring(next,w.SAGE,1.62,.624)
        end(w,false)

func pose(actor,time:float):
    hero.clearance=actor.air*1.09
    hero.bank=bank
    hero.pitch=pitch
    hero.phase=phase
    hero.power=lift
    hero.turn=steering
    hero.ending=incoming and hero.clearance<.14
    hero.animate(actor,time,.0)

# Store only the small set of flight controls necessary to resume. Rebuild
# motion and all visuals from the current map, never a cached scene.
func save_state(w)->Dictionary:
    if not active:return {}
    var kin={}
    for a in w.party:
        if a.get("flight") is Flight:kin[a.id]=a.flight.snapshot(a)
    return {"at":[w.player.pos.x,w.player.pos.y,w.b.y],"v":[velocity.x,velocity.y,w.b.vy],
        "clock":age,"index":index,"hits":hits,"caught":caught,"distance":w.p.distance-from_air,"phase":phase,
        "surge":surge,"brake":brake,"stroke":stroke,"cool":cool,"bank":bank,"pitch":pitch,"lift":lift,
        "turn":steering,"happy":happy,"miss":miss,"air":w.b.air,"kin":kin}

func resume(w,data):
    if not data is Dictionary or not available(w) or not w.has_wings():return
    for key in ["at","v"]:
        var a=data.get(key)
        if not a is Array or a.size()!=3 or not a.all(func(n):return (n is int or n is float) and is_finite(n)):return
    for key in ["clock","index","hits","caught","distance","phase"]:
        var n=data.get(key)
        if not (n is float or n is int) or not is_finite(n):return
    var pt=Vector2(data.at[0],data.at[1])
    if absf(pt.x)>104. or pt.y<START_Z or pt.y>3.4 or pt.distance_to(w.player.pos)>12.:return
    var passed=RISES.filter(func(i):return pt.y>=i.y).size()
    if data.index!=passed or data.caught!=int(data.caught) or data.caught<0 or data.caught>passed:return
    if data.hits<0 or data.hits>=(1<<passed) or data.hits!=floorf(data.hits):return
    var taken=0
    for i in passed:
        if int(data.hits)&(1<<i):taken+=1
    if taken!=int(data.caught):return
    if data.clock<0. or data.clock>330. or data.distance<.0 or data.distance>2600. or data.distance>w.p.distance+.5:return
    var ground=Wild.floor_at(pt)
    if data.at[2]<ground-.04 or data.at[2]>119.:return
    velocity=Vector2(data.v[0],data.v[1]).limit_length(25.)
    w.b.vy=clampf(data.v[2],-15.,15.)
    active=true
    index=passed
    age=data.clock
    hits=int(data.hits)
    caught=int(data.caught)
    incoming=index==RISES.size()
    from_air=w.p.distance-data.distance
    phase=wrapf(data.phase,.0,TAU)
    previous_height=data.at[2]
    w.player.pos=pt
    w.b.ground=ground
    w.b.jump=maxf(.06,previous_height-ground)
    w.b.y=ground+w.b.jump
    w.b.speed=velocity.length()
    w.b.glide_start=w.p.distance
    w.b.jumps=1
    w.b.glide=true
    w.b.air=w.Design.number(data.get("air"),.0,1.,1.)
    w.b.safe=2.
    surge=w.Design.number(data.get("surge"),.0,2.181,.0)
    brake=w.Design.number(data.get("brake"),.0,1.,.0)
    cool=w.Design.number(data.get("cool"),.0,1.34,.0)
    stroke=w.Design.number(data.get("stroke"),.0,1.27,.0)
    cool=maxf(cool,stroke)
    steering=w.Design.number(data.get("turn"),-1.71,1.71,.0)
    bank=w.Design.number(data.get("bank"),-.745,.745,.0)
    pitch=w.Design.number(data.get("pitch"),-.491,.324,.0)
    lift=w.Design.number(data.get("lift"),.0,1.,.0)
    happy=w.Design.number(data.get("happy"),.0,1.54,.0)
    miss=w.Design.number(data.get("miss"),.0,.814,.0)
    streak=0
    for k in passed:
        if not (hits&(1<<(passed-k-1))):break
        streak+=1
    var kin=data.get("kin")
    if kin is Dictionary:
        for k in w.party.size():
            var a=w.party[k]
            if a.id in kin:Flight.restore(w,a,k,kin[a.id])
    w.near={}
    w.focus={}
    w.selected={}
    w.started=true

