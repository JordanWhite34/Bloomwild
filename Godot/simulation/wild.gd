extends Node
const Wings=preload("res://actors/wings.gd")
const Faces=preload("res://simulation/faces.gd")
const Parts=preload("res://simulation/parts.gd")

const RangeBook=preload("res://simulation/ranges.gd")

# Shared, immutable body profiles, habitats and art libraries.
var book: Dictionary
var island: Dictionary
var tiles: PackedFloat32Array
var colors: PackedByteArray
var biomes: PackedByteArray
var cache: Dictionary = {}
var mesh_guard=Mutex.new()
var objects: Dictionary = {}
const TREE_CELL=40.
var tree_cells: Dictionary[Vector2i,Array] = {}
var tree_giants: Array[Dictionary] = []
var regions: Array
var icons: Dictionary = {}
var plates: Dictionary = {}
var settings: Dictionary = {
    "music":0.58,"effects":0.72,"ambience":0.48,"sound":true,"vibration":.71,
    "quality":"Balanced","camera":0.84,"reduce_motion":false,"hud":"Field",
    "follow":true,"depth":true,"labels":true,"drain":true,"difficulty":"Normal",
    "fullscreen":false,"invert":false,"ui_scale":1.0,"autopause":true,"hints":true
}
var test_run=false
var perf=false
var save_dir="user://"
var captures="user://playtest/captures/"
const Continent=preload("res://simulation/continent.gd")
const N=Continent.WIDTH
const SPAN=3200.
const LIMIT=1520.
const HALF=SPAN*.5
const Z0=HALF+192.
var micro_cells:PackedByteArray
var micro:PackedFloat32Array
var horizon:PackedVector2Array
var cell_chart:ImageTexture
var patch_chart:ImageTexture
const TOTAL=N*N
const OTHER_FEATURES={
    "branch":"Branch antler","ram":"Ram curl","scales":"Scale fan","bristles":"Bristles",
    "gills":"Gill folds","lure":"Angler lure","barbs":"Hook spines","armor":"Armor","feather":"Flight feather"}
const BONE_NAMES=["Body","Head","Eyes","Jaw","Pinna L","Pinna R",
    "Hind L","Hind R","Front L","Front R","Extra L","Extra R",
    "Shin L","Shin R","Forearm L","Forearm R","Extra shin L","Extra shin R",
    "Heel L","Heel R","Foot L","Foot R","Extra foot L","Extra foot R",
    "Caudal 1","Caudal 2","Wing L","Wing R","Caudal 3","Pelvis","Thorax","Neck",
    "Hock L","Hock R","Carpal L","Carpal R","Extra hock L","Extra hock R","Left wing fan","Right wing fan",
    "Maxilla L","Maxilla R","Trunk proximal","Trunk mid","Trunk distal","Tongue",
    "Eye L","Pupil L","Upper lid L","Lower lid L","Eye R","Pupil R","Upper lid R","Lower lid R",
    "Eye L2","Pupil L2","Upper lid L2","Lower lid L2","Eye R2","Pupil R2","Upper lid R2","Lower lid R2",
    "Eye L3","Pupil L3","Upper lid L3","Lower lid L3","Eye R3","Pupil R3","Upper lid R3","Lower lid R3",
    "Hyoid","Naris L","Naris R"]

# Rigid changes to the entire head (a juvenile skull or a banking
# Skyshrike) also carry the jaw chain, orbit and lids.
const HEAD_JOINTS=[1,2,3,4,5,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,71,72]

# Launch keeps the title on screen while large tables are read. Unit
# scenes and offline baking still get a fully prepared world on entry.
const ATLAS="res://assets/plates/starfall.webp"
var map_in_flight=false
var preparation=0
const STAGES=5

func _ready() -> void:
    var args=OS.get_cmdline_user_args()
    test_run="--qa" in args
    perf="--profile" in args
    if test_run:
        save_dir="user://playtest/"
        var dest=OS.get_environment("BLOOMWILD_CAPTURES")
        if not dest.is_empty():captures=dest.trim_suffix("/")+"/"
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(captures+"score"))
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_dir))
    if not test_run:read_settings()
    if staged_load():
        map_in_flight=ResourceLoader.load_threaded_request(ATLAS,"Texture2D")==OK
    else:
        while preparation<STAGES:prepare_more()

func staged_load()->bool:
    return "--opening" in OS.get_cmdline_user_args() if test_run else DisplayServer.get_name()!="headless"

func prepare_more():
    match preparation:
        0:read_profiles()
        1:Continent.terrain(self)
        2:Continent.canopy(self)
        3:index_forest()
        4:
            Continent.populate(self)
            preload("res://simulation/forage_sites.gd").plant_orchard(self)
        _:return
    preparation+=1

