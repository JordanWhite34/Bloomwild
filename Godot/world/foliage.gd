extends Node3D
const Growth=preload("res://world/succession.gd")
const Climate=preload("res://world/climate.gd")
const GardenShader=preload("res://shaders/botany.gdshader")
const LAMINA=preload("res://assets/materials/lamina.png")
const CROWNS=preload("res://assets/materials/crowns.png")
const SurfaceMaps=preload("res://world/surfaces.gd")
const Sim=preload("res://simulation/simulation.gd")
const SMALL=["aster","buttercup","iris","daisy","sunwheel","anemone","rock","scatter","prairie","coalblossom","wrack","lint","heath","sorrel","oats","clubmoss","bracket","sapling"]
const REGIONAL=["sedge","cradle","prairie","ashbrush","coalblossom","saltwort","cascade","stonecrop","wrack","lint","heath","sorrel","oats","fieldfern","clubmoss","bracket","sapling"]
const ROCKS=["crags","shale","flint","sandstone","tufa","slate"]
# These mature forms share rimepine's stand record, ground contact and
# total reach. Picking by world position keeps silhouettes stable across
# nests, photographs, changed visual settings, shadows and return visits.
const FIR_FORMS=["rimepine","rainfir","cragpine","rainfir","rimepine","rainfir","rimepine"]
const SPIRES=["spire","basalt","needle","hoodoos","vents"]
var vents=[]
var climate:Climate
var vistas=preload("res://world/vistas.gd").new()
const Woodline=preload("res://world/woodline.gd")
var woodline:Woodline
var materials={}
var templates={}
var groups={}
var shell_sites=[]
var sight_meshes={}
var sight_leaves:Image
var sight_crowns:Image
var sight_nearby=[]
var photo_gap=0.
var shrubs={}
var near_food={}
var cell_map={}
var range_plants=25.
var range_small=16.
var tree_radius=27.
var extent=206.
var sight_cell=Vector2i(9999,9999)
const VIEW_MARGIN=.094
const CACHE_SHIFT=8.
const CACHE_TURN=.32
var cache_eye=Vector3.INF
var cache_spot=Vector2.INF
var cache_planes:Array=[]
var cache_shadows=.0
var colonies:Dictionary[Vector2i,Array]={}
var advance_cells:Array[Vector2i]=[]
var wildflowers=preload("res://world/undergrowth.gd").new()
var old_p=Vector2.INF
var old_eye=Vector3.INF
var sight=Vector3.INF
var old_fov=-1.
var old_aspect=-1.
var planes:Array=[]
var tree_refresh=false
var tree_origin=Vector2.INF
var tree_eye=Vector3.INF
var tree_direction=Vector3.INF
var tree_fov=-1.
var tree_aspect=-1.
var tree_photo=false
var old_light=Vector3.INF
var observation=Vector2.ZERO
var photo=false
var last_time=-1.
var old_status=""
var flowers={}
var home:MeshInstance3D
var eggs:Array[MeshInstance3D]=[]
var shells:Array[MeshInstance3D]=[]
var stores:MeshInstance3D
var family=-1
var hatch_times=[0.,0.,0.]
var buds={}
var map_props={}
var orbs={}
var winds=[]
var lights={}
var web_mesh:ImmediateMesh
var active_food=[]
var traces=preload("res://world/rare_finds.gd").new()
var close_clumps=[]

func template(key:String)->Mesh:
    if key in templates:return templates[key]
    var mesh=preload("res://world/flora_mesh.gd").build(key)
    templates[key]=mesh
    return mesh

func kind_material(k:String)->ShaderMaterial:
    if materials.has(k):return materials[k]
    var m=ShaderMaterial.new()
    m.shader=GardenShader
    m.set_shader_parameter("grain",Wild.noise_map())
    m.set_shader_parameter("lamina",LAMINA)
    m.set_shader_parameter("crowns",CROWNS)
    # All vegetation uses a shared shader. Only bind the extra texture sets
    # to materials that use the corresponding surface.
    if k in ["stone","outcrop","wood","nest","flowers","distant"]:
        SurfaceMaps.apply(m,["bark","lichen"] if k=="distant" else ["bark","strata","lichen"])
        m.set_shader_parameter("relief_maps",true)
    if k in ["stone","outcrop"]:m.set_shader_parameter("rock",true)
    if k=="outcrop":m.set_shader_parameter("tiny",true)
    if k in ["food","flowers"]:m.set_shader_parameter("forage",true)
    if k=="nest":m.set_shader_parameter("is_nest",true)
    if k in ["flower","plant"]:m.set_shader_parameter("tiny",true)
    if k=="distant" or k=="shade":m.set_shader_parameter("silhouette",true)
    materials[k]=m
    return m

