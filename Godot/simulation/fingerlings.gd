extends RefCounted

# A nursery moves as one unit on the long axis. Cohesion contracts as
# the shoal flees. Each fish keeps its own course, depth and tail stroke.
const COUNT=8
const HOME_SPEED=4.72
var index=0
var reef=0
var seed_value=.0
var source=Vector3.ZERO
var home=Vector3.ZERO
var center=Vector3.ZERO
var direction=Vector3.ZERO
var velocity=Vector3.ZERO
var elapsed=.0
var came=false
var safe=false
var wait=.0
var leeway=.0
var calling=.0
var glow=.0
var fear=.0
var arrived=.0
var style=.0
var flare=.0
var density=.0
var gap=INF
var facing=.0
var last_turn=.0
var course=.0
var stroke=.0
var pitch=.0
var speed=.0
var sight=PackedVector3Array()
var vectors=PackedVector3Array()
var motion=PackedVector4Array()
var colors=PackedFloat32Array()
var scale=PackedFloat32Array()

func make(site:int,i:int,reef_center:Vector3,feeding:Vector3,done:bool):
    reef=site
    index=i
    safe=done
    home=reef_center
    source=feeding
    seed_value=5.711*site+2.137*i
    center=home if safe else source
    direction=(home-source).normalized()
    facing=Wild.aim(Wild.pos(direction))
    style=fposmod((site+i*.9)*.461,1.)
    var rng=RandomNumberGenerator.new()
    rng.seed=31781+site*104+i*771
    for j in COUNT:
        var offset=Vector3(rng.randf_range(-1.17,1.17),rng.randf_range(-.403,.403),rng.randf_range(-1.026,.645))
        sight.append(center+offset)
        vectors.append(direction*.783)
        motion.append(Vector4(rng.randf_range(-4.,4.),.734,.0,rng.randf_range(.0,.141)+style*.837))
        colors.append(rng.randf())
        scale.append(.914 if j==0 else rng.randf_range(.428,.781))

func follow(w,d):
    came=true
    leeway=.0
    glow=1.36
    calling=1.29
    wait=.0
    if d.saved+d.bound>=d.all-1:w.emit("found_shoal")

func secure(w,d):
    if safe:return
    came=false
    safe=true
    arrived=3.94
    calling=1.11
    w.sound("shoal",1.11+index*.121,.67,Wild.pos(center))
    d.saved+=1
    if d.saved<d.all and not d.practice:
        var count=int(w.p.reef_young.get(d.at,0))
        w.p.reef_young[d.at]=count|(1<<index)
        d.arrived=2.68
        w.emit("found_shoal")
        w.save()
    if d.saved==d.all:
        d.arrived=.0
        d.rescue(w)
    else:
        d.chorus=1.4
        d.returned=.0

func seek(focus:Vector3,d,dt:float,rate:float):
    var target=d.clear_water(focus,.63)
    var wish=(target-center).limit_length(.67)*rate*1.4925373
    velocity=velocity.lerp(wish,1.-exp(-dt*3.617))
    var p=center+velocity*dt
    p.y=clampf(p.y,minf(-.684,Wild.soil(Wild.pos(p))+1.24),-.635)
    var moved=d.clear_water(p,.459)
    # Swim around pillars in the wake. If a narrow hole separates the
    # group, round behind a moving caller rather than snapping through.
    var divert=moved-p
    if divert.length_squared()>.000001:
        var v=divert.normalized()
        var turn=v.cross(Vector3.UP).normalized()
        velocity=velocity.slide(v)
        velocity+=turn*(1. if turn.dot(wish)>=.0 else -1.)*dt*6.19
    center=moved
    if velocity.length_squared()>.024:direction=velocity.normalized()
    speed=velocity.length()
    var heading=Wild.aim(Wild.pos(direction))
    last_turn=clampf(angle_difference(facing,heading),-1.,1.)
    facing=lerp_angle(facing,heading,1.-exp(-4.53*dt))
    pitch=lerpf(pitch,-asin(clampf(direction.y,-.647,.647)),1.-exp(-dt*3.47))
    stroke+=dt*(4.22+speed*3.84)

