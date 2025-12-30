extends RefCounted
# Above the timberline the wind curls around the tree. Below it the
# warm air comes up through a clearing. Each clearing was surveyed with
# full-resolution branch spans, rather than just the trunk collisions.
# Anchor, turn sense, bottom of the turn (world metres), tint, swatch.
const GROVES={
    "choir":[Vector2(-453.133,-260.722),1.,103.,"Pine smoke",["#4c5450","#acac90","#283532"]],
    "ember":[Vector2(271.805,-187.982),-1.,98.,"Red bark",["#733327","#d4a074","#371e1b"]],
    "elder":[Vector2(-299.203,75.468),1.,39.,"Salt moss",["#7c7d51","#d2c597","#474c34"]],
    "harp":[Vector2(-628.111,-598.649),-1.,86.,"Cloud ash",["#606a74","#d4cbb4","#3f4754"]],
    "silt":[Vector2(-164.830,487.043),-1.,144.,"River clay",["#765341","#bf956d","#483d3c"]],
    "root":[Vector2(-762.720,-64.641),1.,99.,"Old bronze",["#5b5841","#b2a174","#995734"]],
    "pillar":[Vector2(381.864,-451.),-1.,118.,"Rime",["#b2b5ac","#dcdaca","#58554f"]],
    "lantern":[Vector2(196.415,761.843),1.,93.,"Tree gold",["#875128","#ddb16c","#4a251e"]],
    "north":[Vector2(36.549,-531.493),1.,79.,"Lichen",["#3d4737","#c1b696","#93985d"]]
}
const TINT=Color("c6dbab")
const RADIUS=3.85
const REWARD=12
const HEADROOM=10.
const REACH=13.7
const AIR_SPEED=15.
const TIME=5.3
var sites={}
var current={}
var cooling=false
var emerged=false
var turn=.0
var coast=.0
var path_age=.0
var active:bool:
    get:return not current.is_empty()

func index(first:int):
    sites.clear()
    var labels=GROVES.keys()
    for tree in Wild.tree_giants:
        if tree.kind not in Wild.Continent.FOREST:continue
        var n=sites.size()
        if n>=labels.size():break
        var key=labels[n]
        var preset=GROVES[key]
        var origin:Vector2=preset[0]
        var center=Wild.at(tree)
        var top=tree.y+tree.height+HEADROOM
        var base=Wild.floor_at(origin)
        sites[key]={"key":key,"name":tree.name,"id":first+n,"point":origin,"base":base,"center":center,
            "kind":tree.kind,"angle":tree.angle,"height":tree.height,"scale":tree.scale,"ground":tree.y,
            "turn":preset[1],"roof":preset[2],"radius":origin.distance_to(center),"top":top}

func reset():
    current={}
    cooling=false
    emerged=false
    coast=.0
    path_age=.0
    turn=.0

func closest(pos:Vector2,limit:float=INF,omit:Array=[])->Dictionary:
    var best={}
    var d=limit*limit
    for key in sites:
        if key in omit:continue
        var near=sites[key].point.distance_squared_to(pos)
        if near<d:
            d=near
            best=sites[key]
    return best

func marker(w,site:Dictionary)->Dictionary:
    if not site:return {}
    var earned=site.key in w.p.canopies
    var row={"id":"treetop_"+site.key,"pos":site.point,"title":site.name,"icon":"tree","color":TINT,
        "type":"Canopy   ·   %d m"%roundi(site.top-HEADROOM-site.base)}
    var line="Fit wings or a membrane. " if not w.has_wings() else ""
    var key="Space"
    row.description=line+"Hold "+key+" in the falling leaves. Let go of the direction controls to rise. Steer to glide away."
    if earned:row.description="You learned "+GROVES[site.key][3]+". Return to the clearing and hold "+key+" to soar again."
    return row

func goal(w)->Dictionary:
    return marker(w,closest(w.player.pos,INF,w.p.canopies))

