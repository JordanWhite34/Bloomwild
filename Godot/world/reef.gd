extends Node3D
## Starfall's submerged gardens. Coordinates use the same metre survey
## as the swimmers and the seabed. The camera and simulated body can
## therefore query the same rock formations as the visible colonies.

const Dive=preload("res://simulation/downcurrent.gd")
const GROWTH=preload("res://shaders/reef.gdshader")
const CALCITE=preload("res://shaders/reef_stone.gdshader")
const PATH="res://art/reef/"
const CELL=14.
const SOLID_CELL=.2
const BORDER=.464
const LANE=2.361
const SHELTER=2.65
const STEP=1.317
const KEEP=7

# Key, detail distance, end distance, maximum tilt from the vertical.
# The lower canopy and rubble stop first. Colonies of rock and tall kelp
# hold the horizon across the more transparent patches of the outer reef.
const GUILDS=[
    [["oar","crown","tangle"],13.9,48.,.0],
    [["grass","grass_blue"],7.8,24.,.58],
    [["feather","quill"],9.9,32.,.383],
    [["fan","fan_gold"],11.3,43.,.097],
    [["pipe","vase"],8.8,29.,.436],
    [["nettle","star","worm","spiral"],7.48,21.,.329],
    [["grit","shells"],7.4,18.,.981],
    [["step","shale","marl","basalt"],13.,44.,.731],
    [["organ","wall","fold","needles"],19.1,56.,.0],
    [["arch","ruin"],24.7,61.,.0]]
# Stands and terraced outcrops in polar coordinates, in metres from the
# actual shelter. Gates face their swimming lanes. These settings never
# scale with graphics quality, so a solid obstacle remains where it grew.
const OUTCROPS={
    "amber":[["step",-117,5.8,1.21,27],["marl",-148,8.1,.92,118],["shale",-82,8.2,1.39,7],
        ["step",43,6.7,1.19,-17],["step",152,16.5,1.24,-49]],
    "pipes":[["organ",-147,6.2,1.04,16],["organ",-128,8.9,.731,79],["basalt",-97,6.4,1.18,22],
        ["organ",-31,12.6,.86,131],["basalt",126,5.9,1.332,12],["marl",161,9.4,1.17,-27]],
    "fans":[["marl",-109,6.4,1.17,68],["marl",-128,8.3,1.16,54],["marl",-148,7.,.78,83],
        ["step",41,7.4,1.087,116],["shale",143,6.1,.95,146],["marl",178,8.,1.07,87]],
    "fold":[["fold",122,7.17,1.274,-27],["fold",102,9.84,1.037,-29],["fold",83,12.8,.731,-42],
        ["marl",92,5.3,.869,6],["step",21,6.7,1.16,-2],["marl",-147,9.6,1.42,43]],
    "lantern":[["arch",21,12.,1.222,21],["step",-127,6.31,1.65,126],["marl",-159,8.2,1.1,54],
        ["step",-73,6.4,1.53,62],["wall",89,16.43,1.22,86]],
    "wall":[["wall",-94,7.2,1.91,84],["wall",-144,10.9,1.41,86],["wall",-56,10.5,1.62,96],
        ["wall",-40,16.6,.971,73],["wall",-161,16.4,1.22,79],["shale",134,6.31,1.13,49],
        ["step",82,7.4,1.971,12],["shale",101,9.2,1.81,47]],
    "cloisters":[["arch",11,12.5,1.341,11],["arch",-77,11.4,1.335,-77],
        ["wall",112,8.2,1.526,106],["fold",146,9.2,1.231,113],
        ["step",95,6.3,1.201,62],["organ",81,16.,1.273,53]],
    "needle":[["needles",-142,8.2,1.574,-126],["needles",-113,7.6,.891,29],
        ["needles",-96,14.9,1.244,47],["needles",136,8.4,1.323,-171],
        ["basalt",171,6.9,1.776,16],["organ",42,10.2,1.323,14]],
    "gate":[["ruin",-121,11.,1.372,-121],["fold",71,11.2,1.26,118],
        ["step",88,6.41,1.356,67],["wall",-28,13.42,1.41,28],
        ["marl",-33,7.2,1.572,-37],["ruin",138,16.5,1.13,-42]]}