func instance(key:String,material:String,at:Vector3,k=1.,angle=.0)->MeshInstance3D:
    var obj=MeshInstance3D.new()
    obj.name=key
    obj.mesh=template(key)
    obj.material_override=kind_material(material)
    obj.transform=transform_at(at,k,angle)
    add_child(obj)
    return obj

func transform_at(at:Vector3,k:float,angle:float)->Transform3D:
    return Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*k),at)

# The native renderer can cull a newly populated MultiMesh against its
# previous frame's empty bounds. Accumulate the real transformed mesh boxes
# while filling each tier. This also avoids a second scan of the buffer.
class Grove:
    extends MultiMesh
    var local:AABB
    var area:AABB

    func place(slot:int,tr:Transform3D):
        var bounds=tr*local
        area=bounds if slot==0 else area.merge(bounds)
        set_instance_transform(slot,tr)

    func present(count:int):
        if count and custom_aabb!=area:custom_aabb=area
        if count!=visible_instance_count:visible_instance_count=count

func batch(id:String,material:String,amount:int,cast=true)->MultiMeshInstance3D:
    var node=MultiMeshInstance3D.new()
    node.name=id
    var m=Grove.new()
    m.transform_format=MultiMesh.TRANSFORM_3D
    m.mesh=template(id)
    m.local=m.mesh.get_aabb()
    if material in ["wood","distant","shade"]:
        # Keep swaying leaders in the frame, including the large conifers.
        m.local=m.local.grow(clampf(m.local.size.y*.137,.57,4.17))
    m.instance_count=amount
    m.visible_instance_count=0
    node.multimesh=m
    node.material_override=kind_material(material)
    if not cast:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if id in ["sunfruit","sunfruit_field","berry","berry_field"]:
        node.set_instance_shader_parameter("fruit_center",.58)
    node.extra_cull_margin=.871
    add_child(node)
    return node

func light(at:Vector3,c:Color,radius:float)->OmniLight3D:
    var o=OmniLight3D.new()
    o.position=at
    o.light_color=c
    o.omni_range=radius
    o.omni_attenuation=1.223
    o.light_energy=.0
    o.light_specular=.521
    o.shadow_enabled=false
    o.distance_fade_enabled=true
    o.distance_fade_begin=27.
    o.distance_fade_length=22.
    add_child(o)
    return o

func landmark(prop:Dictionary)->String:
    if prop.kind=="rimepine":
        var seed=absi(int(prop.angle*223.307+prop.x*157.11+prop.z*61.997))
        if seed%5:
            var site=Growth.site(Wild.at(prop))
            if site.b>.59:return "cragpine"
            if site.r+.271*site.g>.651:return "rainfir"
            if site.a<.319:return "rimepine"
        return FIR_FORMS[seed%FIR_FORMS.size()]
    if prop.kind in Wild.Continent.FOREST or prop.kind in Wild.Continent.TREE_NAMES:return prop.kind
    var region=Wild.habitat(Wild.at(prop))
    var variant=absi(int(prop.angle*13.997+prop.x*4.146+prop.z*8.157))
    var low=prop.y<.86
    match prop.kind:
        "crags":
            if low and region!="basalt":return "tufa" if (variant%4)==0 else "slate"
            match region:
                "basalt":return "flint" if variant%4 else "shale"
                "ridge":return "shale" if variant%3 else "sandstone"
                "summit":return "slate" if variant%3 else "crags"
                "glade":return "tufa" if variant%2 else "crags"
                "coast":return "sandstone" if variant%3 else "tufa"
                "fen":return "tufa" if variant%2 else "slate"
                _:return "crags" if variant%4 else "slate"
        "spire":
            if region=="basalt":return "vents" if variant%3==0 else "basalt"
            if region=="summit":return "needle"
            return "hoodoos" if variant%2 else "spire"
    if prop.kind in ["arch","starTree"]:return prop.kind
    if region=="fen":
        if prop.kind in ["rosewood","honey","bottle","ribbon"]:return "wetwood" if low or variant%3 else "rustcrown"
        if prop.kind=="mooncap" and variant%5:return "wetwood"
    if region=="basalt":return "smoketree"
    if region=="ridge" and prop.kind=="honey" and variant%2:return "rustcrown"
    if region=="coast" and prop.kind=="bottle" and low:return "wetwood"
    return prop.kind

func herb_position(kind:String,at:Vector3,k:float,angle:float):
    var cell=Vector2i(floori(at.x*.1),floori(at.z*.1))
    if not cell in cell_map:cell_map[cell]=[]
    var t=transform_at(at,k,angle)
    if kind in ["rock","lint","wrack","scatter","stonecrop","clubmoss","bracket"]:
        var d=.191
        var dx=Wild.height(at.x+d,at.z)-Wild.height(at.x-d,at.z)
        var dz=Wild.height(at.x,at.z+d)-Wild.height(at.x,at.z-d)
        t.basis=Basis(Quaternion(Vector3.UP,Vector3(-dx,2*d,-dz).normalized()))*t.basis
        t.origin.y+=.014
    elif kind!="lotus":
        # A shared prevailing wind and small differences between rootstocks.
        # Pollinators use this complete transform when resolving a landing.
        var tilt=.088*sin(at.x*.561-at.z*.241)+.073*cos(angle)
        var sway=.041*cos(at.x*.773+at.z*.158)+.053*sin(angle)
        var elongation=.917+.137*cos(at.x*.731+at.z*.374+angle)
        t.basis=Basis.from_euler(Vector3(tilt,.0,sway))*t.basis.scaled(Vector3(1.,elongation,1.))
    cell_map[cell].append([kind,t])

