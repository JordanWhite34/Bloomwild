extends RefCounted

# The same recipes dress the feeding groups, shell interiors and the
# player's editable design. Site ids survive reordering of the survey.
const Mark=preload("res://simulation/markings.gd")
const SITES={
    "oyster":[Vector2(-210.83,141.96),"nautil","Black pearl",["#434658","#c9bfab","#826976"],"marble",.977,
        {"ink":1.04,"edge":.44,"width":1.142,"mask":-.73,"legs":-.681,"bib":.77,"tail":.64,"flecks":1.38},2,2.47],
    "rush":[Vector2(-138.53,96.57),"reed","Rush gold",["#816040","#dec8a0","#ba8038"],"blaze",1.106,
        {"ink":.943,"edge":.599,"offset":.117,"mask":.92,"legs":-.79,"bib":-.53,"tail":.89,"flecks":.23},2,2.24],
    "fox":[Vector2(96.73,-37.37),"mippit","Fire fox",["#91472b","#e4cdac","#402723"],"saddle",1.154,
        {"ink":1.19,"width":1.302,"edge":.712,"offset":-.128,"mask":-.72,"legs":-.768,"bib":.82,"tail":.994,"flecks":.21},2,2.02],
    "tarn":[Vector2(265.45,-92.93),"cairn","Malachite",["#34514a","#ac9c78","#947243"],"rosettes",.922,
        {"ink":.879,"width":.728,"edge":.581,"offset":.158,"mask":.94,"legs":.572,"bib":.561,"tail":-.792,"flecks":1.12},3,1.91],
    "flint":[Vector2(-142.87,-115.85),"glint","Kingfisher",["#305565","#bb8d64","#a74d23"],"bands",1.098,
        {"ink":.88,"width":.85,"edge":.53,"offset":.095,"mask":.937,"legs":-.793,"bib":.755,"tail":.703,"flecks":.413},3,2.218],
    "aurora":[Vector2(-1.96,-352.45),"tor","Winter dusk",["#918c8b","#e9dcca","#584151"],"rosettes",1.034,
        {"ink":1.097,"width":1.191,"edge":.64,"offset":-.097,"mask":-.768,"legs":.921,"bib":.694,"tail":-.678,"flecks":1.4},4,1.821],
    "chestnut":[Vector2(-279.97,-193.29),"brist","Chestnut",["#6c382b","#b7825b","#d29f59"],"freckles",1.153,
        {"ink":1.29,"width":.9,"edge":.35,"offset":-.174,"mask":-.784,"legs":-.668,"bib":-.671,"tail":.841,"flecks":1.37},3,1.816],
    "iris":[Vector2(246.13,187.02),"pipkin","Sea violet",["#54394c","#c1b0a0","#79596f"],"marble",1.1,
        {"ink":1.13,"width":1.342,"edge":.91,"offset":.273,"mask":-.894,"legs":-.892,"bib":.89,"tail":-.74,"flecks":.69},4,1.992]
}
const COUNT=3
const PRIZE=12
const REACH=3.71
const RANGE=6.2
const TINT=Color("b3e5d5")
const PITCH=[.6674199,.7937005,1.,1.3348399] # D F A D from A440
var fans:Dictionary={}
var active:Dictionary={}
var touched:Dictionary={}
var collecting=.0
var time=.0
var last=-5.
var pulse=0
var mistakes=0
var remaining=0.
var flash=.0
var response=""
var index=0
var total:int:
    get:return int(SITES[active.id][7]) if active else 0
var site_name:String:
    get:return SITES[active.id][2] if active else ""
var window:float:
    get:
        if Wild.settings.difficulty=="Story":return .237
        var ease=minf(.079,float(mistakes)*.021)
        return ease+(.112 if Wild.settings.difficulty=="Wild" else .163)
var period:float:
    get:
        if not active:return 2.
        var rhythm=float(SITES[active.id][8])
        var variation=[1.,.837,1.124,.776][mini(index,3)]
        return rhythm*variation*(1.14 if Wild.settings.difficulty=="Story" else 1.)
var at:float:
    get:return clampf(time/period,.0,1.)
var open:bool:
    get:return active and progress()>=1.-window
var assisted:bool:
    get:return Wild.settings.difficulty=="Story" or mistakes>=4

