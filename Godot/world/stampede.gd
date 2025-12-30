extends Node3D

# Record the landing of each animated sole in world space. The lifted foot
# can already be several metres away by the time its spray comes down.
signal strike(at:Vector3,force:float,wet:bool)
const Streams=preload("res://simulation/streams.gd")
const Beast=preload("res://actors/beast.gd")
const EpicPose=preload("res://simulation/epic_pose.gd")
const WASH=preload("res://shaders/scour.gdshader")
const SHEET=preload("res://shaders/crown_splash.gdshader")
const DROPS=preload("res://shaders/ballistics.gdshader")
const PRESSURE=preload("res://shaders/hammer.gdshader")
const TTL=2.64
const CAPACITY=24
# Local coordinates in the animal's pad mesh, including the splayed digits.
const SOLE=[Vector3(.0,.0,.11),Vector3(-.146,.0,.22),Vector3(.146,.0,.22),
    Vector3(.0,.0,.321),Vector3(.0,.0,-.096),Vector3(-.18,.0,.04),Vector3(.18,.0,.04),
    Vector3(-.176,.0,.313),Vector3(.176,.0,.313)]
var sky
var batches:Array[MultiMeshInstance3D]=[]
var trail:Array[Dictionary]=[]
var target_id=0
var target_rig=0
var last_root=Vector3.ZERO
var soles:Array[Dictionary]=[]
var serial=0
var pressure:MeshInstance3D
var reeds:ShaderMaterial
var treading=false
var foot_fields=PackedVector4Array()

func setup(stage):
    sky=stage
    top_level=true
    global_transform=Transform3D.IDENTITY

# A single mesh for an entire burst. The sprays, grit and suspended mist
# share a draw. The other two draws are the impact surface and wet sheets.
class Shape:
    var v=PackedVector3Array()
    var uv=PackedVector2Array()
    var uv2=PackedVector2Array()
    var c=PackedColorArray()
    var triangles=PackedInt32Array()

    func point(p:Vector3,q:Vector2,s:Vector2,attr:Color):
        v.append(p)
        uv.append(q)
        uv2.append(s)
        c.append(attr)

    func cell(start:int,stride:int):
        triangles.append_array(PackedInt32Array([start,start+stride,start+1,start+1,start+stride,start+stride+1]))

    func make()->ArrayMesh:
        var arrays=[]
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX]=v
        arrays[Mesh.ARRAY_TEX_UV]=uv
        arrays[Mesh.ARRAY_TEX_UV2]=uv2
        arrays[Mesh.ARRAY_COLOR]=c
        arrays[Mesh.ARRAY_INDEX]=triangles
        var mesh=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        return mesh

func batch(title:String,mesh:ArrayMesh,shader:Shader):
    var mat=ShaderMaterial.new()
    mat.shader=shader
    mat.set_shader_parameter("grain",Wild.noise_map())
    mat.render_priority=7+batches.size()
    if shader==WASH:Wild.bind_heights(mat)
    var node=MultiMeshInstance3D.new()
    node.name=title
    node.material_override=mat
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mm=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.use_custom_data=true
    mm.mesh=mesh
    mm.instance_count=CAPACITY
    mm.visible_instance_count=0
    node.multimesh=mm
    add_child(node)
    batches.append(node)