func remove_den(id:String):
    if id in map_props:
        var old=map_props[id]
        map_props.erase(id)
        old.hide()
        old.queue_free()

func install_den(den:Dictionary):
    remove_den(den.id)
    var spot=den.pos
    var obj=instance("nest_"+den.variant,"wood",Wild.point(spot,-.024),1.02,den.angle)
    var dx=Wild.soil(spot+Vector2.RIGHT)-Wild.soil(spot+Vector2.LEFT)
    var dz=Wild.soil(spot+Vector2.DOWN)-Wild.soil(spot+Vector2.UP)
    var normal=Vector3(-dx,2.,-dz).normalized()
    obj.basis=Basis(Quaternion(Vector3.UP,normal))*obj.basis
    map_props[den.id]=obj

func setup(w:Sim,weather:Climate):
    climate=weather
    for f in w.nacre.fans.values():shell_sites.append(f.pos)
    vistas.setup(self)
    home=instance("nest","nest",Wild.point(w.nest.pos),1.,.391)
    for i in 3:
        var a=.345+TAU*i/3.
        var at=home.transform*Vector3(.509*sin(a),.067,.483*cos(a))
        var k=[1.04,.91,1.143][i]
        for kind in ["clutch","shell"]:
            var piece=instance(kind,"nest",at,k,.391+a)
            if kind=="clutch":eggs.append(piece)
            else:shells.append(piece)
    stores=instance("stash","nest",home.transform*Vector3(.738,.173,-.544),1.04,.131)
    for den in w.ranges.dens.values():install_den(den)
    for s in w.sites:
        var site=w.sites[s]
        var b=Wild.point(site.pos)
        flowers[s]=instance("bloom_"+s,"flowers",b,1.046 if s=="star" else 1.)
        buds[s]=instance("bud_"+s,"flowers",b+Vector3.UP*2.857,.956)
        lights[s]=light(b+Vector3.UP*2.397,site.tint,6.84)
    lights.nest=light(home.position+Vector3.UP*1.54,Color("efb364"),4.81)
    var locations:Dictionary[Vector2i,Dictionary]={}
    for prop in Wild.island.trees:
        var key=landmark(prop)
        if key=="vents":vents.append(prop)
        if not groups.has(key):
            groups[key]={"source":[],"candidates":[],"total":0,"near":null,"far":null,"horizon":null}
        var point=Vector3(prop.x,prop.y,prop.z)
        prop.form=key
        prop.pose=transform_at(point,prop.scale,prop.angle)
        groups[key].total+=1
        if prop.kind=="starTree" or prop.get("giant",false):continue
        var square=Vector2i((Vector2(prop.x,prop.z)/Wild.TREE_CELL).floor())
        if not locations.has(square):locations[square]={}
        var stands=locations[square]
        var depth=2 if prop.kind=="crags" else 0 if prop.kind in Wild.Continent.TREE_NAMES else 1
        var stand_id=StringName(key+str(depth))
        if not stands.has(stand_id):stands[stand_id]=[groups[key].source,depth,[]]
        stands[stand_id][2].append(prop.pose)
    for square in locations:colonies[square]=locations[square].values()
    for k in groups:
        var row=groups[k]
        var material="stone" if k in ROCKS or k in SPIRES or k=="arch" else "wood"
        row.near=batch(k,material,mini(row.total,144),false)
        row.far=batch(k+"_far","stone" if k in ROCKS or k in SPIRES or k=="arch" else "wood" if k=="mooncap" else "distant",mini(row.total,433),false)
        row.skyline=batch(k+"_vista","stone" if material=="stone" else "distant",mini(row.total,896),false)
        if k in Wild.Continent.FOREST or k in Wild.Continent.TREE_NAMES or k in FIR_FORMS:
            row.horizon=batch(k+"_sky","distant",mini(row.total,1640),false)
        if k in ROCKS:
            if k not in ["flint","shale"]:row.far.material_override=vistas.outcrop
            row.skyline.material_override=vistas.outcrop
        row.shadow=batch(k+"_shade","shade",mini(row.total,156),true)
        row.shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
        var hull=template(k).get_aabb().merge(template(k+"_far").get_aabb())
        row.center=hull.get_center()
        row.radius=hull.size.length()*.501
    woodline=Woodline.new()
    add_child(woodline)
    woodline.setup(self)
    for kind in Wild.island.herbs.keys()+REGIONAL:
        var small=kind in SMALL
        var cap=380 if small else 211
        var material="outcrop" if kind in ["rock","scatter"] else "flower" if small else "plant"
        var node=batch("flora_"+kind,material,cap,false)
        var field=batch("flora_"+kind+"_field",material,cap,false)
        var hull=node.multimesh.mesh.get_aabb()
        shrubs[kind]={"node":node,"field":field,"count":0,"low":0,"small":small,"cap":cap,
            "radius":hull.size.length()*.5,"center":hull.get_center(),"fern":kind=="fieldfern"}
    # Riverbank species and the nursery's ferns are hand-placed. The same
    # seed then regrows the rest by ten-metre square as we move through it.
    wildflowers.nursery(self)
    Sim.Streams.bankside(self)
    for type in Sim.FOODS:
        near_food[type]={"node":batch(type,"food",98),"field":batch(type+"_field","food",128,false),"count":0,"low":0}
    quality()
    move(w,Vector3(0,3.9,8.1),true)

