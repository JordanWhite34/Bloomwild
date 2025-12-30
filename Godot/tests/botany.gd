extends Node
# Validate the atlas through the production loader, not the source cages.
const Garden=preload("res://world/foliage.gd")
const TREES=["rosewood","honey","amber","pearl","starTree","wetwood","rustcrown","smoketree","fan","bottle","ribbon","mooncap","arch"]
const Bugs=preload("res://world/pollinators.gd")
const HERBS=["aster","daisy","buttercup","iris","anemone","sunwheel","fern","broadleaf","pepper","mushrooms","curls","moonbell","reeds","lotus","coral"]
var checks=0
var failed=0
var charts={}
var extents={}
var garden=Garden.new()

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failed+=1
        push_error("Botany check failed: "+label)

func inspect(key:String)->int:
    var data=Wild.mesh_data("botany",key)
    var known=not data.is_empty()
    check(known,"asset "+key)
    if not known:return 0
    var valid=true
    var indices:PackedInt32Array=data.indices
    var binding:PackedVector4Array=data.joints
    var xyz:PackedVector3Array=data.xyz
    var normals:PackedVector3Array=data.norm
    var shape=PackedInt32Array()
    shape.resize(data.count)
    shape.fill(-1)
    var bounds=AABB(xyz[0],Vector3.ZERO)
    var folded=0
    var spores=0
    var growth=0
    var gills=0
    var petals=0
    var pads=0
    var veil=0
    var fibres=0
    var cap=0
    var mapped_roots=0
    var stems=0
    var forks=0
    var flex=.0
    for i in data.count:
        var uv=binding[i]
        var p=xyz[i]
        if not (p.is_finite() and normals[i].is_normalized() and uv.is_finite()):valid=false
        bounds=bounds.expand(p)
        if int(uv.z)==4:
            if p.y<.761:mapped_roots+=1
            if uv.w>3.:stems+=1
            if p.y>.83 and p.y<4.71:forks+=1
        if int(uv.z)==32:growth+=1
        if int(uv.z)==12:spores+=1
        if int(uv.z)==10:gills+=1
        if int(uv.z)==6:petals+=1
        if int(uv.z)==36:pads+=1
        if int(uv.z)==38:veil+=1
        if int(uv.z)==40:fibres+=1
        if int(uv.z)==8:cap+=1
        flex=maxf(flex,uv.x)
        if uv.y<=1.5 or (int(uv.z)!=2 and int(uv.z)!=6):continue
        var chart=floori((uv.y-1.5)*.5)
        charts[chart]=true
        shape[i]=chart
        folded+=1
        if chart<0 or chart>=32:valid=false
    extents[key]=bounds.size
    check(valid and indices.size()%3==0,key+" vertex attributes")
    var triangles=true
    var continuous=true
    var herb_mesh=key.begins_with("flora_")
    var separate=true
    for i in range(0,indices.size(),3):
        var a=indices[i]
        var b=indices[i+1]
        var c=indices[i+2]
        if mini(a,mini(b,c))<0 or maxi(a,maxi(b,c))>=data.count:
            triangles=false
            break
        if shape[a]!=shape[b] or shape[a]!=shape[c]:continuous=false
        if herb_mesh and (int(binding[a].z)!=int(binding[b].z) or int(binding[a].z)!=int(binding[c].z)):
            separate=false
    check(triangles,key+" topology")
    check(continuous,key+" chart seams")
    if herb_mesh:check(separate,key+" uses one shader material per triangle")
    if key=="flora_mushrooms":
        check(cap>1900 and fibres>700 and veil>280 and gills>1600,"rounded mushrooms on fibrous stems")
    if key.ends_with("_far") and key.trim_suffix("_far") in TREES and key not in ["arch_far","bottle_far"]:
        check(mapped_roots>76,key+" bark follows the outer roots")
        if key not in ["mooncap_far","fan_far","ribbon_far"]:
            check(stems>135,key+" continuous grain through the length of the bole")
            check(forks>480,key+" shoulder and lateral grain")
    var kind=key.trim_suffix("_far").trim_suffix("_vista").trim_suffix("_shade")
    if kind in ["ribbon","fan","bottle"]:
        check(folded>310 and flex>.08 and stems>58,key+" folded palms, grain and flexible tips")
    if kind=="mooncap":
        check(gills>280 and growth>36 and flex>.066,key+" radial gills, bracket fungi and cords")
    if key.begins_with("flora_") and key.ends_with("_field"):
        var herb=key.trim_prefix("flora_").trim_suffix("_field")
        if herb=="mushrooms":
            check(cap>=160 and gills>=180 and veil>=60 and fibres>=109 and flex>.01,key+" veil and gill folds")
        elif herb=="bracket":
            check(growth>=90 and folded>75 and spores>=6,key+" brackets and moss capsules")
        else:
            check(folded>data.count*.47,key+" profiled blades")
            if herb in ["wrack","lint"]:
                check(flex==.0,key+" anchored to the slope")
            else:check(flex>.024,key+" flexible tips")
        if herb=="lotus":check(pads>121 and petals>200,key+" curled floating pads with flowers")
        if herb in Bugs.CENTERS or herb in ["pepper","sorrel","cascade","moonbell","stonecrop"]:
            check(petals>=40,key+" individual petals")
    if key in ["flora_fieldfern","flora_fieldfern_field"]:
        check(bounds.size.x>.79 and bounds.size.x<1.03 and bounds.size.z>.79 and bounds.size.z<1.03 and bounds.size.y>.59 and bounds.size.y<.719,"field fern size")
        check(folded>40,"field fern has individually charted fronds")
    if key=="flora_clubmoss":
        check(folded>640 and spores>64 and flex>.016,"club moss pinnae, erect capsules and wind tips")
        check(bounds.size.y<.39 and bounds.size.x>.56,"club moss stays low")
    if key=="flora_bracket":
        check(growth>300 and folded>151 and spores>11,"brackets, moss and spores share one fragment of bark")
        check(bounds.position.y<.0 and bounds.size.x>1.19 and bounds.size.y<.627,"deadwood rooted below grade")
    if key=="flora_sapling":
        check(folded>459 and flex>.089 and bounds.size.y>1.3,"sapling with a flexible canopy")
    if key in TREES and key!="bottle":
        check(folded>80,key+" high detail canopy")
    return indices.size()/3