func prepare():
    if batches:return
    var rng=RandomNumberGenerator.new()
    rng.seed=7617143
    var wash=Shape.new()
    var sheets=Shape.new()
    var drops=Shape.new()
    for i in 25:
        for j in 25:
            var uv=Vector2(i-12,j-12)/12.
            wash.point(Vector3(uv.x,.0,uv.y),uv,Vector2.ZERO,Color.WHITE)
            if i<24 and j<24:wash.cell(wash.v.size()-1,25)
    # Widths and speeds vary independently. Wet threads and drops share
    # the launch cone of their parent sheet, then break into free flight.
    for i in 17:
        var angle=(i+rng.randf_range(-.37,.37))*TAU/17.
        var fan=rng.randf_range(.167,.359)
        var launch=rng.randf_range(3.261,6.377)
        var forward=rng.randf_range(3.41,6.18)
        var shift=rng.randf_range(.0,.046)
        for j in 5:
            var fine=j>0
            var arc=angle+rng.randf_range(-fan,fan) if fine else angle
            var tip=launch*rng.randf_range(.88,1.37) if fine else launch
            var speed=forward*rng.randf_range(.85,1.344) if fine else forward
            var width=rng.randf_range(.007,.037) if fine else fan
            var p=Vector3(arc,tip,speed)
            var attr=Color(rng.randf(),rng.randf(),shift+rng.randf()*.039,1. if fine else .0)
            var columns=2 if fine else 12
            for y in 10:
                for x in columns:
                    sheets.point(p,Vector2(2.*x/(columns-1)-1.,y/9.),Vector2(width,.0),attr)
                    if x<columns-1 and y<9:sheets.cell(sheets.v.size()-1,columns)
            for k in 12:
                var scatter=1. if k>6 else .381
                var burst=p+Vector3(rng.randf_range(-.291,.291),rng.randf_range(-2.143,2.243),rng.randf_range(-2.313,2.408))*scatter
                var size=lerpf(.007,.055,pow(rng.randf(),2.71))
                var code=Color(rng.randf(),rng.randf(),attr.b+.169*rng.randf(),rng.randf())
                flake(drops,burst,size,.0,code)
    for i in 53:
        var p=Vector3(i*2.39996,rng.randf_range(.27,1.826),rng.randf_range(1.92,4.178))
        var attr=Color(rng.randf(),rng.randf(),rng.randf()*.331,rng.randf())
        flake(drops,p,rng.randf_range(.654,1.868),1.,attr)
    batch("Scoured ground",wash.make(),WASH)
    batch("Breaking water",sheets.make(),SHEET)
    batch("Spray and sediment",drops.make(),DROPS)

func flake(shape:Shape,p:Vector3,size:float,kind:float,attr:Color):
    shape.cell(shape.v.size(),2)
    for uv in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
        shape.point(p,uv,Vector2(size,kind),attr)

# A north-south slice through Longwater with one texel per decimetre.
# Avoid polling the full channel index for every wake vertex.
func river_profile()->ImageTexture:
    var result=Image.create(580,1,false,Image.FORMAT_RGBAF)
    Streams.setup()
    var valley=Streams.runs.filter(func(run):return run.id=="longwater")[0]
    var section=valley.course
    var j=1
    for k in range(579,-1,-1):
        var z=(k+.5)*.1-12.
        if z>section[0][1] or z<section[-1][1]:continue
        while j<section.size()-1 and section[j][1]>z:j+=1
        var a=section[j-1]
        var b=section[j]
        var t=inverse_lerp(a[1],b[1],z)
        var span=lerpf(a[2],b[2],t)
        var scale=sqrt(1.+pow((b[0]-a[0])/(b[1]-a[1]),2))
        result.set_pixel(k,0,Color(lerpf(a[0],b[0],t),span*scale,lerpf(a[4],b[4],t),1.))
    return ImageTexture.create_from_image(result)

func make_front():
    var band=Shape.new()
    var rng=RandomNumberGenerator.new()
    rng.seed=772955
    for i in 385:
        var angle=TAU*i/384.
        for j in 9:
            var t=j/8.
            band.point(Vector3(angle,lerpf(-3.17,1.02,t),.0),Vector2(i/384.,t),Vector2.ZERO,Color.WHITE)
            if i<384 and j<8:band.cell(band.v.size()-1,9)
    for i in 1777:
        var p=Vector3(fposmod(i*2.3999632,TAU),rng.randf(),rng.randf())
        var color=Color(rng.randf(),rng.randf(),rng.randf(),rng.randf())
        flake(band,p,1. if i<464 else 2.,.0,color)
    pressure=MeshInstance3D.new()
    pressure.name="Pressure front"
    pressure.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    pressure.mesh=band.make()
    pressure.custom_aabb=AABB(Vector3(-42.,-28.,-42.),Vector3(84.,66.,84.))
    var mat=ShaderMaterial.new()
    mat.shader=PRESSURE
    mat.render_priority=3
    mat.set_shader_parameter("grain",Wild.noise_map())
    mat.set_shader_parameter("course",river_profile())
    Wild.bind_heights(mat)
    pressure.material_override=mat
    add_child(pressure)