# Companion growths cluster around individual sites, but the surrounding
# meadow also reflects regional exposure and depth.
const NURSERY={
    "amber":["oar","oar","tangle","quill","grass","pipe","nettle","worm"],
    "pipes":["pipe","pipe","vase","quill","grass_blue","feather","star","spiral"],
    "fans":["fan","fan","fan","fan_gold","feather","tangle","nettle","worm"],
    "fold":["feather","feather","fan_gold","tangle","grass","vase","pipe","nettle"],
    "lantern":["spiral","nettle","star","crown","fan_gold","vase","pipe","oar"],
    "wall":["crown","crown","crown","oar","grass_blue","spiral","vase","fan"],
    "cloisters":["fan","fan_gold","fan_gold","quill","vase","star","spiral","crown"],
    "needle":["spiral","crown","vase","vase","grass_blue","fan","nettle","worm"],
    "gate":["feather","tangle","crown","oar","nettle","nettle","worm","fan"]}
const WALLS=["wall","fold","organ","needles"]
const LARGE=["oar","crown","tangle","fan","fan_gold"]
const LEDGES=["step","shale","marl","basalt"]
const RIBBON=["oar","crown","tangle"]
const TUFTS=["grass","grass_blue"]
const WEED=["feather","quill"]
const LITTER=["grit","shells"]
const POLYPS=["nettle","star","worm","spiral"]
const ARMS=["fan","fan_gold"]
const POROUS=["pipe","vase"]

class Volume:
    var origin:Vector3
    var axes:Basis
    var half:Vector3
    var radius:float

class Strand:
    var node:MultiMeshInstance3D
    var count=0
    var bounds:AABB
    var local:AABB
    var poses:Array[Transform3D]=[]
    var boxes:Array[AABB]=[]
    var capacity=0

    func plant(t:Transform3D):
        var b:AABB
        if count==poses.size():
            poses.append(t)
            b=t*local
            boxes.append(b)
            node.multimesh.set_instance_transform(count,t)
        elif poses[count]!=t:
            poses[count]=t
            b=t*local
            boxes[count]=b
            node.multimesh.set_instance_transform(count,t)
        else:
            b=boxes[count]
        bounds=b if count==0 else bounds.merge(b)
        count+=1

    func present():
        if count>0 and node.multimesh.custom_aabb!=bounds:node.multimesh.custom_aabb=bounds
        if count!=node.multimesh.visible_instance_count:node.multimesh.visible_instance_count=count
        count=0

class Kind:
    var key:String
    var group:int
    var tilt:float
    var width:float
    var top:float
    var near:float
    var end:float
    var full:Strand
    var field:Strand
    var cages:Array[Volume]=[]

class Site:
    var name:String
    var root:Vector2
    var ways:Array[Vector2]=[]
    var stools:Array[Vector3]=[]

class Plant:
    var kind:Kind
    var pose:Transform3D
    var p:Vector2
    var boxes:Array[Volume]=[]

var types:Dictionary[String,Kind]={}
var sites:Array[Site]=[]
var founders:Array[Plant]=[]
var cells:Dictionary[Vector2i,Array]={}
var blocks:Dictionary[Vector2i,Array]={}
var stone=ShaderMaterial.new()
var tissue=ShaderMaterial.new()
var old_eye=Vector2.INF
var collision_eye=Vector2.INF
var neighboring:Array[Plant]=[]
var center_tile=Vector2i(30000,30000)
var quality=""
var grown=false
var active=false
var fields=Vector2.ONE


var ready_to_draw=false
var target_forms:Array[Kind]=[]
var progress=0
var cluster_index=0
var candidate=Vector2.INF
var underplant:Array[Vector2i]=[]
var table:Dictionary={}

func setup():
    if grown:return
    grown=true
    visible=false
    for i in GUILDS.size():
        var group=GUILDS[i]
        for key in group[0]:
            var k=Kind.new()
            types[key]=k
            k.key=key
            k.group=i
            k.near=group[1]
            k.end=group[2]
            k.tilt=group[3]
            target_forms.append(k)
    for id in Dive.SITES:
        var record=Dive.SITES[id]
        var site=Site.new()
        site.name=id
        site.root=record[1]
        for way in record[2]:site.ways.append(Wild.dir(deg_to_rad(way.x))*way.y)
        sites.append(site)

