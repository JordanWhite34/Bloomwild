extends MultiMeshInstance3D
# The toes have already been animated and grounded by Beast. Listen for
# stance transitions here, after Population has posed the visible animals.
const Watersign=preload("res://world/watersign.gd")
const Gait=preload("res://actors/stride.gd")
const Joints=preload("res://simulation/appendages.gd")
const Relief=preload("res://shaders/footprints.gdshader")
const SHAPES=["paw","rake","spring","web","hoof","bird","grip","gecko"]
const BELLY=24
const PERSONAL=96
const WILD=144
const GRID=6
# Horizontal half-width, half-length and forward offset in sole space.
# Leave room for the longest nails and for displaced grains at the rim.
const BOUNDS=[Vector3(.29,.42,.20),Vector3(.31,.51,.287),Vector3(.28,.53,.241),
    Vector3(.44,.43,.19),Vector3(.28,.33,.0),Vector3(.458,.684,.126),
    Vector3(.43,.46,.242),Vector3(.46,.445,.22)]
const STRIDER={"sole":"paw","digits":3,"nails":"short","nail_size":.68}
var splash:Watersign
var sward=preload("res://world/swath.gd").new()
var changed=false
var own=[]
var wildlife=[]
var active=[]
var states={}
var elapsed=.0
var last_clock=.0
var last_world=0
var previous=Vector2.INF
var ink=ShaderMaterial.new()

# One row per shape/digit combination. The low-detail nail tips already
# encode the individual toe directions, including the rear-facing hallux.
# This uses the same axes and length dial as Physique.toe_roll().
func anatomy()->Image:
    var data=Image.create(5,BELLY,false,Image.FORMAT_RGBAF)
    for group in SHAPES.size():
        var shape=SHAPES[group]
        if shape=="hoof":continue
        for count in Joints.DIGITS[shape]:
            var nail=Wild.mesh_data("fauna","ungual_"+shape+str(count)+"_light")
            var row=group*3+count-Joints.DIGITS[shape][0]
            var n=int(nail.count/count)
            for toe in count:
                var tip=Vector2.ZERO
                var samples=0
                var d=nail.joints[toe*n]
                for i in range(toe*n,(toe+1)*n):
                    var t=nail.joints[i].y
                    if (-1.-t if t<0. else t)<.9999:continue
                    tip+=Wild.pos(nail.xyz[i])
                    samples+=1
                tip/=maxi(1,samples)
                data.set_pixel(toe,row,Color(tip.x-d.x,tip.y-d.z,d.x,d.z))
    return data

# Match the half-metre terrain grid, including its triangle diagonals. The
# vertex shader collapses unused rows and columns on small impressions.
func lattice()->ArrayMesh:
    var vertices=PackedVector3Array()
    var indices=PackedInt32Array()
    for z in GRID+1:
        for x in GRID+1:
            var i=vertices.size()
            vertices.append(Vector3(x,0,z))
            if x<GRID and z<GRID:
                var j=i+GRID+1
                indices.append_array([i,i+1,j,j,i+1,j+1])
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=vertices
    arrays[Mesh.ARRAY_INDEX]=indices
    var mesh=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return mesh

func setup(_relief:Texture2D,atlas:Texture2D,ground=null):
    name="Tracks in the soil"
    ink.shader=Relief
    ink.set_shader_parameter("anatomy",ImageTexture.create_from_image(anatomy()))
    ink.set_shader_parameter("grain",Wild.noise_map())
    Wild.bind_heights(ink)
    ink.set_shader_parameter("atlas",atlas)
    ink.set_shader_parameter("bounds",PackedVector3Array(BOUNDS))
    ink.set_shader_parameter("grid_size",float(GRID))
    ink.render_priority=-2
    material_override=ink
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.use_colors=true
    multimesh.mesh=lattice()
    multimesh.instance_count=PERSONAL+WILD
    if ground:
        splash=Watersign.new()
        add_child(splash)
        splash.setup(ground)
        sward.meadow=ground.get("reed")
    reset()

func reset():
    if splash:splash.reset()
    sward.reset()
    active.clear()
    own.clear()
    wildlife.clear()
    states.clear()
    previous=Vector2.INF
    elapsed=.0
    multimesh.visible_instance_count=0

# Each trail has a separate quota. A herd cannot erase the player's trail.
# Keep live instances contiguous, moving at most one entry on expiration.
func write(row:Dictionary):
    changed=true
    multimesh.set_instance_transform(row.slot,row.pose)
    multimesh.set_instance_custom_data(row.slot,row.data)
    multimesh.set_instance_color(row.slot,row.press)
    active[row.slot]=row

func current(row:Dictionary)->bool:
    return not row.is_empty() and row.slot<active.size() and is_same(active[row.slot],row)