# Grass is one material across every layer. Set it only during the
# encounter, and release all sites once when the animal leaves the bank.
func bend_grass(beast:Node3D):
    if not reeds:return
    if not valid(beast) or beast.asleep or beast.swimming:
        if treading:reeds.set_shader_parameter("tread_area",Vector3.ZERO)
        treading=false
        return
    observe(beast)
    if foot_fields.is_empty():foot_fields.resize(6)
    foot_fields.fill(Vector4.ZERO)
    var center=Wild.pos(beast.global_position)
    var span=.0
    for i in mini(6,soles.size()):
        var pad=paw(beast,i)
        var location=Wild.pos(pad*Vector3(.0,.0,.113))
        var lift=pad.origin.y-Wild.soil(Wild.pos(pad.origin))
        var weight=1.-smoothstep(.054,.657,lift)
        var radius=maxf(.08,.118*pad.basis.x.length()+.127*pad.basis.z.length())
        span=maxf(span,center.distance_to(location)+radius*1.54)
        foot_fields[i]=Vector4(location.x,location.y,1./(radius*radius),weight)
    reeds.set_shader_parameter("heavy_paws",foot_fields)
    reeds.set_shader_parameter("tread_area",Vector3(center.x,center.y,span*span))
    treading=true

func front(origin:Vector2=Vector2.ZERO,radius:float=.0,progress:float=.0):
    if radius<=.0 or progress>=1.:
        if pressure and pressure.visible:
            if reeds:reeds.set_shader_parameter("shock_gust",Vector4.ZERO)
            pressure.hide()
        return
    if not pressure:make_front()
    pressure.visible=true
    pressure.position=Wild.point(origin)
    if reeds:
        var gust=smoothstep(.014,.083,progress)*(1.-smoothstep(.862,1.,progress))
        if Wild.settings.reduce_motion:gust*=.38
        reeds.set_shader_parameter("shock_gust",Vector4(origin.x,origin.y,radius,gust))
    var mat=pressure.material_override
    mat.set_shader_parameter("radius",radius)
    mat.set_shader_parameter("progress",progress)
    mat.set_shader_parameter("detail",sky.advanced)
    mat.set_shader_parameter("breeze",sky.breeze)
    mat.set_shader_parameter("sun",sky.direction)
    mat.set_shader_parameter("lightning",sky.lightning)

func flush():
    for i in batches.size():
        var node=batches[i]
        var mm=node.multimesh
        var count=0
        var extent=AABB()
        for hit in trail:
            if i==1 and (not hit.wet or hit.age>.94):continue
            if i==2 and hit.age>2.33:continue
            var p:Vector3=hit.transform.origin
            extent=extent.expand(p) if count else AABB(p,Vector3.ZERO)
            mm.set_instance_transform(count,hit.transform)
            var seed=hit.seed
            if i==2 and hit.get("shatter",false) and not hit.wet:seed+=1.
            mm.set_instance_custom_data(count,Color(hit.age,hit.force,1. if hit.wet else .0,seed))
            count+=1
        mm.visible_instance_count=count
        if count==0:continue
        # Include the shader-driven runout of the spray and dust.
        mm.custom_aabb=extent.grow(12.)
        var mat=node.material_override
        mat.set_shader_parameter("detail",sky.advanced)
        mat.set_shader_parameter("breeze",sky.breeze)
        mat.set_shader_parameter("sun",sky.direction)
        mat.set_shader_parameter("lightning",sky.lightning)

func shoreline(p:Vector2)->float:
    return maxf(.0,Streams.waterline(p))

