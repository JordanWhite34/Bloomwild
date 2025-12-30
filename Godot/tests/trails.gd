extends Node3D
# Uses real contact transforms from the rig. The simulation stays in memory.
const World=preload("res://simulation/simulation.gd")
const Habitat=preload("res://world/habitat.gd")
const Start=preload("res://simulation/founders.gd")
const Design=preload("res://simulation/designs.gd")
const Trails=preload("res://world/footprints.gd")
const DT=1./30.
const ROAD=Vector2(-2.,1.6)
var w:World
var view=Habitat.new()
var marks=view.signs.tracks
var actors=view.actors
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Trail check failed: "+label)

func place(g:Dictionary,at:Vector2=ROAD):
    w.settle(at)
    w.player.model=g
    w.refresh_stats()
    w.player.yaw=.0
    w.b.safe=90.
    w.b.stride=.0
    actors.grow(w)
    actors.visible_animals.clear()
    marks.reset()
    view.move(DT,true)
    actors.visible_animals.clear()

func advance(i:int,at:Vector2=ROAD):
    w.clock+=DT
    w.player.pos=at+Vector2(.0,i*.128)
    w.b.ground=Wild.floor_at(w.player.pos)
    w.b.y=w.b.ground+w.b.jump
    w.b.moving=1.
    w.b.stride=TAU*i*.128/(1.887*w.stride_scale)
    actors.player(w,DT,true)
    marks.step(w,actors,DT,.0,true)

func walking():
    var g=Start.design("stalker")
    g.joints[0].merge({"sole":"hoof","digits":2,"turn":.45},true)
    g.joints[1].merge({"sole":"rake","digits":5,"nails":"hook"},true)
    g.toeSpread=1.31
    var at=Vector2(7.,-91.)
    place(g,at)
    var hero=actors.hero
    var exact=true
    var roles={}
    var before=0
    var peak=.0
    for i in 61:
        advance(i,at)
        for row in marks.own.slice(before):
            roles[int(row.data.r)]=row.data.g
            var match_foot=false
            for k in hero.r.legs.size():
                var t=hero.transform*hero.pose[18+k]*hero.r.paw_transform(k)
                if not row.pose.is_equal_approx(t):continue
                match_foot=true
                var ankle=hero.transform*(hero.pose[18+k]*hero.r.legs[k].foot)
                var clearance=ankle.y-hero.r.legs[k].foot.y*w.scale
                peak=maxf(peak,absf(clearance-Wild.soil(Wild.pos(ankle))))
            exact=exact and match_foot
        before=marks.own.size()
    check(before>=12 and before<=18,"one impression per landing on sloped ground")
    check(exact and peak<.01,"sole transform and contact height")
    check(marks.sward.live and marks.sward.recent.size()==before,"one press into grass per contact")
    check(marks.sward.written>0 and marks.sward.blades.get_width()==marks.sward.TILE,"shader receives real tracks")
    var uploads=marks.sward.uploads
    check(roles.size()==2 and 13 in roles and roles.get(5,0.)<.0,"cloven hind feet, hooked five-toed forefeet")
    for i in 15:
        w.clock+=DT
        actors.player(w,DT)
        marks.step(w,actors,DT,.0,true)
    check(before==marks.own.size(),"stationary pose")
    check(uploads==marks.sward.uploads,"standing does not refresh grass")
    var weather_clock=marks.sward.now
    view.signs.event({"event":"footstep","swimming":true,"pos":w.player.pos})
    check(not view.signs.ripples.is_empty(),"water ripple retained")
    var time=marks.elapsed
    view.cam.photo=true
    view.signs.step(5.,actors)
    check(marks.elapsed==time and before==marks.own.size() and view.signs.ripples[-1].age==.0,"photo freeze")
    check(weather_clock==marks.sward.now,"freeze every bent blade in photo mode")
    view.cam.photo=false
    w.settle(ROAD)
    view.move(DT,true)
    check(marks.active.is_empty() and marks.multimesh.visible_instance_count==0,"teleport clears trails")
    check(not marks.sward.live and marks.sward.recent.is_empty(),"teleport clears grass")
    for i in 22:advance(i)
    check(not marks.own.is_empty(),"tracks resume after teleport")
    w.clock=.0
    marks.step(w,actors,DT,.0,true)
    check(marks.active.is_empty(),"time reset")
    for i in 22:advance(i)
    marks.step(World.new(),actors,DT,.0,true)
    check(marks.active.is_empty() and marks.states.is_empty(),"restart with new world")