func read_profiles():
    book=JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog/wilds.json"))
    island=JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog/island.json"))
    book.base.marks=[]
    book.base.joints=Parts.Joints.clean([])
    # The valley's native stalker has a high wither and a broad jaw.
    for a in [book.base,book.plans[0].model]:
        a.eyes=.848
        a.brow=1.183
        a.cheek=1.081
        a.muzzleWidth=1.097
        a.jaw=1.105
        a.crownSize=.917
        a.earTilt=.19
        a.ear=1.016
        a.neck=.893
        a.iris="#d48127"
        a.haunch=1.091
        a.shoulder=1.087
        a.quills=.836
        a.forearm=1.073
        a.thigh=1.074
        a.pawSize=1.085
        a.form.bulk=1.026
        a.form.tailSize=.986
        a.form.height=1.081
        a.form.length=1.046
        style(a,["#3f605c","#b6a177","#ac5f33"])
    book.naturalPalettes[0]=["#3f605c","#b6a177","#ac5f33"]
    for plan in book.plans:plan.model.marks=[]
    book.features.append_array(OTHER_FEATURES.keys())
    book.ornamentNames.merge(OTHER_FEATURES)
    Parts.register(book)
    book.patterns.append_array(["marble","rosettes","saddle"])
    for animal in book.bestiary.values():
        animal.look.marks=[]
    # Put sensory organs above the brow so they do not obscure the eyes.
    for spec in book.bestiary.values():
        for raw in spec.look.decorations:
            if raw.type=="eyes" and raw.zone=="head":
                raw.u=.328
                raw.angle=.73
                raw.size=.274
                raw.tone="coat"
                raw.offset=-.039
            if raw.type=="tufts" and raw.zone=="head":
                raw.u=.124
                raw.angle=1.812
                raw.size=.761
                raw.tone="coat"
                raw.tilt=-.916
            if raw.type=="sails" and raw.zone=="head":
                raw.u=.209
                raw.angle=.051
                raw.size=.634
            if raw.type=="gems" and raw.zone=="head":
                raw.u=.216
                raw.angle=.362
                raw.size=.476
            if raw.type=="feelers" and raw.zone=="head":
                raw.u=.261
                raw.size*=.692
                raw.angle=.58
    for slot in book.slots:
        for kind in book.partNames[slot]:book.parts[kind].slot=slot
    RangeBook.register(book)
    Faces.register(book)
    preload("res://simulation/caudal.gd").register(book)
    Wings.register(book)
    preload("res://simulation/integument.gd").register(book)
    var column=preload("res://simulation/spine.gd")
    book.base.spine=column.clean(book.base.spine)
    for p in book.plans:
        p.model.spine=column.clean(p.model.spine)
        p.model.foundation=p.mode
    for creature in book.bestiary.values():creature.look.spine=column.clean(creature.look.spine)
    preload("res://simulation/morphology.gd").native(book)
    load("res://simulation/frontier.gd").register(book)
    regions=book.regions.keys()

func index_forest():
    # The largest fluted trunks are wider than an entire bin.
    for a in island.obstacles:
        var key=Vector2i(floori(a.x/6.),floori(a.z/6.))
        if not objects.has(key):objects[key]=[]
        objects[key].append(a)
        if a.r>4.4:
            var radius=ceili((a.r+1.7)/6.)-1
            for i in range(-radius,radius+1):
                for j in range(-radius,radius+1):
                    if i==0 and j==0:continue
                    var offset=key+Vector2i(i,j)
                    if not objects.has(offset):objects[offset]=[]
                    objects[offset].append(a)
    index_trees()

# Build once after the clearings, nursery and groves have been placed.
# Cells contain references to the original rows, including giant trees.
func index_trees():
    tree_cells.clear()
    tree_giants.clear()
    for tree:Dictionary in island.trees:
        var cell=Vector2i(floori(tree.x/TREE_CELL),floori(tree.z/TREE_CELL))
        if not tree_cells.has(cell):
            var rows:Array[Dictionary]=[]
            tree_cells[cell]=rows
        tree_cells[cell].append(tree)
        if tree.get("giant",false) or tree.kind=="starTree":tree_giants.append(tree)

func read_settings() -> void:
    var file=ConfigFile.new()
    if file.load(save_dir+"options.cfg")!=OK:return
    for k in settings:
        var x=file.get_value("options",k,settings[k])
        if typeof(x)==typeof(settings[k]):settings[k]=x
    if not settings.quality in ["High","Balanced","Performance"]:settings.quality="High"
    if not settings.hud in ["Field","Full"]:settings.hud="Field"
    if not settings.difficulty in ["Normal","Story","Wild"]:settings.difficulty="Normal"
    settings.ui_scale=clampf(settings.ui_scale,0.8,1.25)
    settings.vibration=clampf(settings.vibration,.0,1.) if is_finite(settings.vibration) else .0