func gradient(p:Vector2,axis:Vector2,level:float)->float:
    var a=shoreline(p+axis)
    var b=shoreline(p-axis)
    if absf(a-level)>.29:a=level
    if absf(b-level)>.29:b=level
    return clampf(.5*(a-b),-.136,.136)

func record(at:Vector3,force:float,wet:bool,elapsed:float,direction:Vector2,size:Vector2):
    if not is_finite(elapsed) or elapsed>=TTL or not at.is_finite() or not is_finite(force) or force<=.0:return
    prepare()
    var p=Wild.pos(at)
    var basis=Basis(Vector3.UP,Wild.aim(direction)).scaled_local(Vector3(size.x,1.,size.y))
    if wet:
        var water=shoreline(p)
        at.y=water
        # The auxiliary Y column carries the local free-surface gradient.
        basis.y=Vector3(gradient(p,Vector2.RIGHT,water),1.,gradient(p,Vector2.DOWN,water))
    else:at.y=Wild.soil(p)
    var power=clampf(force,.231,1.72)
    if trail.size()>=CAPACITY:trail.pop_front()
    serial+=1
    trail.append({"transform":Transform3D(basis,at),"age":maxf(.0,elapsed),
        "force":power,"wet":wet,"seed":fposmod(serial*.61803399,.9999)})
    strike.emit(at,power,wet)

func impact(at:Vector3,force:float,wet:bool,elapsed:float=.0):
    var before=serial
    record(at,force,wet,elapsed,Vector2.DOWN,Vector2(1.7,1.83))
    if serial>before:trail.back().shatter=true
    flush()

func paw(beast:Node3D,i:int)->Transform3D:
    var foot=soles[i]
    return beast.global_transform*beast.pose[foot.bone]*foot.palm

func contact(pad:Transform3D)->Dictionary:
    var middle=pad*Vector3(.0,.0,.141)
    var pick=middle
    var score=.0
    var depth=.0
    var weight=.0
    var area=.0
    var centroid=Vector2.ZERO
    for j in SOLE.size():
        var foot=pad*SOLE[j]
        var p=Wild.pos(foot)
        var water=shoreline(p)
        var d=water-Wild.soil(p)
        if d<.022:continue
        var w=minf(.353,d+.166)*(.529+3.693*SOLE[j].z)
        centroid+=p*w
        area+=w
        if w>score:
            score=w
            pick=Vector3(p.x,water,p.y)
            depth=d
        weight+=1.
    if area>.0:
        # Seek the centre of the wet part of the foot. A narrow dry strip
        # separating two toes can put the centroid outside the water.
        var center=centroid/area
        var level=shoreline(center)
        if level-Wild.soil(center)>.012:
            pick=Vector3(center.x,level,center.y)
            depth=level-Wild.soil(center)
    return {"at":pick,"wet":weight>0.,"depth":depth,"cover":weight/SOLE.size()}

func plant(pad:Transform3D,site:Dictionary,force:float,elapsed:float):
    var direction=Wild.pos(pad.basis.z).normalized()
    var size=Vector2(.221*pad.basis.x.length(),.281*pad.basis.z.length())
    if site.wet:
        # A claw clipping the shallows makes less of a plume than a full
        # foot in the pool. Constrain wash at the shoreline.
        force*=lerpf(.59,1.,smoothstep(.0,.44,site.cover))
        size*=lerpf(.759,1.,smoothstep(.0,.607,site.cover))
    record(site.at,force,site.wet,elapsed,direction,size)

func valid(beast:Node3D)->bool:
    return is_instance_valid(beast) and beast.is_inside_tree() and beast.is_visible_in_tree() and beast.r!=null

