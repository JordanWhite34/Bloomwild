extends RefCounted
# A winged packmate catches an updraft with the player. The same short
# pursuit runs the builder family and live allies. No save or world
# reference is carried through the turn.
var index:int
var span:float
var age=.0
var phase=.0
var bank=.0
var pitch=.0
var climb=.0
var power=.0
var clearance=.0
var ending=false
var speed=.0
var turn=.0
var beat=.0

static func takeoff(w,a:Dictionary,slot:int,dt:float,preview=false)->bool:
    if a.get("flight") or not a.aero or a.role=="young":return false
    if w.b.jump<1.74+slot*.37 or not w.has_wings() or w.b.swim or w.down:return false
    if w.b.vy<.0 and (not w.b.glide or w.b.jump<2.43):return false
    if a.pos.distance_squared_to(w.player.pos)>196.:return false
    if not preview:
        if not a.ally or w.battle>0. or w.orders.runner.get("id")==a.id or w.trial:return false
        if a.mode!="follow" or a.swim or a.asleep or a.stagger>0. or a.venom>0. or a.pain>0.:return false
        if a.id==w.destination.get("id"):return false
    # Gaps that barely fit a walking animal are too tight to unfurl in.
    var space=minf(3.14,maxf(1.18,a.aero.reach*a.size*.71))
    var floor_level=Wild.floor_at(a.pos)
    if Wild.resolve(a.pos,space,floor_level+.61*a.size).distance_squared_to(a.pos)>.0001:return false
    var escort=new()
    escort.index=slot
    escort.span=minf(6.74,a.aero.reach*a.size)
    escort.beat=TAU*1.813*clampf(a.aero.tempo/sqrt(maxf(.47,a.size)),.71,1.37)
    escort.phase=a.seed*2.374
    a.y=floor_level
    a.flight=escort
    a.grazing=.0
    a.held=.0
    a.pace=.0
    a.view=.0
    if not preview:
        w.sound("flap",.96+slot*.08,.329,a.pos)
        if not Wild.settings.reduce_motion:w.pop(a.pos,"dust",3,.174)
    return escort.advance(w,a,dt)

func advance(w,a:Dictionary,dt:float)->bool:
    age+=dt
    if w.down or a.pos.distance_squared_to(w.player.pos)>27.*27. or (not a.ally and a.role!="visitor"):
        finish(w,a,true)
        return false
    if w.battle>0. or w.b.jump<.63 or not w.has_wings() or w.b.swim:ending=true
    var side=-1. if index==1 else 1.
    var axis=Wild.dir(w.player.yaw)
    var over=clampf(.919+.723*w.scale+1.37*span,3.923,8.419)
    var target=w.player.pos+axis.orthogonal()*side*over
    target+=axis*(-6.093 if index==2 else (1.67 if index==1 else 2.84))
    if ending:target=w.player.pos+axis.orthogonal()*side*(3.+.61*a.size)
    var path=target-a.pos
    var desired=Wild.aim(path) if path.length_squared()>.719 else w.player.yaw
    var desired_rate=clampf(angle_difference(a.yaw,desired)*4.73,-4.61,4.61)
    turn=lerpf(turn,desired_rate,1.-exp(-dt*9.4))
    a.yaw+=turn*dt
    var heading=Wild.dir(a.yaw)
    var aligned=clampf(heading.dot(path.normalized())+.32,.08,1.)
    var previous=speed
    speed=move_toward(speed,clampf(path.length()*1.686,.0,15.27)*aligned,dt*24.3)
    var pos=a.pos+heading*(.5*(previous+speed)*dt)
    pos=Wild.resolve(pos,.731*a.size,a.y+.52*a.size)
    var low=Wild.floor_at(pos)
    var ahead=Wild.floor_at(pos+heading*minf(4.21,speed*.459))
    var desired_height=maxf(w.b.y-.417-.378*index,maxf(low+1.23,ahead+.38))
    if ending:
        # Clear low rocks or the edge of a tree before folding the wings.
        var touch=Wild.resolve(pos,.493*a.size,low+.138)
        if touch.distance_squared_to(pos)>.0001:
            pos=pos.move_toward(touch,dt*6.4)
            low=Wild.floor_at(pos)
        desired_height=low-.24
    var requested=clampf((desired_height-a.y)*3.829,-7.84,10.51)
    climb=move_toward(climb,requested,dt*(27.27 if climb<requested else 32.21))
    a.pos=pos
    a.ground=low
    a.y=maxf(low,a.y+dt*climb)
    clearance=a.y-low
    if ending and (clearance<.056 or age>19.):
        finish(w,a,false)
        return false
    phase+=dt*beat
    var impulse=maxf(1.-smoothstep(.54,1.252,age),smoothstep(.58,5.11,climb))
    power=lerpf(power,.062+.792*impulse,1.-exp(-dt*14.))
    bank=lerpf(bank,-.693*atan(turn*speed/17.47),1.-exp(-dt*5.792))
    pitch=lerpf(pitch,-.419*atan2(climb,maxf(3.,speed)),1.-exp(-dt*4.23))
    a.weight=move_toward(a.weight,.0,dt*4.9)
    a.run=move_toward(a.run,.0,dt*4.7)
    a.wet=maxf(.0,a.wet-dt*.171)
    if a.ally:
        a.swim=false
        for key in ["fatigue","hit_cd","tame","sing","bite","delay","alert"]:a[key]=maxf(.0,a[key]-dt)
    return true

