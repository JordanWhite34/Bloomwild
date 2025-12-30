extends RefCounted

# One source of lift per clearing. Rise with the air by opening the wings,
# peel out at any height, or turn into another column without touching down.
# Physics is derived from the current pose, so there is no flight timer to
# advance across an editor visit or to reconstruct when loading a save.
const Flight=preload("res://simulation/escort.gd")
const SHEAR=7.7
const BAND=24.
const HIGH=4.16
var columns={}
var sites=[]
var canopy=preload("res://simulation/canopy_flight.gd").new()
var rolling=.0
var climb=.0
var chirp=.0
var pilot=Flight.new()
var flare=.0
var recoil=.0

func index(springs:Array):
    columns.clear()
    sites.clear()
    for i in springs.size():
        var q=springs[i]
        var center:Vector2=q.pos
        var base=Wild.floor_at(center)
        var end=base+Wild.Continent.PLUMES[i]
        var data={"point":center,"base":base,"top":end,"id":i}
        sites.append(data)
        for x in range(floori((center.x-SHEAR)/BAND),floori((center.x+SHEAR)/BAND)+1):
            for z in range(floori((center.y-SHEAR)/BAND),floori((center.y+SHEAR)/BAND)+1):
                var k=Vector2i(x,z)
                if not columns.has(k):columns[k]=[]
                columns[k].append(data)

    canopy.index(sites.size())

func source(pos:Vector2)->Dictionary:
    var k=Vector2i(floori(pos.x/BAND),floori(pos.y/BAND))
    if not columns.has(k):return {}
    for v in columns[k]:
        if pos.distance_squared_to(v.point)<SHEAR*SHEAR:return v
    return {}

static func unoccupied(w)->bool:
    return not w.tailwind.active and not w.trial and not w.ranges.job and not w.epic.music and w.battle<=.0 and not w.duet and not w.down

func strength(w)->float:
    if canopy.active:return canopy.lift(w)
    var q=source(w.player.pos)
    if q.is_empty():
        w.b.erase("spent")
        return .0
    if w.b.get("spent",-1)==q.id or not unoccupied(w):return .0
    var at:float=w.b.y
    var expansion=smoothstep(.0,10.,at-q.base)
    var gap=q.top-at
    if gap<=.146:
        w.b.spent=q.id
        return .0
    var radius=lerpf(4.18,SHEAR,expansion)
    var r=w.player.pos.distance_to(q.point)
    if r>=radius:return .0
    var wind=1.-smoothstep(radius*.704,radius,r)
    # Broad, steady climb in the column, a soft wing-over at the top.
    return wind*minf(12.8,sqrt(20.8*gap))

func reset(b:Dictionary):
    canopy.reset()
    b.erase("windborne")
    b.erase("spent")
    reset_pose()
    recoil=.0

# As the ground rises into reach, brake against the remaining height.
# Kinetic energy varies with speed squared. A constant deceleration here
# gives the player the same short flare at 24 or 90 Hz, even on a slope.
func descend(w,dt:float):
    var b=w.b
    b.vy-=dt*17.47
    if not b.has("windborne") or not w.has_wings():return
    var falling=maxf(.0,-b.vy)
    if falling<7.6 and flare<=.0:return
    var room=(falling*falling-9.)/75.
    if b.jump<=room+falling*.178+.61 or flare>0.:
        if flare<=.0:w.sound("flap",.682,.627)
        flare=move_toward(flare,1.,dt*4.94)
        var brake=sqrt(maxf(9.,9.+75.*b.jump))
        b.vy=maxf(b.vy,-brake)

func plant(b:Dictionary):
    var load=flare
    reset(b)
    recoil=.28*load

func reset_pose():
    rolling=.0
    climb=.0
    chirp=.0
    flare=.0

func push(w,u:float,dt:float):
    var b=w.b
    if u>.01:
        if not b.has("windborne"):
            b.windborne=true
            chirp=w.clock+.74
        if u>2.5:
            w.player.stamina=minf(100.,w.player.stamina+17.*dt)
        b.vy=move_toward(b.vy,u,dt*(22.6 if u>b.vy else 17.))
    elif b.vy>.0:
        # Taking speed out naturally keeps a lateral exit from acting as a
        # second launch. A mastery dash away from a column uses the same arc.
        b.vy=maxf(.0,b.vy-dt*17.47)

func attitude(w,dt:float,old_heading:float):
    recoil=maxf(.0,recoil-dt)
    if w.b.glide:flare=.0
    elif not w.b.has("windborne"):flare=.0
    if not w.b.glide:
        rolling=.0
        climb=.0
        return
    var sway=smoothstep(1.417,5.3,w.b.jump)
    var turn=angle_difference(old_heading,w.player.yaw)/maxf(.005,dt)
    rolling=lerpf(rolling,clampf(turn*.204,-.557,.557)*sway,1.-exp(-dt*5.83))
    climb=lerpf(climb,clampf(-w.b.vy*.029,-.399,.176)*sway,1.-exp(-dt*4.796))
    if w.b.has("windborne") and w.b.vy>3. and w.clock>chirp:
        chirp=w.clock+1.473
        w.sound("flap",.823+.021*sin(w.clock),.377)

func pose(w,actor):
    pilot.clearance=actor.air
    pilot.pitch=climb
    pilot.bank=rolling*(.39 if Wild.settings.reduce_motion else 1.)
    pilot.phase=w.clock*TAU*1.367
    pilot.power=.066+.668*smoothstep(.3,6.43,w.b.vy)
    pilot.turn=rolling
    pilot.animate(actor,w.clock,.0)

