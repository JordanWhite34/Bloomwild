extends RefCounted

# These are ridges and dry lanes through the actual groves. Offsets are
# measured across the line between the two nests at evenly spaced points.
# Each home sends a single family, leaving another parent and young behind.
const TRAILS={
    "den1":["den0","cinder",1.,[0.,.38,.6,.12,0.]],
    "den3":["den4","cinder",-1.,[0.,.33,1.89,2.94,0.]],
    "den5":["den6","vesper",-1.,[0.,-.3,-.75,-1.81,0.]],
    "den9":["den10","vesper",-1.,[0.,-.44,-2.46,-2.1,-.96,-.8,-.52,-.38,0.]],
    "den15":["den16","cinder",1.,[0.,2.58,2.27,1.18,.33,-.79,-1.79,-.39,0.]],
    "den18":["den17","vesper",-1.,[0.,0.,0.]]
}
const LURE=9.
const HELP_TIME=7.
const GAP=132.
var settlers={}
var next_offer=19.

func adults(w,den:Dictionary)->Dictionary:
    for i in range(den.adults.size()-1,-1,-1):
        var a=w.actors[den.adults[i]]
        if a.ally or not w.live(a) or a.aggro>0. or a.venom>0. or a.stagger>0.:continue
        if a.pos.distance_squared_to(den.pos)<144.:return a
    return {}

func family(w,id:String)->Array:
    if w.p.stage<1 or id not in TRAILS or id in settlers:return []
    var d=w.ranges.dens[id]
    if d.young.size()<2 or d.adults.size()<2:return []
    var parent=adults(w,d)
    var child=w.actors[d.young.back()]
    var host=adults(w,w.ranges.dens[TRAILS[id][0]])
    if not parent or not host or not w.live(child):return []
    return [parent,child,host]

func invite(w):
    var r=w.ranges
    var seeking=w.p.tracked_goal>=0 and w.guide.get("kind")=="passage" and w.guiding
    if w.p.stage<1 or (not seeking and (w.p.elapsed<next_offer or r.offer)) or w.trial or r.job or w.battle>0. or w.down:return
    var best=56. if seeking or (w.p.stage>=3 and w.b.moving>.25) else 23.
    if best>23. and r.far_calls(w):best=81.
    var id=""
    for key in TRAILS:
        if key in settlers or key not in r.available_jobs:continue
        if r.available_jobs[key]=="passage" or key==r.overnight:continue
        var d=r.dens[key].pos.distance_to(w.player.pos)
        if d<best and family(w,key):
            best=d
            id=key
    if not id:return
    var home=r.dens[id]
    r.available_jobs[id]="passage"
    r.resume_offer(w,id,26.)
    r.next=maxf(31.,r.next)
    next_offer=w.p.elapsed+GAP
    var parent=adults(w,home)
    parent.sing=.97
    var child=w.actors[home.young.back()]
    child.sing=.72
    w.sound("call",1.13,.62,parent.pos)
    w.sound("peep",1.08,.41,child.pos)

# Remember the same local offer between visits, including its rest period.
# In-progress encounters are never saved, just like the ordinary den jobs.
func invitations(w)->Dictionary:
    var ids=[]
    for key in TRAILS:
        if w.ranges.available_jobs.get(key)=="passage":ids.append(key)
    var wait=maxf(0.,next_offer-w.p.elapsed)
    if ids or wait>0. and next_offer>19.:return {"nests":ids,"wait":wait}
    return {}

func resume(w,saved):
    if not saved is Dictionary or w.p.stage<1:return
    var wait=saved.get("wait")
    if (wait is float or wait is int) and is_finite(wait):
        next_offer=maxf(19.,w.p.elapsed+clampf(wait,.0,GAP))
    var ids=saved.get("nests")
    if not ids is Array:return
    for id in ids.slice(0,TRAILS.size()):
        if id is String and id in TRAILS and not id in settlers and id in w.ranges.available_jobs:
            w.ranges.available_jobs[id]="passage"

func memory(w,id:String)->String:
    for key in settlers:
        var other=TRAILS[key][0]
        if id==key:return "A family moved to "+w.ranges.dens[other].title
        if id==other:return "New family from "+w.ranges.dens[key].title
    return ""

func brief(w,id:String)->String:
    var to=w.ranges.dens[TRAILS[id][0]]
    var name=w.fauna[TRAILS[id][1]].name
    return "A %s blocks the trail to %s. Sing to lure it away, offer fruit or fight. Earn shelter access at both nests and a starberry patch."%[name,to.title]

