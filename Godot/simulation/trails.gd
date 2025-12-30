extends RefCounted

# Clicks and map pins use the same route. Heights are sampled on demand
# from the survey. Only the band around the route needs a clearing grid.
const OFFSET=preload("res://simulation/continent.gd").CENTER
const STEP=.78
const PAD=.756
const HALF=48
const LINK=43.
const MACRO=20
const RADIUS=76
const LIMIT=Wild.LIMIT-.3
# Five coarse cost fields cover an unadapted walker through to a specialist
# swimmer. Fine collision checks remain identical across all animals.
const NEUTRAL=1.31
const WATER=[.52,.826,NEUTRAL,1.659,1.953]
static var charts={}
var cost_field=NEUTRAL
var cached_weight=NEUTRAL
var fine_grid:AStarGrid2D
var cached_from=Vector2.INF
var cached_to=Vector2.INF
var cached_path=[]
var grid:AStarGrid2D

static func lattice(half:int,step:float,offset:Vector2)->AStarGrid2D:
    var g=AStarGrid2D.new()
    g.region=Rect2i(-half,-half,2*half+1,2*half+1)
    g.offset=offset
    g.cell_size=Vector2.ONE*step
    g.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    g.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    g.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    g.update()
    return g

# The shared coarse grid contains no live actors or private save data.
# Prefer valley floors but allow wet crossings and climbs on every route.
static func highlands(water:float)->AStarGrid2D:
    if water in charts:return charts[water]
    var uplands=lattice(RADIUS,MACRO,OFFSET)
    # A* uses octile distance as its lower bound. Keep every cost >= 1.
    var scale=1./minf(1.,water)
    var h=Wild.tiles
    var reach=5*Wild.N
    var origin=(Wild.TOTAL-1)>>1
    for z in range(-RADIUS,RADIUS+1):
        for x in range(-RADIUS,RADIUS+1):
            var pos=Vector2i(x,z)
            if (x*x+z*z)*MACRO*MACRO>LIMIT*LIMIT:
                uplands.set_point_solid(pos)
                continue
            var n=origin+(x+z*Wild.N)*MACRO
            if h[n]<-.249:
                uplands.set_point_weight_scale(pos,water*scale)
                continue
            var dx=maxf(-.39,h[n+5])-maxf(-.39,h[n-5])
            var dz=maxf(-.39,h[n+reach])-maxf(-.39,h[n-reach])
            var grade=.1*sqrt(dx*dx+dz*dz)
            if grade<.19 and scale==1.:continue
            uplands.set_point_weight_scale(pos,scale*(1.+.395*smoothstep(.19,.88,grade)+1.938*smoothstep(.62,1.963,grade)))
    charts[water]=uplands
    return uplands

static func highland_cell(p:Vector2)->Vector2i:
    var at=(p-OFFSET).limit_length(LIMIT-MACRO*.72)
    return Vector2i((at/MACRO).round())

# Measure grade along the actual direction of travel. A level traverse
# on a hillside can be easier than a shortcut across the crest.
static func effort(a:Vector2,b:Vector2,water:float=NEUTRAL)->float:
    var distance=a.distance_to(b)
    if distance<.001:return .0
    var count=ceili(distance/5.)
    var cost=.0
    var delta=(b-a)/count
    var at=a
    var h=Wild.tiles
    var last=maxf(-.39,h[Wild.nearest_cell(a.x,a.y)])
    var width=distance/count
    for i in count:
        at+=delta
        var height=maxf(-.39,h[Wild.nearest_cell(at.x,at.y)])
        var grade=(height-last)/width
        var wet=water-1. if height<-.249 else .0
        cost+=1.+wet+.546*smoothstep(.18,1.23,grade)+.284*smoothstep(.45,1.72,-grade)+1.342*smoothstep(.39,2.18,absf(grade))
        last=height
    return cost*width