func quality():
    var high=climate.high_quality
    range_plants=28. if high else 23. if climate.advanced else 16.2
    range_small=17.5 if high else 14. if climate.advanced else 11.
    tree_radius=22. if high else 17. if climate.advanced else 12.
    extent=411. if high else 321. if climate.advanced else 214.
    sight_cell=Vector2i(9999,9999)
    for k in ["outcrop","plant","flower"]:
        if k in materials:materials[k].set_shader_parameter("shrink",range_plants if k=="plant" else range_small)
    old_p=Vector2.INF
    tree_origin=Vector2.INF

# The garden tracks the photo subject independently of the player. A
# conservative frustum border accommodates motion between batch updates.
func move(w:Sim,eye:Vector3,force=false,actor=null,camera=null):
    var is_photo=camera!=null and camera.photo
    if is_photo:photo_gap=minf(3.73,.51+.236*eye.distance_to(camera.frame_point))
    var p=Wild.pos(camera.frame_point) if is_photo else w.player.pos
    var actor_p=w.player.pos
    var changed=force or p.distance_squared_to(old_p)>.54 or photo!=is_photo
    var direction=-camera.basis.z if camera!=null else Vector3.FORWARD
    var angle=camera.fov if camera!=null else 46.
    var aspect=get_viewport().get_visible_rect().size.aspect()
    var refresh_view=changed or direction.distance_squared_to(sight)>.005 or eye.distance_squared_to(old_eye)>.738 or absf(angle-old_fov)>.99 or absf(aspect-old_aspect)>.026
    if refresh_view:
        photo=is_photo
        observation=p
        sight=direction
        old_eye=eye
        old_p=p
        old_fov=angle
        old_aspect=aspect
        planes=camera.get_frustum() if camera!=null else []
        if planes.size()==6:
            # Left, right, top and bottom exclude most of the slopes.
            # Test near and far last. Godot returns near, far, left,
            # top, right and bottom.
            planes=[planes[2],planes[4],planes[3],planes[5],planes[0],planes[1]]
        herbs(p)
    var turns=direction.distance_squared_to(tree_direction)
    var moved=eye.distance_squared_to(tree_eye)
    var urgent=traces.gather(self,w) or force or is_photo!=tree_photo or is_photo and refresh_view
    urgent=urgent or p.distance_squared_to(tree_origin)>.98 or moved>1.44 or turns>.0079 or absf(angle-tree_fov)>1.18 or absf(aspect-tree_aspect)>.03
    # The expanded border can keep trees visible during a single
    # intervening plant update. Recenter immediately for a photo, sharp
    # turn or teleport. At walking speed this avoids two spikes in one tick.
    var redraw=urgent or (tree_refresh and not refresh_view) or climate.direction.distance_squared_to(old_light)>.016
    if redraw:
        tree_photo=is_photo
        tree_origin=observation
        tree_eye=old_eye
        tree_direction=sight
        tree_fov=old_fov
        tree_aspect=old_aspect
        tree_refresh=false
        old_light=climate.direction
        trees(p)
    elif refresh_view:tree_refresh=true
    # In fast flight, plant and tree refreshes can alternate for many
    # seconds. Let the cheaper plant pass prepare one square ahead too.
    if not redraw and advance_cells and not is_photo:
        wildflowers.populate(self,advance_cells.pop_back())
    traces.move(self,w,p)
    if refresh_view or w.clock-last_time>.151:
        food(w,p)
        last_time=w.clock
    var hero=Vector3(actor_p.x,w.b.y,actor_p.y)
    var center=hero+Vector3.UP*1.1
    var head=center
    var haunch=center
    var clearance=.771
    if actor!=null:
        var r=actor.r
        var skin:Transform3D=actor.transform
        center=skin*(actor.pose[0]*r.core)
        head=skin*(actor.pose[1]*(r.head+Vector3.BACK*(r.head_span*r.size*.462)))
        haunch=skin*(actor.pose[29]*(r.core-Vector3.BACK*r.half*.643))
        clearance=clampf(.591+maxf(r.width,.415)*.643,.73,1.731)*w.scale
    for m in materials.values():
        m.set_shader_parameter("chest",camera.frame_point if is_photo else center)
        m.set_shader_parameter("snout",head)
        m.set_shader_parameter("hips",haunch)
        m.set_shader_parameter("clearance",clearance)
        m.set_shader_parameter("creature",hero)
        m.set_shader_parameter("observer",p)
        m.set_shader_parameter("photograph",is_photo)
        m.set_shader_parameter("air_phase",climate.air_phase)
        m.set_shader_parameter("rain",climate.rain)
        m.set_shader_parameter("wind",climate.air)
        m.set_shader_parameter("night",climate.night)
    for k in w.sites:
        var active=w.site_available(k) or k in w.p.blooms
        var a=w.sites[k]
        var progress=k in w.p.blooms
        var dist=p.distance_squared_to(a.pos)
        var unfolded=not (w.trial.get("site")==k and k!="grove")
        flowers[k].visible=dist<3300 and unfolded
        buds[k].visible=dist<3300 and unfolded
        if dist>3300 or not unfolded:lights[k].visible=false;continue
        lights[k].visible=active
        lights[k].light_energy=(1.378+2.261*climate.night)*(.94+.077*sin(w.clock*2.111))
        buds[k].rotation.y=w.clock*.361
        buds[k].position.y=Wild.floor_at(a.pos)+3.631+.139*sin(w.clock*1.764)
        buds[k].scale=Vector3.ONE*(.868 if progress else .621 if active else .316)
    lights.nest.light_energy=.334+climate.night*1.561
    home.visible=eye.distance_squared_to(home.position)<3918. and (is_photo or eye.distance_squared_to(home.position)>39. or p.distance_to(w.nest.pos)<3.1)
    household(w)
    if changed:
        for id in map_props:
            var d=p.distance_squared_to(w.ranges.dens[id].pos)
            var obj=map_props[id]
            obj.visible=d<(1510 if climate.advanced else 730)
            obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d<441. else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func in_frame(point:Vector3,radius:float)->bool:
    var margin=radius+1.32+old_eye.distance_to(point)*VIEW_MARGIN
    for plane:Plane in planes:
        if plane.distance_to(point)>margin:return false
    return true

