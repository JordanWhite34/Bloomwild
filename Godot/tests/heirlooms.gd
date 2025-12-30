extends Node
# Exercise the meshes via the renderer's actual binding path, including
# the copies that appear when companions and rare animals move food.
const Garden=preload("res://world/foliage.gd")
const Finds=preload("res://world/rare_meshes.gd")
const DENS=["reef","lair","bower","eyrie","brood","warren","ring"]
const SITES=["grove","tide","ember","star"]
var checks=0
var failures=0
var garden=Garden.new()

func check(ok:bool,reason:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Field finds: "+reason)

func asset(key:String,required:Array,lower:int,upper:int)->AABB:
    var a=Wild.mesh_data("botany",key)
    check(not a.is_empty(),key+" loaded")
    if a.is_empty():return AABB()
    var xyz:PackedVector3Array=a.xyz
    var norm:PackedVector3Array=a.norm
    var uv:PackedVector4Array=a.joints
    var tri:PackedInt32Array=a.indices
    var charts=PackedInt32Array()
    charts.resize(xyz.size())
    charts.fill(-1)
    var bands={}
    var valid=true
    for i in xyz.size():
        if not (xyz[i].is_finite() and norm[i].is_normalized() and uv[i].is_finite()):valid=false
        var band=int(uv[i].z)&(~1)
        bands[band]=true
        if uv[i].y<=1.5 or (band!=2 and band!=6):continue
        var chart=floori((uv[i].y-1.5)*.5)
        if chart<0 or chart>=32:valid=false
        charts[i]=chart
    check(valid,key+" vertices and normals")
    for band in required:check(band in bands,key+" material %d"%band)
    var seams=true
    var topology=tri.size()%3==0
    for i in range(0,tri.size()-2,3):
        var v=tri[i]
        var w=tri[i+1]
        var u=tri[i+2]
        if mini(v,mini(w,u))<0 or maxi(v,maxi(w,u))>=xyz.size():
            topology=false
            break
        if charts[v]!=charts[w] or charts[v]!=charts[u]:seams=false
    check(seams and topology,key+" triangle indices and leaf charts")
    check(tri.size()>=lower*3 and tri.size()<=upper*3,key+" face budget")
    var model=garden.template(key)
    check(garden.template(key)==model and model.get_surface_count()==1,key+" cached mesh")
    return model.get_aabb()

func _ready():
    add_child(garden)
    check(garden.kind_material("nest").get_shader_parameter("relief_maps"),"bower samples bark maps")
    check(garden.kind_material("food").get_shader_parameter("forage"),"forage material")
    for key in Finds.FINDS:
        var mesh_key=Finds.FINDS[key]
        var bands={"fallen":[2,12,30],"quill":[20,26],"scallop":[12,18,22]}
        var box=asset(mesh_key,bands[mesh_key],2400,14000)
        var item=Finds.new().build(key)
        var particles=Finds.new().build(key,false)
        check(item.get_aabb().is_equal_approx(box),key+" finds share the same baked silhouette")
        check(item.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()>1800,key+" detailed geometry")
        check(particles.get_aabb().size.length()<.5,key+" spray stays small")
        var drift=garden.traces.materialize(garden,key).cloud.multimesh
        var at=Wild.point(Vector2(-373.,94.),5.)
        var event={"kind":key,"site":{"from":at,"dir":Vector2.RIGHT},"time":.41,"release":.0}
        garden.traces.drift(drift,event,.0)
        check(drift.visible_instance_count>0 and drift.custom_aabb.has_volume() and drift.custom_aabb.get_center().distance_to(at)<7.,key+" drift at a remote feeding site")
        if key=="sentinel":
            check(box.has_point(Vector3(0.,.414,0.)) and box.end.y>.84 and box.end.y<1.04,"fruit grip and stem")
        if key=="leviathan":check(box.size.x>1.15 and box.end.y>.648,"open valve")
        if key=="redwind":check(box.end.y>1.1 and box.end.z>.56 and box.position.y<.05,"arched feather shaft")
    var saved=asset("stash",[2,12,30],1300,4800)
    check(saved.end.y<.71 and saved.position.y<.08,"cache in the bed")
    var full=asset("clutch",[16],2500,6000)
    var broken=asset("shell",[16,20,30],3100,7800)
    check(absf(full.position.y-broken.position.y)<.005 and full.end.y>broken.end.y+.11,"shell opens at the original pivot")
    var home=asset("nest",[2,4,6,26,28,30],18000,44000)
    check(home.position.y<0. and home.end.y>2.42 and home.end.y<3.91,"living roof over nursery")
    for key in DENS:
        var nest=asset("nest_"+key,[2,4,16,28,30],3700,20000)
        check(nest.position.y<0. and nest.size.x>3.047 and nest.end.y>.627 and nest.end.y<3.8,key+" natural nest proportions")
    var fossil=asset("fossil",[2,18,28],6400,16300)
    var low=asset("fossil_field",[2,18,28],800,3900)
    check(fossil.has_point(Vector3(0.,.52,0.)) and low.size.distance_to(fossil.size)<.424,"whorl silhouette across levels")
    var meat=asset("meat",[20,22,30],2400,6400)
    var cache=asset("meat_field",[20,22,30],500,1300)
    check(meat.has_point(Vector3(0.,.22,0.)) and meat.size.distance_to(cache.size)<.164,"rib saddle pick point")
    var variants={}
    for s in SITES:
        var flower=asset("bloom_"+s,[2,4,6,12,28],16000,46000)
        var bud=asset("bud_"+s,[6,12,24],1600,5200)
        check(flower.position.y<=0. and flower.end.y>3.83 and flower.end.y<5.236,s+" living gate")
        check(bud.has_point(Vector3.ZERO) and bud.position.y>-.73 and bud.end.y<.77,s+" floating seed origin")
        var count=garden.template("bloom_"+s).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
        variants[count]=true
    check(variants.size()==SITES.size(),"distinct flowering habits at each site")
    print("Field finds ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