func available(w)->bool:
    return not cooling and not w.down and not w.dive.active and not w.b.swim and w.b.dash<=.0 and w.b.stun<=.0 and not w.nacre.active and not w.outing.active and not w.route and not w.destination and not w.special.action and w.wind.unoccupied(w)

func cue(w)->Dictionary:
    if w.b.jump>.45 or w.route or w.b.swim or w.aloft or w.battle>0. or w.outing.active:return {}
    return closest(w.player.pos,REACH)

func opportunities(w)->bool:
    return w.has_wings() and w.jump_held and w.auto_walk.length_squared()<.018 and available(w)

func prepare(w,dt:float)->bool:
    var b=w.b
    if not active:
        if cooling and b.jump<=.001:reset()
        if b.jump<=.012 or b.jump>3.81 or b.vy<.0 or b.has("windborne") or not opportunities(w):return false
        var q=closest(w.player.pos,RADIUS)
        if not q:return false
        current=q
        b.windborne=true
        w.wind.chirp=w.clock+.61
        w.sound("flap",.866,.69)
    elif not opportunities(w):
        leave()
        return false
    path_age+=dt
    if emerged:
        coast+=dt
        if coast>TIME:
            leave()
            return false
    return true

func leave():
    reset()
    cooling=true

func steer(w,dt:float)->Vector2:
    # Follow the local tangent, leaning gently into the turn. Recover
    # crosswind error continuously. Never reposition a flying animal.
    var delta=w.player.pos-current.center
    var dist=delta.length()
    if dist<.5:return Vector2.ZERO
    var outward=delta/dist
    var progress=smoothstep(current.roof,current.roof+10.,w.b.y)
    var tangent=outward.orthogonal()*current.turn
    var favor=1.-smoothstep(TIME-1.64,TIME,coast)
    var speed=AIR_SPEED*progress*favor
    var recovery=clampf((current.radius-dist)*1.33,-3.4,3.4)-.5*speed*speed*dt/dist
    var aim=tangent*speed+outward*recovery
    turn=speed/current.radius
    return aim.limit_length(AIR_SPEED)/AIR_SPEED

func lift(w)->float:
    var height=w.b.y
    var gap=current.top-height
    if gap<=.24 or emerged:return .0
    var level=smoothstep(current.roof,current.roof+10.,height)
    var ratio=clampf((current.top-current.roof)/13.,3.6,9.1)
    # Slow above the lower branches for a long bank around the crown.
    var target=lerpf(13.88,ratio,level)
    return minf(target,sqrt(maxf(.0,20.8*gap)))

func finish(w):
    if not active or emerged or w.b.y<current.top-.24:return
    emerged=true
    coast=.0
    var k=current.key
    if k in w.p.canopies:return
    w.p.canopies.append(k)
    w.gain(REWARD,w.player.pos,false)
    var name=GROVES[k][3]
    w.record(current.name+"   ·   "+name,"tree")
    w.refresh_goals()
    w.sound("highwood")
    w.banner(current.name,"Paint   ·   "+name+"     +%d DNA"%REWARD,"tree")
    w.save()

func snapshot()->Dictionary:
    if not active:return {}
    return {"site":current.key,"coast":coast,"time":path_age,"above":emerged}

func restore(w,s):
    reset()
    if not s is Dictionary or not s.get("site") is String or not sites.has(s.site):return
    if not w.b.get("windborne") or not w.has_wings() or not w.wind.unoccupied(w):return
    var q=sites[s.site]
    if w.b.y<q.base-2. or w.b.y>q.top+1.1:return
    if absf(w.player.pos.distance_to(q.center)-q.radius)>RADIUS+.27:return
    if w.b.y<q.roof and w.player.pos.distance_to(q.point)>RADIUS+.52:return
    if w.b.vy< -2.5 or w.b.vy>14.4:return
    current=q
    path_age=w.Design.number(s.get("time"),.0,66.,.0)
    emerged=s.get("above") is bool and s.above and w.b.y>=q.top-8. and q.key in w.p.canopies
    if emerged:coast=w.Design.number(s.get("coast"),.0,TIME,.0)