# Keep narrow gaps in a frond open to the camera. This samples the same
# atlas as the plant shader. The CPU needs a copy only after the player
# takes a photograph through foliage. Opaque terrain bypasses the lookup.
static func surface_channel(data:Dictionary,i:int)->Vector4:
    if data.has("uv"):
        var first:Vector2=data.uv[i]
        var second:Vector2=data.uv2[i]
        return Vector4(first.x,second.x,second.y,first.y)
    return data.joints[i]

func covered(data:Dictionary,hit:Dictionary)->bool:
    var index:int=3*hit.face_index
    var a:int=data.indices[index]
    var base:Vector4=surface_channel(data,a)
    if base.y<=1.5 or (int(base.z)!=2 and int(base.z)!=6):return true
    var b:int=data.indices[index+1]
    var c:int=data.indices[index+2]
    var weights=Geometry3D.get_triangle_barycentric_coords(hit.position,data.xyz[a],data.xyz[b],data.xyz[c])
    var channels:Vector4=base*weights.x+surface_channel(data,b)*weights.y+surface_channel(data,c)*weights.z
    var chart=floori((channels.y-1.5)*.5)
    var u=channels.y-2.-chart*2.
    var v=fposmod(channels.z,1.)
    if u<=.0 or u>=1.:return false
    if chart>=32:
        if sight_crowns==null:
            sight_crowns=CROWNS.get_image().duplicate()
            if sight_crowns.is_compressed():sight_crowns.decompress()
            sight_crowns.clear_mipmaps()
            sight_crowns.shrink_x2()
        var tx=(chart%4)*512+8+int(u*496.)
        var ty=((chart-32)>>2)*1024+8+int(v*1008.)
        return sight_crowns.get_pixel(tx>>1,ty>>1).a>=.44
    if sight_leaves==null:
        # A headless renderer may return the same Image to every world.
        # Keep the full-size import and its mip chain intact.
        sight_leaves=LAMINA.get_image().duplicate()
        if sight_leaves.is_compressed():sight_leaves.decompress()
        # A one-megapixel CPU copy matches the first mip. No per-pixel
        # pass runs on the main thread during viewfinder use.
        sight_leaves.clear_mipmaps()
        sight_leaves.shrink_x2()
    var x=(chart%8)*256+8+int(u*240.)
    var y=(chart>>3)*512+8+int(v*496.)
    return sight_leaves.get_pixel(x>>1,y>>1).a>=.48