func observe(beast:Node3D):
    if target_id==beast.get_instance_id() and target_rig==beast.r.get_instance_id() and last_root.distance_squared_to(beast.global_position)<100.:return
    target_id=beast.get_instance_id()
    target_rig=beast.r.get_instance_id()
    last_root=beast.global_position
    soles.clear()
    for i in beast.r.legs.size():
        var leg=beast.r.legs[i]
        if leg.off or leg.hand:continue
        sole(Beast.TOE+i,beast.r.paw_transform(i))
    for slot in beast.r.living:
        if EpicPose.strider(slot):sole(slot.index+3,slot.chain.palm)

func sole(bone:int,palm:Transform3D):
    soles.append({"bone":bone,"palm":palm,"high":.0,"previous":.0,"lock":.0})

# For an intentional two-foot body drop, after applying its pose. The elapsed
# offset lets a replay open partway into the already airborne splash.
func slam(beast:Node3D,force:float=1.35,elapsed:float=.0):
    if not valid(beast):return
    observe(beast)
    bend_grass(beast)
    var parent=beast.global_transform*beast.transform.affine_inverse()
    var supports=EpicPose.impact_pads(beast)
    if supports.is_empty():
        # A crawler presses the front of its chest into the bank.
        var p=Wild.pos(parent*Wild.point(EpicPose.chest(beast)))
        var wet=shoreline(p)>Wild.soil(p)+.015
        impact(Wild.point(p),force,wet,elapsed)
        return
    for row in supports:
        var pad=parent*row.pad
        plant(pad,contact(pad),force,elapsed)
        for foot in soles:
            if foot.bone!=row.bone:continue
            foot.high=.0
            foot.lock=.341
            break
    flush()

# The warning bellow lifts the right forepaw. Use the same evaluated
# paw and river surface as the walk. A dry brace raises silt instead.
func brace(beast:Node3D,elapsed:float):
    if not valid(beast):return
    observe(beast)
    var parent=beast.global_transform*beast.transform.affine_inverse()
    for row in EpicPose.impact_pads(beast):
        var index=row.bone-Beast.TOE
        if index<0 or index>=beast.r.legs.size() or beast.r.legs[index].side<0:continue
        var pad=parent*row.pad
        var site=contact(pad)
        plant(pad,site,1.57 if site.wet else .956,elapsed)
        for foot in soles:
            if foot.bone!=row.bone:continue
            foot.high=.0
            foot.lock=.36
            break
    flush()

func track(beast:Node3D,dt:float):
    observe(beast)
    last_root=beast.global_position
    if beast.asleep or beast.swimming or beast.rear_up>.0:
        # An intentional rear resolves through slam() in the encounter,
        # including a replay that jumps directly to the impact pose.
        for foot in soles:
            foot.high=.0
            foot.previous=.0
            foot.lock=.0
        return
    for i in soles.size():
        var pad=paw(beast,i)
        var foot=soles[i]
        var h=pad.origin.y-(Wild.soil(Wild.pos(pad.origin)) if beast.ground_enabled else last_root.y)
        var fall=foot.previous-h
        foot.previous=h
        foot.lock=maxf(.0,foot.lock-dt)
        if beast.paw_brace>.0:
            foot.high=.0
            continue
        if foot.lock>0.:continue
        foot.high=maxf(foot.high,h)
        if fall<=.0 or foot.high<.156 or h>maxf(.126,foot.high*.646):continue
        var site=contact(pad)
        # Catch the downward stroke at the surface, without re-triggering
        # through stance when several digits slide along the bottom.
        if h>maxf(.072,minf(.675,site.depth)):continue
        var power=.498+.266*beast.walking+.209*beast.run+.192*minf(1.44,foot.high)
        plant(pad,site,power,.0)
        foot.high=.0
        foot.lock=.214

func step(dt:float,watched_beast:Node3D):
    bend_grass(watched_beast)
    if dt<=.0:
        if not trail.is_empty():flush()
        return
    var active=not trail.is_empty()
    for i in range(trail.size()-1,-1,-1):
        trail[i].age+=dt
        if trail[i].age>=TTL:trail.remove_at(i)
    if valid(watched_beast):track(watched_beast,dt)
    else:target_id=0
    if active or not trail.is_empty():flush()
