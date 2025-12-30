extends Node3D
# Feed the same edited skeletons, poses and world-space water levels to
# the contact layer that a live population sends after its animation tick.
const World=preload("res://simulation/simulation.gd")
const Beast=preload("res://actors/beast.gd")
const Founders=preload("res://simulation/founders.gd")
const Design=preload("res://simulation/designs.gd")
const Streams=preload("res://simulation/streams.gd")
const Surf=preload("res://shaders/water.gdshader")
const Film=preload("res://shaders/whitewater.gdshader")
const START=Vector2(-21.,8.7)
const SEA=Vector2(-8.,-13.)
const Tracks=preload("res://world/footprints.gd")
var trails=Tracks.new()
var waves
var w:World
var models={"hero":null,"visible_animals":[],"models":{},"family":[]}
var ground={"waves":ShaderMaterial.new(),"cascades":{"river":ShaderMaterial.new(),"flow":ShaderMaterial.new(),
    "cataracts":{"surface":ShaderMaterial.new()},"posed_contacts":false}}
var checks=0
var failures=0
var planted=0
var clear=0
var lifted=0
var sprayed=0
var cues=0
var max_cues=0
var wet_frame=0

func check(value:bool,what:String):
    checks+=1
    if not value:
        failures+=1
        push_error(what)

func animal(g:Dictionary)->Beast:
    var b=Beast.new(false)
    b.r=Beast.Sculpt.new().rig_only(g,0)
    b.g=b.r.g
    b.browser.fit(b.r)
    for i in b.r.joint_count:b.pose.append(Transform3D.IDENTITY)
    b.ground_enabled=true
    return b

func walk(b:Beast,p:Vector2,t:float,run=.0,swim=false):
    b.position=Wild.point(p)
    b.surface_y=Wild.floor_at(p)
    b.phase=t*TAU/(lerpf(1.887,3.219,run)*b.r.length_factor*b.scale.y)
    b.walking=1.
    b.run=run
    b.swimming=swim
    b.animate(w.clock)

func place(design:Dictionary,origin=START):
    if models.hero:models.hero.free()
    models.hero=animal(design)
    models.visible_animals.clear()
    models.models.clear()
    trails.reset()
    w.settle(origin)
    w.events.clear()
    planted=0
    clear=0
    lifted=0
    sprayed=0
    cues=0
    max_cues=0
    wet_frame=0

func advance(at:Vector2,dt:float):
    w.player.pos=at
    w.clock+=dt
    trails.step(w,models,dt,.0,false)
    var count=0
    for event in w.events:
        if event.event=="sound" and event.id=="splash":
            count+=1
            if event.at.is_finite() and event.gain<.49 and event.pitch<1.35:cues+=1
    max_cues=maxi(max_cues,count)
    w.events.clear()
    if waves.visible:sprayed+=1
    for row in waves.hits:
        if row.age>.0:continue
        if row.stroke>.0:planted+=1
        if row.stroke<.0:lifted+=1
        var p=Wild.pos(row.at)
        var target=maxf(.0,Streams.waterline(p))
        if not row.at.is_finite() or absf(row.at.y-target)>.001 or target<Wild.soil(p)+.011:clear+=1
    if waves.hits:wet_frame+=1

func cross(g:Dictionary,hz:int,pace:float,at=START):
    place(g,at)
    var delta=1./hz
    for i in ceili(7./pace*hz):
        var d=i*pace*delta
        var p=at+Vector2(.0,d)
        walk(models.hero,p,d,smoothstep(3.9,6.1,pace))
        advance(p,delta)
    print("  ",g.foundation," ",hz," Hz   wet ",wet_frame,"  down ",planted,"  up ",lifted,"  sound ",cues,"  spray ",sprayed)
    check(planted>=3 and wet_frame>5,"visibly wades at "+str(hz)+" Hz")
    check(not clear,"level and bank clipping")
    check(cues>0 and max_cues<=1 and cues<=planted,"bounded spatial cues")
    check(sprayed>0 and waves.hits.size()<=waves.LIMIT,"recycled spray geometry")
    check(not waves.sea.active and waves.stream.active>0,"fresh water film only")
    check(ground.cascades.river.get_shader_parameter("wet_count")==waves.stream.active,"Longwater uniform count")
    check(ground.cascades.flow.get_shader_parameter("wet_origin")==ground.cascades.river.get_shader_parameter("wet_origin"),"shared stream contacts")