# Use the real leaf and bark triangles for field photographs. This
# structure is never populated during normal gameplay. The object-space
# acceleration tree for each species is built on first intersection.
func trace_foliage(from:Vector3,to:Vector3)->bool:
    var span=to-from
    var span_sq=span.length_squared()
    if span_sq<.01:return true
    for a in sight_nearby:
        var t=clampf((a.center-from).dot(span)/span_sq,0.,1.)
        if (from+t*span).distance_squared_to(a.center)>a.radius_sq:continue
        if not a.key in sight_meshes:
            var tree=TriangleMesh.new()
            tree.create_from_faces(template(a.key).get_faces())
            sight_meshes[a.key]=tree
        var inverse:Transform3D=a.inverse
        var gap=1.356 if a.rock else maxf(1.356,photo_gap)
        if span_sq<=gap*gap:continue
        var start=from+span*(gap/sqrt(span_sq))
        var local=inverse*start
        var end=inverse*to
        var ray=(end-local).normalized()
        for i in 16:
            var hit=sight_meshes[a.key].intersect_segment(local,end)
            if hit.is_empty():break
            if covered(Wild.vertex_data("botany",a.key),hit):return false
            local=hit.position+ray*.001
            if (end-local).dot(ray)<=.0:break
    return true

func visible_groves(p:Vector2):
    var cell=Vector2i((p/Wild.TREE_CELL).floor())
    if cell==sight_cell:return
    sight_cell=cell
    cache_eye=Vector3.INF
    for row in groups.values():row.source.clear()
    for prop in Wild.tree_giants:
        groups[prop.form].source.append(prop.pose)
    var width=Wild.TREE_CELL
    var radius=ceili(extent/width)+1
    var limit=(extent+width*1.4143)**2
    for x in range(-radius,radius+1):
        for z in range(-radius,radius+1):
            var local=cell+Vector2i(x,z)
            var d=(x*x+z*z)*width*width
            if d>limit or local not in colonies:continue
            var tier=0 if d>62500. else 1 if absi(x)+absi(z)>6 else 2
            for stand:Array in colonies[local]:
                if stand[1]<=tier:stand[0].append_array(stand[2])

# Retain trees that can enter the frame before the next full scan. Check
# the change in every plane at the original eye, including lens changes.
func rescan(p:Vector2)->bool:
    if not cache_eye.is_finite() or cache_planes.size()!=planes.size():return true
    if cache_eye.distance_squared_to(old_eye)>CACHE_SHIFT*CACHE_SHIFT:return true
    if cache_spot.distance_squared_to(p)>CACHE_SHIFT*CACHE_SHIFT:return true
    if climate.sun.directional_shadow_max_distance>cache_shadows:return true
    for i in planes.size():
        var now:Plane=planes[i]
        var past:Plane=cache_planes[i]
        if now.normal.distance_squared_to(past.normal)>CACHE_TURN*CACHE_TURN:return true
        if past.distance_to(cache_eye)-now.distance_to(cache_eye)>CACHE_SHIFT:return true
    return false