static func apply(g:Dictionary,id:String):
    if not id in SITES:return
    var d=SITES[id]
    Wild.style(g,d[3])
    g.form.motif=d[4]
    g.patternScale=d[5]
    Mark.store(g,d[6])

func populate(w):
    var rng=RandomNumberGenerator.new()
    rng.seed=29761347
    for id in SITES:
        var d=SITES[id]
        var origin:Vector2=d[0]
        var kind:String=d[1]
        var pack=[]
        var initial=rng.randf_range(-PI,PI)
        for i in COUNT:
            var k=w.fauna[kind].size*[.91,1.017,.797][i]
            var yaw=initial+TAU*i/COUNT+.218*i
            var anchor=spot(origin,yaw,2.72+1.13*k)
            var tag="shoal_%s_%d"%[id,i]
            var a=w.make_animal({"id":tag,"kind":kind,"x":anchor.x,"z":anchor.y,
                "yaw":Wild.aim(origin-anchor),"size":k,"seed":rng.randf(),"timer":rng.randf_range(.37,2.8)})
            a.order=i
            a.garden=id
            a.role="forager"
            a.mode="graze"
            a.grazing=1.
            a.bearing=yaw
            pack.append(tag)
        fans[id]={"tag":"shell","id":id,"pos":origin,"group":pack,"angle":initial}

static func spot(center:Vector2,bearing:float,d:float)->Vector2:
    var candidate=center
    var best=INF
    for j in 13:
        var offset=(1. if j%2 else -1.)*float((j+1)>>1)*.321
        var point=center+Wild.dir(bearing+offset)*(d if j<9 else .83*d)
        var y=Wild.soil(point)
        var walk=Wild.resolve(point,.681,y+.1)
        var cost=absf(y-Wild.floor_at(center))+9.*maxf(.0,-y-.061)+5.*point.distance_to(walk)+.218*absf(offset)
        if cost<best:
            candidate=walk
            best=cost
            if cost<.172:break
    return candidate

func feed(w,a:Dictionary,dt:float):
    # Leave the clearing open for the player. The other two lift their
    # heads as the leading forager calls, then the group settles again.
    var f=fans[a.garden]
    var gap=w.player.pos-a.pos
    var visitor=not w.tailwind.active and w.player.pos.distance_squared_to(f.pos)<14.*14.
    var watch=visitor and (not active.is_empty() and f.id==active.id or a.order==0 and w.b.speed>1.3)
    var yield_path=visitor and gap.length()<(2.02+.582*a.size) and (w.b.speed>.4 or watch)
    if a.timer<=0. or yield_path:
        if yield_path:
            a.goal=spot(f.pos,Wild.aim(a.pos-f.pos)-signf(gap.cross(a.pos-f.pos)+.0001)*1.19,5.8+a.seed)
            a.timer=3.1
        elif a.mode in ["graze","idle","watch"]:
            var rotation=.71*sin(w.p.elapsed*.264+a.seed*37.)
            a.goal=spot(f.pos,a.bearing+rotation,2.81+a.size*(1.+2.*sin(.224*w.p.elapsed+a.seed)*sin(1.2*a.seed)))
            a.timer=4.14
        else:
            a.goal=a.pos
            a.timer=1.76+3.*a.seed
    if a.pos.distance_squared_to(f.pos)>9.*9. or a.stuck>.984:
        a.goal=a.home
        a.timer=3.7
        a.stuck=.0
    if yield_path and (a.pos-a.goal).dot(gap)>.0:
        w.separate(a,w.player.pos,2.23+.578*a.size,dt*2.)
    if (a.pos.distance_squared_to(a.goal)>.467 or yield_path) and not (watch and not yield_path and a.mode=="watch"):
        a.mode="walk"
        w.walk(a,Wild.aim(a.goal-a.pos),2.68 if yield_path else 1.27,dt)
    else:
        a.mode="watch" if watch else "graze"
        a.yaw=lerp_angle(a.yaw,Wild.aim((w.player.pos if watch else f.pos)-a.pos),1.-exp(-dt*3.27))
        w.idle(a,dt)

func eligible(w)->bool:
    return not w.b.swim and w.b.jump<1.82 and not w.down and not w.duet and not w.trial and not w.ranges.job and not w.tailwind.active and w.battle<=0. and not w.epic.music