func leave(pose:Transform3D,shape:int,extension:float,role:int,press=Color.WHITE):
    var pool=own if role==0 else wildlife
    var slot=active.size()
    if pool.size()>=(PERSONAL if role==0 else WILD):slot=pool.pop_front().slot
    else:active.append(null)
    var row={"slot":slot,"pose":pose,"data":Color(shape,extension,elapsed,role),"press":press}
    pool.append(row)
    write(row)
    return row

func weather(pool:Array,life:float,limit:int)->float:
    while not pool.is_empty() and elapsed-pool[0].data.b>=life:
        changed=true
        var id=pool.pop_front().slot
        var last=active.pop_back()
        if id<active.size():
            last.slot=id
            write(last)
    # Under continuous traffic fade the oldest impressions before recycling.
    if pool.size()>.6*limit:
        var fullness=float(pool.size())/limit
        var remaining=clampf((elapsed-pool[0].data.b)/fullness,.3,life)
        return lerpf(life,remaining,smoothstep(.6,1.,fullness))
    return life

func contact(state:Dictionary,bone:int,ankle:Vector3,rest:float,lift:float)->bool:
    var was=state.get(bone,true)
    state[bone]=false
    if lift>.002:return false
    var y=Wild.soil(Wild.pos(ankle))
    if y<.018 or absf(ankle.y-rest-y)>.034+.049*rest:return false
    state[bone]=true
    return not was

func impression(pose:Transform3D,foot:Dictionary,role:int,state:Dictionary,moisture=.0):
    var group=SHAPES.find(foot.sole)
    var row=group*3+foot.digits-Joints.DIGITS[foot.sole][0]
    var nail=.0 if foot.nails=="bare" else foot.nail_size*(-1. if foot.nails=="hook" else 1.)
    # Direct registration is common in a stalking animal. When the hind
    # foot steps into a foreprint, leave only a ghost of the earlier edge.
    var pads=state.get("pads",[])
    for old in pads:
        if not current(old):continue
        var length=minf(old.pose.basis.z.length(),pose.basis.z.length())
        var gap=old.pose.origin.distance_to(pose.origin)
        if gap>=.34*length:continue
        old.press.r=minf(old.press.r,.111+.889*smoothstep(.174,.34,gap/length))
        multimesh.set_instance_color(old.slot,old.press)
    # Giants and oversized grafted feet can cover many hillside cells.
    # Tile these instead of skipping vertices or floating over a ridge.
    var b=BOUNDS[group]
    var x=Wild.pos(pose.basis.x)
    var z=Wild.pos(pose.basis.z)
    var center=Wild.pos(pose.origin)+z*b.z
    sward.lay(center,z,x.length()*b.x,z.length()*b.y,role)
    var extent=x.abs()*b.x+z.abs()*b.y
    var span=((center+extent)*2.).ceil()-((center-extent)*2.).floor()
    var blocks=(span/GRID).ceil()
    for j in int(blocks.y):
        for i in int(blocks.x):
            var tile=leave(pose,row,nail,role,Color(1.,i/8.,j/8.,1.-moisture))
            if blocks==Vector2.ONE:
                pads.append(tile)
                if pads.size()>6:pads.pop_front()
    state.pads=pads

func belly(beast,state:Dictionary,role:int):
    var pivot=Vector3(0,beast.r.core.y,-.46*beast.r.half)
    var p=Wild.pos(beast.transform*(beast.pose[29]*pivot))
    var start=state.get("belly",p)
    if Wild.soil(p)<.018:
        state.erase("belly")
        state.erase("segment")
        return
    var v=p-start
    var size=beast.scale.y
    if v.length()<.132*size and state.has("belly"):return
    state.belly=p
    if v.length()<.01 or v.length()>1.13*size:
        state.erase("segment")
        return
    var width=clampf(.876*beast.r.width,.272,.531)*size
    var forward=Vector3(v.x,0.,v.y)
    var across=Vector3.UP.cross(forward).normalized()*width
    var pose=Transform3D(Basis(across,Vector3.UP,forward),Wild.point(start.lerp(p,.5)))
    sward.lay(Wild.pos(pose.origin),v,width,.5*v.length(),role,true)
    var row=leave(pose,BELLY,state.get("length",.0),role)
    var previous_strip=state.get("segment",{})
    # Cut adjacent strips on their shared angle bisector. Leave rounded
    # caps at the start, the end and sharp turns back upon themselves.
    if current(previous_strip):
        var ahead=forward.normalized()
        var rear=previous_strip.pose.basis.z.normalized()
        var turn=rear.dot(ahead)
        if turn>.17:
            var miter=Vector3.UP.cross(rear).dot(ahead)/(1.+turn)
            previous_strip.press.b=.5-.5*miter
            row.press.g=.5+.5*miter
            multimesh.set_instance_color(previous_strip.slot,previous_strip.press)
            multimesh.set_instance_color(row.slot,row.press)
    state.segment=row
    state.length=state.get("length",.0)+v.length()