func trees(p:Vector2):
    woodline.follow(p,extent,climate.night)
    visible_groves(p)
    var scan:=rescan(p)
    if scan:
        cache_eye=old_eye
        cache_spot=p
        cache_planes=planes.duplicate()
        cache_shadows=climate.sun.directional_shadow_max_distance
    sight_nearby.clear()
    traces.swaying.clear()
    for k in groups:
        var row=groups[k]
        var near:Grove=row.near.multimesh
        var far:Grove=row.far.multimesh
        var vista:Grove=row.skyline.multimesh
        var shade:Grove=row.shadow.multimesh
        var sky:Grove=row.horizon.multimesh if row.horizon else null
        var rock=k in ROCKS
        var titan=k in Wild.Continent.FOREST
        var landmark=k=="arch" or k=="starTree"
        var end=81. if rock else 2010. if titan or k=="starTree" else extent if row.horizon else minf(188.,extent)
        var limit=14. if rock else 89. if titan else 57. if landmark else tree_radius+12. if k=="mooncap" and climate.advanced else tree_radius
        var skyline=241. if titan else 38. if rock else 115. if landmark else 76. if climate.advanced else 54.
        var outer=501. if titan else 155. if climate.advanced else 121.
        var o=0
        var n=0
        var l=0
        var m=0
        var s=0
        var shadow_range=minf(limit+5.,climate.sun.directional_shadow_max_distance)
        var shaking=k==traces.branch
        var pivot:Vector3=row.center
        var arc:float=row.radius
        var cutoff:float=end*end
        var near_sq:float=limit*limit
        var middle_sq:float=skyline*skyline
        var horizon_sq:float=outer*outer
        var shadow_sq:float=shadow_range*shadow_range
        var depth=1./maxf(.221,climate.direction.y)
        var candidates:Array=row.candidates
        var source:Array=row.source if scan else candidates
        if scan:candidates.clear()
        var reach:float=(end+CACHE_SHIFT+.01)**2 if scan else cutoff
        var casters:float=(shadow_range+CACHE_SHIFT+.01)**2
        for a:Transform3D in source:
            var d:=Vector2(a.origin.x,a.origin.z).distance_squared_to(p)
            if d>reach:continue
            var size:=a.basis.x.length()
            var center:=a*pivot
            var radius:=arc*size+.413
            var distance:=old_eye.distance_to(center)
            var margin:=radius+1.32+distance*VIEW_MARGIN
            var visible_here:=true
            for plane:Plane in planes:
                var gap:=plane.distance_to(center)
                if gap<=margin:continue
                # A plane can move by its shift plus the change of its
                # normal times distance. Allow the eye margin to grow too.
                # Keep nearby casters unconditionally, even behind the eye.
                if scan and (d<=casters or gap<=margin+CACHE_SHIFT*(1.+VIEW_MARGIN)+distance*CACHE_TURN+.01):
                    candidates.append(a)
                visible_here=false
                break
            if scan:
                if visible_here:candidates.append(a)
                if d>cutoff:continue
            # Shadows can enter the frame from the side. Follow the path
            # of sunlight to the ground, including off-screen casters.
            if d<shadow_sq and s<shade.instance_count:
                var projection=minf(radius*depth,17.)
                if visible_here or in_frame(center-climate.direction*projection,radius+projection*.882):
                    shade.place(s,traces.sway(shade,s,a) if shaking else a)
                    s+=1
            if not visible_here:continue
            if d<near_sq:
                if n>=near.instance_count:continue
            elif d<middle_sq:
                if l>=far.instance_count:continue
            elif sky and d>horizon_sq:
                if o<sky.instance_count:
                    sky.place(o,a)
                    o+=1
                continue
            elif m>=vista.instance_count:continue
            if shaking:
                a=traces.sway(near,n,a) if d<near_sq else traces.sway(far,l,a) if d<middle_sq else traces.sway(vista,m,a)
            if rock and d>196.:a=vistas.bed(a,size,sqrt(d))
            if photo and d<middle_sq:
                var kind=k if d<near_sq else k+"_far"
                sight_nearby.append({"center":center,"radius_sq":radius*radius,"inverse":a.affine_inverse(),"key":kind,"rock":rock or k in SPIRES or k=="arch"})
            if d<near_sq:
                near.place(n,a)
                n+=1
            elif d<middle_sq:
                far.place(l,a)
                l+=1
            else:
                vista.place(m,a)
                m+=1
        near.present(n)
        far.present(l)
        vista.present(m)
        shade.present(s)
        if sky:sky.present(o)

# Fill the outer ring gradually. Each square has its own random stream
# and only emits shoots inside that cell. The arrival order is irrelevant.
func prepare_trail(cell:Vector2i,p:Vector2):
    advance_cells.clear()
    for i in range(-4,5):
        for j in range(-4,5):
            if absi(i)<4 and absi(j)<4:continue
            var key=cell+Vector2i(i,j)
            if not wildflowers.pending.has(key):advance_cells.append(key)
    var bias=p*.1-Vector2(.5,.5)
    advance_cells.sort_custom(func(a,b):return Vector2(a).distance_squared_to(bias)>Vector2(b).distance_squared_to(bias))

# Keep cell_map intact for the pollinators. Only the render data for
# nearby squares needs bounds and two separate distance bands. Each
# species uses one band, so its original drawing order is preserved.
class Patch:
    var poses:Array[Transform3D]=[]
    var kinds:Array[Dictionary]=[]
    var centers:PackedVector3Array
    var radii:PackedFloat64Array
    var middle:Vector3
    var reach:float

    func _init(items:Array,shrubs:Dictionary,small:bool):
        var box:=AABB()
        var width:=.0
        for pair:Array in items:
            var row:Dictionary=shrubs[pair[0]]
            if row.small!=small:continue
            var a:Transform3D=pair[1]
            var center:Vector3=a*row.center
            var radius:float=row.radius*a.basis.x.length()+.213
            box=box.expand(center) if poses else AABB(center,Vector3.ZERO)
            width=maxf(width,radius)
            poses.append(a)
            kinds.append(row)
            centers.append(center)
            radii.append(radius)
        middle=box.get_center()
        # Account for the largest possible eye margin inside this box.
        reach=box.size.length()*.5*(1.+VIEW_MARGIN)+width+.01

var patches:Dictionary[Vector2i,Array]={}

