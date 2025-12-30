extends RefCounted
# The lakes interrupt two of the long routes across the island. Residents
# belong to the water, independent of the objective and approach direction.
# They remain real animals in the field guide, available for a duet or hunt.
const CHANNELS=[
    [Vector2(-117.,-81.),Vector2(-.76,-.65),21.,7.],
    [Vector2(-205.,-154.),Vector2(-.77,-.64),24.,9.]
]
const WADERS=[
    [Vector2(-378.,-101.),.4421],[Vector2(-374.,-103.),.3203],
    [Vector2(-238.,-167.),1.669],[Vector2(-236.,-157.),2.248]
]
var welcomed={}
var pull=.0

static func shoal(path:Array,t:float)->Vector2:
    return path[0]+path[1]*(path[2]*cos(t))+path[1].orthogonal()*(path[3]*sin(t))

func populate(w):
    for i in CHANNELS.size():
        for n in 2:
            var path=CHANNELS[i]
            var phase=1.12+PI*n+i*.91
            var at=shoal(path,phase)
            var tip=shoal(path,phase+.1)
            var a=w.make_animal({"id":"current_%d_%d"%[i,n],"kind":"skerry","x":at.x,"z":at.y,
                "seed":fposmod(.763+.313*n+.514*i,1.),"size":1.23-.196*n,"timer":.0,"yaw":Wild.aim(tip-at)})
            a.inlet=i
            a.order=n
            a.channel_t=phase
            a.swim=true
            a.wet=1.
            a.raise=.0
    for i in WADERS.size():
        var cue=WADERS[i]
        var a=w.make_animal({"id":"fisher_"+str(i),"kind":"reed","x":cue[0].x,"z":cue[0].y,
            "seed":fposmod(.327+i*.427,1.),"size":1.18-.122*(i%2),"timer":.0,"yaw":cue[1]})
        a.wading=i
        a.fishing=false
        a.alarm=.0

func step(dt:float):
    # Retain only enough impulse to cover the interval between AI ticks.
    pull=maxf(.0,pull-dt)

func steer(w,a:Dictionary,dist:float,dt:float)->bool:
    if a.ally or a.tame>0. or a.pain>0. or a.venom>0.:return false
    if a.has("inlet"):
        if a.home.distance_squared_to(CHANNELS[a.inlet][0])>2704.:return false
        swim(w,a,dist,dt)
    else:
        if a.home.distance_squared_to(WADERS[a.wading][0])>144.:return false
        fish(w,a,dist,dt)
    return true

func swim(w,a:Dictionary,dist:float,dt:float):
    var path=CHANNELS[a.inlet]
    var here=w.player.pos
    var direction=Wild.dir(w.player.yaw)
    # Close on the flanks and follow the swimmer with a little lead.
    # Avoid shadowing a player who has left the lake or turned to fight.
    var follow=dist<28. and w.b.swim and w.b.moving>.4 and not w.battle and not w.trial and not w.ranges.job and here.distance_squared_to(path[0])<39.*39.
    var target=shoal(path,a.channel_t)
    if follow:
        var side=-1. if a.order else 1.
        var lead=here+direction.orthogonal()*(side*(3.36+.53*sin(w.clock*1.36)))+direction*(3.92+a.seed)
        if Wild.soil(lead)<-.27:target=lead
        else:follow=false
    if not follow and target.distance_squared_to(a.pos)<1.47:
        a.channel_t=wrapf(a.channel_t+.21,.0,TAU)
        target=shoal(path,a.channel_t)
    a.mode="walk"
    var gap=target.distance_to(a.pos)
    var speed=clampf(1.32+gap*1.11,1.61,7.96) if follow else clampf(gap*.91,1.341,2.032)
    if dist<2.:speed*=.66
    if gap>.42:w.walk(a,Wild.aim(target-a.pos),speed,dt,4.41)
    else:w.idle(a,dt)
    if not follow or dist>9. or not a.swim:return
    if direction.dot(Wild.dir(a.yaw))<.25:return
    pull=.25
    if a.inlet not in welcomed:
        welcomed[a.inlet]=true
        a.sing=.38
        w.Calls.utter(w,a,.6)
        w.toast("Swim beside the reef snakes for speed","waves",w.ICE)
        if not w.p.wake:
            w.p.wake=true
            w.record("Swam in the wake of a reef snake","waves")
            w.save()
    a.raise-=dt
    if a.raise<=0. and a.pace>2.7:
        a.raise=.79+.34*a.seed
        var at=a.pos-Wild.dir(a.yaw)*a.size
        if Wild.soil(at)<-.22:w.pop(at,"splash",4,.42)

func fish(w,a:Dictionary,dist:float,dt:float):
    var pair=a.wading%2
    var spot=WADERS[a.wading]
    var bank=spot[0]
    var face=spot[1]
    var time=fposmod(w.clock+pair*4.83+floori(a.wading/2.)*2.6,9.66)
    a.alarm=maxf(.0,a.alarm-dt)
    if dist<2.:
        a.mode="walk"
        w.walk(a,Wild.aim(a.pos-w.player.pos),2.34,dt)
        a.fishing=false
        return
    if bank.distance_squared_to(a.pos)>.15:
        w.broods.go(w,a,bank,"walk",1.558,dt,.32)
        a.fishing=false
        return
    w.idle(a,dt)
    if time>=4.83:
        a.mode="watch"
        var heading=Wild.aim(w.player.pos-a.pos) if dist<12. else face+sin(time)*.88
        a.yaw=lerp_angle(a.yaw,heading,1.-exp(-2.15*dt))
        if dist<10. and a.alarm<=0.:
            a.sing=.41
            a.alarm=31.
            w.Calls.utter(w,a,.54)
        return
    a.yaw=lerp_angle(a.yaw,face,1.-exp(-3.77*dt))
    a.mode="graze" if time>2.81 and time<3.66 else "idle"
    if time<2.81:a.fishing=false
    elif time>=3.34 and time<3.66 and not a.fishing:
        a.fishing=true
        a.bite=.381
        if dist<24.:
            var at=a.pos+Wild.dir(a.yaw)*1.3*a.size
            w.pop(at,"splash",7,.4)
            w.sound("splash",1.28,.49,at)