func founders():
    var g=Founders.design("stalker")
    for hz in [17,30,60]:
        cross(g,hz,3.77)
    g=Founders.design("piper")
    g.gait="wade"
    cross(g,30,4.7,Vector2(-19.4,8.7))
    check(lifted>0,"foot draws droplets from the shallows")
    g=Founders.design("littoral")
    var leg=Design.ornament("strider",true,0)
    leg.limb.merge({"sole":"web","digits":3,"paw":1.241,"turn":.223},true)
    g.decorations.append(leg)
    cross(g,30,5.2)
    var row=waves.walkers["player"]
    check(row.toes.size()==2,"extra mirrored legs carry the whole animal")
    for slot in models.hero.r.living:
        if not slot.has("chain"):continue
        var toe=row.toes[slot.index+3]
        check(toe.pose==slot.chain.palm,"uses the edited sole transform")
        check(toe.reach.is_equal_approx((slot.chain.shoe.left+slot.chain.shoe.right)*.397),"outsole reach includes claws")
    var stamp=waves.hits.back().age
    var t=waves.elapsed
    trails.step(w,models,.0,.8,false)
    check(waves.hits.back().age==stamp and waves.elapsed==t,"photo freezes pressure and airborne drops")
    models.hero.walking=.0
    for i in 55:advance(w.player.pos,.03)
    check(not waves.hits and not waves.visible and not waves.stream.active,"pressure and foam dissipate")
    check(ground.cascades.river.get_shader_parameter("wet_count")==0,"shader retires all entries")
    check(ground.cascades.posed_contacts,"single owner for stream ripples")

func slide():
    var g=Founders.design("littoral")
    place(g)
    for i in 54:
        var p=START+Vector2(.0,i*.092)
        walk(models.hero,p,i*.092)
        advance(p,1./30.)
    check(wet_frame>32 and not planted and not lifted,"continuous wake for limbless walker")
    check(not clear and cues>0 and cues<13,"legless body displaces the surface")
    place(Founders.design("stalker"),SEA)
    w.b.swim=true
    for i in 41:
        var p=SEA+Vector2(.0,-i*.054)
        walk(models.hero,p,i*.054,.0,true)
        advance(p,1./30.)
    check(waves.sea.active>0 and not waves.stream.active and not clear,"swimming eddies on sea only")
    check(wet_frame>23 and not trails.own,"no ordinary tracks while swimming")
    check(ground.waves.get_shader_parameter("wet_count")==waves.sea.active,"sea uniform count")
    check(water_sounds(),"paired sound and attenuation")
    trails.reset()
    check(not waves.heard(w.player.pos,w.clock) and not waves.walkers,"reset and fallback on recall")

func water_sounds()->bool:
    if not w.water_step.is_valid():return false
    return w.water_step.call(w.player.pos,w.clock) and not w.water_step.call(w.player.pos+Vector2(14.,.0),w.clock) and not w.water_step.call(w.player.pos,w.clock+.36)

