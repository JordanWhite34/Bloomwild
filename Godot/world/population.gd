extends Node3D
const Beast=preload("res://actors/beast.gd")
const Soaring=preload("res://simulation/soaring.gd")
const Sim=preload("res://simulation/simulation.gd")
const Rig=preload("res://actors/physique.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Lens=preload("res://world/lens.gd")
var scheduler=preload("res://world/field_cache.gd").new()
var cache:Dictionary=scheduler.cache
var versions=scheduler.versions
var stock:RefCounted
var streaming=DisplayServer.get_name()!="headless"
var sample_clock=.0
var below=false
var trail_center=Vector3.INF
var near_center=Vector2.INF
var near_clock=.0
var revision_seen=-1
var near_population=[]
const RADIUS_GUARD=9.
var prune_clock=.0
var models:Dictionary={}
var seen:Dictionary={}
var hero:Beast
var transfer=Beast.WeightShift.new()
var parcel=preload("res://world/pack_fruit.gd").new()
var family:Array=[]
var previous_count=-1
var hatching={}
var distance=44.
var close=13.
var visible_animals:Array=[]
var clock=.0
var footprint=PackedVector3Array()
var last_pose=.0
var near_keys:Dictionary={}
var phase=.0
var fade=.0
var last_swim=.0
var mesh_count=0
var max_herd=38
var num_visible=0
var last_update=0.
var pose_index=0
var count_active=0
var high_count=0
var portrait_count=0
var exposure=-1.
var rime=Color("77d8bd")

func mesh_key(kind:String,lod:int,build:int)->String:
    return scheduler.key(kind,lod,build)

func model(kind:String,lod:int,build:int=0)->Dictionary:
    return scheduler.exact(stock,kind,lod,build)

func _exit_tree():
    scheduler.stop()

func anticipate(w:Sim,focus:Vector3,force:bool):
    if not streaming:return
    if force or sample_clock<=0. or focus.distance_squared_to(trail_center)>49.:
        sample_clock=.38
        trail_center=focus
        scheduler.survey(stock,w.animals,focus,distance,close)
    scheduler.pump(stock)

func recycle(w:Sim,next:Dictionary):
    # Invisible meshes are also held by actors. Release bodies far behind
    # the player, sparing short camera orbits and ordinary grazing.
    for id in models.keys():
        if id in next:continue
        var row=models[id]
        if id in w.actors and clock-row.get("sighted",-999.)<7.0 and w.actors[id].pos.distance_squared_to(w.player.pos)<distance*distance*1.68:continue
        row.beast.queue_free()
        models.erase(id)

func setup(w:Sim):
    name="Herds and hunters"
    stock=w.stock
    hero=Beast.new()
    hero.name="Protagonist"
    add_child(hero)
    footprint.resize(6)
    grow(w)
    quality()
    scheduler.disabled=not streaming

func quality():
    var high=Wild.settings.quality=="High"
    var medium=Wild.settings.quality=="Balanced"
    scheduler.ceiling=2350000 if high else 1850000 if medium else 1320000
    near_center=Vector2.INF
    distance=132. if high else 103. if medium else 69.
    close=36. if high else 28. if medium else 19.
    max_herd=44 if high else 34 if medium else 22

const Catalog=preload("res://simulation/founders.gd")
var studio_mesh:Mesh
var field_source=""
func prepare_player(model:Dictionary):
    studio_mesh=model.mesh if model and model.lod==Sculpt.HIGH else null

func player_sculpt(recipe:Dictionary)->Dictionary:
    # Geometry can cross the studio boundary. Poses, coat canvases and
    # lineages cannot. Compare the mesh's immutable creation key.
    var candidate=studio_mesh
    studio_mesh=null
    var token=Wild.recipe_key(recipe)
    var previous=hero.body.mesh
    if candidate and candidate.get_meta("blueprint","")==token:
        field_source="studio"
    elif previous and previous.get_meta("blueprint","")==token:
        candidate=previous
        field_source="preview"
    else:
        var id=recipe.get("foundation","")
        candidate=null
        var path="res://art/population/founder_"+id+".res"
        if id in Catalog.KIN and ResourceLoader.exists(path):
            var baked=load(path)
            if baked and baked.get_meta("blueprint","")==token:
                candidate=baked
                field_source="founder"
    if not candidate:
        field_source="sculpt"
        return Sculpt.new().run(recipe,0)
    return {"mesh":candidate,"rig":Sculpt.new().rig_only(recipe,0),"lod":0,
        "verts":candidate.surface_get_array_len(0),"polys":candidate.surface_get_array_index_len(0)/3}

func grow(w:Sim):
    hero.install(player_sculpt(w.player.model))
    hero.ground_enabled=true
    hero.body.set_instance_shader_parameter("outdoor",0.673)
    hero.body.set_instance_shader_parameter("player_light",1.)
    hero.body.set_instance_shader_parameter("outline_tint",Vector3(.27,.43,.31))
    for a in family:a.install(hero.sculpt)

func bell(v:float,length:float)->float:
    return sin(PI*clampf(v/length,0.,1.))

# Buoyancy follows body size. It is a render offset so movement,
# interaction range and collision remain consistent at the waterline.
func waterline(a:Beast,p:Vector2,k:float,clock:float)->float:
    var body_height=maxf(.27,minf(a.r.core.y-.061,a.r.head.y-.311)*k)
    var depth=-Wild.soil(p)
    var sink=clampf(depth-.218,.0,body_height)*smoothstep(.238,.547,depth)
    var bob=(.039*sin(p.x*1.03+p.y*.65+clock*1.378)+.028*cos(p.y*2.167-clock*1.724))
    return minf(.0,(.39-sink)+bob*minf(1.,sink))

func player(w:Sim,dt:float,force=false):
    var b=w.b
    var a=hero
    var pos=w.player.pos
    a.position=Vector3(pos.x,b.y,pos.y)
    if b.swim:a.position.y+=waterline(a,pos,w.scale,w.clock)
    a.rotation=Vector3(.0,w.player.yaw,.0)
    a.scale=Vector3.ONE*w.scale
    a.surface_y=b.ground
    a.walking=b.moving
    a.prowl=w.prowl.weight
    a.phase=b.stride
    a.run=b.run
    a.glance=b.look+.054*sin(.829*w.clock)+.128*sin(1.299*w.clock)*sin(.59*w.clock)*(1.-b.moving)
    a.darkness=smoothstep(.177,.286,absf((w.day if exposure<0. else exposure)-.5))
    a.aim_offset=Vector2(.192*b.look,0.)
    a.bite=pow(bell(b.bite,.421),.66)
    a.call_amt=w.Calls.motion(b,w.clock,bell(b.sing,.774))
    a.forage=.974*bell(b.eat,.618)
    if b.eat>0:a.bite+=.147*(.67+.247*sin(w.clock*36.))
    a.hurt=bell(b.hurt,.443)
    a.air=b.air
    # The flare is visual and physical braking. Letting go still ends the
    # player's measured glide immediately, even on final approach.
    var wind=w.wind
    var approaching=wind.flare>0. and not b.glide
    a.braking=wind.flare if approaching else smoothstep(.0,.28,wind.recoil)
    a.landing=sin(PI*clampf(wind.recoil/.28,.0,1.)) if wind.recoil>0. else .0
    a.glide=b.glide or approaching or wind.recoil>.193
    a.swimming=b.swim
    a.asleep=w.down
    a.nod=.517*bell(b.rest,1.241)-.13*a.call_amt
    a.joy=bell(b.happy,1.784)
    a.lean=-.143 if b.swim else b.lean
    a.wetness=b.wet
    a.sense_amount=.271*smoothstep(.0,.71,b.immunity)
    w.special.pose(a)
    transfer.prepare(a,w,force)
    if a.prowl>.0 or w.outing.active:
        if not a.listening:a.listening=Beast.Attention.new()
        a.listening.seek(a,w)
    else:a.listening=null
    a.travelling=not force and b.dash<.001
    if w.dive.active:
        var d=w.dive
        var anchor=Vector3(.0,a.r.core.y,.0)
        var pivot=a.transform*anchor
        var afloat=clampf(minf(a.r.core.y-.061,a.r.head.y-.311)*w.scale,.27,2.73)
        var f=smoothstep(.0,1.42,d.depth)
        # Pitch around the ribs. Rotating about the paws would throw
        # long-necked bodies a metre sideways on a steep ascent.
        a.rotation.x=d.pitch+.1*f
        a.rotation.z=-d.bank*f
        a.position+=pivot-a.transform*anchor
        a.position.y-=maxf(.0,anchor.y*w.scale-afloat)*f
        a.call_amt=maxf(a.call_amt,d.mouth)
        a.aim_offset.y-=d.pitch*.28
        if d.mouth>.0:a.nod-=.126*d.mouth
        a.animate(w.clock)
    elif w.tailwind.active:
        w.tailwind.pose(a,w.clock)
    elif b.glide and b.has("windborne"):
        w.wind.pose(w,a)
    else:a.animate(w.clock)
    w.special.muzzle=a.transform*(a.pose[a.HEAD]*w.special.form_end)
    w.special.muzzle_time=w.p.elapsed
    w.special.muzzle_yaw=a.rotation.y if a.balance else w.player.yaw
    var none=Vector3(0,77.,0)
    for i in 6:
        if i<a.r.legs.size() and not a.r.legs[i].hand and not a.r.legs[i].off:
            footprint[i]=a.transform*(a.pose[18+i]*a.r.legs[i].foot)
        else:footprint[i]=none
    if b.swim:last_swim=1.
    else:last_swim=maxf(.0,last_swim-dt*.714)
    if w.family_count or not family.is_empty():kin(w,dt)
    previous_count=w.family_count

func prune(w:Sim):
    for id in models.keys():
        if id in w.actors:continue
        seen.erase(id)
        var obj=models[id].beast
        obj.hide()
        obj.queue_free()
        models.erase(id)

func animal(a:Dictionary,id:String)->Dictionary:
    var data=models.get(id,{})
    if not data.is_empty() and data.kind==a.kind:return data
    if not data.is_empty():data.beast.queue_free()
    var beast=Beast.new()
    beast.name=id
    add_child(beast)
    beast.body.set_instance_shader_parameter("outdoor",0.87)
    beast.body.set_instance_shader_parameter("variety",a.seed*2.-1.)
    beast.body.set_instance_shader_parameter("outline_tint",Vector3(.814,.28,.097) if a.role in ["raider","rogue"] else Vector3(.91,.71,.38) if a.role=="giant" else Vector3(.18,.847,.619))
    data={"beast":beast,"kind":a.kind,"lod":-1,"update":-1.,"last":a.pos,"y":a.y,"facing":float(a.yaw),"supine":.0,"seed":.013+38.274*a.seed,"stride":a.stride,"cover":0.}
    models[id]=data
    return data

func set_pose(w:Sim,row:Dictionary,animal:Dictionary,lod:int,d:float,dt:float,force:bool):
    var beast:Beast=row.beast
    var a=animal
    if not stock:stock=w.stock
    var revision=stock.turn(a.kind)
    if row.get("revision",0)!=revision or row.get("build",0)!=a.build:
        row.lod=-1
        row.revision=revision
        row.seed=.013+38.274*a.seed
        beast.body.set_instance_shader_parameter("variety",a.seed*2.-1.)
        row.build=a.build
    var changed=not beast.visible or row.lod!=lod or force
    if row.lod!=lod:
        beast.install(model(a.kind,lod,a.build))
        if a.has("garden"):nacre_coat(w,beast,a.garden)
        # Preserve the same hide in a herd as under the studio lighting.
        beast.material.set_shader_parameter("simple",lod==2 and Wild.settings.quality=="Performance")
        row.lod=lod
    beast.visible=true
    var flex=1. if changed or a.pos.distance_squared_to(row.last)>4.67 else 1.-exp(-dt*31.267)
    row.last=row.last.lerp(a.pos,flex)
    row.y=lerpf(row.y,a.y,flex)
    row.facing=lerp_angle(row.facing,a.yaw,flex)
    row.stride=lerp_angle(row.stride,a.stride,flex)
    var actor_pos=Vector3(row.last.x,row.y,row.last.y)
    var dead=a.mode=="dead"
    var collapse=smoothstep(.0,.831,a.dead_time) if dead else 0.
    var k=a.size
    if dead:k*=1.-smoothstep(.826,1.428,a.dead_time)
    if collapse>0.:actor_pos.y-=k*.19*collapse
    var in_jump=0.
    if a.kind=="mippit" and not dead:in_jump=pow(maxf(.0,sin(a.stride*2.)),2.)*a.run*.082*k
    actor_pos.y+=in_jump
    if a.swim:actor_pos.y+=waterline(beast,row.last,k,w.clock)
    beast.rotation=Vector3(.0,row.facing,1.411*collapse)
    beast.position=actor_pos
    beast.scale=Vector3.ONE*maxf(.0001,k)
    var interval=.0 if a.has("flight") or d<18. or a.boss or a.ally or a.role in ["giant","rogue","raider"] else 2./60. if lod<2 else 4./60. if d<67. else 7./60.
    if changed or row.update<=w.clock or interval==.0:
        row.update=scheduler.next_pose(w.clock,interval,a.seed)
        # Use maturity relative to this species, including user-sized herds.
        beast.juvenile=Beast.Growth.immaturity(a.size/maxf(.01,w.stock.profile(a.kind).size)) if a.role=="young" else .0
        beast.asleep=a.asleep or dead
        beast.ground_enabled=lod<2 or a.role=="giant"
        beast.travelling=not changed and d<42. and not a.has("flight")
        beast.surface_y=a.ground
        beast.walking=a.weight
        beast.run=a.run
        beast.phase=row.stride
        beast.glance=a.view
        beast.darkness=hero.darkness if hero else smoothstep(.177,.286,absf(w.day-.5))
        var interest=.0 if w.prowl.concealed(a) else clampf((8.-a.pos.distance_to(w.player.pos))*.246,.0,1.)
        var target=Vector3(w.player.pos.x,w.b.y+1.28*w.scale,w.player.pos.y)
        var head=beast.position+Vector3.UP*beast.r.head.y*k
        var dx=target-head
        var angle=angle_difference(a.yaw,Wild.aim(Wild.pos(dx)))-a.view
        if a.prey and a.prey!="player" or a.mode in ["graze","guard","cover","play","stalk","soar"]:interest=0.
        beast.aim_offset=Vector2(clampf(angle,-.192,.192),clampf(-atan2(dx.y,Wild.pos(dx).length()),-.188,.148))*interest
        beast.bite=pow(bell(a.bite,.42),.78)
        var second=w.clock+row.seed
        var swallow=smoothstep(.526,.979,cos(second*.836+.377*sin(second*.267)))
        beast.forage=a.grazing*(1.-.663*swallow) if not dead and a.mode not in ["windup","roar","lunge","soar","bite"] else .0
        var free_gaze=(1.-a.weight)*(1.-beast.forage)*(1.-interest)
        if dead or a.mode not in ["idle","graze","rest","guard","watch"]:free_gaze=.0
        beast.glance+=free_gaze*(.299*sin(.92*second)+.169*sin(.671*second-5.217))
        beast.nod=free_gaze*(.131*cos(second*.61)+.079*sin(second*1.241))
        if a.mode=="windup":beast.nod=.46*clampf(1.-a.tell_left/maxf(.01,a.tell_total),.0,1.)
        if a.mode=="roar":beast.nod=-.27
        beast.call_amt=w.Calls.motion(a,w.clock,bell(a.sing,1.41 if a.boss else .82))
        beast.hurt=bell(a.pain,.357)
        beast.air=0.
        beast.glide=a.winged and (a.mode in ["lunge","roar"] or a.run>.54 and a.weight>.791)
        beast.swimming=a.swim
        beast.joy=.371 if a.ally else .0
        beast.display_amt=.44*sin(PI*clampf(w.greeting.age/2.65,.0,1.)) if w.greeting.phase=="greeting" and is_same(a,w.greeting.actor) else .0
        var forward=Wild.dir(a.yaw)
        if lod<2 or a.role=="giant":
            var slope=(Wild.floor_at(a.pos-forward*.681*k)-Wild.floor_at(a.pos+forward*.681*k))/maxf(.27,k)
            beast.lean=-.143 if beast.swimming else clampf(slope,-.493,.493)
        else:beast.lean=.0
        beast.wetness=a.wet
        beast.sense_amount=smoothstep(.0,.65,w.scanned)*.372 if not a.ally and w.trial.is_empty() else .038
        if a.has("flight"):a.flight.animate(beast,w.clock+row.seed,w.fauna_accum)
        elif a.kind in w.ranges.tracks.active and a.mode==w.ranges.tracks.active[a.kind].mode:
            w.ranges.tracks.active[a.kind].animate(beast,w.clock+row.seed,w.fauna_accum)
        elif a.ally and a.id==w.orders.runner.get("id"):
            parcel.animate(beast,w.orders,w.clock+row.seed)
        elif a.winged and not beast.swimming and not beast.asleep and not Wild.settings.reduce_motion:
            Soaring.landed(beast,a,w.day,w.clock+row.seed)
        else:beast.animate(w.clock+row.seed)
        pose_index+=1
    beast.body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if a.has("flight") or d<46. or a.boss or a.role=="giant" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Pick a small fixed number by apparent size. Keeping a slight preference
# for the current subjects stops mesh toggles when the herd moves together.
func close_subjects(plan:Array,cam:Lens,eye:Vector3,look:Vector3)->Dictionary:
    var limit=3 if cam.photo else 2 if Wild.settings.quality=="High" else 1 if Wild.settings.quality=="Balanced" else 0
    if not limit:return {}
    var ranked=[]
    var focal=.5/tan(deg_to_rad(cam.fov*.5))
    for row in plan:
        var a=row[1]
        var vec=Vector3(a.pos.x,a.y+a.size*1.02,a.pos.y)-eye
        var range_to=maxf(.1,vec.length())
        var forward=vec.dot(look)/range_to
        if forward<.641:continue
        var size=a.size*focal/range_to
        var retain=a.id in models and models[a.id].lod==0
        var min_size=.043 if cam.photo else .087 if limit==2 else .128
        if size<min_size*(.831 if retain else 1.):continue
        var score=size*(.44+forward*forward)*(.968 if not retain else 1.175)
        # The focus plane matters more than foreground silhouettes in a photo.
        if cam.photo:
            var at_subject=clampf(row[2]/maxf(1.3,a.size*2.6),.0,4.)
            score*=.131+1./(1.+at_subject*at_subject)
        ranked.append([score,a.id])
    ranked.sort_custom(func(a,b):return a[0]>b[0])
    var result={}
    for i in mini(ranked.size(),limit):result[ranked[i][1]]=true
    return result

# Skip the island-wide projection pass between short changes of position.
# A second margin allows a moving animal to cross the boundary during a
# sample, even while we approach. The actual distance and angle tests
# below still run every frame. Photo jumps and terrain warps scan anew.
func gather(w:Sim,focus:Vector2,dt:float,force:bool):
    near_clock-=dt
    if not force and near_clock>.0 and near_center.is_finite() and near_center.distance_squared_to(focus)<RADIUS_GUARD*RADIUS_GUARD and revision_seen==w.flock_revision:return
    revision_seen=w.flock_revision
    near_center=focus
    near_clock=.24
    var span=distance*1.431+RADIUS_GUARD+9.
    near_population.clear()
    for animal in w.animals:
        if animal.pos.distance_squared_to(focus)<span*span or animal.role=="giant":
            near_population.append(animal)

# Land subjects continue to live in the model. Stop posing them when
# the lens drops through the surface. Release any queued loads and keep
# cached rigs ready for short dives and a quick return to dry land.
func swim(w:Sim,dt:float):
    if not below:
        below=true
        visible_animals.clear()
        for id in seen:models[id].beast.visible=false
        for cub in family:cub.visible=false
        seen.clear()
        num_visible=0
        high_count=0
        portrait_count=0
        scheduler.pending.clear()
        near_center=Vector2.INF
        sample_clock=.0
        prune_clock=.0
    if streaming:scheduler.poll(stock)
    clock+=dt
    if parcel.fruit:parcel.fruit.visible=false

func move(w:Sim,cam:Lens,dt:float,force=false):
    below=false
    visible_animals.clear()
    var plan=[]
    var look=-cam.basis.z
    var eye=cam.position
    var view_angle=clampf((cam.fov*.5)*get_viewport().get_visible_rect().size.aspect()+10.,41.,69.)
    var cone=cos(deg_to_rad(view_angle))
    var focus=cam.frame_point if cam.photo else hero.position
    clock+=dt
    sample_clock-=dt
    prune_clock-=dt
    anticipate(w,focus,force)
    var next={}
    high_count=0
    pose_index=0
    gather(w,Wild.pos(focus),dt,force)
    for a in near_population:
        if a.mode=="dead" and a.dead_time>=1.419:continue
        var pos=Vector3(a.pos.x,a.y+a.size*1.131,a.pos.y)
        var d=pos.distance_to(focus)
        var giant=a.role=="giant"
        if d>distance*(2.58 if giant else clampf(.58+.36*a.size,.644,1.43)):continue
        var delta=pos-eye
        var depth=look.dot(delta)
        if depth<-a.size*2.72 or depth<delta.length()*cone-a.size*2.91-.473:continue
        var priority=(8. if giant or a.boss or a.ally else 2.4 if not a.role=="young" else .0)
        plan.append([d-priority,a,d])
    if plan.size()>max_herd:plan.sort_custom(func(a,b):return a[0]<b[0])
    num_visible=mini(plan.size(),max_herd)
    var portraits=close_subjects(plan.slice(0,num_visible),cam,eye,look)
    portrait_count=0
    for i in num_visible:
        var entry=plan[i]
        var a=entry[1]
        var d=entry[2]
        var row=animal(a,a.id)
        # The eye sees a continuous silhouette across telephoto shots,
        # giant encounters and juvenile herds at very different scales.
        var projection=clampf(.436/tan(deg_to_rad(.5*cam.fov)),.737,4.317)
        var range_to=eye.distance_to(Vector3(a.pos.x,a.y+1.07*a.size,a.pos.y))
        var radius=close*clampf(.412+.681*a.size,.631,4.17)*projection
        var medium=range_to<radius*(1.096 if row.lod in [0,1] else 1.) or d<minf(close,18.) or a.boss
        var lod=0 if a.id in portraits else 1 if medium else 2
        row.sighted=clock
        if streaming and not force and not cam.photo:
            lod=scheduler.choose(stock,a.kind,lod,a.build)
        var id_=mesh_key(a.kind,lod,a.build)
        if id_ in cache:scheduler.accessed(id_)
        if lod<2:high_count+=1
        var cover=.0
        if not cam.photo and d<cam.distance+6.62:
            var offset=Vector3(a.pos.x,a.y+a.size*row.beast.r.core.y if row.lod>=0 else a.y+a.size*1.045,a.pos.y)-eye
            var depth=look.dot(offset)
            var gap=(offset-look*depth).length()
            var ahead=cam.target.distance_to(eye)
            var ellipsoid=clampf(a.size*1.423,.727,4.421)
            var between=(1.-smoothstep(ahead*.64,ahead-.38,depth))*smoothstep(-ellipsoid,-.09,depth)
            var threshold=ellipsoid*.88+.883*(depth/maxf(.1,ahead))
            cover=between*(1.-smoothstep(threshold*.837,threshold+1.188,gap))
            if gap<threshold and depth+ellipsoid*.291<ahead-1.816:cover=1.
            if depth<ellipsoid*1.417 and gap<ellipsoid*.97:cover=1.
        row.cover=cover if force or row.lod<0 else lerpf(row.cover,cover,1.-exp(-dt*21.))
        if row.cover>.795:
            row.beast.visible=false
            next[a.id]=true
            continue
        row.beast.body.set_instance_shader_parameter("conceal",row.cover)
        next[a.id]=true
        if row.cover<.71:visible_animals.append(a)
        if lod==0:portrait_count+=1
        set_pose(w,row,a,lod,d,dt,force)
    for id in seen:
        if id in next:continue
        models[id].beast.visible=false
        if not id in w.actors:
            models[id].beast.queue_free()
            models.erase(id)
    seen=next
    if prune_clock<.0 or force:
        recycle(w,next)
        for id in next:
            var entry=models[id]
            if entry.lod>=0:scheduler.hot[mesh_key(entry.kind,entry.lod,entry.get("build",0))]=true
        scheduler.trim()
        prune_clock=.95
    parcel.move(self,w)

# Keep a patch of ground for each youngster outside the woven rim.
const NURSERY_ANGLES=preload("res://simulation/outings.gd").NURSERY_ANGLES

# The clutch and its shell swap are drawn in Foliage.household. Each cub
# springs from its own shell, clearing the woven rim under normal gravity.
const HOP_TIME=.68

func hatch(w:Sim,b:Beast,i:int)->bool:
    var age=w.clock-hatching[i]
    if age<0.:return true
    var u=clampf(age/HOP_TIME,0.,1.)
    var angle=.345+TAU*i/3.
    var egg=Vector2(.509*sin(angle),.483*cos(angle)).rotated(-.391)
    var start=Wild.point(w.nest.pos,.36)+Vector3(egg.x,0.,egg.y)
    var end=Wild.point(w.nest.pos+Wild.dir(NURSERY_ANGLES[i])*2.89)
    b.visible=true
    b.position=start.lerp(end,u)
    b.position.y+=.5*17.47*HOP_TIME*HOP_TIME*u*(1.-u)
    b.rotation.y=Wild.aim(Wild.pos(end-start))
    b.surface_y=Wild.floor_at(Wild.pos(b.position))
    b.scale=Vector3.ONE*(.46-.043*i)*lerpf(.67,1.,smoothstep(0.,.72,u))
    b.juvenile=Beast.Growth.immaturity(b.scale.x)
    b.air=sin(PI*u)
    b.lean=(u-.5)*.56
    b.joy=1.
    b.call_amt=b.air
    b.animate(w.clock*1.37+1.83*i)
    return age<HOP_TIME

func kin(w:Sim,dt:float):
    while family.size()>w.family_count:
        family.pop_back().queue_free()
        hatching.erase(family.size())
    while family.size()<w.family_count:
        var j=family.size()
        var cub=Beast.new()
        cub.name="Yearling "+str(j+1)
        add_child(cub)
        cub.install(hero.sculpt)
        cub.ground_enabled=true
        cub.travelling=true
        cub.visible=false
        cub.body.set_instance_shader_parameter("outdoor",0.743)
        cub.body.set_instance_shader_parameter("variety",float(j-1)*.619)
        family.append(cub)
        if previous_count>=0 and not Wild.settings.reduce_motion:
            hatching[j]=w.clock+.33+.081*(j-previous_count)
    var visitor=w.player.pos-w.nest.pos
    var gap=visitor.length()
    var sleeping=w.night and gap>5.
    var welcome=1.-smoothstep(3.8,8.,gap)
    for i in family.size():
        var b:Beast=family[i]
        if w.outing.index==i or w.outing.going_home and w.outing.child.index==i:
            hatching.erase(i)
            field_child(w,b,i,dt)
            continue
        if b.has_meta("outside"):
            b.remove_meta("outside")
            b.swimming=false
            b.wetness=.0
            b.forage=.0
            b.bite=.0
            b.lean=.0
            b.nod=.0
            b.air=.0
            b.aim_offset=Vector2.ZERO
        if i in hatching:
            if not Wild.settings.reduce_motion and hatch(w,b,i):continue
            hatching.erase(i)
            if Wild.settings.reduce_motion:b.visible=false
            b.air=0.
            b.lean=0.
        if gap>=23.:
            b.visible=false
            continue
        var goal=w.outing.yearling_spot(w,i,visitor,sleeping)
        if not b.visible:
            b.visible=true
            var start=w.nest.pos+Wild.dir(NURSERY_ANGLES[i])*2.61 if gap<5. else goal
            b.position=Wild.point(start)
            b.rotation.y=Wild.aim(w.player.pos-start)
        var before=Wild.pos(b.position)
        var at=before.move_toward(goal,dt*(2.58-.14*i))
        var step=at-before
        var speed=step.length()/maxf(.0001,dt)
        var size=.46-.043*i
        b.position=Wild.point(at)
        b.surface_y=b.position.y
        b.scale=Vector3.ONE*size
        b.juvenile=Beast.Growth.immaturity(size)
        b.asleep=sleeping and at.distance_squared_to(goal)<.001
        b.walking=clampf(speed/(size*2.23),0.,1.)
        b.run=smoothstep(.98,2.18,speed)
        var stride=Beast.Gait.distance(b.walking,b.run)*b.r.length_factor*size
        b.phase=fposmod(b.phase+TAU*step.length()/stride,TAU)
        var facing=w.nest.pos-at if sleeping else w.player.pos-at
        if speed>.48:facing=step
        b.rotation.y=lerp_angle(b.rotation.y,Wild.aim(facing),1.-exp(-dt*9.))
        b.joy=0. if b.asleep else .16+.71*welcome
        b.darkness=hero.darkness
        b.glance=.21*sin(w.clock*1.47+i)*float(not b.asleep)
        b.call_amt=welcome*maxf(bell(w.b.rest,1.02-.164*i),bell(w.b.sing,.611-.105*i))
        if w.outing.reply.get("index")==i:
            var reply=w.outing.reply
            reply.pos=at
            reply.y=b.position.y
            b.call_amt=Sim.Calls.motion(reply,w.clock)
        elif w.outing.reply:b.call_amt=.0
        b.animate(w.clock*1.37+1.83*i)

func field_child(w:Sim,b:Beast,i:int,dt:float):
    var a=w.outing.child
    var size=a.size
    b.visible=w.player.pos.distance_squared_to(a.pos)<39.*39.
    if not b.visible:return
    var begin=not b.has_meta("outside")
    var previous=.0 if begin else b.get_meta("outside")
    var moved=clampf(a.stride-previous,.0,dt*11.51)
    b.set_meta("outside",a.stride)
    b.position=Wild.point(a.pos)
    if a.swim:b.position.y+=waterline(b,a.pos,size,w.clock)
    b.rotation.y=a.yaw
    b.scale=Vector3.ONE*size
    b.juvenile=Beast.Growth.immaturity(size)
    b.surface_y=a.y
    b.asleep=false
    b.swimming=a.swim
    b.wetness=a.wet
    b.walking=a.walk
    b.run=a.run
    b.air=.0
    b.lean=-.117 if a.swim else .0
    var stride=Beast.Gait.distance(b.walking,b.run)*b.r.length_factor*size
    b.phase=fposmod(b.phase+TAU*moved/stride,TAU)
    b.joy=.31+.44*(1.-b.walking)
    b.darkness=hero.darkness
    var eating=w.outing.dig
    var bow=smoothstep(.04,.48,eating)*(1.-smoothstep(.813,1.3,eating))
    b.forage=bow*.968
    b.bite=bow*(.14+.116*sin(22.73*w.clock))
    b.call_amt=Sim.Calls.motion(a,w.clock)
    var attention=1.-maxf(a.walk,bow)
    var turn=angle_difference(a.yaw,Wild.aim(w.player.pos-a.pos))
    b.glance=clampf(turn,-.44,.44)*attention
    b.aim_offset=Vector2(.24*b.glance,-.123*attention)
    b.nod=-.129*b.call_amt-.09*attention
    # A listening youngster tips its nose up to the parent.
    if w.outing.converse():
        var close=1.-smoothstep(4.4,6.1,w.outing.gap)
        b.nod-=.239*attention*close
    b.animate(w.clock*1.37+1.83*i)

func label_point(a:Dictionary,head:bool=false)->Vector3:
    var row=models.get(a.id,{})
    if row.is_empty() or row.lod<0:return Vector3(a.pos.x,a.y+a.size*2.38,a.pos.y)
    var q:Beast=row.beast
    var pt=q.pose[1]*q.r.head
    if head:return q.transform*pt
    var y=maxf(q.r.core.y+.581,pt.y+.59*q.r.size)
    if q.g.form.crown in ["antlers","horn"]:y+=.417
    return q.transform*Vector3(.0,y+.111,pt.z*.47)


# The shared rig supplies all three LODs. Only this individual's material
# changes, leaving the species prototype and every other herd untouched.
func nacre_coat(w:Sim,beast:Beast,id:String):
    var g=beast.g
    var base=Wild.color3(g.form.coat)
    var sample={"form":g.form.duplicate()}
    w.nacre.apply(sample,id)
    var mat=beast.material
    mat.set_shader_parameter("wild_root",Vector4(base.x,base.y,base.z,1.))
    mat.set_shader_parameter("wild_tip",Wild.color3(g.form.belly))
    mat.set_shader_parameter("wild_coat",Wild.color3(sample.form.coat))
    mat.set_shader_parameter("under_color",Wild.color3(sample.form.belly))
    mat.set_shader_parameter("saddle",Wild.color3(sample.form.accent))
    mat.set_shader_parameter("marking_scale",sample.patternScale)
    mat.set_shader_parameter("pattern",Wild.book.patterns.find(sample.form.motif))
    mat.set_shader_parameter("mark_detail",w.nacre.Mark.pattern(sample))
    mat.set_shader_parameter("mark_zones",w.nacre.Mark.regions(sample))
    mat.set_shader_parameter("mark_flecks",w.nacre.Mark.flecks(sample))

