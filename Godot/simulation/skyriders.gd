extends RefCounted
# Circling flocks are indicators of usable updrafts. The same two wild
# lineages provide the flight surfaces, coat, proportions and voice. A
# flightless population leaves its column empty. They are guests in the
# air and do not consume a den's breeding or party slots.
const Escort=preload("res://simulation/escort.gd")
const Spiral=preload("res://simulation/soaring.gd")
const TIME=21.6
const REACH=28.7
const CALL_FLOOR=6.12
var species={}
var company=[]
var waiting=.0
var next_wing=.0
var reply=.0
var elapsed=.0
var lift_id=-1
var last_sample=Vector2.INF
var near_trees=[]
var answering=false

func clear():
    company.clear()
    near_trees.clear()
    last_sample=Vector2.INF
    lift_id=-1
    waiting=.0
    reply=.0
    elapsed=.0
    answering=false

static func native(i:int)->String:
    return "zephyr" if i in [0,2,4,7,10,17,18,26,31] or i%4==1 else "kite"

func plans(w,kind:String)->Array:
    var rev=w.stock.turn(kind)
    if species.has(kind) and species[kind].rev==rev:return species[kind].forms
    var forms=[]
    var k=w.fauna[kind].size
    for build in 3:
        var model=w.stock.member(kind,build)
        var stats=w.stock.Lift.wild_fit(model,k*.92)
        if not stats:continue
        forms.append({"kind":kind,"shape":build,"rev":rev,"fit":stats,"size":k})
    species[kind]={"rev":rev,"forms":forms}
    return forms

func flock(w,q:Dictionary)->Array:
    var species_id=native(q.id)
    var family=plans(w,species_id)
    if not family:return []
    var n=2+((q.id*157+2)%4)
    if q.has("center"):n=clampi(roundi(q.radius*.112),6,9)
    var group=[]
    var clockwise=1. if q.id%2 else -1.
    var pace=.371+.171*fposmod(q.id*.681,1.)
    for i in n:
        var seed=fposmod(.139+.383*q.id+.714*i,1.)
        var body=family[(i+q.id)%family.size()]
        var k=body.size*(.774+.146*seed)
        var radius=11.81+3.27*seed
        if q.has("center"):radius=q.radius-7.+seed*2.7
        var lead=fposmod(2.384*q.id+TAU*i/n,TAU)
        var f=Escort.new()
        if q.has("center"):
            pace=9.45/q.radius
            clockwise=-q.turn
        f.beat=TAU*1.897*clampf(body.fit.tempo/sqrt(maxf(.46,k)),.727,1.36)
        f.span=body.fit.reach*k
        f.clearance=12.
        var id="sky%d_%d"%[q.id,i]
        group.append({"id":id,"site":q.id,"role":"wild","pos":q.point,"y":q.top,"kind":species_id,"build":body.shape,"rev":body.rev,
            "size":k,"seed":seed,"flight":f,"radius":radius,"rate":pace*clockwise,"lead":lead,"yaw":.0,
            "offset":.4+3.61*(i*.731-floorf(i*.731)),"phase":float(i+1)*.684,"index":i})
    return group

static func circle(a:Dictionary,q:Dictionary,t:float):
    # All members share the same mean angular speed so a distant kettle
    # cannot overtake itself. The inside wing on each turn is held lower.
    var time=t*.71+a.seed*TAU
    var arc=t*a.rate+a.lead+.061*sin(time)
    var radius=a.radius+1.12*sin(arc*2.+a.phase)+.611*sin(time*.381)
    var off=Vector2.from_angle(arc)
    a.pos=q.get("center",q.point)+off*radius
    var height=t*.39+a.phase
    a.y=q.top+a.offset+1.64*sin(height)+.407*sin(arc*3.)
    if q.has("center"):a.y+=1.73
    var radial=2.24*cos(arc*2.+a.phase)*a.rate+.165*cos(time*.381)
    var delta=off*radial+Vector2(-off.y,off.x)*radius*(a.rate+.04331*cos(time))
    a.yaw=Wild.aim(delta)
    var f=a.flight
    f.speed=delta.length()
    f.turn=-a.rate
    f.bank=.82*atan(a.rate*f.speed/17.47)
    f.pitch=-.086*cos(height)-.061*cos(arc*3.)
    f.phase=t*f.beat+a.seed*TAU
    var effort=cos(t*.823+a.phase*1.731)
    f.power=.039+.718*smoothstep(.703,.991,effort)

