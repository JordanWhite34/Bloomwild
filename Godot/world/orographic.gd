extends MeshInstance3D
# Valley mist and windward cloud share a single volume pass. Opaque
# geometry limits the view ray so peaks show through the fog.
const SOURCE=preload("res://shaders/stratus.gdshader")
const DEPTH=128
var beam:ShaderMaterial
var last_drift=.0
static var field:ImageTexture3D
static var catchments:ImageTexture
static var cloud_belts:ImageTexture

# Blender/stratus.py records the valley and windward condensation heights
# in metres, then the local strength of each bank. Linear, no mip levels.
static func belts()->ImageTexture:
    if cloud_belts:return cloud_belts
    const SIZE=201
    var source=FileAccess.get_file_as_bytes("res://art/highlands/stratus.dat")
    var pixels=source.decompress(SIZE*SIZE*4,FileAccess.COMPRESSION_ZSTD)
    cloud_belts=ImageTexture.create_from_image(Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,pixels))
    return cloud_belts

static func map_texture()->ImageTexture:
    if catchments:return catchments
    var size=1601
    var source=FileAccess.get_file_as_bytes("res://art/highlands/weathering.dat")
    var image=Image.create_from_data(size,size,false,Image.FORMAT_RGBA8,source.decompress(size*size*4,FileAccess.COMPRESSION_ZSTD))
    image.generate_mipmaps()
    catchments=ImageTexture.create_from_image(image)
    return catchments

static func density()->ImageTexture3D:
    if field:return field
    var amount=DEPTH*DEPTH*2
    var source=FileAccess.get_file_as_bytes("res://art/highlands/scud.dat").decompress(amount*DEPTH,FileAccess.COMPRESSION_ZSTD)
    var layers:Array[Image]=[]
    for i in DEPTH:
        layers.append(Image.create_from_data(DEPTH,DEPTH,false,Image.FORMAT_RG8,source.slice(i*amount,(i+1)*amount)))
    field=ImageTexture3D.new()
    var code=field.create(Image.FORMAT_RG8,DEPTH,DEPTH,DEPTH,false,layers)
    if code!=OK:push_error("Stratus field unavailable "+error_string(code))
    return field

func _init():
    name="Orographic mist"
    mesh=QuadMesh.new()
    mesh.size=Vector2(2.,2.)
    custom_aabb=AABB(Vector3.ONE*-5680.,Vector3.ONE*11360.)
    ignore_occlusion_culling=true
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    beam=ShaderMaterial.new()
    beam.shader=SOURCE
    beam.render_priority=7
    material_override=beam

func quality(stage):
    visible=stage.advanced and DisplayServer.get_name()!="headless"
    if not visible:return
    beam.set_shader_parameter("vapor",density())
    beam.set_shader_parameter("catchment",belts())
    beam.set_shader_parameter("intricate",stage.high_quality)
    # The game can remain paused while the user changes the quality tier.
    # Restore the current light and wind even if the world has not ticked.
    update(stage,last_drift)

func update(stage,clock:float):
    last_drift=clock
    if not visible:return
    var amount=.884*stage.cover+.377*stage.clouds
    if stage.preset=="Mist":amount+=.436
    if stage.region=="fen":amount+=.147
    # The nocturnal inversion survives until shortly after sunrise.
    # Photo weather changes the air mass without advancing the clock.
    var wake=exp(-pow((stage.day-.276)*16.,2))
    var pool=maxf(.66*stage.night,.92*wake)
    pool=maxf(pool,.73*stage.rain)
    if stage.preset=="Mist":pool=1.
    var drop=6.*stage.rain+2.4*stage.clouds
    beam.set_shader_parameter("pressure",Vector2(pool,drop))
    beam.set_shader_parameter("cloaking",clampf(amount,.0,1.42))
    beam.set_shader_parameter("light_axis",stage.direction)
    beam.set_shader_parameter("daylight",stage.direction.y)
    beam.set_shader_parameter("night",stage.night)
    beam.set_shader_parameter("dusk",stage.dusk)
    beam.set_shader_parameter("burst",stage.lightning)
    beam.set_shader_parameter("front",stage.clouds)
    beam.set_shader_parameter("storm",stage.rain)
    beam.set_shader_parameter("drift",clock*.937)