func exclusions():
    place(Start.design("stalker"))
    for mode in ["glide","swim","air","jump"]:
        w.settle(ROAD)
        w.b[mode]=true if mode in ["glide","swim"] else .73
        for i in 30:advance(i)
        check(marks.own.is_empty(),mode)
    w.settle(ROAD)
    for i in 32:advance(i,Vector2(-127.,-62.))
    check(marks.own.is_empty(),"submerged soil")
    var g=Start.design("piper")
    g.joints[0].nails="bare"
    place(g)
    for i in 45:advance(i)
    check(marks.own.size()>=4 and marks.own.all(func(r):return r.data.r==16 and r.data.g==.0),"bare bird feet, no hand impressions")
    g=Start.design("stalker")
    # Paw with three digits is the strider print. Make the main pair
    # distinct even on founders that naturally have three toes.
    g.joints[1].sole="paw"
    g.joints[1].digits=4
    g.decorations.append(Design.ornament("strider",true,0))
    place(g)
    for i in 45:advance(i)
    check(marks.own.any(func(r):return r.data.r==.0),"additional planted legs")
    g.decorations[0].plant=false
    place(g)
    for i in 45:advance(i)
    check(not marks.own.any(func(r):return r.data.r==.0),"additional leg carried off the ground")

func fitted():
    var g=Start.design("littoral")
    var leg=Design.ornament("strider",true,0)
    leg.limb.merge({"sole":"hoof","digits":2,"paw":1.326,"turn":.192},true)
    g.decorations.append(leg)
    place(g)
    var hero=actors.hero
    var matched=true
    var sides={}
    for i in 51:
        var start=marks.own.size()
        advance(i)
        for row in marks.own.slice(start):
            var correct=false
            for slot in hero.r.living:
                if not slot.has("chain") or not slot.chain.planted:continue
                var t=hero.transform*hero.pose[slot.index+3]*slot.chain.palm
                if not row.pose.is_equal_approx(t):continue
                correct=true
                sides[slot.side]=true
            matched=matched and correct
    check(matched and sides.size()==2,"mirrored add-on print frames")
    check(marks.own.size()>=4 and marks.own.all(func(row):return row.data.r==13.),"fitted hooves replace the belly trace")
    leg.size=2.181
    leg.width=2.52
    leg.depth=2.34
    leg.limb.merge({"sole":"bird","digits":4,"paw":1.724,"turn":.781},true)
    place(g)
    for i in 42:advance(i)
    check(marks.own.any(func(row):return row.press.g>0. or row.press.b>0.),"oversize foot spans multiple terrain tiles")
    check(marks.own.all(func(row):return row.data.r==17. and row.pose.is_finite()),"oversize foot keeps the correct toes")

func digits():
    var data=marks.anatomy()
    for k in Trails.SHAPES.size():
        var shape=Trails.SHAPES[k]
        for n in Trails.Joints.DIGITS[shape]:
            var row=k*3+n-Trails.Joints.DIGITS[shape][0]
            var count=0
            for i in 5:
                var toe=data.get_pixel(i,row)
                if Vector2(toe.b,toe.a).length()>.001:count+=1
            check(count==(0 if shape=="hoof" else n),shape+str(n)+" digit table")
    check(data.get_pixel(3,17).a<0.,"backward bird toe")

func slither():
    place(Start.design("littoral"))
    for i in 64:advance(i)
    var continuous=true
    var prev=Vector3.INF
    var width=.0
    for row in marks.own:
        var a=row.pose.origin-row.pose.basis.z*.5
        var b=row.pose.origin+row.pose.basis.z*.5
        if prev.is_finite() and Wild.pos(prev).distance_to(Wild.pos(a))>.0001:continuous=false
        width=maxf(width,absf(b.x-ROAD.x))
        prev=b
    check(marks.own.size()>20 and continuous and width>.09,"continuous sinuous drag")
    check(marks.own.all(func(r):return r.data.r==Trails.BELLY),"no imaginary feet")
    var joined=true
    for i in range(1,marks.own.size()):
        joined=joined and is_equal_approx(marks.own[i-1].press.b+marks.own[i].press.g,1.)
    check(joined,"joined drag segments")
    check(marks.sward.recent.size()==marks.own.size() and marks.sward.recent.all(func(r):return r.slide),"belly moves the grass")
    var n=marks.own.size()
    w.b.swim=true
    for i in range(64,83):advance(i)
    check(n==marks.own.size(),"no swimming drag")
    w.b.swim=false
    w.b.glide=true
    for i in range(83,96):advance(i)
    check(n==marks.own.size(),"no aerial drag")
    w.b.glide=false
    advance(96)
    check(n==marks.own.size(),"no bridge across missing contacts")
    view.signs.event({"event":"recenter"})
    check(marks.active.is_empty(),"recall clears contacts")