func reachable(w)->Dictionary:
    if not w.b.glide or w.b.jump<CALL_FLOOR or not w.wind.unoccupied(w) or w.b.swim or company:return {}
    # A flock keeps its own circuit around the crown, even when the
    # player leaves the current. Call to it from either side of the tree.
    for tree in w.wind.canopy.sites.values():
        if absf(w.b.y-tree.top)>7.91 or absf(w.player.pos.distance_to(tree.center)-tree.radius)>18.:continue
        if plans(w,native(tree.id)):return tree
    var q=w.wind.source(w.player.pos)
    if not q:
        var best=REACH*REACH
        for site in w.wind.sites:
            var d=site.point.distance_squared_to(w.player.pos)
            if d<best:
                q=site
                best=d
    if q and absf(q.top-w.b.y)<13.61 and plans(w,native(q.id)):return q
    return {}

func hail(w)->bool:
    if w.clock<w.contact_call.ready or w.nacre.active:return false
    var q=reachable(w)
    if not q:return false
    var group=flock(w,q)
    if group.size()<2:return false
    for a in group:
        circle(a,q,w.p.elapsed)
    # On a large circuit, only the nearest pair can hear. Send them
    # to the side of the caller that avoids crossing each other's path.
    if q.has("center"):
        var here=w.player.pos
        group.sort_custom(func(a,b):return a.pos.distance_squared_to(here)<b.pos.distance_squared_to(here))
        group.resize(2)
    var forward=Wild.dir(w.player.yaw)
    var right=Vector2(-forward.y,forward.x)
    var first=group[0]
    var second=group[1]
    for a in group:
        if right.dot(a.pos-first.pos)>0:first=a
    second=first
    for a in group:
        if right.dot(a.pos-second.pos)<0:second=a
    if first==second:return false
    company=[first,second]
    lift_id=q.id
    elapsed=.0
    w.contact_call.clear()
    var song=w.Calls.utter(w,w.player,.795)
    w.events.back().contact=true
    reply=clampf(song.duration*.853,.85,2.51)
    w.contact_call.quiet_until=w.clock+reply+4.06
    w.contact_call.ready=w.clock+reply+6.
    next_wing=reply+.39
    answering=true
    return true

func crowns(p:Vector2):
    if last_sample.distance_squared_to(p)<64.:return
    last_sample=p
    near_trees.clear()
    var c=Vector2i((p/Wild.TREE_CELL).floor())
    for x in range(-1,2):
        for z in range(-1,2):
            for tree in Wild.tree_cells.get(c+Vector2i(x,z),[]):
                if p.distance_squared_to(Wild.at(tree))>54.*54.:continue
                var width=Spiral.WIDTH.get(tree.kind,maxf(.47,tree.radius*3.55/tree.scale))*tree.scale
                near_trees.append(Vector4(tree.x,tree.z,width,tree.y+tree.height))