func save_settings():
    if test_run:return
    var file=ConfigFile.new()
    for k in settings:file.set_value("options",k,settings[k])
    file.save(save_dir+"options.cfg")

func icon(key:String) -> Texture2D:
    if not icons.has(key):
        var path="res://assets/icons/"+key+".svg"
        if not ResourceLoader.exists(path):path="res://assets/icons/dot.svg"
        icons[key]=load(path)
    return icons[key]

func _exit_tree():
    # A close during the survey must also retire ResourceLoader's ticket.
    if map_in_flight:
        ResourceLoader.load_threaded_get(ATLAS)
        map_in_flight=false

func plate(key:String) -> Texture2D:
    if map_in_flight and key=="starfall":
        map_in_flight=false
        var chart=ResourceLoader.load_threaded_get(ATLAS)
        if chart is Texture2D:plates[key]=chart
    if not plates.has(key):
        var path="res://assets/plates/"+key+".webp"
        if not ResourceLoader.exists(path):return icon("bone")
        plates[key]=load(path)
    return plates[key]

# Only the inspection code, pollinators and camera ray tests need the
# original Blender attributes. The common path uploads the cooked charts
# directly, without a per-vertex loop on the main thread.
func mesh_data(section:String,key:String)->Dictionary:
    var data=vertex_data(section,key)
    if not data.has("rgba"):return data
    mesh_guard.lock()
    if not data.has("joints"):
        var tint:PackedColorArray=data.rgba
        var uv:PackedVector2Array=data.uv
        var uv2:PackedVector2Array=data.uv2
        var n:int=data.count
        var fixed=PackedVector3Array()
        var pigment=PackedVector3Array()
        var joints=PackedVector4Array()
        fixed.resize(n)
        pigment.resize(n)
        joints.resize(n)
        for j in n:
            var c=tint[j]
            fixed[j]=Vector3(c.r,c.g,c.b)
            joints[j]=Vector4(uv[j].x,uv2[j].x,uv2[j].y,uv[j].y)
        data.fixed=fixed
        data.pigment=pigment
        data.joints=joints
    mesh_guard.unlock()
    return data

func vertex_data(section:String,key:String)->Dictionary:
    var path="res://art/"+section+"/"+key+".bio"
    mesh_guard.lock()
    var found=cache.get(path)
    mesh_guard.unlock()
    if found!=null:return found
    var f=FileAccess.open(path,FileAccess.READ)
    if not f:
        push_error("Unknown sculpt "+key)
        return {}
    var encoding=f.get_buffer(4).get_string_from_ascii()
    if encoding!="BIO3" and (encoding!="BIO4" or section!="botany"):
        push_error("Unrecognized sculpt format in "+path)
        return {}
    var n=f.get_32()
    var ni=f.get_32()
    var pack={
        "count":n,
        "xyz":f.get_buffer(n*12).to_vector3_array(),
        "norm":f.get_buffer(n*12).to_vector3_array()
    }
    if encoding=="BIO4":
        pack.rgba=f.get_buffer(n*16).to_color_array()
        pack.uv=f.get_buffer(n*8).to_vector2_array()
        pack.uv2=f.get_buffer(n*8).to_vector2_array()
    else:
        pack.fixed=f.get_buffer(n*12).to_vector3_array()
        pack.pigment=f.get_buffer(n*12).to_vector3_array()
        pack.joints=f.get_buffer(n*16).to_vector4_array()
    pack.indices=f.get_buffer(ni*4).to_int32_array()
    mesh_guard.lock()
    cache[path]=pack
    mesh_guard.unlock()
    return pack

func height(x:float,z:float)->float:
    var u=clampf(x+HALF,0.,N-1.001)
    var v=clampf(z+Z0,0.,N-1.001)
    var cx=int(u)>>6
    var cz=int(v)>>6
    var tile=micro_cells[cx+cz*50]-1
    if tile>=0:
        u=(u-cx*64)*2.
        v=(v-cz*64)*2.
        var pos=int(u)+129*(tile&7)+(int(v)+129*(tile>>3))*1032
        var s=u-int(u)
        return lerpf(lerpf(micro[pos],micro[pos+1],s),lerpf(micro[pos+1032],micro[pos+1033],s),v-int(v))
    var i=int(u)+int(v)*N
    var t=u-int(u)
    return lerpf(lerpf(tiles[i],tiles[i+1],t),lerpf(tiles[i+N],tiles[i+N+1],t),v-int(v))