func place(j:Dictionary,s:float,side=.0)->Vector2:
    var lane=j.trail[3]
    var t=clampf(s/j.length,.0,1.)*(lane.size()-1)
    var i=mini(lane.size()-2,floori(t))
    return j.start+j.axis*s+j.flank*(side+lerpf(lane[i],lane[i+1],t-i))

func along(j:Dictionary,p:Vector2)->float:
    return (p-j.start).dot(j.axis)

func stage(j:Dictionary,phase:String,task:String,target:Dictionary,label:String):
    j.phase=phase
    j.prompt=task
    j.info.task=task
    j.target=target
    j.label=label

func start(w,j:Dictionary,group:Array):
    j.info=j.info.duplicate()
    j.trail=TRAILS[j.id]
    j.family=group
    j.start=j.home.pos
    j.dest=w.ranges.dens[j.trail[0]]
    j.length=j.start.distance_to(j.dest.pos)
    j.axis=(j.dest.pos-j.start)/j.length
    j.flank=j.axis.orthogonal()
    j.gate=j.length*.46
    j.stop=place(j,j.gate)
    j.lost=.0
    j.needed=3
    j.reason=""
    for i in group.size():
        var a=group[i]
        w.calm(a)
        a.crossing=i
        a.turn=.0
        a.stuck=.0
        a.asleep=false
    var kind=j.trail[1]
    var at=place(j,j.gate,j.trail[2]*7.61)
    at=Wild.resolve(at,.94,Wild.floor_at(at)+.16)
    var size=w.fauna[kind].size*1.292
    var hunter=w.ranges.spawn(w,kind,"passage_hunter",at,size,"raider")
    hunter.ambush=true
    hunter.yaw=Wild.aim(j.stop-hunter.pos)
    hunter.mode="stalk"
    j.hunter=hunter
    j.actors.append(hunter.id)
    j.family[0].sing=.931
    w.sound("peep",1.02,.78,group[1].pos)
    stage(j,"wait","Press Y to call the family.",group[0],"Call the family")

func call_family(w):
    var j=w.ranges.job
    if w.cooldown.sing>0.:return
    if j.phase=="wait":
        if w.player.pos.distance_to(j.family[0].pos)>w.voice_range+7.:
            w.toast("Move closer to the calling parent","sing")
            return
        w.free_song()
        j.count=1
        j.home=j.dest
        j.family[1].sing=.77
        w.sound("peep",1.18,.72,j.family[1].pos)
        stage(j,"walk","Walk with them. Press Y to follow.",j.dest,j.dest.title)
    elif j.phase in ["guard","lead"]:
        var hunter=j.hunter
        if w.player.pos.distance_to(hunter.pos)>w.voice_range+10.:
            w.toast("Move closer so the hunter can hear you","sing")
            return
        w.free_song()
        hunter.aggro=12.
        hunter.prey="player"
        if j.phase=="lead":return
        hunter.mode="alert"
        hunter.timer=.4
        hunter.turn=.0
        hunter.alert=1.21
        w.sound("warn",.94,.83,hunter.pos)
        var spot=place(j,j.gate,j.trail[2]*13.4)
        spot=Wild.resolve(spot,.71,Wild.floor_at(spot)+.16)
        var lead={"pos":spot,"id":"clear_path"}
        stage(j,"lead","Draw it 9 m away from the family.",lead,"Draw it here")
        w.ring(spot,w.GOLD,2.12,1.267)
    else:
        w.free_song()
        j.family[1].sing=.71
        w.sound("peep",1.17,.66,j.family[1].pos)
        # Stop beside the yearling, out of the two adults' line of sight.
        if j.phase=="walk" and along(j,w.player.pos)<j.gate-4.:
            var at=place(j,j.gate-3.52,-j.trail[2]*2.19)
            at=Wild.resolve(at,.64,Wild.floor_at(at)+.16)
            if along(j,at)<j.gate-4.6 or Wild.soil(at)<-.21:at=j.stop
            w.approach(at)
        else:w.approach(j.dest.pos)

