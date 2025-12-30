extends Node3D
const Growth=preload("res://world/succession.gd")
const GROUND=preload("res://shaders/ground.gdshader")
const WATER=preload("res://shaders/water.gdshader")
const GRASS=preload("res://shaders/grasses.gdshader")
const CLIMATE=preload("res://world/climate.gd")
const PATCH=64
# Neighbouring cuts are separated by at least a patch width. As the outer
# edge of each grid is approached the vertices merge into the parent grid.
const CUTS=[61.,204.,416.,746.,1371.,5500.]
const HIGH_CUTS=[74.,362.,708.,994.,1529.,5500.]
var cuts=CUTS
var meshes:Array[ArrayMesh]=[]
var summit_mesh:Dictionary={}
var grid_limit=PackedByteArray()
var ridge_mesh:Array[ArrayMesh]=[]
const WEST=1
const EAST=2
const NORTH=4
const SOUTH=8
const SIDE=50
const LAST=5
const NO_MERGE=7200.
var lod_centres=PackedVector2Array()
var lod_cache=PackedByteArray()
var last_survey=Vector2.INF
const SurfaceMaps=preload("res://world/surfaces.gd")
var surface:ShaderMaterial
var waves:ShaderMaterial
var reed:ShaderMaterial
var atlas:Texture2D
var relief:Texture2D
var grass:MultiMeshInstance3D
var stage:CLIMATE
var terrain:Array[MeshInstance3D]=[]
var sea:MeshInstance3D
const Streams=preload("res://simulation/streams.gd")
const Falls=preload("res://world/cascades.gd")
var cascades:Falls
var nameplate="Starfall’s valleys"

func texture(bytes:PackedByteArray,fmt:Image.Format)->ImageTexture:
    return ImageTexture.create_from_image(Image.create_from_data(Wild.N,Wild.N,false,fmt,bytes))

# A metre survey and the distant-wave spectrum share one transfer.
# Generate filter levels once so high overlooks resolve the narrowest waves
# the current pixel can show without rolling interference patterns.
func set_coast():
    const CHART=1600
    const SWELL=512
    var end=CHART*CHART*4
    var maps=Wild.Continent.load_table("windwater",end+SWELL*SWELL*4)
    var chart=Image.create_from_data(CHART,CHART,false,Image.FORMAT_RGBA8,maps.slice(0,end))
    var slopes=Image.create_from_data(SWELL,SWELL,false,Image.FORMAT_RGBA8,maps.slice(end))
    chart.generate_mipmaps()
    slopes.generate_mipmaps()
    waves.set_shader_parameter("shoreline",ImageTexture.create_from_image(chart))
    waves.set_shader_parameter("wave_bands",ImageTexture.create_from_image(slopes))

func setup(current:CLIMATE):
    stage=current
    atlas=texture(Streams.banks(),Image.FORMAT_RGBA8)
    relief=Wild.relief_texture()
    surface=ShaderMaterial.new()
    surface.shader=GROUND
    surface.set_shader_parameter("succession",Growth.texture())
    surface.set_shader_parameter("grain",Wild.noise_map())
    surface.set_shader_parameter("exposure_map",preload("res://world/orographic.gd").map_texture())
    surface.set_shader_parameter("map",atlas)
    SurfaceMaps.apply(surface,["sward","loam","dune","strata","mud","shingle"])
    surface.set_shader_parameter("upland",load("res://assets/materials/rocky_terrain_02_diff.jpg"))
    surface.set_shader_parameter("moor",load("res://assets/materials/aerial_grass_rock_diff.jpg"))
    Wild.bind_heights(surface)
    cuts=HIGH_CUTS if stage.high_quality else CUTS
    for i in cuts.size():meshes.append(make_grid(i))
    prepare_ridges(stage.high_quality,stage.advanced)
    for z in 50:
        for x in 50:
            var heights:Vector2=Wild.horizon[z*50+x]
            if heights.y<-.57:continue
            build_section(x*PATCH-Wild.HALF,z*PATCH-Wild.Z0,heights)
    follow_lens(Vector2.ZERO,false)
    waves=ShaderMaterial.new()
    waves.shader=WATER
    set_coast()
    waves.set_shader_parameter("grain",Wild.noise_map())
    Wild.bind_heights(waves)
    for key in ["bank","clearing"]:
        waves.set_shader_parameter(key,stage.sky_mat.get_shader_parameter(key))
    sea=MeshInstance3D.new()
    sea.name="Opal Sea"
    var plane=PlaneMesh.new()
    plane.size=Vector2(710,710)
    plane.subdivide_width=207
    plane.subdivide_depth=207
    sea.mesh=plane
    # The outer rows of the plane spread out in the water shader.
    sea.extra_cull_margin=3420.
    sea.material_override=waves
    sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(sea)
    cascades=Falls.new()
    add_child(cascades)
    cascades.setup()
    grass=MultiMeshInstance3D.new()
    grass.name="Living grasses"
    grass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    reed=ShaderMaterial.new()
    reed.shader=GRASS
    reed.set_shader_parameter("succession",Growth.texture())
    reed.set_shader_parameter("grain",Wild.noise_map())
    Wild.bind_heights(reed)
    reed.set_shader_parameter("field",atlas)
    grass.material_override=reed
    add_child(grass)
    grasses.prepare(self,grass,reed)
    quality()