func nearest_cell(x:float,z:float)->int:
    return clampi(roundi(x+HALF),0,N-1)+clampi(roundi(z+Z0),0,N-1)*N

func habitat(p:Vector2)->String:
    return regions[biomes[nearest_cell(p.x,p.y)]]

func soil(p:Vector2)->float:
    return height(p.x,p.y)

func floor_at(p:Vector2)->float:
    return maxf(-0.39,soil(p))

func point(p:Vector2,y:float=0.0)->Vector3:
    return Vector3(p.x,floor_at(p)+y,p.y)

func at(d:Dictionary)->Vector2:
    return Vector2(d.x,d.z)

func pos(v:Vector3)->Vector2:
    return Vector2(v.x,v.z)

func dir(yaw:float)->Vector2:
    return Vector2(sin(yaw),cos(yaw))

func aim(v:Vector2)->float:
    return atan2(v.x,v.y)

func resolve(p:Vector2,radius:float,elev:float)->Vector2:
    var cell=Vector2i(floori(p.x/6),floori(p.y/6))
    for x in 3:
        for z in 3:
            var key=cell+Vector2i(x-1,z-1)
            if not objects.has(key):continue
            for o in objects[key]:
                if elev>o.top:continue
                var center=Vector2(o.x,o.z)
                var d=p-center
                var safe=float(o.r)+radius
                if d.length_squared()<safe*safe:
                    p=center+(Vector2.RIGHT if d.length_squared()<0.00001 else d.normalized())*safe
    return Continent.CENTER+(p-Continent.CENTER).limit_length(LIMIT)

func stats(g:Dictionary,level:int)->Dictionary:
    var out={"life":100+10*(level-1),"power":15+2*(level-1),"voice":1,"guard":0,"agility":5}
    for key_part in Parts.loadout(g,book.slots):
        var part=book.parts[key_part]
        for key in part.mods:out[key]+=int(part.mods[key])
    out.guard=mini(65,out.guard)
    return out

func color3(html:String)->Vector3:
    var c=Color(html)
    return Vector3(c.r,c.g,c.b)

func smooth(a:float,b:float,x:float)->float:
    var k=clampf((x-a)/(b-a),0,1)
    return k*k*(3-2*k)

func style(model:Dictionary,swatch:Array):
    var names=["coat","belly","accent"]
    for k in 3:model.form[names[k]]=swatch[k]

func set_plan(model:Dictionary,i:int):
    for key in ["colossus","ridgeBill","bracers","foundation","relief","motion","markings"]:model.erase(key)
    var scheme=book.plans[i].model
    for k in scheme:
        if not k in ["form","decorations","marks","iris"]:model[k]=scheme[k]
    model.spine=scheme.spine.duplicate(true)
    model.joints=Parts.Joints.clean(scheme.get("joints",[]))
    for k in scheme.form:
        if not k in book.slots:model.form[k]=scheme.form[k]


# All variants, including those compiled offline for distant herds, must
# render the exact body plan available to the player in the editor.
func recipe_key(model:Dictionary)->String:
    var edition="BW110D_"
    return edition+JSON.stringify(model,"",true).sha256_text()

var elevation_image:ImageTexture
func relief_texture()->ImageTexture:
    if not elevation_image:
        elevation_image=ImageTexture.create_from_image(Image.create_from_data(N,N,false,Image.FORMAT_RF,tiles.to_byte_array()))
    return elevation_image

func bind_heights(mat:ShaderMaterial):
    if not cell_chart:
        cell_chart=ImageTexture.create_from_image(Image.create_from_data(50,50,false,Image.FORMAT_R8,micro_cells))
        patch_chart=ImageTexture.create_from_image(Image.create_from_data(1032,1032,false,Image.FORMAT_RF,micro.to_byte_array()))
    mat.set_shader_parameter("relief",relief_texture())
    mat.set_shader_parameter("micro_relief",patch_chart)
    mat.set_shader_parameter("micro_cells",cell_chart)

var noise_texture:Texture2D
func noise_map()->Texture2D:
    if noise_texture:return noise_texture
    var sequence=RandomNumberGenerator.new()
    sequence.seed=1223195
    var array=PackedByteArray()
    array.resize(256*256*4)
    for i in 256*256:array.encode_u32(i*4,sequence.randi())
    var map=Image.create_from_data(256,256,false,Image.FORMAT_RGBA8,array)
    map.generate_mipmaps()
    noise_texture=ImageTexture.create_from_image(map)
    return noise_texture

