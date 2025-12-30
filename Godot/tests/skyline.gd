extends Node
# A CPU copy of the two edge calculations in ground.gdshader. If just
# one side of a shared edge drops an extra level, sunlight gets through.
const RangeGrid=preload("res://world/terrain.gd")
const STEP=64
const SIDE=50
const PEAKS=[Vector2.ZERO,Vector2(23.,-265.),Vector2(-314.,-836.),Vector2(345.,859.),Vector2(900.,-233.),Vector2(-861.,-1278.),Vector2(1185.,110.)]
var checks=0
var failed=0
var lookup={}
var profiles={}
var ridges=RangeGrid.new()
var sampled=0
var edge_count=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failed+=1
        if failed<7:push_error("Skyline "+label)

func rim(mesh:ArrayMesh,border:int)->Array:
    var key=mesh.get_instance_id()*8+border
    if not profiles.has(key):
        var data=mesh.surface_get_arrays(0)
        var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
        var verts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
        var count=roundi(sqrt(verts.size()))
        var samples=[]
        for i in count:
            var n=i if border==0 else (count-1)*count+i if border==1 else i*count if border==2 else (i+1)*count-1
            samples.append(Vector3(verts[n].x if border<=1 else verts[n].z,uv[n].x,uv[n].y))
        profiles[key]=samples
    return profiles[key]

func profile(mesh:ArrayMesh,border:int,along:float,across:float)->PackedFloat32Array:
    var points=PackedFloat32Array()
    for a in rim(mesh,border):
        var r=Vector2(a.x+along,across).length()
        var morph=smoothstep(a.z-clampf(a.z*.124,11.,65.),a.z-3.7,r)
        var parent=floorf(a.x/(2.*a.y)+.001)*2.*a.y
        var x=lerpf(a.x,parent,morph)
        if points.is_empty() or absf(points[-1]-x)>.0001:points.append(x)
    return points

func seam(a:int,b:int,eye:Vector2,across:bool):
    var offset=ridges.lod_centres[b]-Vector2(32.,32.)-eye
    var x=offset.y if across else offset.x
    var z=offset.x if across else offset.y
    var l=ridges.terrain[a].mesh
    var r=ridges.terrain[b].mesh
    if l==r and l in ridges.meshes:return
    var u=profile(l,3 if across else 1,x,z)
    var v=profile(r,2 if across else 0,x,z)
    edge_count+=1
    check(u==v,"edge %d %d at %s; %d / %d points"%[a,b,eye,u.size(),v.size()])

func survey(eye:Vector2,measure:bool):
    ridges.follow_lens(eye,false)
    var triangles=0
    var original=0
    var need=0.
    var remaining=0.
    var improved=0
    for cell in lookup:
        var i=lookup[cell]
        if lookup.has(cell+SIDE):seam(i,lookup[cell+SIDE],eye,false)
        if cell%SIDE<SIDE-1 and lookup.has(cell+1):seam(i,lookup[cell+1],eye,true)
        var mesh=ridges.terrain[i].mesh
        var level=ridges.lod_cache[i]
        var lens=((ridges.lod_centres[i]-eye).abs()-Vector2.ONE*32.).max(Vector2.ZERO).length()
        var before=0
        while before<5 and lens>ridges.cuts[before]:before+=1
        check(level==mini(before,ridges.grid_limit[i]),"distance selection")
        original+=32768>>(2*before)
        triangles+=mesh.surface_get_array_index_len(0)/3
        if not measure or level==before or Wild.horizon[cell].y<51.:continue
        improved+=1
        var origin=ridges.lod_centres[i]-Vector2.ONE*32.
        var point=Vector2(7,9)
        for j in 9:
            point.x=fposmod(point.x+17.,62.)+.5
            point.y=fposmod(point.y+27.,62.)+.5
            var h=Wild.soil(origin+point)
            for lod in [before,level]:
                var stride=.5*(1<<lod)
                var a=(point/stride).floor()*stride
                var f=(point-a)/stride
                var center=origin+a
                var bx=Wild.soil(center+Vector2.RIGHT*stride)
                var by=Wild.soil(center+Vector2.DOWN*stride)
                var height=.0
                if f.x+f.y<1.:
                    height=(1.-f.x-f.y)*Wild.soil(center)+f.x*bx+f.y*by
                else:
                    height=(f.x+f.y-1.)*Wild.soil(center+Vector2.ONE*stride)+(1.-f.y)*bx+(1.-f.x)*by
                if lod==before:need+=absf(height-h)
                else:remaining+=absf(height-h)
            sampled+=1
    check(triangles>=original and triangles-original<=526000,"bounded detail")
    if measure and improved:
        check(remaining<need*.69,"terrain height accuracy")
        print("Lens ",eye,"   ",triangles," triangles (+",triangles-original,")  ",improved," ridges, remaining error ",snappedf(100.*remaining/need,.1),"%")

func inspect(mode:int):
    var high=mode==2
    ridges.cuts=ridges.HIGH_CUTS if high else ridges.CUTS
    ridges.meshes.clear()
    ridges.lod_cache.fill(255)
    for i in ridges.cuts.size():ridges.meshes.append(ridges.make_grid(i))
    ridges.prepare_ridges(high,mode!=0)
    if not lookup:
        for cell in Wild.horizon.size():
            var limits=Wild.horizon[cell]
            if limits.y<-.57:continue
            lookup[cell]=ridges.terrain.size()
            ridges.build_section((cell%SIDE)*STEP-Wild.HALF,int(cell/SIDE)*STEP-Wild.Z0,limits)
    check(ridges.terrain.size()==ridges.grid_limit.size(),"one limit per land parcel")
    check(ridges.summit_mesh.size()<=48,"bounded grid variants")
    profiles.clear()
    print("Quality ",mode,"  meshes ",ridges.summit_mesh.size())
    for eye in PEAKS:
        survey(eye,true)
        survey(eye+Vector2(2.,2.),false)
    for s in 5:
        var at=Vector2(-256.,-768.)+Vector2.from_angle(.791+s*.532)*ridges.cuts[s]
        survey(at-Vector2(2.,2.),false)
        survey(at+Vector2(2.,2.),false)

func _ready():
    ridges.surface=ShaderMaterial.new()
    for m in 3:inspect(m)
    print("Seams ",edge_count,"  elevations ",sampled)
    check(edge_count>30000 and sampled>10000,"sample density")
    ridges.free()
    print("Skyline ",checks," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)