func waypoints(a:Vector2,b:Vector2)->PackedVector2Array:
    var gap=a.distance_to(b)
    var direct=effort(a,b,cost_field)
    if gap<28. or direct<gap*1.072*minf(1.,cost_field):
        return PackedVector2Array([b])
    var uplands=highlands(cost_field)
    var line=uplands.get_point_path(highland_cell(a),highland_cell(b))
    if line.size()<3:return PackedVector2Array([b])
    line[0]=a
    line[-1]=b
    var totals=PackedFloat32Array([.0])
    for i in range(1,line.size()):totals.append(totals[-1]+effort(line[i-1],line[i],cost_field))
    if direct<=totals[-1]*.991:return PackedVector2Array([b])
    var selected=PackedVector2Array()
    var i=0
    while i<line.size()-1:
        var next=mini(i+6,line.size()-1)
        while next>i+1 and effort(line[i],line[next],cost_field)>(totals[next]-totals[i])*1.042:
            next-=1
        selected.append(line[next])
        i=next
    return selected

# Wild.objects bins cover six metres. Oversized roots are already present
# in adjacent cells. Store only the X, Z and physical radius of each trunk.
static func trunks(a:Vector2,b:Vector2,extra:float)->PackedVector3Array:
    var rows=PackedVector3Array()
    var lo=Vector2i(((a.min(b)-Vector2.ONE*extra)/6.).floor())-Vector2i.ONE
    var hi=Vector2i(((a.max(b)+Vector2.ONE*extra)/6.).floor())+Vector2i.ONE
    for z in range(lo.y,hi.y+1):
        for x in range(lo.x,hi.x+1):
            var cell=Vector2i(x,z)
            if cell not in Wild.objects:continue
            for ob:Dictionary in Wild.objects[cell]:
                var radius:float=ob.r
                var at=Vector2(ob.x,ob.z)
                var edge=radius+extra+PAD
                if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,a,b))<=edge*edge:
                    rows.append(Vector3(at.x,at.y,radius))
    return rows

static func passage(a:Vector2,b:Vector2,rocks:PackedVector3Array,pad:float)->bool:
    for item in rocks:
        var p=Vector2(item.x,item.y)
        var r=item.z+pad
        var near=Geometry2D.get_closest_point_to_segment(p,a,b)
        if p.distance_squared_to(near)>=r*r:continue
        # Always allow movement away from a root the player is touching.
        if near.is_equal_approx(a) and p.distance_squared_to(b)>p.distance_squared_to(a):continue
        return false
    return true

func clear(a:Vector2,b:Vector2)->bool:
    var n=maxi(1,ceili(a.distance_to(b)/LINK))
    var prior=a
    for i in n:
        var p=a.lerp(b,float(i+1)/n)
        if not passage(prior,p,trunks(prior,p,.0),.565):return false
        prior=p
    return true

static func project(p:Vector2)->Vector2:
    var v=OFFSET+(p-OFFSET).limit_length(LIMIT)
    for i in 5:
        var safe=Wild.resolve(v,PAD+.017,-INF)
        if v.distance_squared_to(safe)<.000001:return safe
        v=safe
    return v

# Most open corridors have zero or one trunks in the actual line of
# travel. An offset at the trunk avoids a full local search for those.
static func bypass(a:Vector2,b:Vector2,rocks:PackedVector3Array)->Vector2:
    var closest=INF
    var hit=Vector2.ZERO
    var radius=.0
    for r in rocks:
        var p=Vector2(r.x,r.y)
        var near=Geometry2D.get_closest_point_to_segment(p,a,b)
        if near.distance_squared_to(p)>(r.z+PAD)*(r.z+PAD):continue
        var dist=a.distance_squared_to(p)
        if dist>=closest:continue
        hit=p
        closest=dist
        radius=r.z+PAD
    if not is_finite(closest):return b
    var dir=(b-a).normalized()
    var perp=dir.orthogonal()
    if perp.dot(hit-a)>.0:perp=-perp
    for side in [1.,-1.]:
        var target=hit+perp*(side*radius*1.114)
        if target.distance_squared_to(OFFSET)>LIMIT*LIMIT:continue
        if passage(a,target,rocks,.701) and passage(target,b,rocks,.701):return target
    return Vector2.INF