func wildlife():
    var g=Founders.design("stalker")
    for ally in [false,true]:
        place(g)
        models.hero.walking=.0
        var data={"id":"a0","pos":START,"asleep":false,"ally":ally,"role":"wild","mode":"walk","kind":"puffle","swim":false}
        var other=animal(g)
        other.scale=Vector3.ONE*.813
        models.models[data.id]={"beast":other}
        models.visible_animals=[data]
        for i in 63:
            data.pos=START+Vector2(.0,i*.084)
            walk(other,data.pos,i*.084)
            advance(START,.033)
        check(planted>1 and waves.hits and not clear and cues>0,"wild and allied footsteps displace water")
        check(ally==(not trails.wildlife),"ally makes no scent tracks")
        check(not waves.heard(w.player.pos,w.clock),"wildlife cannot suppress player cues")
        check(waves.hits.all(func(h):return not h.hero),"wildlife quota")
        data.flight=true
        advance(START,.033)
        check(not data.id in waves.walkers,"ignore flying animals")
        other.free()
    place(g)
    var wet=Wild.settings.reduce_motion
    Wild.settings.reduce_motion=true
    for i in 42:
        var p=START+Vector2(.0,i*.107)
        walk(models.hero,p,i*.107)
        advance(p,.033)
    Wild.settings.reduce_motion=wet
    check(wet_frame>24 and not sprayed,"motion setting leaves a gentle surface wave")
    advance(Vector2(533.,-412.),.033)
    check(not waves.hits and not waves.visible,"teleport clears all water contacts")

func cadence():
    var g=Founders.design("stalker")
    for pace in [1.56,3.97,6.89]:
        place(g)
        w.auto_walk=Vector2(.0,1.)
        w.sprinting=pace>5.
        w.player.yaw=.0
        w.player.model=g
        w.refresh_stats()
        var count=0
        var near=0
        var phase=w.steps_taken
        var nearest=INF
        var prev=-1.
        var from_foot=0
        var event_trace=[]
        for i in 320:
            if w.player.pos.y>16.2:break
            w.b.speed=pace
            w.clock+=.025
            w.move(.025)
            var p=w.player.pos
            var b=models.hero
            b.position=Wild.point(p)
            b.phase=w.b.stride
            b.walking=w.b.moving
            b.run=w.b.run
            b.swimming=w.b.swim
            b.surface_y=w.b.ground
            b.animate(w.clock)
            trails.step(w,models,.025,.0,false)
            for event in w.events:
                if event.event!="sound" or event.id not in ["splash","step"]:continue
                event_trace.append(str(snappedf(w.clock,.001))+(" foot" if event.at.is_finite() else " ground" if event.id=="step" else " water"))
                count+=1
                if event.at.is_finite():from_foot+=1
                if w.clock-prev<.082:near+=1
                nearest=minf(nearest,w.clock-prev)
                prev=w.clock
            w.events.clear()
        print("  wet cadence ",pace," m/s  ",count," cues, ",from_foot," posed  ",near," close, ",nearest," s minimum  ",w.steps_taken-phase," strides")
        if near>0:print("  ",event_trace)
        check(count>2 and count*2>=w.steps_taken-phase,"wading cues retain cadence")
        check(from_foot>0,"posed sound reaches the live simulation")
        check(not near,"avoid coincident hero splashes")
    w.auto_walk=Vector2.ZERO
    w.sprinting=false

func nursery():
    place(Founders.design("littoral"))
    models.hero.walking=.0
    var cub=animal(Founders.design("stalker"))
    cub.scale=Vector3.ONE*.46
    models.family=[cub]
    w.p.nursery=1
    for i in 56:
        var d=i*.052
        walk(cub,START+Vector2(.0,d),d)
        advance(START,.033)
    check(planted>1 and not trails.wildlife,"yearling wades without leaving a scent track")
    check(waves.walkers.has("kin0"),"yearling owns its spray")
    cub.visible=false
    advance(START,.033)
    check(not waves.walkers.has("kin0"),"a hidden cub releases its contact state")
    models.family=[]
    w.p.nursery=0
    cub.free()