func nearest(w)->Dictionary:
    var best=INF
    var choice={}
    for f in fans.values():
        if f.id in w.p.get("shells",[]):continue
        var d=w.player.pos.distance_squared_to(f.pos)
        if d<best:
            best=d
            choice=f
    return choice

func marker(w)->Dictionary:
    var f=nearest(w)
    if not f:return {}
    return {"pos":f.pos,"title":"Shell garden","icon":"shell","color":TINT,"id":f.id}

func live(w,f:Dictionary)->bool:
    return f.get("id") in fans and f.id not in w.p.shells and eligible(w)

func attempt(w,f:Dictionary):
    if active:tap(w);return
    if not live(w,f) or not is_same(f,fans[f.id]) or w.player.pos.distance_to(f.pos)>REACH:return
    w.cancel_route()
    w.started=true
    w.selected={}
    w.near=f
    pulse=0
    mistakes=0
    last=-6.
    index=0
    time=.0
    remaining=.0
    flash=.0
    response=""
    active=f
    w.reached_object(f)
    w.player.yaw=Wild.aim(f.pos-w.player.pos)
    if not Wild.settings.reduce_motion:w.emit("face",{"at":f.pos,"duration":.836,"duo":true})
    chime(w)
    w.b.safe=maxf(3.,w.b.safe)

func progress()->float:
    # Closes briefly before gradually fanning towards the next
    # echo. Each complete miss waits for a new beat, with no fruit cost.
    if remaining>0.:return 0.
    return 1.-2.*absf(at-.5)

func chime(w):
    var a=w.actors.get(active.group[index%COUNT])
    if a and not a.ally and w.live(a) and a.pos.distance_to(active.pos)<11. and not a.aggro:
        a.sing=.66
        a.yaw=Wild.aim(active.pos-a.pos)
        w.Calls.imitate(w,a,index,PITCH[index],.681)
    w.sound("chime",PITCH[index%4],.382,active.pos)

func tap(w):
    if not active or not valid(w):cancel();return
    if remaining>0. or w.clock-last<.157:return
    last=w.clock
    if not open:
        # Do not let a single early press spoil a later, timely answer.
        if response!="miss":mistakes+=1
        response="miss"
        flash=.43
        w.sound("tap",.77,.33)
        return
    var count=total
    index+=1
    w.b.sing=.674
    w.Calls.imitate(w,w.player,index-1,PITCH[index-1],.349 if index==count else .584)
    w.ring(active.pos,TINT,1.47,.501)
    if index==count:
        var id=active.id
        w.p.shells.append(id)
        w.gain(PRIZE,active.pos,false)
        w.b.happy=1.462
        w.b.safe=maxf(2.,w.b.safe)
        w.pop(active.pos,"pollen",16,1.12)
        w.sound("nacre",1.,.91)
        w.record("Found "+site_name+"   ·   Shell garden","shell")
        w.banner(site_name,"Paint   ·   Shell colors     +%d DNA"%PRIZE,"shell")
        touched=active
        collecting=1.62
        cancel()
        w.refresh_goals()
        w.context()
        w.save()
        return
    response="hit"
    flash=.438
    remaining=.414
    time=.0
    pulse=0

func cancel():
    active={}
    time=.0
    last=-5.
    pulse=0
    index=0
    response=""
    flash=.0
    remaining=.0

func valid(w):
    return active and live(w,active) and w.player.pos.distance_to(active.pos)<=RANGE

func step(w,dt:float):
    if collecting>0.:
        collecting=maxf(.0,collecting-dt)
        if collecting<=0.:touched={}
    if not active:return
    if not valid(w):
        cancel()
        return
    flash=maxf(.0,flash-dt)
    if remaining>0.:
        remaining=maxf(.0,remaining-dt)
        if remaining<=0.:chime(w)
        return
    var now=period
    time+=dt
    if pulse==0 and open:
        pulse=1
        w.sound("pearl",PITCH[index%4],.412,active.pos)
        w.pop(active.pos,"spark",4,.663)
    if assisted:time=minf(.5*now,time)
    if time<now:return
    time-=now
    pulse=0
    mistakes+=1
    chime(w)