func feeding_spots(key:String):
    # Wild pollinators can stay on a flower as the camera backs away.
    # Require every complete seed disc or anther on the smaller mesh.
    var tips=[]
    for suffix in ["","_field"]:
        var data=Wild.mesh_data("botany","flora_"+key+suffix)
        var found=[]
        for i in data.count:
            var mark:Vector4=data.joints[i]
            if absf(mark.w-Bugs.CENTERS[key])>.0001 or absf(mark.z-12.999)>.0001:continue
            found.append(Vector4(data.xyz[i].x,data.xyz[i].y,data.xyz[i].z,mark.x))
        if suffix.is_empty():
            tips=found
            continue
        var complete=not tips.is_empty() and tips.size()==found.size()
        for tip in tips:
            var close=false
            for point in found:
                if tip.distance_squared_to(point)<.00000001:
                    close=true
                    break
            if not close:complete=false
        check(complete,key+" every feeding position and wind weight survives the tier change")

func masks():
    var texture=Garden.LAMINA
    check(texture.get_size()==Vector2(2048,2048),"32 atlas profiles")
    for key in ["wood","food","shade","distant","flower","plant","nest","stone"]:
        check(garden.kind_material(key).get_shader_parameter("lamina")==texture,key+" binds the same atlas")
    # A camera ray through the middle of a leaf stops, a ray through a
    # missing outer corner passes through, and bare bark always blocks.
    var leaf={"xyz":[Vector3.ZERO,Vector3.RIGHT,Vector3.UP],"indices":[0,1,2],
        "joints":[Vector4(0.,2.,2.,.2),Vector4(0.,3.,2.,.2),Vector4(0.,2.,2.999,.2)]}
    check(garden.covered(leaf,{"face_index":0,"position":Vector3(.481,.39,.0)}),"opaque blade")
    check(not garden.covered(leaf,{"face_index":0,"position":Vector3(.03,.051,.0)}),"open margin")
    leaf.joints[0]=Vector4(.0,.0,4.,.2)
    check(garden.covered(leaf,{"face_index":0,"position":Vector3(.03,.051,.0)}),"opaque bark")
    var image=garden.sight_leaves
    check(texture.get_image().get_size()==Vector2i(2048,2048),"a photograph preserves the imported atlas")
    var other=Garden.new()
    add_child(other)
    leaf.joints[0]=Vector4(0.,2.,2.,.2)
    check(other.covered(leaf,{"face_index":0,"position":Vector3(.481,.39,.0)}) and other.sight_leaves.get_size()==Vector2i(1024,1024),"new garden keeps full chart coverage")
    for k in 32:
        var amount=0
        for y in range(5,254,11):
            for x in range(5,126,7):
                if image.get_pixel(x+(k%8)*128,y+(k>>3)*256).a>.48:amount+=1
        check(amount>29 and amount<365,"profile %d has both tissue and air"%k)