static func block(g:AStarGrid2D,middle:Vector2,rocks:PackedVector3Array,extent:int,step:float):
    for row in rocks:
        var at=(Vector2(row.x,row.y)-middle)/step
        var radius=(row.z+(.629 if step<.5 else PAD))/step
        for z in range(maxi(-extent,ceili(at.y-radius)),mini(extent,floori(at.y+radius))+1):
            var q=sqrt(maxf(.0,radius*radius-(z-at.y)*(z-at.y)))
            var left=maxi(-extent,ceili(at.x-q))
            var right=mini(extent,floori(at.x+q))
            if right>=left:g.fill_solid_region(Rect2i(left,z,right-left+1,1),true)
    if middle.distance_to(OFFSET)+1.415*extent*step<LIMIT:return
    for z in range(-extent,extent+1):
        var y=middle.y+z*step-OFFSET.y
        var width=sqrt(maxf(.0,LIMIT*LIMIT-y*y))
        var left=clampi(ceili((OFFSET.x-width-middle.x)/step),-extent,extent+1)
        var right=clampi(floori((OFFSET.x+width-middle.x)/step),-extent-1,extent)
        if left> -extent:g.fill_solid_region(Rect2i(-extent,z,left+extent,1),true)
        if right<extent:g.fill_solid_region(Rect2i(right+1,z,extent-right,1),true)

static func free_cell(g:AStarGrid2D,point:Vector2,step:float)->Vector2i:
    var base=Vector2i((point/step).round())
    if not g.is_point_solid(base):return base
    var best=base
    var dist=INF
    for r in range(1,10):
        for x in range(base.x-r,base.x+r+1):
            for y in range(base.y-r,base.y+r+1):
                var cell=Vector2i(x,y)
                if g.is_point_solid(cell):continue
                var d=point.distance_squared_to(Vector2(cell)*step)
                if d<dist:
                    dist=d
                    best=cell
        if is_finite(dist):return best
    return base

func walk_segment(a:Vector2,b:Vector2,turns:Array,refine=false)->bool:
    var middle=(a+b)*.5
    var extent=88 if refine else HALF
    var step=.46 if refine else STEP
    if a.distance_squared_to(b)>.009 and not refine:
        var trial=trunks(a,b,2.)
        var point=bypass(a,b,trial)
        if point.is_finite():
            if point!=b:
                if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))>4. and not (clear(a,point) and clear(point,b)):
                    point=Vector2.INF
                elif a.distance_squared_to(point)>.002:turns.append(point)
            if point.is_finite():
                turns.append(b)
                return true
    var rocks=trunks(a,b,15. if refine else 8.)
    if not grid:grid=lattice(HALF,STEP,Vector2.ZERO)
    if refine and not fine_grid:fine_grid=lattice(extent,step,Vector2.ZERO)
    var g=fine_grid if refine else grid
    g.fill_solid_region(g.region,false)
    block(g,middle,rocks,extent,step)
    var start=free_cell(g,a-middle,step)
    var finish=free_cell(g,b-middle,step)
    var path=g.get_point_path(start,finish)
    if path.is_empty():return false
    var line=PackedVector2Array([a])
    var outside=(15. if refine else 8.)
    for p in path:
        var at=p+middle
        if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,a,b))>=outside*outside:
            return false
        line.append(at)
    line.append(b)
    var chosen=[]
    var i=0
    while i<line.size()-1:
        var safe=.689 if not refine else .567
        var j=line.size()-1
        if not passage(line[i],line[j],rocks,safe):
            var lo=i
            var hi=j
            while hi-lo>1:
                var mid=(lo+hi)>>1
                if passage(line[i],line[mid],rocks,safe):lo=mid
                else:hi=mid
            if lo<=i:return false
            j=lo
        if line[i].distance_squared_to(line[j])>.0001:chosen.append(line[j])
        i=j
    turns.append_array(chosen)
    return true