# Every stamp is already in world space. Bound only the live trail,
# wherever it is on the continent. No broad box covering the whole map.
func refit():
    changed=false
    if active.is_empty():return
    var extent=AABB(active[0].pose.origin,Vector3.ZERO)
    var margin=2.
    for mark in active:
        extent=extent.expand(mark.pose.origin)
        var t:Basis=mark.pose.basis
        margin=maxf(margin,.77+t.z.length()+.47*t.x.length())
    multimesh.custom_aabb=extent.grow(margin)

func follow(beast,id:String,role:int,next:Dictionary,print_soil=true):
    if beast.walking<.085 or beast.asleep or beast.glide or beast.air>.095:return
    if not beast.swimming and (not beast.ground_enabled or beast.weight_on_legs<.89):return
    var wet=splash.watch(beast,id) if splash else null
    if beast.swimming:return
    if not wet and not print_soil:return
    var state=states.get(id,{})
    if print_soil:
        var p=Wild.pos(beast.position)
        var moved=p.distance_to(state.get("center",p))
        if moved>1.83:state={}
        state.center=p
        next[id]=state
        if moved<.0002 and state.size()>1:return
        if beast.r.creeping:belly(beast,state,role)
    var size=beast.scale.y
    for i in beast.r.legs.size():
        var leg=beast.r.legs[i]
        if leg.hand or leg.off:continue
        var at=beast.transform*beast.pose[18+i]
        var cycle=Gait.cycle(beast.r,i,beast.phase,beast.walking,beast.run)
        if wet:splash.foot(beast,wet,18+i,at,leg,cycle.y)
        if print_soil and contact(state,18+i,at*leg.foot,leg.foot.y*size,cycle.y):
            impression(at*beast.r.paw_transform(i),leg,role,state,splash.moisture(wet,18+i) if wet else .0)
    for slot in beast.r.living:
        if not slot.has("chain") or not slot.chain.planted:continue
        var joint=slot.index+3
        var at=beast.transform*beast.pose[joint]
        var angle=beast.phase+slot.part.get("phase",.0)
        var cycle=Gait.cycle(beast.r,slot.ordinal,angle,beast.walking,beast.run)
        if wet:splash.foot(beast,wet,joint,at,slot,cycle.y)
        if not print_soil or not contact(state,joint,at*slot.toe,slot.toe.y*size,cycle.y):continue
        var moisture=splash.moisture(wet,joint) if wet else .0
        if slot.chain.foot.is_empty():
            # Original striders retain the three-toed pad in the graft mesh.
            var sole=at*slot.chain.maps[3]
            sole.origin=sole*Vector3(.082,1.26,.15)
            impression(sole,STRIDER,role,state,moisture)
        else:
            impression(at*slot.chain.palm,slot.chain.foot,role,state,moisture)

func step(w,actors,dt:float,rain:float,scan:bool):
    if w.get_instance_id()!=last_world or w.clock<last_clock or previous.is_finite() and previous.distance_to(w.player.pos)>maxf(1.83,dt*23.):
        reset()
    last_world=w.get_instance_id()
    last_clock=w.clock
    previous=w.player.pos
    if dt>0.:
        sward.start(dt)
        elapsed+=dt*(1.+1.42*rain)
        var next={}
        if splash:splash.begin(dt,w.player.pos)
        if w.started and not w.down and not w.b.glide and w.b.jump<=.001 and w.b.vy<=.0:
            follow(actors.hero,"player",0,next,not w.b.swim)
        if w.started:
            if w.family_count and splash:
                for i in actors.family.size():
                    var cub=actors.family[i]
                    if cub.visible:follow(cub,"kin"+str(i),1,next,w.outing.index==i and not cub.swimming)
            for a in actors.visible_animals:
                if a.asleep or a.mode in ["dead","soar"] or a.has("flight"):continue
                if a.pos.distance_squared_to(w.player.pos)>(729. if a.role=="giant" else 289.):continue
                var role=2 if a.role=="giant" else 3 if a.role in ["rogue","raider"] or w.fauna[a.kind].temper=="hunter" else 1
                follow(actors.models[a.id].beast,a.id,role,next,not a.ally and not a.swim)
        if splash:splash.finish(w)
        states=next
    sward.update(w.player.pos,dt<=.0)
    var life=Vector2(weather(own,38.,PERSONAL),weather(wildlife,24.,WILD))
    if changed:refit()
    multimesh.visible_instance_count=active.size()
    ink.set_shader_parameter("clock",elapsed)
    ink.set_shader_parameter("lifetime",life)
    ink.set_shader_parameter("rain",rain)
    ink.set_shader_parameter("sense",Vector4(w.player.pos.x,w.player.pos.y,w.sense_range,w.scan_age if scan and w.trial.is_empty() else .0))