func guard(w,j:Dictionary):
    var hunter=j.hunter
    # Local adults scatter on the first warning. Only the two parents
    # stand their ground. Leave herds, companions and other fights alone.
    if j.phase=="walk":
        for i in w.neighbors(j.stop,7.5):
            var a=w.awake[i]
            if a.role!="wild" or a.has("crossing") or not w.broods.available(a):continue
            if a.pos.distance_squared_to(j.stop)>56.25 or w.fauna[a.kind].temper=="hunter":continue
            a.mode="bolt"
            a.timer=1.89
            a.alert=.74
            a.goal=hunter.pos
    stage(j,"guard","Lure with Y, offer fruit or bite.",hunter,w.fauna[hunter.kind].name)
    j.family[0].sing=.84
    j.family[2].sing=.54
    w.cancel_route()
    w.focus=hunter
    w.encounter_time=9.
    w.emit("face",{"at":hunter.pos,"duration":.48,"duo":false})
    w.sound("warn",.77,.88,hunter.pos)
    w.pop(j.family[0].pos,"dust",8,.36)
    w.toast("The "+j.label+" blocks the path","alert",w.GOLD)

func clear(w,j:Dictionary):
    var hunter=j.hunter
    if hunter.mode!="dead":
        w.calm(hunter)
        hunter.mode="bolt"
        hunter.retreat=8.
        hunter.stagger=.0
        hunter.goal=j.stop
        hunter.turn=.0
        w.sound("growl",1.18,.65,hunter.pos)
    if w.focus.get("id")==hunter.id:w.focus={}
    if w.destination.get("id")==hunter.id:w.cancel_route()
    w.battle=.0
    j.count=2
    j.family[0].sing=.87
    w.sound("trill",1.12,.82,j.family[0].pos)
    stage(j,"home","Reach "+j.dest.title+". Press Y to follow.",j.dest,j.dest.title)
    w.toast("Path clear   ·   "+j.dest.title+" is ahead","nest",w.SAGE)

func step(w,j:Dictionary,dt:float):
    if j.time<=0.:
        j.reason="Time ran out"
        w.ranges.finish(w,false)
        return
    var p=w.player.pos
    var on_path=place(j,clampf(along(j,p),.0,j.length))
    if p.distance_to(on_path)>22.:
        j.lost+=dt
        j.info.task="Return to the trail   ·   %d s"%ceili(HELP_TIME-j.lost)
        if j.lost>=HELP_TIME:
            j.reason="The family lost your scent"
            w.ranges.finish(w,false)
        return
    if j.lost>0.:
        j.lost=.0
        j.info.task=j.prompt
    var parent=j.family[0]
    var kid=j.family[1]
    var hunter=j.hunter
    if j.phase=="walk" and along(j,parent.pos)>j.gate-1.34 and kid.pos.distance_to(j.stop)<5.2:
        if hunter.retreat>0. or hunter.hp<=w.fauna[hunter.kind].health*.54:
            clear(w,j)
            return
        guard(w,j)
    if j.phase in ["guard","lead"]:
        var gap=hunter.pos.distance_to(j.stop)
        if hunter.retreat>0. or hunter.hp<=w.fauna[hunter.kind].health*.54 or j.phase=="lead" and gap>=LURE:
            clear(w,j)
        elif j.phase=="lead":
            if hunter.aggro<=0.:
                guard(w,j)
            else:j.info.task="Draw the hunter away   ·   %d / 9 m"%floori(gap)
    if j.phase=="home" and p.distance_to(j.dest.pos)<5.24:
        if kid.pos.distance_to(j.dest.pos)<5.65 and parent.pos.distance_to(j.dest.pos)<5.89:
            w.ranges.finish(w,true)
        else:j.info.task="Wait here for the family to catch up."
    elif j.phase=="home":j.info.task=j.prompt