# All sections of each detail level share one flat lattice. The vertex
# shader samples exactly the same half-metre survey as the actors' feet.
# UV contains the cell size and the distance at which it doubles.
func make_grid(level:int,borders:int=-1)->ArrayMesh:
    var cells=128>>level
    var spacing=.5*float(1<<level)
    var points=PackedVector3Array()
    var survey=PackedVector2Array()
    var normals=PackedVector3Array()
    var indices=PackedInt32Array()
    var width=cells+1
    points.resize(width*width)
    survey.resize(points.size())
    survey.fill(Vector2(spacing,cuts[level]))
    normals.resize(points.size())
    normals.fill(Vector3.UP)
    indices.resize(6*cells*cells)
    var j=0
    for z in width:
        for x in width:
            var a=z*width+x
            points[a]=Vector3(x*spacing,0.,z*spacing)
            if borders>=0:
                # Internal vertices stay on the finer survey. At a shared
                # edge the finer side can collapse to one coarser step.
                var join=(x==0 and borders&WEST) or (x==cells and borders&EAST)
                join=join or (z==0 and borders&NORTH) or (z==cells and borders&SOUTH)
                if not join:survey[a]=Vector2(spacing,NO_MERGE)
            if x==cells or z==cells:continue
            var b=a+width
            indices[j]=a;indices[j+1]=a+1;indices[j+2]=b
            indices[j+3]=b;indices[j+4]=a+1;indices[j+5]=b+1
            j+=6
    var data=[]
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX]=points
    data[Mesh.ARRAY_NORMAL]=normals
    data[Mesh.ARRAY_TEX_UV]=survey
    data[Mesh.ARRAY_INDEX]=indices
    var mesh=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
    return mesh

# Give each square a coarsest permitted spacing. Sharp folds in the
# skyline are visible well beyond the range for grass and small features.
# Choose the limits from the surveyed height range so the contour remains
# identical for the same viewpoint, even when turning the camera quickly.
func prepare_ridges(high:bool,advanced:bool):
    var limits=PackedByteArray()
    limits.resize(SIDE*SIDE)
    limits.fill(LAST)
    for i in limits.size():
        var h:Vector2=Wild.horizon[i]
        if h.y<-.57:continue
        var span=h.y-h.x
        if high and (h.y>126. or span>113.):limits[i]=2
        elif advanced and (h.y>56. or span>53.):limits[i]=3
        elif h.y>31. or span>36.:limits[i]=4
    # Keep the ratio of two adjacent grids within 2:1. Propagate fine
    # levels out in order. An edge never has to match two steps at once.
    for level in range(2,LAST-1):
        for i in limits.size():
            if limits[i]!=level:continue
            var x=i%SIDE
            if x>0:limits[i-1]=mini(limits[i-1],level+1)
            if x+1<SIDE:limits[i+1]=mini(limits[i+1],level+1)
            if i>=SIDE:limits[i-SIDE]=mini(limits[i-SIDE],level+1)
            if i+SIDE<limits.size():limits[i+SIDE]=mini(limits[i+SIDE],level+1)
    summit_mesh.clear()
    grid_limit.clear()
    ridge_mesh.clear()
    for i in limits.size():
        if Wild.horizon[i].y<-.57:continue
        var level=limits[i]
        grid_limit.append(level)
        if level==LAST:
            ridge_mesh.append(meshes[LAST])
            continue
        var borders=0
        if i%SIDE>0 and limits[i-1]>level:borders|=WEST
        if i%SIDE<SIDE-1 and limits[i+1]>level:borders|=EAST
        if i>=SIDE and limits[i-SIDE]>level:borders|=NORTH
        if i+SIDE<limits.size() and limits[i+SIDE]>level:borders|=SOUTH
        var k=level*16+borders
        if not summit_mesh.has(k):summit_mesh[k]=make_grid(level,borders)
        ridge_mesh.append(summit_mesh[k])