func fauna():
    place(Start.design("stalker"))
    w.b.moving=.0
    var sizes={}
    for kind in ["sentinel","drifter","puffle"]:
        var a=w.animals.filter(func(x):return x.kind==kind and x.role!="young" and not x.ally)[0]
        var model=actors.animal(a,a.id)
        a.mode="walk"
        a.weight=1.
        a.run=.0
        a.yaw=.0
        a.swim=false
        a.asleep=false
        actors.visible_animals=[a]
        marks.reset()
        for i in 91:
            w.clock+=DT
            a.pos=ROAD+Vector2(.0,.128*i)
            a.y=Wild.soil(a.pos)
            a.ground=a.y
            a.stride=.128*i*TAU/(1.887*a.size)
            actors.set_pose(w,model,a,1,5.,DT,true)
            marks.step(w,actors,DT,.0,true)
        var role={"sentinel":2,"drifter":3,"puffle":1}[kind]
        check(not marks.wildlife.is_empty() and marks.wildlife.all(func(x):return x.data.a==role),"wild "+kind)
        check(marks.sward.live and marks.sward.recent.size()>0,"field response from "+kind)
        if not marks.wildlife.is_empty():sizes[kind]=marks.wildlife[0].pose.basis.z.length()
        a.ally=true
        marks.step(w,actors,DT,.0,true)
        check(not a.id in marks.states,"ally excluded")
        a.ally=false
        a.flight=true
        marks.step(w,actors,DT,.0,true)
        check(not a.id in marks.states,"flight excluded")
        a.erase("flight")
    check(sizes.get("sentinel",.0)>sizes.get("puffle",INF)*2.7,"giant and prey scale")
    w.scanned=5.4
    marks.step(w,actors,.0,.0,true)
    check(is_equal_approx(marks.ink.get_shader_parameter("sense").w,.7),"sense pulse")
    w.p.level=3
    w.p.fossils=["one","two","three"]
    w.scanned=w.sense_duration-.7
    marks.step(w,actors,.0,.0,true)
    check(is_equal_approx(marks.ink.get_shader_parameter("sense").w,.7),"same wave travel with shell sense")
    marks.step(w,actors,.0,.0,false)
    check(marks.ink.get_shader_parameter("sense").w==.0,"sense hidden in photo")
    w.scanned=.0
    marks.step(w,actors,.0,.0,true)
    check(marks.ink.get_shader_parameter("sense").w==.0,"expired pulse")

func budget():
    marks.reset()
    for i in 1100:
        marks.leave(Transform3D.IDENTITY,1,1.,0 if i%3==0 else 1)
    check(marks.own.size()==Trails.PERSONAL and marks.wildlife.size()==Trails.WILD,"independent quotas")
    check(marks.active.size()==Trails.PERSONAL+Trails.WILD,"bounded batch")
    marks.elapsed=25.
    marks.weather(marks.wildlife,24.,Trails.WILD)
    var dense=true
    for i in marks.active.size():
        if marks.active[i].slot!=i or marks.active[i].data.a!=.0:dense=false
    check(dense and marks.active.size()==Trails.PERSONAL,"packed after wildlife expires")
    marks.elapsed=40.
    marks.weather(marks.own,38.,Trails.PERSONAL)
    check(marks.active.is_empty(),"old marks disappear")
    check(marks.multimesh.mesh.get_surface_count()==1 and marks.multimesh.instance_count*Trails.GRID*Trails.GRID*2<=18000,"single surface, bounded geometry")

func lodging():
    var field=marks.sward
    field.reset()
    field.start(.04)
    var center=Vector2(-991.343,733.662)
    var p=center+Vector2(.57,1.317)
    var width=.373
    field.lay(p,Vector2(1.,2.),width,.451,1)
    field.update(center)
    var uv=(p-field.center+Vector2.ONE*field.HALF)/field.STEP
    var first=field.field.get_pixelv(Vector2i(uv))
    check(first.b>.41 and absf(first.a/first.b-(field.now-field.epoch))<.002,"compressed stems store contact time")
    check(first.g>0. and first.r*first.r+first.g*first.g<=first.b*first.b+.002,"bend follows step")
    check(field.field.get_pixel(0,0)==Color(.0,.0,.0,.0),"clear beyond pad")
    var revisions=field.uploads
    field.start(.21)
    field.update(center)
    check(field.uploads==revisions,"recovery uses no new uploads")
    field.update(center+Vector2(7.23,4.31))
    check(field.uploads==revisions+1,"walking to the next swath")
    uv=(p-field.center+Vector2.ONE*field.HALF)/field.STEP
    var same=field.field.get_pixelv(Vector2i(uv))
    check(absf(same.b-first.b)<.001 and absf(same.g-first.g)<.001,"same plants stay folded after recenter")
    check(absf(field.now-field.epoch-same.a/same.b-.21)<.002,"no visible restart")
    var proxy=preload("res://world/swath.gd").new()
    proxy.meadow=field.meadow
    proxy.reset()
    check(field.meadow.get_shader_parameter("track_field")==Vector4.ZERO,"builder field leaves the old trail alone")
    field.update(center,true)
    check(field.meadow.get_shader_parameter("track_bends")==field.blades,"original bends restored")
    field.start(8.)
    field.update(center)
    check(not field.live and not field.recent and field.meadow.get_shader_parameter("track_field")==Vector4.ZERO,"no pressure after recovery")
    for i in range(field.LIMIT*2):
        field.start(.01)
        field.lay(center+Vector2(float(i)*.09,2.),Vector2.RIGHT,.279,.416,1)
    field.update(center)
    check(field.recent.size()==field.LIMIT and field.field.get_size()==Vector2i(field.TILE,field.TILE),"constant field capacity")
    print("Grass passes ",field.uploads,"; samples bent ",field.written)
    field.reset()

func _ready():
    w=World.new()
    w.started=true
    add_child(view)
    view.setup(w)
    walking()
    exclusions()
    fitted()
    digits()
    slither()
    fauna()
    budget()
    lodging()
    print("Trails ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