func finish(w,a:Dictionary,interrupted:bool):
    a.erase("flight")
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    if a.ally:
        a.swim=Wild.soil(a.pos)<-.248
        if not interrupted:
            var water=a.swim
            w.sound("splash" if water else "flap",.948,.242,a.pos)
            if not Wild.settings.reduce_motion:w.pop(a.pos,"splash" if water else "dust",4,.17)

func animate(b,time:float,remainder:float):
    var up=smoothstep(.0,.618,clearance)
    var pulse=phase+beat*remainder
    b.travelling=false
    b.air=up
    b.glide=not ending or clearance>.156
    b.lean=lerpf(b.lean,.141,up)
    b.aim_offset+=Vector2(.058*turn,.115)*up
    b.animation_phase=pulse
    b.wing_beat=power
    b.animate(time)
    b.wing_beat=.0
    b.animation_phase=.0
    if absf(bank)+absf(pitch)<.001:return
    # Counter-roll at the skull keeps the eyes level through a turn.
    var lean=Basis.from_euler(Vector3(pitch*up,.0,bank*up))
    var level=Basis(Vector3.BACK,-bank*.79*up)
    var eyes=b.pose[1]*b.r.head
    var gaze=Transform3D(level,eyes-level*eyes)
    for j in Wild.HEAD_JOINTS:b.pose[j]=gaze*b.pose[j]
    for slot in b.r.living:
        if slot.part.type=="membrane":continue
        b.attachment(slot,time)
    b.apply_pose()
    var sway=-.053*power*up*sin(pulse)
    b.transform*=Transform3D(lean,b.r.core-lean*b.r.core+Vector3.UP*sway)

# Only live winged members of the same pack may resume flight. Derive
# wingspan, choice of formation and wingbeat frequency from the rig.
func snapshot(a)->Dictionary:
    return {"pos":[a.pos.x,a.pos.y,a.y],"heading":wrapf(a.yaw,-PI,PI),
        "clock":age,"phase":fposmod(phase,TAU),"speed":speed,"bank":bank,"pitch":pitch,
        "climb":climb,"turn":turn,"power":power,"ending":ending}

static func restore(w,a:Dictionary,slot:int,s):
    if not a.aero or a.role=="young" or not a.ally or not s is Dictionary:return
    var coords=s.get("pos")
    if not coords is Array or coords.size()!=3:return
    for v in coords:
        if not (v is int or v is float) or not is_finite(v):return
    var p=Vector2(coords[0],coords[1])
    if not p.is_finite() or p.distance_to(w.player.pos)>28.1:return
    var floor_y=Wild.floor_at(p)
    if coords[2]<floor_y-.04 or coords[2]>119. or absf(coords[2]-w.b.y)>58.:return
    if Wild.resolve(p,.38*a.size,coords[2]+.61*a.size).distance_squared_to(p)>.04:return
    var f=new()
    f.index=slot
    f.span=minf(6.74,a.aero.reach*a.size)
    f.beat=TAU*1.813*clampf(a.aero.tempo/sqrt(maxf(.47,a.size)),.71,1.37)
    f.age=w.Design.number(s.get("clock"),.0,330.,.0)
    f.phase=w.Design.number(s.get("phase"),.0,TAU,.0)
    f.speed=w.Design.number(s.get("speed"),.0,15.27,.0)
    f.bank=w.Design.number(s.get("bank"),-1.11,1.11,.0)
    f.pitch=w.Design.number(s.get("pitch"),-.669,.669,.0)
    f.climb=w.Design.number(s.get("climb"),-7.84,10.51,.0)
    f.turn=w.Design.number(s.get("turn"),-4.61,4.61,.0)
    f.power=w.Design.number(s.get("power"),.0,1.,.0)
    f.ending=s.get("ending") is bool and s.ending and w.b.jump<3.6
    a.pos=p
    a.y=coords[2]
    a.ground=floor_y
    a.swim=false
    a.grazing=.0
    a.pace=.0
    a.yaw=w.Design.number(s.get("heading"),-PI,PI,w.player.yaw)
    f.clearance=a.y-floor_y
    a.flight=f