func build_section(x:int,z:int,heights:Vector2):
    var m=MeshInstance3D.new()
    m.name="Plateau %d %d"%[x,z]
    m.position=Vector3(x,0,z)
    m.mesh=ridge_mesh[terrain.size()]
    m.custom_aabb=AABB(Vector3(0,heights.x,0),Vector3(PATCH,heights.y-heights.x,PATCH))
    m.material_override=surface
    m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(m)
    terrain.append(m)
    lod_centres.append(Vector2(x+32.,z+32.))
    lod_cache.append(grid_limit[lod_cache.size()])

func follow_lens(at:Vector2,place_sea=true):
    surface.set_shader_parameter("focus_xz",at)
    if at.distance_squared_to(last_survey)<9. and place_sea:return
    last_survey=at
    if place_sea:sea.position=Vector3(snappedf(at.x,24.),0.,snappedf(at.y,24.))
    for i in lod_centres.size():
        var gap:Vector2=((lod_centres[i]-at).abs()-Vector2(32.,32.)).max(Vector2.ZERO)
        var d=gap.length_squared()
        var level=0
        var limit=grid_limit[i]
        while level<limit and d>cuts[level]*cuts[level]:level+=1
        if level==lod_cache[i]:continue
        terrain[i].mesh=ridge_mesh[i] if level==limit else meshes[level]
        terrain[i].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level<=1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        lod_cache[i]=level

var grasses=preload("res://world/tussocks.gd").new()

var ridge_mode=-1
func quality():
    var high=stage.high_quality
    var desired=HIGH_CUTS if high else CUTS
    var mode=2 if high else 1 if stage.advanced else 0
    if ridge_mode==-1:ridge_mode=mode
    if cuts!=desired or ridge_mode!=mode:
        ridge_mode=mode
        # A tile and its neighbour must change their sampling lattice
        # together, including the morph distances stored in their UVs.
        cuts=desired
        for i in cuts.size():meshes[i]=make_grid(i)
        prepare_ridges(high,stage.advanced)
        lod_cache.fill(255)
        follow_lens(last_survey,false)
    cascades.quality(stage)
    surface.set_shader_parameter("detailed",stage.advanced)
    waves.set_shader_parameter("reflect_environment",high)
    waves.set_shader_parameter("has_waves",stage.advanced)
    grasses.quality(2 if high else 1 if stage.advanced else 0)
    surface.set_shader_parameter("turf_layout",grasses.PLANTING[0][grasses.level])
    surface.set_shader_parameter("turf_live",true)

# Low bodies part grass along the living spine. Each span joins two
# moving skeleton positions. A high tail, like a raised foot, releases
# its patch of grass. Only the actor at the camera needs this detail.
func under_body(hero):
    var rig=hero.r
    var weight=1. if rig.creeping else 1.-smoothstep(.51,.852,rig.core.y)
    weight*=1.-hero.air
    var width=clampf(.299+.756*rig.width,.428,1.153)*hero.scale.x
    reed.set_shader_parameter("spine_extent",Vector2(width,weight))
    if weight<=.001:return
    var path=PackedVector3Array()
    for pair in [[hero.TIP,rig.tail[3]],[hero.MID,rig.tail[1]],[hero.PELVIS,rig.tail[0]],
                 [hero.BODY,rig.core],[hero.NECK,rig.neck],[hero.HEAD,rig.head]]:
        path.append(hero.transform*(hero.pose[pair[0]]*pair[1]))
    reed.set_shader_parameter("spine_path",path)

func update(center:Vector3,paws:PackedVector3Array,swim:float,focus=Vector3.INF):
    follow_lens(Wild.pos(focus if focus.is_finite() else center))
    cascades.advance(stage,center,swim,paws)
    surface.set_shader_parameter("center",center)
    surface.set_shader_parameter("prints",paws)
    surface.set_shader_parameter("rainfall",stage.rain)
    surface.set_shader_parameter("clock",stage.clock)
    reed.set_shader_parameter("creature",center)
    var observer=Wild.pos(center if not focus.is_finite() else focus)
    reed.set_shader_parameter("observer",observer)
    grasses.frame(observer,get_viewport().get_camera_3d())
    stage.wind_at(Wild.pos(center))
    reed.set_shader_parameter("wind",stage.air)
    reed.set_shader_parameter("rain",stage.rain)
    reed.set_shader_parameter("night",stage.night)
    reed.set_shader_parameter("air_phase",stage.air_phase)
    reed.set_shader_parameter("prints",paws)
    surface.set_shader_parameter("turf_observer",observer)
    waves.set_shader_parameter("creature",center)
    waves.set_shader_parameter("swimming",swim)
    waves.set_shader_parameter("clock",stage.clock)
    waves.set_shader_parameter("rain",stage.rain)
    waves.set_shader_parameter("sun",stage.direction)
    waves.set_shader_parameter("night",stage.night)
    waves.set_shader_parameter("dusk",stage.dusk)
    waves.set_shader_parameter("overcast",stage.cover)

