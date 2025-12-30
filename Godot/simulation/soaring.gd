extends RefCounted

# Each adult returns to its own perch. The circuit is selected once, using
# the bird's seed and the relief under the entire approach and departure.
# No references to the world or animal are retained across simulation ticks.
const Escort=preload("res://simulation/escort.gd")
const PREPARE=.85
const FOLD=.73
const GRAVITY=17.47
# Half-widths of full-size crowns, before the individual tree scale.
const WIDTH={"arch":6.2,"starTree":6.2,"ribbon":2.1,"mooncap":2.1,
    "rimepine":4.216,"reedfan":3.404,"sough":6.819,"windthorn":5.995}
const INNER_ARC=6.74
var routine:String
var reach:float
var dip:float
var origin:Vector2
var forward:Vector2
var inside:Vector2
var height:float
var radius:float
var lift:float
var period:float
var turn:float
var heading:float
var initial:float
var age:float=-PREPARE
var bank:float
var pitch:float
var beat_rate:float
var trust_until:float
var wing_length=2.76

static func eligible(w,a:Dictionary)->bool:
    if not a.aero or a.role!="wild" or a.ally or a.boss:return false
    if a.mode not in ["idle","walk","graze"] or a.swim or a.asleep:return false
    if a.aggro>0 or a.tame>0 or a.pain>0 or a.sing>0 or a.venom>0 or a.stagger>0 or a.prey!="":return false
    if a.den and (w.broods.gathering(a) or w.broods.patrol.get("den")==a.den):return false
    if a.knock.length_squared()>.001 or a.hp<w.fauna[a.kind].health*.9:return false
    if w.night or w.down or not w.started or w.battle>0 or not w.duet.is_empty():return false
    if not w.trial.is_empty() or not w.ranges.job.is_empty() or not w.route.is_empty():return false
    if not w.destination.is_empty() or a.id in [w.selected.get("id"),w.focus.get("id"),w.near.get("id")]:return false
    var d=a.pos.distance_squared_to(w.player.pos)
    return d>81. and d<1681. and a.pos.distance_squared_to(a.home)<64.

# Reserve the first parent for the brood and at least one adult in each
# group without a den. No more than one member of a group patrols at once.
static func has_company(w,a:Dictionary)->bool:
    var grounded=false
    if a.den:
        var ids=w.ranges.dens[a.den].adults
        if ids[0]==a.id:return false
        for id in ids:
            var peer=w.actors[id]
            if peer.mode=="soar":return false
            if peer.id!=a.id and not peer.ally and peer.mode!="dead" and peer.pos.distance_squared_to(a.home)<196.:grounded=true
    else:
        for peer in w.animals:
            if peer.kind!=a.kind or peer.role!="wild" or peer.den or peer.ally or peer.id==a.id:continue
            if peer.home.distance_squared_to(a.home)>400.:continue
            if peer.mode=="soar":return false
            if peer.mode!="dead":grounded=true
    return grounded

# Called before distance culling. Airborne animals finish their circuit
# even if the player moves away, and don't take part in ground avoidance.
static func step(w,a:Dictionary,dt:float)->bool:
    if a.has("flight"):
        var flight=a.flight
        if flight is Escort:return flight.advance(w,a,dt)
        # Feeding a brood or bonding with a flockmate calms the entire
        # family. Apply that greeting at the perch, never midair.
        if a.mode=="idle" and a.tame>0 and not a.ally:
            flight.trust_until=w.clock+a.tame
            a.mode="soar"
            a.tame=.0
            a.sing=.0
        if a.mode!="soar" or a.ally or a.role!="wild" or a.tame>0:
            flight.finish(w,a,true)
            return false
        return flight.advance(w,a,dt)
    if a.ally:return Escort.takeoff(w,a,w.party.find(a),dt)
    if w.clock<a.get("next_flight",.0) or not eligible(w,a):return false
    if not a.has("next_flight"):
        a.next_flight=w.clock+.61+4.188*a.seed
        return false
    a.next_flight=w.clock+3.1+1.59*a.seed
    if not has_company(w,a):return false
    var plan=new()
    if not plan.prepare(a,w.day):return false
    a.flight=plan
    a.mode="soar"
    a.turn=.0
    a.stuck=.0
    a.pace=.0
    return plan.advance(w,a,dt)