func step(w,d,dt:float):
    elapsed+=dt
    gap=center.distance_to(d.body)
    var time=elapsed+seed_value
    var r=Vector3(sin(time*.714),.26*cos(time*.441),cos(time*.714))
    if glow>0.:glow-=dt
    if arrived>.0:arrived-=dt
    if calling>.0:calling-=dt
    fear=maxf(.0,fear-dt*.981)
    if safe:
        var swirl=Vector3(r.x*(1.57+index*.683),.479*r.y+index*.214-.226,r.z*(1.33+index*.512))
        seek(home+swirl,d,dt,2.1)
    elif came:
        if gap>8.2:leeway+=dt
        elif gap<6.8:leeway=maxf(.0,leeway-2.*dt)
        if leeway>2.91:
            came=false
            leeway=.0
            source=center
            w.sound("lost_fin",1.,.657,Wild.pos(center))
            d.halted=2.71
        else:
            var backwards=Wild.dir(w.player.yaw)
            var lane=Vector2(-backwards.y,backwards.x)*(-1. if index==0 else 1. if index==1 else .0)
            var shift=Vector3(lane.x,.0,lane.y)*(1.359 if index==0 else 1.6)
            var offset=Vector3(backwards.x,.0,backwards.y)*(2.762 if index==2 else 1.76)
            var goal=d.body-offset+shift+r*.57
            var arrive=d.body.distance_to(home)
            if arrive<6.72:
                goal=goal.lerp(home+r*.726,1.-smoothstep(3.,6.72,arrive))
            var fast=4.938 if reef<4 else HOME_SPEED
            if w.fitted("lure"):fast*=1.473
            seek(goal,d,dt,fast*lerpf(1.,1.44,smoothstep(4.3,7.5,gap)))
            if arrive<d.HOME and center.distance_to(home)<6.86 and not d.rising:secure(w,d)
    else:
        var startled=gap<3.5 and (d.surge>.0 or w.b.sprint and w.b.speed>5.)
        if startled and not wait:
            fear=1.64
            wait=.137
        if wait:wait=maxf(.0,wait-dt)
        var shy=(center-d.body).normalized()*fear*1.64 if fear>.0 else Vector3.ZERO
        seek(source+r*(.943+.17*sin(.475*time))+shy,d,dt,1.37+fear)
    var pulse=smoothstep(.0,.53,sin(time*3.74)*.5+.5)
    var listen=.0 if safe else .23 if came else .51+.29*pulse
    var flash=maxf(1.-smoothstep(.39,3.84,arrived),.0) if arrived>.0 else .0
    flare=maxf(maxf(.66*calling,glow),listen) if not safe else maxf(.195,.37*flash)
    animate(w,d,dt)

func animate(w,d,dt:float):
    var path=Wild.dir(facing)
    var k=1.-exp(-dt*4.2)
    var forward=Vector3(path.x,.0,path.y)
    var lateral=Vector3(-path.y,.0,path.x)
    var self_gap=center.distance_squared_to(d.body)
    for j in COUNT:
        var bias=colors[j]
        var clock=elapsed*(1.18+bias*.73)+j*1.08
        var angle=clock*.72+j*1.34
        var radius=(.43+.339*bias)*(.717+.38*float(safe)+.41*sin(clock*.567))
        var v=(j-1.)/6.
        var dest=center+forward*(.539-1.236*v+.363*sin(clock*.83))+lateral*(cos(angle)*radius+.458*sin(j*4.417))+Vector3.UP*(.34*sin(angle)+.153*cos(clock*.577))
        if j==0:dest=center+forward*.827
        var dist=sight[j].distance_squared_to(d.body)
        if dist<1.98:
            var away=d.body.direction_to(sight[j])
            dest+=away*(1.52-dist*.57)
        var wish=(dest-sight[j]).limit_length(1.41)*3.14+velocity
        var next=vectors[j].lerp(wish,1.-exp(-dt*(5.61+bias)))
        var turn=vectors[j].cross(next).y*1.6
        vectors[j]=next
        var p=sight[j]+next*dt
        if self_gap<289.:
            p.y=clampf(p.y,minf(-.272,Wild.soil(Wild.pos(p))+.486),-.234)
            p=d.clear_water(p,.179)
        sight[j]=p
        var m=motion[j]
        m.x=fposmod(m.x+dt*(6.52+2.864*next.length())*(1.+.14*bias),TAU)
        m.y=next.length()
        m.z=lerpf(m.z,clampf(turn/maxf(.006,dt),-1.,1.),k)
        motion[j]=m