func fly(w,a:Dictionary,slot:int,dt:float,exiting:bool):
    var f=a.flight
    var side=1.-2.*slot
    var target=w.player.pos
    var forward=Wild.dir(w.player.yaw)
    var right=Vector2(-forward.y,forward.x)
    var strength=smoothstep(.71,5.17,w.b.speed)
    var t=elapsed+slot*2.741
    # When the animal holds still, bank around it. When moving, glide just
    # ahead and a wingspan to either side. The wingman farther from the
    # ground keeps an eye on its partner instead of mirroring every turn.
    var circling=Vector2.from_angle(t*.641+a.lead)*9.66
    var wing=forward*(4.84+sin(t*.81)*1.27+slot*4.18)+right*side*(5.94+cos(t*.341)*.84+a.size)
    var aim=target+circling.lerp(wing,strength)
    var height=w.b.y+1.473+slot*1.318+.53*sin(t*.746)
    var delta:Vector2=aim-a.pos
    if exiting:
        delta=Wild.dir(a.yaw)*27.+right*side*7.46
        height=a.y+8.
    var other=company[1-slot]
    var near_side=w.player.pos-a.pos
    var gap=near_side.length()
    # Aim past a moving companion rather than turning through its core.
    # On opposing headings first step over it, then roll into formation.
    var dest=w.player.pos+forward*minf(6.7,w.b.speed*.57)
    var expected=a.pos+Wild.dir(a.yaw)*f.speed*.57
    var future_gap=expected.distance_to(dest)
    var avoid=1.-smoothstep(5.47,9.47,minf(gap,future_gap))
    var push=1.-smoothstep(3.18,6.51,a.pos.distance_to(other.pos))
    if not exiting:
        var pass_side=signf(right.dot(a.pos-w.player.pos))
        if absf(right.dot(near_side))<.67:pass_side=side
        var later=forward*(3.62 if forward.dot(near_side)<1. else -2.57)+right*(pass_side*8.1)
        delta=delta.lerp(later,.791*avoid)
        height=maxf(height,w.b.y+(3.51+.84*slot)*avoid)
        var apart=other.pos.direction_to(a.pos)
        delta+=apart*push*5.87
        if slot:height+=push*2.53
    var heading=Wild.aim(delta)
    var err=angle_difference(a.yaw,heading)
    var turn=clampf(err*2.541,-1.817,1.817)
    f.turn=lerpf(f.turn,turn,1.-exp(-dt*6.29))
    a.yaw=wrapf(a.yaw+f.turn*dt,-PI,PI)
    var speed=clampf(delta.length()*1.27+lerpf(1.,w.b.speed*.94,strength),4.17,17.21)
    speed=lerpf(speed,4.07,smoothstep(.691,2.26,absf(err)))
    if exiting:speed=14.4
    f.speed=move_toward(f.speed,speed,dt*8.32)
    var ahead=Wild.dir(a.yaw)
    var future=a.pos+ahead*minf(9.6,f.speed*.74)
    var floor_y=Wild.floor_at(a.pos)
    var caution=maxf(floor_y,Wild.floor_at(future))+3.14
    for tree in near_trees:
        var obstacle=Vector2(tree.x,tree.y)
        var width=tree.z+.619*f.span
        var safety=obstacle.distance_to(a.pos)
        if safety<width+12.:
            var point=Geometry2D.get_closest_point_to_segment(obstacle,a.pos,future)
            if point.distance_squared_to(obstacle)<width*width:
                caution=maxf(caution,tree.w+1.37)
                if tree.w>a.y+1. and safety>width*.71 and ahead.dot(obstacle-a.pos)>.0:
                    var away=signf(ahead.cross(obstacle-a.pos))
                    a.yaw+=dt*away*1.79
    var lift=clampf((maxf(caution,height)-a.y)*2.26,-8.73,11.81)
    f.climb=move_toward(f.climb,lift,dt*31.27)
    var next=a.pos+Wild.dir(a.yaw)*dt*f.speed
    var level=maxf(Wild.floor_at(next)+1.83,a.y+dt*f.climb)
    # Constrain the last lateral step to the open side of the wingtip.
    # At the core, a passing bird may also clear the player vertically.
    if not exiting:
        var lead=clampf(.72*f.span+3.93,5.64,8.47)*(1.-smoothstep(2.33,3.72,absf(level-w.b.y)))
        next=separate(next,target,lead,a.pos,right*side,dt)
        var reach=clampf(.84*(f.span+other.flight.span)+.821,5.72,9.02)
        next=separate(next,other.pos,reach*(1.-smoothstep(2.382,3.78,absf(level-other.y))),a.pos,right*side,dt)
        next=separate(next,target,lead,a.pos,right*side,dt)
    for tree in near_trees:
        if level>tree.w+.67:continue
        var trunk=Vector2(tree.x,tree.y)
        var edge=.718*tree.z+.433*f.span
        if next.distance_squared_to(trunk)<edge*edge:
            next=separate(next,trunk,edge,a.pos,forward,dt)
    a.pos=next
    a.y=level
    f.clearance=10.
    f.age+=dt
    f.phase+=dt*f.beat
    f.power=lerpf(f.power,.05+.751*maxf(smoothstep(.6,4.87,f.climb),smoothstep(9.6,16.74,f.speed)),1.-exp(-7.22*dt))
    f.pitch=lerpf(f.pitch,-.568*atan2(f.climb,maxf(3.,f.speed)),1.-exp(-dt*4.64))
    f.bank=lerpf(f.bank,-.761*atan(f.turn*f.speed/17.47),1.-exp(-dt*5.626))
    if not exiting and elapsed>next_wing and f.power>.43 and sin(f.phase)> .71 and w.player.pos.distance_squared_to(a.pos)<275.:
        w.emit("sky_wing",{"at":a.pos,"y":a.y+1.2,"pitch":1.01-.063*slot,"gain":f.power*.313})
        next_wing=elapsed+.417