func herbs(p:Vector2):
    var cell=Vector2i(floori(p.x*.1),floori(p.y*.1))
    if cell!=wildflowers.previous:
        prepare_trail(cell,p)
        wildflowers.release_old_cells(self,cell)
        for key in patches.keys():
            if key not in wildflowers.pending:patches.erase(key)
    var detail=12. if climate.high_quality else 9.3 if climate.advanced else 6.64
    var small_sq=(range_small+1.)*(range_small+1.)
    var large_sq=(range_plants+1.)*(range_plants+1.)
    var detail_sq=detail*detail
    var fern_sq=detail_sq*.748*.748
    var bed=Vector2.INF
    for f in shell_sites:
        if f.distance_squared_to(p)<1600.:bed=f;break
    for row in shrubs.values():
        row.count=0
        row.low=0
    for x in range(cell.x-3,cell.x+4):
        for y in range(cell.y-3,cell.y+4):
            var key=Vector2i(x,y)
            wildflowers.populate(self,key)
            if not key in cell_map:continue
            # Test against the closest point in the ten-metre square first.
            # Don't walk the plant list at the four corners of a patch.
            var base=Vector2(key)*10.
            var edge:=p.distance_squared_to(p.clamp(base,base+Vector2(10.,10.)))
            if edge>=large_sq:continue
            if key not in patches:
                patches[key]=[Patch.new(cell_map[key],shrubs,false),Patch.new(cell_map[key],shrubs,true)]
            for tier in 2:
                var limit:float=large_sq if tier==0 else small_sq
                if edge>=limit:continue
                var patch:Patch=patches[key][tier]
                if not patch.poses or not in_frame(patch.middle,patch.reach):continue
                for i in patch.poses.size():
                    var a:=patch.poses[i]
                    var dx:=a.origin.x-p.x
                    var dz:=a.origin.z-p.y
                    var d:=dx*dx+dz*dz
                    if d>=limit:continue
                    # A bare rim where the feeding group trampled the shoots.
                    if bed.is_finite() and bed.distance_squared_to(Wild.pos(a.origin))<2.41:continue
                    if not in_frame(patch.centers[i],patch.radii[i]):continue
                    var row:=patch.kinds[i]
                    # Near-bank clumps keep the rolled buds while distant ferns
                    # use the same silhouettes with a lighter rib structure.
                    var fern=row.fern and not photo
                    if d<(fern_sq if fern else detail_sq) or a.origin.distance_squared_to(old_eye)<(28. if fern else 43.):
                        if row.count>=row.cap:continue
                        row.node.multimesh.place(row.count,a)
                        row.count+=1
                    else:
                        if row.low>=row.cap:continue
                        row.field.multimesh.place(row.low,a)
                        row.low+=1
    for row in shrubs.values():
        row.node.multimesh.present(row.count)
        row.field.multimesh.present(row.low)

func food(w:Sim,p:Vector2):
    active_food.clear()
    for row in near_food.values():
        row.count=0
        row.low=0
    var detail=17. if climate.high_quality else 12.3 if climate.advanced else 9.
    for item in w.food_near(p,33.):
        if item.timer>0.:continue
        var d=item.pos.distance_squared_to(p)
        if d>1071.:continue
        var location=Wild.point(item.pos,-.023)
        if not in_frame(location,1.46*item.size):continue
        if item.has("source"):
            active_food.append(item)
            continue
        var row=near_food[item.type]
        var t=transform_at(location,item.size*(1.-smoothstep(25.7,32.6,sqrt(d))),item.angle)
        if d<detail*detail or location.distance_squared_to(old_eye)<29.:
            if row.count>=98:continue
            row.node.multimesh.place(row.count,t)
            row.count+=1
        else:
            if row.low>=128:continue
            row.field.multimesh.place(row.low,t)
            row.low+=1
        active_food.append(item)
    for row in near_food.values():
        row.node.multimesh.present(row.count)
        row.field.multimesh.present(row.low)

func household(w:Sim):
    var arrivals=w.family_count
    var prev=family
    if arrivals!=prev:
        family=arrivals
        if prev>=0 and arrivals>prev:
            for j in range(prev,arrivals):hatch_times[j]=w.clock+.081*(j-prev)
    for i in 3:
        var dt=w.clock-hatch_times[i] if hatch_times[i]>0 else 100.
        var motion=not Wild.settings.reduce_motion and dt<1.19
        var born=i<family and (dt>.33 or not motion)
        var tilt=[-.221,-.347,-.162][i]
        var k=clampf(dt/.343,0.,1.)
        var crack=sin(k*PI*7.)*k*.161 if motion else .0
        var pulse=.026*sin(w.clock*(1.481+i*.17)+i*2.29) if not Wild.settings.reduce_motion and i==family else .0
        eggs[i].rotation.x=tilt+crack+pulse
        var opened=smoothstep(.319,.937,dt)
        shells[i].rotation.x=tilt-.462*opened
        shells[i].position.y=eggs[i].position.y-.132*opened
        eggs[i].visible=home.visible and not born
        shells[i].visible=home.visible and born
    stores.visible=home.visible and w.gift_ready