func prepare_surface():
    # Store the raw mip chain in the build to avoid rebuilding it on a
    # shallow swim. Godot reads its bytes directly, with no image importer.
    var image=FileAccess.get_file_as_bytes(PATH+"tissue.dat")
    var atlas=Image.create_from_data(1024,1024,true,Image.FORMAT_RGBA8,image)
    var pigments=ImageTexture.create_from_image(atlas)
    # Reuse the textures retained by the terrain's SurfaceMaps.apply().
    # ResourceLoader shares them by path, including the normal map.
    stone.set_shader_parameter("strata_diff",load("res://assets/materials/rock_face_04_diff.jpg"))
    stone.set_shader_parameter("strata_normal",load("res://assets/materials/rock_face_04_normal.jpg"))
    stone.set_shader_parameter("shingle_diff",load("res://assets/materials/brown_mud_rocks_01_diff.jpg"))
    for m in [stone,tissue]:
        m.set_shader_parameter("tissue",pigments)
        m.set_shader_parameter("grain",Wild.noise_map())
    table=JSON.parse_string(FileAccess.get_file_as_string(PATH+"stone.json"))

func prepare_kind(k:Kind):
    k.full=batch(k,false)
    k.field=batch(k,true)
    var hull=k.full.local.merge(k.field.local)
    var extent=Vector2(maxf(absf(hull.position.x),absf(hull.end.x)),maxf(absf(hull.position.z),absf(hull.end.z)))
    k.width=extent.length()
    k.top=hull.end.y
    if not table.has(k.key):return
    for row in table[k.key]:
        var shape=Volume.new()
        shape.origin=Vector3(row[0],row[1],row[2])
        shape.axes=Basis(Vector3(row[6],row[7],row[8]),Vector3(row[9],row[10],row[11]),Vector3(row[12],row[13],row[14])).orthonormalized()
        shape.half=Vector3(row[3],row[4],row[5])
        shape.radius=shape.half.length()
        k.cages.append(shape)

# Optional approach work. Prepare one species per frame on surface swims
# and at most a few local squares with a lens. Session start and saves
# restored on the reef can step straight to move() with no precondition.
func warm(eye:Vector3=Vector3.INF)->bool:
    if not grown:setup()
    if ready_to_draw:
        if quality!=Wild.settings.quality:adjust()
        if eye.is_finite() and not active:premix(Wild.pos(eye),5)
        return underplant.is_empty()
    # First shader assignment prepares the spatial materials. Give each
    # pipeline and the atlas transfer their own frame on an approach.
    if progress==0:
        stone.shader=CALCITE
    elif progress==1:
        tissue.shader=GROWTH
    elif progress==2:
        prepare_surface()
    elif progress<target_forms.size()+3:
        prepare_kind(target_forms[progress-3])
    elif cluster_index<sites.size():
        nursery(sites[cluster_index])
        cluster_index+=1
    else:
        ready_to_draw=true
        table.clear()
        adjust()
        if eye.is_finite():premix(Wild.pos(eye),5)
        return underplant.is_empty()
    progress+=1
    return false

func reach()->float:
    return 56.*fields.y+22.+STEP

func premix(p:Vector2,count:int):
    if p.distance_squared_to(candidate)>10.5:
        candidate=p
        underplant.clear()
        var tile=Vector2i((p/CELL).floor())
        trim(tile)
        # Scatter centres its ring on the current 14 m square. Prepare
        # all of that ring and a margin for both a cell change and camera
        # movement between calls. Crossing a corner can change both axes.
        var diameter=reach()+CELL+3.25
        var near:Array[Vector2i]=[]
        for dz in range(-KEEP,KEEP+1):
            for dx in range(-KEEP,KEEP+1):
                var cell=tile+Vector2i(dx,dz)
                if cells.has(cell):continue
                var q=(Vector2(cell)+Vector2.ONE*.5)*CELL
                var d=q.distance_squared_to(p)
                if d>diameter*diameter:continue
                if d<42.*42.:near.append(cell)
                else:underplant.append(cell)
        underplant.append_array(near)
    for i in mini(count,underplant.size()):
        var key:Vector2i=underplant.pop_back()
        if not cells.has(key):cells[key]=meadow(key)