func torrents():
    for row in [[0,151],[1,95]]:
        var river=Streams.falls[row[0]]
        var path=river.path
        place(Founders.design("stalker"),path[row[1]])
        var b=models.hero
        for i in 46:
            var j=row[1]-i/2
            var p=path[j].lerp(path[j-1],.5 if i%2 else .0)
            b.rotation.y=Wild.aim(path[j-1]-path[j])
            walk(b,p,.126*i)
            advance(p,1./30.)
        check(wet_frame>11 and planted>1 and not clear,river.title+" reaches the feet")
        check(waves.falls.active>0 and not waves.stream.active,river.title+" directs only to its water sheet")
        check(ground.cascades.cataracts.surface.get_shader_parameter("wet_count")==waves.falls.active,river.title+" close material")

func leaving():
    place(Founders.design("stalker"))
    var points=[]
    var saturation=.0
    var faded=false
    var before=0
    var b=models.hero
    b.rotation.y=PI*.5
    for i in 105:
        var d=i*.122
        var p=START+Vector2(d,.0)
        walk(b,p,d)
        advance(p,.033)
        for n in range(before,trails.own.size()):
            var mark=trails.own[n]
            if Streams.wet(Wild.pos(mark.pose.origin)):continue
            var amount=1.-mark.press.a
            saturation=maxf(saturation,amount)
            if saturation>.1 and amount==.0:faded=true
            points.append(snappedf(amount,.001))
        before=trails.own.size()
    check(saturation>.21 and faded,"first prints after a ford darken, then dry")
    check(not waves.hits and not waves.visible,"no spray across dry grass")
    if saturation<.21:print("Moisture ",points)

func crowd():
    place(Founders.design("stalker"))
    for f in 32:
        var p=START+Vector2(.0,f*.081)
        walk(models.hero,p,f*.081)
        advance(p,.03)
    var walker=waves.walkers["player"]
    var before=waves.hits.size()
    var other=waves.Walker.new()
    other.size=.851
    other.origin=START+Vector2(9.,.0)
    var at=Vector3(other.origin.x,.0,other.origin.y)
    for i in 34:
        waves.wave(other,at,Vector2(.0,2.),.16,.427,.0)
    check(waves.hits.size()==waves.LIMIT and waves.hits.filter(func(h):return h.hero).size()==before,"herd cannot erase hero")
    var goal=START+Vector2(.34,.81)
    waves.wave(walker,Vector3(goal.x,Streams.waterline(goal),goal.y),Vector2(.0,2.),.18,.963,1.)
    check(waves.hits.size()==waves.LIMIT and waves.hits.back().hero,"player stride can replace a distant wake")
    waves.finish(w)
    trails.reset()

func budget():
    trails.reset()
    var m=waves.multimesh
    var cost=m.mesh.surface_get_array_index_len(0)/3*m.instance_count
    check(cost<1000 and m.mesh.get_surface_count()==1,"one draw, triangle cap")
    print("  Maximum wet batch ",cost," triangles")
    var far=Vector2(774.,-322.)
    for i in 48:
        trails.leave(Transform3D(Basis.IDENTITY,Wild.point(far+Vector2(i*.81,.0))),1,1.,0)
    trails.refit()
    var box=trails.multimesh.custom_aabb
    check(box.has_point(Wild.point(far)) and box.has_point(Wild.point(far+Vector2(38.,.0))),"contiguous tracks outside the nursery")
    check(box.size.x<64. and not box.has_point(Vector3.ZERO),"local bounds")

func _ready():
    Streams.setup()
    w=World.new()
    w.started=true
    ground.cascades.river.shader=Film
    ground.cascades.flow.shader=Film
    ground.waves.shader=Surf
    ground.cascades.cataracts.surface.shader=preload("res://shaders/cataract.gdshader")
    add_child(trails)
    trails.setup(Wild.relief_texture(),Wild.noise_map(),ground)
    waves=trails.splash
    w.water_step=waves.heard
    founders()
    slide()
    wildlife()
    cadence()
    nursery()
    torrents()
    leaving()
    crowd()
    budget()
    models.hero.free()
    trails.free()
    check(not w.water_step.is_valid(),"scene teardown returns ownership")
    print("Water contact ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures>0 else 0)