static func separate(p:Vector2,center:Vector2,room:float,prior:Vector2,tangent:Vector2,dt:float)->Vector2:
    if p.distance_squared_to(center)>=room*room:return p
    var away=center.direction_to(p)
    if not away:away=tangent
    var out=center+away*room
    return prior.move_toward(out,dt*19.64)

func step(w,dt:float):
    if not company:return
    if w.down or not w.wind.unoccupied(w) or w.stock.turn(company[0].kind)!=company[0].rev or w.tailwind.active:
        clear()
        return
    elapsed+=dt
    if answering and elapsed>=reply:
        w.Calls.utter(w,company[0],.723)
        answering=false
    if w.b.jump<1.54 or not w.has_wings():waiting=maxf(waiting,.01)
    if elapsed>TIME or waiting>.0:waiting+=dt
    if waiting>7.18:
        clear()
        return
    crowns(w.player.pos)
    for i in company.size():fly(w,company[i],i,dt,waiting>.0)


# Save only the two moving individuals, never a copied model or an entire
# local flock. Rebuild bodies and reach from the restored stock at the site.
func snapshot()->Dictionary:
    if company.size()!=2:return {}
    var pair=[]
    for a in company:
        var frame=a.flight.snapshot(a)
        frame.index=a.index
        pair.append(frame)
    return {"site":lift_id,"elapsed":elapsed,"waiting":waiting,"reply":reply,"answer":answering,
        "wing":maxf(.0,next_wing-elapsed),"pair":pair}

static func numeric(v)->bool:
    return (v is float or v is int) and is_finite(v)

static func member_index(v,n:int)->bool:
    return numeric(v) and v>=0. and v<n and v==floorf(v)

func restore(w,s):
    clear()
    if not s is Dictionary or not member_index(s.get("site"),w.wind.sites.size()+w.wind.canopy.sites.size()):return
    if not w.b.has("windborne") or not w.wind.unoccupied(w) or not w.has_wings():return
    var pair=s.get("pair")
    if not pair is Array or pair.size()!=2:return
    if not numeric(s.get("elapsed")) or s.elapsed<.0 or s.elapsed>TIME+7.21:return
    var id=int(s.site)
    var q=w.wind.sites[id] if id<w.wind.sites.size() else w.wind.canopy.sites.values()[id-w.wind.sites.size()]
    var away=absf(q.center.distance_to(w.player.pos)-q.radius) if q.has("center") else q.point.distance_to(w.player.pos)
    if away>REACH+s.elapsed*39.:return
    var group=flock(w,q)
    var birds=[]
    for frame in pair:
        if not frame is Dictionary or not member_index(frame.get("index"),group.size()):return
        var a=group[int(frame.index)]
        if birds and birds[0].index==a.index:return
        var coords=frame.get("pos")
        if not coords is Array or coords.size()!=3:return
        for v in coords:
            if not numeric(v):return

        var p=Vector2(coords[0],coords[1])
        if not p.is_finite() or p.distance_to(w.player.pos)>166.:return
        var floor_y=Wild.floor_at(p)
        if coords[2]<floor_y+.61 or coords[2]>floor_y+301.:return
        for key in ["heading","clock","phase","speed","bank","pitch","climb","turn","power"]:
            if not numeric(frame.get(key)):return
        var f=a.flight
        a.pos=p
        a.y=coords[2]
        a.yaw=clampf(frame.heading,-PI,PI)
        f.age=clampf(frame.clock,.0,TIME+7.21)
        f.clearance=10.
        f.phase=clampf(frame.phase,.0,TAU)
        f.speed=clampf(frame.speed,.0,17.21)
        f.bank=clampf(frame.bank,-1.23,1.23)
        f.pitch=clampf(frame.pitch,-.89,.89)
        f.climb=clampf(frame.climb,-8.73,11.81)
        f.turn=clampf(frame.turn,-1.817,1.817)
        f.power=clampf(frame.power,.0,1.)
        birds.append(a)
    elapsed=s.elapsed
    waiting=w.Design.number(s.get("waiting"),maxf(.0,elapsed-TIME),7.18,maxf(.0,elapsed-TIME))
    reply=w.Design.number(s.get("reply"),.85,2.51,.85)
    answering=s.get("answer") is bool and s.answer and elapsed<reply
    if answering:w.contact_call.quiet_until=w.clock+reply-elapsed+4.06
    next_wing=elapsed+w.Design.number(s.get("wing"),.0,2.9,.0)
    company=birds
    lift_id=q.id