func prepare(a:Dictionary,hour:float=.438)->bool:
    origin=a.pos
    initial=a.yaw
    height=Wild.floor_at(origin)
    routine="play" if hour<.376 else "stoop" if hour>.621 else "patrol"
    reach=1.126 if routine=="patrol" else 1.018 if routine=="play" else 1.207
    dip=.492 if routine=="stoop" else .181 if routine=="play" else .0
    lift=5.94+1.72*a.seed
    beat_rate=TAU*(1.763-.219*a.seed)
    var span=8.26+2.37*a.seed
    if a.get("aero"):
        var tempo=clampf(a.aero.tempo/sqrt(maxf(.48,a.size)),.709,1.417)
        beat_rate*=tempo
        lift*=clampf(1./a.aero.sink,.891,1.153)
        wing_length=maxf(2.26,a.aero.reach)
        span+=minf(3.46,.638*maxf(.0,wing_length*a.size-2.76))
    var crowns=canopy()
    # Tighten the circuit in sheltered roosts, slowing a little as the
    # turn gets tighter. Refuse to launch if neither approach is clear.
    for arc in [span,INNER_ARC,5.816]:
        radius=arc
        var speed=(6.22+.48*a.seed)*sqrt(radius/span)
        if routine=="play":speed*=1.056
        period=maxf(7.14,TAU*radius/speed)
        for offset in [.0,.738,-.738,1.475,-1.475,2.27,-2.27,PI]:
            heading=initial+offset
            forward=Wild.dir(heading)
            for sign_turn in [1.,-1.]:
                turn=sign_turn*(-1. if a.seed<.5 else 1.)
                inside=Wild.dir(heading+turn*PI*.5)
                if path_clear(a.size,crowns):return true
    return false

# The integral of a smooth speed profile. A push-off and a braking flare
# bracket the faster, banked arc over the far side of the valley.
func angle(u:float)->float:
    var seconds=u*period
    var first=clampf(1.-seconds/.379,0.,1.)
    var last=clampf(1.-(period-seconds)/.448,0.,1.)
    var t=TAU*(u*(1.-first*first)+(1.-u)*last*last)
    return t-.53*sin(t)-.055*sin(2.*t)

func point(theta:float)->Vector2:
    return origin+radius*(forward*(reach*sin(theta))+inside*(1.-cos(theta)))

func height_at(t:float)->float:
    # Hermite climb from a leg-assisted jump. The gentler approach ends
    # with a finite downward velocity, taken up by the bent hocks.
    var q=clampf(t/2.61,.0,1.)
    var up=q*(1.59+q*(-.18-.41*q))
    q=clampf((period-t)/3.31,.0,1.)
    var down=q*(.337+q*(2.326-1.663*q))
    var thermal=.371*sin(.981*t+.42)*smoothstep(1.61,2.91,t)*smoothstep(1.3,3.,period-t)
    # An early patrol chases rising air in short undulations. Towards
    # dusk a longer stoop folds the wrists and brings the bird close
    # to the grass before a few powerful recovery strokes.
    var envelope=up*down
    var undulation=.0
    if routine=="play":undulation=.432*sin(1.64*t+.19)*envelope
    return height+envelope*lift*(1.-dip*stoop(t))+thermal+undulation

func stoop(t:float)->float:
    if dip==0.:return .0
    var u=t/period
    return smoothstep(.285,.518,u)*(1.-smoothstep(.518,.729,u))

# Even trees without ground collision have a crown. Only keep the high
# obstructions within reach of this circuit for the launch checks.
func canopy()->PackedVector4Array:
    var near=PackedVector4Array()
    var lower=Vector2i(((origin-Vector2.ONE*38.)/Wild.TREE_CELL).floor())
    var upper=Vector2i(((origin+Vector2.ONE*38.)/Wild.TREE_CELL).floor())
    for x in range(lower.x,upper.x+1):
        for y in range(lower.y,upper.y+1):
            for plant in Wild.tree_cells.get(Vector2i(x,y),[]):
                if plant.kind in ["crags","spire","bottle"]:continue
                if origin.distance_squared_to(Wild.at(plant))>1444.:continue
                var wide=WIDTH.get(plant.kind,3.56)*plant.scale
                var top=plant.y+plant.height
                near.append(Vector4(plant.x,plant.z,top,wide))
    return near

func path_clear(scale:float,crowns:PackedVector4Array)->bool:
    # Test both ends first, including space to open the wings. Obstacles
    # use their canopy heights, so low rocks can be flown over.
    for i in 34:
        var u=((i>>1)+1.)/35. if i%2==0 else 1.-((i>>1)+1.)/35.
        var t=u*period
        var theta=angle(u)
        var p=point(theta)
        var y=height_at(t)
        var spread=smoothstep(.0,1.28,minf(t,period-t))
        if y<Wild.floor_at(p)+spread*1.48:return false
        if Wild.resolve(p,scale*1.82,y+.51*scale).distance_squared_to(p)>.0001:return false
        for tree in crowns:
            if y+.37*scale>tree.z:continue
            var depth=tree.z-y
            var crown=.274+.726*smoothstep(.42,1.73,depth)*(1.-smoothstep(3.26,5.88,depth))
            var space=tree.w*crown+scale*(.427+wing_length*.331*spread)
            if p.distance_squared_to(Vector2(tree.x,tree.y))<space*space:return false
        var wing=(inside*(reach*cos(theta))-forward*sin(theta)).normalized()*(wing_length*scale)
        if maxf(Wild.floor_at(p-wing),Wild.floor_at(p+wing))>y+scale*(1.04-.72*spread):return false
    return true