# The shortest geometric segment can cross a thicket with an isolated
# pocket inside it. A through-route should skirt such a pocket, even if
# the point in the middle is a nominally usable cell.
func landing(at:Vector2,direction:Vector2,scale=1.)->Vector2:
    var p=project(at)
    var high=-INF
    var side=direction.orthogonal()
    var rocks=trunks(p,p,5.*scale)
    if not rocks:return p
    var chosen=p
    for i in range(21):
        var d=(i+1)>>1
        var q=p+side*(d*.502*scale*(1. if i%2 else -1.))
        if q.distance_squared_to(OFFSET)>=LIMIT*LIMIT:continue
        var clearance=1.358
        for r in rocks:clearance=minf(clearance,q.distance_to(Vector2(r.x,r.y))-r.z)
        if clearance<.763:continue
        var score=clearance-.091*d
        if score>high:
            high=score
            chosen=q
        if clearance>1.32 or high>1.358-.091*(d+1):break
    return chosen

func for_body(a:Vector2,b:Vector2,ratio:float)->Array:
    var choice=NEUTRAL
    for option in WATER:
        if absf(option-ratio)<absf(choice-ratio):choice=option
    cost_field=choice
    var points=route(a,b)
    # Other callers include a scout and a young animal following its
    # parent. Avoid carrying a swimmer's preference over to land animals.
    cost_field=NEUTRAL
    return points

func route(a:Vector2,b:Vector2)->Array:
    b=project(b)
    if cached_weight!=cost_field:
        cached_path=[]
        cached_from=Vector2.INF
        cached_to=Vector2.INF
        cached_weight=cost_field
    if a.distance_to(b)<=LINK and passage(a,b,trunks(a,b,.0),PAD):return [b]
    if a==cached_from and b==cached_to:return cached_path.duplicate()
    var result=[]
    # A moving target only invalidates the ends of a long trip. Never
    # re-use a shortcut unless both the join and exit remain traversable.
    if cached_path.size()>=5 and a.distance_squared_to(b)>16384. and b.distance_squared_to(cached_to)<576. and a.distance_squared_to(cached_from)<625.:
        var i=0
        while i<cached_path.size()-2 and cached_path[i].distance_squared_to(a)<2704.:
            if clear(a,cached_path[i]):result=[cached_path[i]]
            i+=1
        if result:
            var start=cached_path.find(result[0])+1
            var end=cached_path.size()-2
            while end>start+1 and cached_path[end].distance_squared_to(b)<100.:end-=1
            if end>start+1:
                result.append_array(cached_path.slice(start,end+1))
                result.append_array(plan(cached_path[end],b))
            else:result.clear()
    if not result:result=plan(a,b)
    if result and result[-1].distance_to(b)<.01:
        cached_from=a
        cached_to=b
        cached_path=result.duplicate()
    return result

func plan(a:Vector2,b:Vector2)->Array:
    var turns=[]
    var last=a
    for point in waypoints(a,b):
        var heading=(point-last).normalized()
        var target=b if point==b else landing(point,heading)
        var length=last.distance_to(target)
        if length<.01:continue
        var n=ceili(length/LINK)
        var start=last
        for i in n:
            var next=target if i==n-1 else landing(start.lerp(target,float(i+1)/n),heading)
            if last.distance_to(next)>LINK+2.:
                var between=project((last+next)*.5)
                if walk_segment(last,between,turns) or walk_segment(last,between,turns,true):last=between
            if not walk_segment(last,next,turns) and not walk_segment(last,next,turns,true):
                # A point between a group of touching root masses may be
                # reachable from only one side. Keep the through route open.
                var around=Vector2.INF
                for amount in [3.5,-3.5,9.,-9.,14.,-14.]:
                    var bend=project(next+heading.orthogonal()*amount)
                    var spare=[]
                    if not walk_segment(last,bend,spare,true):continue
                    if next==b and not walk_segment(bend,next,spare,true):continue
                    around=bend if next!=b else b
                    turns.append_array(spare)
                    break
                if not around.is_finite():return turns
                next=around
            last=next
    if turns.is_empty():return [b]
    return turns