func batch(k:Kind,low:bool)->Strand:
    var name_id=k.key+("_far" if low else "")
    var d=Wild.mesh_data("reef",name_id)
    # BIO3 stores the three charts contiguously. Feed their float buffers
    # directly to the shader and avoid an authoring loop over each vertex.
    var attrs=[]
    attrs.resize(Mesh.ARRAY_MAX)
    attrs[Mesh.ARRAY_VERTEX]=d.xyz
    attrs[Mesh.ARRAY_NORMAL]=d.norm
    attrs[Mesh.ARRAY_INDEX]=d.indices
    attrs[Mesh.ARRAY_CUSTOM0]=d.fixed.to_byte_array().to_float32_array()
    attrs[Mesh.ARRAY_CUSTOM1]=d.joints.to_byte_array().to_float32_array()
    attrs[Mesh.ARRAY_CUSTOM2]=d.pigment.to_byte_array().to_float32_array()
    var a=Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
    var b=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
    var c=Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
    var piece=ArrayMesh.new()
    piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,attrs,[],{},a|b|c)
    var instances=MultiMesh.new()
    instances.transform_format=MultiMesh.TRANSFORM_3D
    instances.mesh=piece
    var layer=Strand.new()
    layer.node=MultiMeshInstance3D.new()
    layer.node.name=name_id
    layer.local=piece.get_aabb()
    layer.capacity=512 if k.group<8 else 72
    instances.instance_count=layer.capacity
    instances.visible_instance_count=0
    layer.node.multimesh=instances
    layer.node.material_override=stone if k.group>=6 else tissue
    layer.node.set_instance_shader_parameter("tier",Vector4(k.near,k.end,1. if low else .0,2. if k.group in [0,3] else 1. if k.group<6 else .0))
    layer.node.extra_cull_margin=2.93 if k.group==0 else .52
    add_child(layer.node)
    return layer