func advance(w,a:Dictionary,dt:float)->bool:
    var before=age
    age+=dt
    if (before<0. and age>=0.) or (before<period and age>=period):
        if origin.distance_squared_to(w.player.pos)<441.:
            var departing=age<period
            w.sound("flap",.81 if departing else .693,.48 if departing else .294,origin)
            if not Wild.settings.reduce_motion:w.pop(origin,"dust",5 if departing else 3,.13)
    if age>=period+FOLD:
        finish(w,a,false)
        return false
    var t=clampf(age,.0,period)
    var u=t/period
    var theta=angle(u)
    var along=reach*cos(theta)
    var across=sin(theta)
    var tangent=forward*along+inside*across
    # A coordinated turn banks into the horizontal acceleration v*d(yaw)/dt.
    var omega=(angle(minf(1.,u+.015/period))-angle(maxf(.0,u-.015/period)))/.03
    var speed=radius*omega*tangent.length()
    var vy=(height_at(t+.025)-height_at(t-.025))/.05
    var air=smoothstep(.0,.53,minf(t,period-t))
    var flare=smoothstep(.0,.53,period-t)*(1.-smoothstep(.56,1.63,period-t))
    bank=-turn*atan(omega*omega*reach*radius/(tangent.length()*GRAVITY))*air
    pitch=(.143-.487*atan2(vy,speed))*air-.614*flare
    a.pos=point(theta) if age>0. and age<period else origin
    if age<0.:
        var yaw=lerp_angle(initial,heading,smoothstep(-PREPARE,-.168,age))
        var step_size=absf(angle_difference(a.yaw,yaw))
        a.stride=fposmod(a.stride+step_size*3.62,TAU)
        a.weight=maxf(a.weight,minf(.49,step_size/maxf(.001,dt)*.184))
        a.yaw=yaw
    else:a.yaw=Wild.aim(tangent)
    a.ground=Wild.floor_at(a.pos)
    a.y=maxf(a.ground,height_at(t))
    a.weight=move_toward(a.weight,0.,dt*3.4)
    a.run=move_toward(a.run,.0,dt*3.4)
    a.grazing=move_toward(a.grazing,.0,dt*3.1)
    a.view=turn*(.186+.112*sin(.84*t)*air)*(1.-.632*stoop(t))*air
    a.wet=maxf(.0,a.wet-dt*.171)
    return true

func finish(w,a:Dictionary,interrupted:bool):
    a.erase("flight")
    if not interrupted:a.pos=origin
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.view=.0
    if a.mode=="soar":
        a.mode="idle"
        a.timer=2.3
    if not interrupted and trust_until>w.clock:
        a.tame=trust_until-w.clock
        a.sing=.74
    a.next_flight=w.clock+12.8+8.61*a.seed