func seedlings():
    # Rebuild patches around three different ancient trees, in reverse
    # order and across an eviction. Preserve a hand-planted fern on return.
    var cells:Array[Vector2i]=[]
    var owners={}
    for host in Wild.tree_giants:
        if host.kind not in Wild.Continent.FOREST or host.kind in owners:continue
        owners[host.kind]=true
        var here=Vector2i((Wild.at(host)*.1).floor())
        for x in range(-2,3):
            for z in range(-2,3):cells.append(here+Vector2i(x,z))
    check(owners.size()==3 and not cells.is_empty(),"the three ancient hosts")
    if cells.is_empty():return
    var beds=garden.wildflowers
    var point=Vector2(cells[0])*10.+Vector2(4.3,5.7)
    garden.herb_position("fieldfern",Wild.point(point),.94,.796)
    var original=garden.cell_map.duplicate(true)
    var seen={}
    var dry=true
    var inside=true
    var match_terrain=true
    for cell in cells:
        beds.populate(garden,cell)
        for item in garden.cell_map.get(cell,[]):
            if item[0] not in ["clubmoss","sapling","bracket"]:continue
            var t:Transform3D=item[1]
            var p=Wild.pos(t.origin)
            var h=Wild.soil(p)
            seen[item[0]]=true
            if Vector2i((p*.1).floor())!=cell:inside=false
            if h<.102 or beds.Water.margin(p)<.328:dry=false
            if not t.is_finite() or t.basis.determinant()<=.0 or absf(h-t.origin.y)>.025:match_terrain=false
    check(seen.size()==3,"a complete woodland community")
    check(dry and inside and match_terrain,"no strays outside the host cell or underwater")
    var prior=garden.cell_map.duplicate(true)
    for cell in cells:beds.populate(garden,cell)
    check(garden.cell_map==prior,"a second visit does not double the patch")
    beds.release_old_cells(garden,Vector2i(417,589))
    check(garden.cell_map==original and beds.pending.is_empty(),"only the planted fern persists after eviction")
    cells.reverse()
    for cell in cells:beds.populate(garden,cell)
    check(garden.cell_map==prior,"the same community grows on the return route")

func root_beds():
    var solids={}
    for stem in Wild.island.obstacles:solids[Vector2(stem.x,stem.z)]=stem
    var inspected=0
    for prop in Wild.island.trees:
        if prop.kind in ["arch","crags","spire"]:continue
        inspected+=1
        var base=Vector2(prop.x,prop.z)
        var floor=Wild.soil(base)
        check(floor>=-.0001,"standing water at "+str(base))
        check(prop.y-floor<.026*prop.scale and prop.y-floor>-.121*prop.scale,"embedded roots at "+str(base))
        if prop.radius>.2 and not prop.get("giant",false):
            check(solids.has(base) and solids[base].top>prop.y,"trunk collider at "+str(base))
    check(inspected>25000,"complete forest")

func _ready():
    add_child(garden)
    root_beds()
    seedlings()
    masks()
    for key in TREES:
        var near=inspect(key)
        var mid=inspect(key+"_far")
        var distant=inspect(key+"_vista")
        var shadow=inspect(key+"_shade")
        check(distant<mid and mid<near and shadow<near*.48,key+" cost decreases with distance")
        if key!="arch":
            check(distant<=2650 and shadow==mid,key+" intact silhouette and shadow tiers")
            var mid_mesh=Wild.mesh_data("botany",key+"_far")
            var shade_mesh=Wild.mesh_data("botany",key+"_shade")
            check(mid_mesh.indices==shade_mesh.indices and mid_mesh.xyz==shade_mesh.xyz and mid_mesh.joints==shade_mesh.joints,
                key+" shadow binds every twig and wind weight")
            for tier in ["_far","_vista"]:
                var ratio:Vector3=extents[key+tier]/extents[key]
                check(ratio[ratio.min_axis_index()]>.77 and ratio[ratio.max_axis_index()]<1.32,key+tier+" stable crown size")
    for key in HERBS+Garden.REGIONAL:
        var near=inspect("flora_"+key)
        var distant=inspect("flora_"+key+"_field")
        check(distant<near*.543,key+" field model")
        if key=="fieldfern":check(distant<700,"bank budget")
        var name_id="flora_"+key
        var ratio:Vector3=extents[name_id+"_field"]/extents[name_id]
        check(ratio[ratio.min_axis_index()]>.83 and ratio[ratio.max_axis_index()]<1.14,key+" retains stems and spread")
        if key in Bugs.CENTERS:feeding_spots(key)
        if key in ["clubmoss","sapling","bracket"]:
            check(near<=1450 and distant<=310,key+" forest floor budget")
    for key in ["sunfruit","berry"]:
        var near=inspect(key)
        check(inspect(key+"_field")<near*.5,key+" distant food")
    check(charts.size()==32,"every profile is in use")
    print("Botany ",checks," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)