func adjust():
    quality=Wild.settings.quality
    var high=quality=="High"
    var normal=quality!="Performance"
    fields=Vector2(1.296,1.164) if high else Vector2.ONE if normal else Vector2(.77,.878)
    for m in [stone,tissue]:m.set_shader_parameter("reach",fields)
    for k in types.values():
        k.field.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        k.full.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (high or normal and (k.group in [0,3] or k.group>=7)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    old_eye=Vector2.INF
    candidate=Vector2.INF
    center_tile=Vector2i(30000,30000)

func move(eye:Vector3,sun:Vector3,clock:float,night:float,reduced:bool,on:bool):
    if not on:
        if active:
            active=false
            visible=false
            old_eye=Vector2.INF
            collision_eye=Vector2.INF
            blocks.clear()
        return
    if not ready_to_draw:
        while not ready_to_draw:warm()
    if quality!=Wild.settings.quality:adjust()
    var here=Wild.pos(eye)
    if not active:
        candidate=Vector2.INF
        underplant.clear()
        center_tile=Vector2i(30000,30000)
    if here.distance_squared_to(old_eye)>STEP*STEP:
        old_eye=here
        scatter(here)
    # The harmonics in the shader return to the same state at the phase
    # boundary. Animating from the simulation clock also handles time jumps.
    var phase=fposmod(clock,256.)*(TAU/256.)
    for m in [stone,tissue]:
        m.set_shader_parameter("phase",phase)
        m.set_shader_parameter("night",night)
        m.set_shader_parameter("lens",eye)
        m.set_shader_parameter("sunlight",sun)
        m.set_shader_parameter("motion",.31 if reduced else 1.)
    if not active:
        active=true
        visible=true

func shelter(site:Site,p:Vector2,extent:float)->bool:
    if not site:return false
    var d=p-site.root
    if d.length_squared()<pow(SHELTER+extent,2.):return true
    for way in site.ways:
        var reach=way.length_squared()
        var near=d-way*clampf(way.dot(d)/reach,.0,1.)
        var clearance=LANE+1.68 if site.name=="gate" and way.x<.0 else LANE
        if near.length_squared()<pow(clearance+extent,2.):return true
    return false

func unoccupied(site:Site,p:Vector2,span:float)->bool:
    if not site:return true
    for seat in site.stools:
        var dx=seat.x-p.x
        var dz=seat.z-p.y
        if dx*dx+dz*dz<(seat.y+span)*(seat.y+span):return false
    return true

func grow(group:Array,key:String,p:Vector2,scale:float,angle:float,site:Site,planted=false)->Plant:
    var k:Kind=types[key]
    var base=Wild.soil(p)
    if base> -1.97:return
    var family=k.group
    var radius=k.width*scale
    if not planted:
        var margin=radius+(.871*scale if family==0 else .071)
        if shelter(site,p,margin) or not unoccupied(site,p,.57*radius):return
    var incline=Basis.IDENTITY
    if k.tilt>.0:
        var fall=Wild.height(p.x-.5,p.y)-Wild.height(p.x+.5,p.y)
        var rise=Wild.height(p.x,p.y-.5)-Wild.height(p.x,p.y+.5)
        var n=Vector3(fall,1.,rise).normalized()
        if n.y<.537:return
        incline=Basis(Quaternion(Vector3.UP,Vector3.UP.lerp(n,k.tilt).normalized()))
    var basis=incline*Basis(Vector3.UP,angle)
    var roof=k.top*basis.y.y+absf(basis.x.y)*k.width+absf(basis.z.y)*k.width
    var size=minf(scale,(-base-BORDER)/maxf(.1,roof))
    if size<.424*scale:return
    var burial=.063 if family==0 else .024 if family<6 else .003 if family==6 else .093
    var origin=Vector3(p.x,base-burial*size,p.y)
    var unit=Plant.new()
    unit.kind=k
    unit.pose=Transform3D(basis.scaled(Vector3.ONE*size),origin)
    unit.p=p
    group.append(unit)
    return unit

func nursery(site:Site):
    var rng=RandomNumberGenerator.new()
    rng.seed=14974+int(site.root.x)*14741+int(site.root.y)*7417
    var formations:Array[Plant]=[]
    for record in OUTCROPS[site.name]:
        var key=record[0]
        var p=site.root+Wild.dir(deg_to_rad(record[1]))*record[2]
        var form=grow(founders,key,p,record[3],deg_to_rad(record[4]),site,true)
        if not form:continue
        formations.append(form)
        var size=form.pose.basis.y.length()
        if key in ["arch","ruin"]:
            # Leave open water beneath the missing rock. Keep associated
            # plants on the two buttresses, with low growth at their feet.
            for sign in [-1.,1.]:
                var position=form.pose*Vector3(sign*(5.745 if key=="ruin" else 3.81),.0,.0)
                site.stools.append(Vector3(position.x,size*1.714,position.z))
        else:
            site.stools.append(Vector3(p.x,form.kind.width*size*.731,p.y))
    var pool=NURSERY[site.name]
    var cast=0.
    for i in 39:
        var a=2.399963*i+rng.randf_range(-.267,.267)
        var gap=4.27+pow(rng.randf(),1.69)*15.84
        var point=site.root+Vector2.from_angle(a)*gap
        var chosen=pool[rng.randi_range(0,pool.size()-1)]
        var spread=1.69 if chosen in LARGE else 1.26
        for j in rng.randi_range(3,6):
            var q=point+Vector2.from_angle(a+j*2.276)*spread*sqrt(rng.randf())
            var plant=chosen if j<2 else pool[rng.randi_range(0,pool.size()-1)] if j==2 else TUFTS[rng.randi()&1]
            if j==4:plant=POLYPS[rng.randi()&3]
            var multiplier=rng.randf_range(.671,1.251)
            if plant in ARMS:multiplier*=1.193
            var direction=cast+rng.randf_range(-.647,.647) if plant in ARMS else rng.randf()*TAU
            var placed=grow(founders,plant,q,multiplier,direction,site)
            if placed and plant in LARGE:
                site.stools.append(Vector3(q.x,multiplier*.473,q.y))
        cast+=.617
    for form in formations:
        skirts(site,form,rng)

# The lee sides shelter short eelgrass, chalk fragments and colonies
# unable to survive in the centre of the tidal flow. Set them at the
# exposed foot of each rock. Leave the actual swimming passage empty.
func skirts(site:Site,form:Plant,rng:RandomNumberGenerator):
    var key=form.kind.key
    var angle=Wild.aim(form.p-site.root)
    var deep=site.name in ["cloisters","gate","lantern","needle","wall"]
    var grass=TUFTS[1 if deep else 0]
    var frond=WEED[1 if site.name in ["pipes","wall","amber"] else 0]
    var gravel=LITTER[1 if key in ["step","fold","marl","arch"] else 0]
    var rim=form.pose.basis.y.length()
    if key in ["arch","ruin"]:
        var base=5.765 if key=="ruin" else 3.82
        for side in [-1.,1.]:
            var anchor=Wild.pos(form.pose*Vector3(base*side,.0,.0))
            var cursor=Wild.pos(form.pose*Vector3(base*side,.0,-1.834))
            var current=Vector2.from_angle(-angle)
            for i in 12:
                var y=(float(i)-4.43)*.317+rng.randf_range(-.174,.174)
                var z=rng.randf_range(-.744,.214)+.218*y*y
                var offset=Wild.pos(form.pose.basis*Vector3(y*side,.0,z))
                var plant=gravel if i%4==0 else frond if i==5 or i==9 else grass
                var scale=rng.randf_range(.531,1.216)
                edge(site,plant,cursor+offset,scale,rng.randf()*TAU)
            var accent="vase" if deep else "pipe"
            edge(site,accent,cursor+current*side*.613,1.34,angle+.721)
            var bright="fan_gold" if site.name!="gate" else "fan"
            edge(site,bright,cursor+current*side*.731-Wild.dir(angle)*1.116,1.113,angle+side*.579)
            # Fit the fringing forest just past the buttress so the open
            # centre of the vault always frames a second habitat beyond.
            for j in 4:
                var shift=side*rng.randf_range(4.19,7.311)
                if key=="ruin":shift+=side*1.61
                var beyond=Wild.dir(angle)*rng.randf_range(5.,15.)+current*shift
                var shoot="crown" if j<2 else bright if j==2 else "oar"
                edge(site,shoot,form.p+beyond,rng.randf_range(.771,1.151),angle+side*.383*j)
            var leeward=Wild.dir(angle)*2.213*rim+anchor
            edge(site,"crown",leeward+current*side*1.7,1.252,angle)
    else:
        var away=Wild.dir(angle)
        var radius=(.619 if form.kind.group==8 else .643)*form.kind.width*rim
        var start=angle+PI+rng.randf_range(-.693,.559)
        var count=7 if form.kind.group==8 else 5
        for j in count:
            var direction=Wild.dir(start+j*.467-.947)
            var gap=radius+rng.randf_range(-.231,.574)
            var kind=gravel if j==1 or j==4 else grass
            edge(site,kind,form.p+direction*gap,rng.randf_range(.536,1.123),angle-.641*j)
        var left=Vector2.from_angle(-angle)*(-1. if rng.randf()>.5 else 1.)
        var position=form.p+left*(radius+.29)-away*.171
        edge(site,frond,position,rng.randf_range(.774,1.271),angle+1.274)
        if site.name in ["amber","wall"]:
            edge(site,"oar",form.p+left*radius+away*2.482,.927,angle)
        if site.name=="fans":
            edge(site,"fan",position+left*.462+away*.637,1.143,angle+1.43)

func edge(site:Site,species:String,p:Vector2,scale:float,angle:float):
    var k=types[species]
    var extent=.18+scale*(k.width+(.932 if k.group==0 else .0))
    if shelter(site,p,extent):return
    grow(founders,species,p,scale,angle,site,true)

func meadow(tile:Vector2i)->Array:
    var list=[]
    var origin=Vector2(tile)*CELL
    var center=origin+Vector2.ONE*(CELL*.5)
    var rng=RandomNumberGenerator.new()
    rng.seed=47837019+tile.x*1254789+tile.y*1393853
    var site:Site
    for row in sites:
        if row.root.distance_squared_to(center)<62.*62.:
            site=row
            break
    # A meandering channel cuts through intervals of forest. The nested
    # fields vary exposure over hundreds of metres, then over individual
    # sandbars. A bed never changes species on an adjacent cell refresh.
    var swale=sin(.0123*center.x+.0099*center.y+.317*sin(.0352*center.y))
    var side=sin(.093*center.x-.021*center.y+.733*cos(.107*center.y+.019*center.x))
    var ledge=sin(.0271*center.y+.031*center.x+.91*side)
    var forest=.641*swale+.433*side-.37*ledge
    var reef=.648*ledge-.241*side+.313*sin(.008*center.x-.021*center.y)
    var thick=absf(side)>.221 and absf(ledge)>.104
    var school=site and site.root.distance_squared_to(center)<17.*17.
    var pieces=rng.randi_range(1,3) if school else rng.randi_range(3,7) if thick else 2
    var poses:Array[Vector3]=[]
    for i in pieces:
        var p=origin+Vector2(rng.randf(),rng.randf())*CELL
        var depth=-Wild.soil(p)
        if depth<1.89:continue
        var angle=rng.randf()*TAU
        var slate=reef>.0
        var long=depth>4.23 and (forest>.146 or (site and site.name in ["amber","wall"]))
        var salt=depth>6.173
        var natural=sin(.114*p.y-.32*cos(p.x*.471)+1.76*swale)
        var above=sin(.079*p.x-.044*p.y+.37*side)
        var favoured=absf(natural)>.197 and absf(above)>.217
        var amber=(swale+natural*.346)>.053
        var trail=1.94+rng.randf()
        var species=TUFTS[1 if salt else 0]
        var c=rng.randf()
        if not thick or not favoured:
            if c<.633:species=LITTER[rng.randi()&1]
        elif c<.197+.196*reef and depth>3.112:
            species=ARMS[1 if amber else 0] if rng.randf()>.527 else POROUS[rng.randi()&1]
        elif long and c<.67:
            species=RIBBON[rng.randi_range(0,2) if salt else 0 if amber else 2]
        elif c<.56:
            species=WEED[1 if amber else 0]
        elif c<.71:
            species=POLYPS[rng.randi()&3]
        if site and favoured and rng.randf()<.437:
            var key_pool=NURSERY[site.name]
            species=key_pool[rng.randi_range(0,key_pool.size()-1)]
        if (i==0 or (i<3 and reef>.337)) and not school and favoured:
            var rock=LEDGES[(rng.randi()&1)+(2 if slate else 0)]
            var size=rng.randf_range(.547,1.443) if depth>3.17 else .69
            if i==0 and salt and thick and rng.randf()<.317:
                rock=WALLS[rng.randi()&3]
                size=minf(size,1.25)
            var form=grow(list,rock,p,size,angle,site)
            if form:
                var exclusion=form.kind.width*size*.617
                poses.append(Vector3(p.x,exclusion,p.y))
                trail+=exclusion
        var count=rng.randi_range(3,7) if thick else rng.randi_range(2,4)
        for j in count:
            var key=species
            if j>=2:
                var q=rng.randf()
                if q<.331:key=TUFTS[1 if salt else 0]
                elif q<.544:key=LITTER[rng.randi()&1]
                elif q<.692:key=WEED[rng.randi()&1]
                elif q<.797:key=POLYPS[rng.randi()&3]
            var yaw=angle+2.398*j+rng.randf_range(-.417,.417)
            var a=Vector2.from_angle(yaw)
            var offset=trail*sqrt(rng.randf())
            var spot=p+a*offset
            var empty=true
            for stand in poses:
                if Vector2(stand.x,stand.z).distance_squared_to(spot)<stand.y*stand.y:
                    empty=false
                    break
            if not empty:continue
            var size=rng.randf_range(.491,1.16)
            if key in TUFTS:size*=rng.randf_range(1.,1.741)
            if key in RIBBON:size*=1.+.271*clampf((depth-4.3)*.316,.0,1.)
            var orientation=.87*swale+rng.randf_range(-.399,.49) if key in ARMS else yaw
            grow(list,key,spot,size,orientation,site)
    return list

func trim(tile:Vector2i):
    for key in cells.keys():
        if abs(key.x-tile.x)>KEEP or abs(key.y-tile.y)>KEEP:cells.erase(key)

func scatter(eye:Vector2):
    var tile=Vector2i((eye/CELL).floor())
    if tile!=center_tile:
        center_tile=tile
        trim(tile)
        neighboring.clear()
        var core=(Vector2(tile)+Vector2.ONE*.5)*CELL
        # The nearest point of a source cell can contribute a colony to
        # any lens position in this square. Candidate expansion accounts
        # for meadow spread and the full range of the largest formation.
        var range_sq=pow(reach(),2.)
        for planted in founders:
            if core.distance_squared_to(planted.p)<range_sq:neighboring.append(planted)
        for dz in range(-KEEP,KEEP+1):
            for dx in range(-KEEP,KEEP+1):
                var square=tile+Vector2i(dx,dz)
                var gap=Vector2(dx,dz)*CELL
                if gap.length_squared()>range_sq:continue
                if not cells.has(square):cells[square]=meadow(square)
                for plant in cells[square]:
                    var limit=plant.kind.end*fields.y+12.414
                    if plant.p.distance_squared_to(core)<=limit*limit:neighboring.append(plant)
    var shapes=eye.distance_squared_to(collision_eye)>5.44*5.44
    if shapes:
        blocks.clear()
        collision_eye=eye
    for plant in neighboring:show_form(plant,eye,shapes)
    for k in types.values():
        k.full.present()
        k.field.present()

func show_form(plant:Plant,eye:Vector2,shapes:bool):
    var k=plant.kind
    var d=plant.p.distance_squared_to(eye)
    var end=k.end*fields.y+STEP
    if d>end*end:return
    var mid=k.near*fields.x
    var band=minf(1.19,mid*.073)+STEP
    if d<=(mid+band)*(mid+band) and k.full.count<k.full.capacity:k.full.plant(plant.pose)
    if d>=(mid-band)*(mid-band) and k.field.count<k.field.capacity:k.field.plant(plant.pose)
    if shapes and d<34.*34. and k.cages:add_cages(plant)

func add_cages(plant:Plant):
    if not plant.boxes:
        var basis=plant.pose.basis.orthonormalized()
        var size=plant.pose.basis.y.length()
        for cage in plant.kind.cages:
            var v=Volume.new()
            v.origin=plant.pose*cage.origin
            v.axes=basis*cage.axes
            v.half=cage.half*size
            v.radius=cage.radius*size
            plant.boxes.append(v)
    for v in plant.boxes:
        var low=Vector2i(((Wild.pos(v.origin)-Vector2.ONE*(v.radius+.93))*SOLID_CELL).floor())
        var high=Vector2i(((Wild.pos(v.origin)+Vector2.ONE*(v.radius+.93))*SOLID_CELL).floor())
        for iz in range(low.y,high.y+1):
            for ix in range(low.x,high.x+1):
                var id=Vector2i(ix,iz)
                if not blocks.has(id):blocks[id]=[]
                blocks[id].append(v)

func clear(p:Vector3,radius:float)->Vector3:
    if not active or blocks.is_empty():return p
    var here=p
    var padding=maxf(.0,radius)+.003
    var limit=padding*padding
    var normal=Vector3.ZERO
    for i in 21:
        var key=Vector2i((Wild.pos(here)*SOLID_CELL).floor())
        if not blocks.has(key):return here
        var moved=false
        for v:Volume in blocks[key]:
            var r=v.radius+padding
            if v.origin.distance_squared_to(here)>r*r:continue
            var point=(here-v.origin)*v.axes
            var q=point.clamp(-v.half,v.half)
            var delta=point-q
            var gap=delta.length_squared()
            if gap>=limit-.0000001:continue
            if gap>.0000001:
                var depth=sqrt(gap)
                var outward=v.axes*(delta/depth)
                var lift=padding-depth
                var backward=minf(.0,outward.dot(normal))
                if backward<-.1:
                    # Two slanted faces can keep pushing in opposite
                    # directions. Resolve the second one by sliding along
                    # the first, retaining the passage between both.
                    var tangent=outward-normal*backward
                    var along=tangent*(lift/maxf(.0021,1.-backward*backward))
                    here+=along.limit_length(maxf(.071,lift))
                else:
                    here+=outward*lift
                normal=outward
            else:
                var margin=v.half-point.abs()
                var axis=margin.min_axis_index()
                var signum=1. if point[axis]>=.0 else -1.
                point[axis]=signum*(v.half[axis]+padding)
                here=v.origin+v.axes*point
            moved=true
        if not moved:return here
        var floor_level=Wild.soil(Wild.pos(here))+padding
        if here.y<floor_level:
            here.y=floor_level
            normal=Vector3.UP
        if i==6 and open_point(here,padding-.001):return here
    if open_point(here,padding-.001) or here.distance_squared_to(p)<.213*.213:return here
    return crevice(here,p,padding)

func open_point(p:Vector3,padding:float)->bool:
    var key=Vector2i((Wild.pos(p)*SOLID_CELL).floor())
    if not blocks.has(key):return true
    for v:Volume in blocks[key]:
        var r=v.radius+padding
        if v.origin.distance_squared_to(p)>r*r:continue
        var a=(p-v.origin)*v.axes
        if a.distance_squared_to(a.clamp(-v.half,v.half))<padding*padding:return false
    return true

# An abrupt lens cut or a restored simulation can start completely
# inside two overlapping ledges. If their projections alternate, find
# the nearest open seam. Ordinary motion never needs this slower pass.
func crevice(at:Vector3,start:Vector3,padding:float)->Vector3:
    var phase=Wild.aim(Wild.pos(at-start))
    var nearest=Vector3.INF
    var limit=INF
    for gap in [.026,.074,.153,.287,.473,.739,1.181,1.829,2.817,4.171]:
        for i in 11:
            var v=Wild.dir(phase+i*TAU/10.)
            var q=at+gap*(Vector3(v.x,.0,v.y) if i<10 else Vector3.UP)
            q.y=maxf(q.y,Wild.soil(Wild.pos(q))+padding)
            var d=q.distance_squared_to(start)
            if d>=limit or q.y>-.051 or not open_point(q,padding):continue
            nearest=q
            limit=d
        if limit<INF:return nearest
    return at