# The normal pose supplies breathing, blinks and the folded pose. Open
# both shoulder and feather fan around their common attachment, then
# trail the fan behind the power stroke. Keep the head near the horizon.
func animate(b,time:float,remainder:float):
    var t=age+remainder
    var left=period-t
    var open=smoothstep(-.56,-.033,t)*smoothstep(-FOLD,-.042,left)
    var air=smoothstep(.0,.32,minf(t,left))
    var tuck=smoothstep(.041,.62,t)*smoothstep(.321,1.133,left)
    var dive=stoop(t)
    var pull=smoothstep(.502,.568,t/period)*(1.-smoothstep(.609,.746,t/period))
    if routine=="patrol":pull=0.
    var power=maxf(1.-smoothstep(1.44,2.947,t),1.-smoothstep(.743,1.74,left))
    power=maxf(power,pull*(.781 if routine=="stoop" else .559))
    var beat=beat_rate*t+.298
    # The loaded downstroke is quicker than the recovery. Small wrist
    # delays carry the motion into the primary fan.
    var stroke=cos(beat+.168*(1.-cos(beat)))
    var flare=1.-smoothstep(.0,1.069,left)
    b.ground_enabled=true
    b.air=air
    b.glide=false
    b.lean=lerpf(b.lean,.241,air)
    b.nod+=.164*air+.215*dive
    b.aim_offset+=Vector2(.107*turn,.161+.121*dive)*air
    # Share articulated feet, hands and fitted legs with the player and
    # the workshop. Keep the patrol's own opening and approach timing.
    b.spread=open*(1.-.107*dive)
    b.wing_beat=power
    b.animation_phase=beat+PI*.5+.168*(1.-cos(beat))
    b.animate(time,tuck)
    var compression=.136*sin(PI*clampf((t+.422)/.422,0.,1.))+.129*sin(PI*clampf(-left/.335,.0,1.))
    if compression>.001:
        b.surface_y-=compression*b.scale.y
        for j in b.r.legs.size():
            if not b.r.legs[j].off and not b.r.legs[j].hand:b.step(j)
        b.surface_y+=compression*b.scale.y
    var lift=.137+.041*sin(t*2.43)+.652*power*stroke+.194*flare
    lift=maxf(lift,lerpf(.093,-.562,smoothstep(.1,.563,minf(t,left))))
    for j in 2:
        var flap=.037*sin(time*2.241)+.046*b.walking*sin(b.phase)
        var inner=bank*(-1. if j==0 else 1.)
        var flex=.046*inner+.027*sin(2.91*time+1.23*j)*air
        var sweep=.028+.124*power*(1.-sin(beat))-.164*flare+.193*dive
        var twist=.059+.156*power*sin(beat)+.276*flare-.144*dive-.069*inner
        var fan=lift-.077+.182*power*sin(beat-.34)+.051*inner
        if b.g.form.back=="wings":
            Wild.Wings.pose(b,j,open*(1.-.107*dive),lift+flex,fan+1.54*flex,sweep,twist,flap)
    var level=Basis(Vector3.BACK,-bank*.83)
    var head=b.pose[1]*b.r.head
    var gaze=Transform3D(level,head-level*head)
    for i in Wild.HEAD_JOINTS:b.pose[i]=gaze*b.pose[i]
    var rudder=Basis.from_euler(Vector3(-.083*air*flare,-.297*bank,-.244*bank))
    var tail=b.pose[0]*b.r.tail[0]
    var steer=Transform3D(rudder,tail-rudder*tail)
    for i in [24,25,28]:b.pose[i]=steer*b.pose[i]
    # A hand-placed wing on a redesigned wild species follows the same
    # loaded beat, including one attached to another moving organ.
    for slot in b.r.living:b.attachment(slot,time)
    b.wing_beat=.0
    b.animation_phase=.0
    b.apply_pose()
    var lean=Basis.from_euler(Vector3(pitch-.031*power*air*sin(beat),0.,bank))
    var shift=-compression-.043*power*air*stroke
    b.transform*=Transform3D(lean,b.r.core-lean*b.r.core+Vector3.UP*shift)

# Juveniles test their wings while chasing siblings. The ground hunter
# loads its shoulders before a charge and flares while running out of it.
# These cues leave foot placement and the combat clock with the normal AI.
static func landed(b,a:Dictionary,hour:float,time:float):
    var juvenile=a.role=="young" and a.mode=="play"
    var poised=a.mode=="windup" and a.kind=="redwind"
    var rush=a.mode=="lunge" and a.kind=="redwind"
    var braking=a.kind=="redwind" and a.mode=="rest" and a.timer>.43 and a.stagger<=.0
    if juvenile:
        var flutter=smoothstep(-.62,.039,cos(5.63*time))
        b.glide=flutter>.191
        b.nod+=.133*flutter
        b.aim_offset.y+=.187*flutter
        b.wing_beat=.732*flutter
        b.animation_phase=time*17.11
    elif poised or rush or braking:
        var windup=1.-clampf(a.tell_left/maxf(.01,a.tell_total),.0,1.) if poised else 1.
        var thrust=1.-clampf(a.timer/.378,.0,1.) if rush else .0
        var recover=smoothstep(.43,.791,a.timer) if braking else 1.
        b.glide=windup>.356 and recover>.53
        b.glance*=.397
        b.lean+=.22*windup*recover
        b.wing_beat=(.741 if rush else .52)*recover
        b.animation_phase=.411+.917*windup+4.195*thrust if not braking else 1.758*recover
    elif not a.ally and a.mode in ["walk","watch","migrating","idle"]:
        var vigilance=smoothstep(.076,.18,absf(hour-.5))
        var poised_head=clampf(sin(time*1.537)*3.,-1.,1.)
        b.glance+=.164*poised_head*vigilance
        b.nod+=.11*vigilance*absf(poised_head)
    b.animate(time)
    b.wing_beat=.0
    b.animation_phase=.0