# The residents keep their normal feet, collisions and silhouettes. Each
# looks only a few strides ahead on the same lane. Running ahead gives them
# room to accelerate, without snapping them to the player's position.
func stride(w,a:Dictionary,dt:float):
    var j=w.ranges.job
    var s=along(j,a.pos)
    var guide=along(j,w.player.pos)
    var child=a.crossing==1
    var host=a.crossing==2
    var goal=.0
    var side=.0
    var mode="migrating"
    var hunter=j.hunter
    var face=w.player.pos
    match j.phase:
        "wait":
            goal=j.length-2.8 if host else .62 if child else 2.64
            side=-.81 if child else .9
            mode="watch"
        "walk":
            goal=j.gate+2.83 if host else minf(j.gate,guide+4.1)
            if child:goal=minf(goal-1.39,along(j,j.family[0].pos)-1.12)
            side=.6 if host else -.63 if child else .0
        "guard","lead":
            goal=j.gate+(1.89 if host else -1.67 if child else -.47)
            side=j.trail[2]*(-1.03 if child else 1.33 if host else 1.54)
            face=hunter.pos
            mode="shelter" if child else "cover" if host else "guard"
        "home":
            goal=minf(j.length-2.57,guide+4.4)
            if child:goal=minf(goal-.51,along(j,j.family[0].pos)+.69)
            side=1.59 if host else -1.59 if not child else .0
            if host:goal+=.7
    var spot=place(j,clampf(goal,s-3.04,s+3.04),side)
    var to=spot-a.pos
    var speed=clampf(2.82+.37*maxf(.0,guide-s),2.8,7.59)
    if j.phase=="walk" and host:speed=4.82
    if child:speed*=1.156
    if to.length()<.59:
        a.mode="watch" if mode=="migrating" else mode
        w.idle(a,dt)
        w.broods.face(a,face,dt)
        if a.timer<=0. and child:
            a.timer=5.1
            a.sing=.64
            w.sound("peep",1.22,.34,a.pos)
    else:
        a.mode=mode
        w.walk(a,Wild.aim(to),minf(speed,1.16+to.length()*2.35),dt,10.9)

func stalk(w,a:Dictionary,dt:float):
    var j=w.ranges.job
    var close=j.phase in ["guard","lead"]
    var spot=place(j,j.gate,j.trail[2]*(5.47 if close else 7.61))
    if w.broods.go(w,a,spot,"stalk",2.1,dt,.67):
        w.broods.face(a,j.family[0].pos,dt)
        if a.timer<=0. and close:
            a.timer=3.4
            a.bite=.344
            w.sound("growl",.93,.45,a.pos)

# A successful crossing changes both census lists. On load, restore the
# household before applying food cooldowns and the ordinary pack roster.
func settle(w,id:String,parent:Dictionary,loading:bool):
    var old=w.ranges.dens[id]
    var home=w.ranges.dens[TRAILS[id][0]]
    var child=w.actors[old.young.back()]
    settlers[id]=parent.id
    old.adults.erase(parent.id)
    home.adults.append(parent.id)
    old.young.erase(child.id)
    child.order=home.young.size()
    home.young.append(child.id)
    if not loading:home.born=3.74
    for a in [parent,child]:
        a.den=home.id
        var near=home.pos+Wild.dir(home.angle+(1.51 if a==parent else -.53))*(3.17 if a==parent else 1.83)
        a.home=Wild.resolve(near,a.size*.54,Wild.floor_at(near)+.16)
        a.goal=a.home
        if loading:
            a.pos=a.home
            a.y=Wild.floor_at(a.pos)
            a.ground=a.y
        else:a.sing=.843
    var fruit=berry(w,home,old)
    w.foods.append(fruit)
    w.broods.plants.clear()
    if not loading:
        w.pop(fruit.pos,"pollen",12,.87)
        w.ring(fruit.pos,w.SAGE,1.83,.74)
        w.sound("friendly",1.18,.87,fruit.pos)

func berry(w,home:Dictionary,old:Dictionary)->Dictionary:
    var angle=Wild.aim(old.pos-home.pos)
    var q=home.pos
    for i in 14:
        q=home.pos+Wild.dir(angle+.97+i*2.38)*4.72
        if Wild.soil(q)<.12 or not w.broods.clear_path(home.pos,q,.61):continue
        var room=true
        for item in w.foods:
            if not item.temporary and not item.has("source") and item.pos.distance_squared_to(q)<4.:
                room=false
                break
        if room:break
    return {"id":"refuge_"+old.id,"tag":"food","type":"berry","temporary":false,
        "pos":q,"angle":angle,"size":1.213,"timer":.0}

func restore(w,saved):
    for id in TRAILS:
        if not id+"_passage" in w.p.stories:continue
        var choices=w.ranges.dens[id].adults
        var key=saved.get(id) if saved is Dictionary else null
        if not key is String or key not in choices:key=choices.back()
        settle(w,id,w.actors[key],true)

func finish(w,j:Dictionary,won:bool,notify:bool):
    for a in j.family:
        a.erase("crossing")
        a.mode="idle" if won else "walk"
        a.goal=a.home
        a.timer=2.4 if won else 14.
        a.turn=.0
    if won:
        settle(w,j.id,j.family[0],false)
        j.family[2].sing=.91
    elif notify:
        var reason=j.reason if j.reason else "The family turned back"
        w.toast(reason+"   ·   Retry at "+w.ranges.dens[j.id].title,"nest",w.GOLD)
