extends Node
# Sample the meshes that are actually submitted to the native renderer.
const Garden=preload("res://world/foliage.gd")
const TREES=["redvault","mistwood","mossdrake"]
const SUFFIX=["","_far","_shade","_vista","_sky"]
const CAPS=[114000,17000,11000,5000,1550]
var checks=0
var failures=0
var charts={}

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        push_error("Old growth: "+label)
        failures+=1

func inspect(key:String,level:int,prop:Dictionary):
    var name_id=key+SUFFIX[level]
    var tree=Wild.mesh_data("botany",name_id)
    check(not tree.is_empty(),name_id+" loads")
    if tree.is_empty():return
    var tris:PackedInt32Array=tree.indices
    var xyz:PackedVector3Array=tree.xyz
    var norm:PackedVector3Array=tree.norm
    var coat:PackedVector4Array=tree.joints
    var bounds=AABB(xyz[0],Vector3.ZERO)
    var sound=true
    var coverage=0
    var rugged=0
    var understory=0
    var count=0
    for i in xyz.size():
        var point=xyz[i]
        var joint=coat[i]
        if not point.is_finite() or not norm[i].is_normalized() or not joint.is_finite():sound=false
        bounds=bounds.expand(point)
        if int(joint.z)==2 and joint.y>1.5:
            if point.y>prop.height*.138 and point.y<prop.height*.308:understory+=1
            var chart=floori((joint.y-1.5)*.5)
            if chart<0 or chart>39:sound=false
            if chart>=32:
                charts[chart]=true
                coverage+=1
        if int(joint.z)==4 and joint.w>3.:rugged+=1
    for i in tris:
        if i<0 or i>=xyz.size():sound=false
    check(sound and tris.size()%3==0,name_id+" geometry")
    check(coverage>20,name_id+" retains canopy")
    check(tris.size()/3<=CAPS[level],name_id+" triangle count")
    check(bounds.end.y>prop.height*.91 and bounds.end.y<prop.height*1.119,name_id+" height")
    check(absf(bounds.position.y-prop.base)<.003 and bounds.end.y>66.,name_id+" base and crown match the survey")
    if level<=1:
        check(understory>32,name_id+" living shoots beneath the high branches")
    if level==0:
        check(rugged>1200,name_id+" grooved heartwood")
        check(absf(bounds.end.y-prop.height)<.002,name_id+" full height in catalog")
        var contacts=[]
        for foot in prop.roots:
            var center=Vector2(foot[0],foot[1])
            var radius=float(foot[2])
            var touches=0
            for point in xyz:
                if absf(point.y)>.61:continue
                if center.distance_squared_to(Vector2(point.x,point.z))<=radius*radius:touches+=1
            check(touches>0,name_id+" roots meet soil")
            for other in contacts:
                var gap=center.distance_to(other[0])-other[1]-radius
                check(gap>1.33,name_id+" traversable arch")
            contacts.append([center,radius])
            count+=1
        check(count>=6,name_id+" more than one root")

func _ready():
    var file="res://assets/catalog/titans.json"
    var info=JSON.parse_string(FileAccess.get_file_as_string(file))
    var garden=Garden.new()
    add_child(garden)
    for material in ["wood","distant","shade"]:
        var atlas=garden.kind_material(material).get_shader_parameter("crowns")
        check(atlas!=null and atlas.get_size()==Vector2(2048,2048),material+" crowns atlas")
        if material=="distant":
            var shaded=garden.kind_material(material)
            check(shaded.get_shader_parameter("relief_maps"),"distant bark keeps relief on large trunks")
            for source in ["bark","lichen"]:
                for layer in ["diff","normal","arm"]:
                    var key=source+"_"+layer
                    var map=shaded.get_shader_parameter(key)
                    check(map!=null and map==garden.kind_material("wood").get_shader_parameter(key),"shared "+key)
    for tree in TREES:
        check(tree in info,"catalog "+tree)
        if tree not in info:continue
        for level in SUFFIX.size():inspect(tree,level,info[tree])
    check(charts.size()==8,"eight distinct branch profiles")
    var sprays=Garden.CROWNS.get_image().duplicate()
    if sprays.is_compressed():sprays.decompress()
    for i in range(4):sprays.shrink_x2()
    for shape in 8:
        var axils=0
        var opaque=0
        var partial=0
        var start=Vector2i((shape%4)*32,(shape>>2)*64)
        for y in range(6,61):
            var gap=false
            var tip=false
            for x in range(2,30):
                var k=sprays.get_pixelv(start+Vector2i(x,y)).a
                if k<.078:gap=true
                if k>.56:
                    tip=true
                    opaque+=1
                if k>.126 and k<.791:partial+=1
            if gap and tip:axils+=1
        check(axils>29 and partial>264 and opaque>156 and opaque<854,"air around distant twigs "+str(shape))
    var coast=JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog/stand.json"))
    var forms={}
    for prop in Wild.island.trees:
        if prop.kind!="rimepine":continue
        var item=garden.landmark(prop)
        check(item in Garden.FIR_FORMS and item==garden.landmark(prop.duplicate()),"stable evergreen form")
        forms[item]=forms.get(item,0)+1
    check(forms.size()==3 and forms.values().min()>30,"three full populations of evergreen forms")
    for key in ["sough","rimepine","rainfir","cragpine","reedfan","windthorn"]:
        var species="rimepine" if key in Garden.FIR_FORMS else key
        check(species in coast,"catalog "+key)
        if species not in coast:continue
        var previous=20000
        for level in SUFFIX.size():
            var tree=Wild.mesh_data("botany",key+SUFFIX[level])
            var valid=not tree.is_empty()
            var high=.0
            var twig_count=0
            var tips=0
            var trunks=0
            var knots=0
            var roots=0
            var graded=0
            var crowns=0
            var arch=0
            var branches=0
            var cones=0
            var span=.0
            if valid:
                for i in tree.count:
                    var v:Vector3=tree.xyz[i]
                    var uv:Vector4=tree.joints[i]
                    if not v.is_finite() or not uv.is_finite() or not tree.norm[i].is_normalized():valid=false
                    high=maxf(high,v.y)
                    span=maxf(span,Vector2(v.x,v.z).length())
                    if int(uv.z)==34:cones+=1
                    if int(uv.z)==2 and uv.y>=1.5:
                        twig_count+=1
                        if uv.y>=65.5 and uv.z>2.95:tips+=1
                        if uv.y>=65.5 and v.y>coast[species].height*.801:crowns+=1
                        if uv.y>=69. and uv.y<74. and uv.z<2.94 and v.y>coast[species].height*.90:arch+=1
                    elif uv.z<1.5 or int(uv.z)==4:
                        trunks+=1
                        if int(uv.z)==4:
                            knots+=1
                            if v.y<.761:roots+=1
                            if uv.w>3.:graded+=1
                            if v.y>.83 and v.y<4.71:branches+=1
            check(valid,key+SUFFIX[level]+" geometry")
            if not level:check(knots>724,key+" fissured bark and knotted branch collars")
            if level==1:check(roots>184,key+" mapped root flares persist through the first detail change")
            if key in Garden.FIR_FORMS:
                check(graded>=16 and crowns>122,key+SUFFIX[level]+" living leader and mapped stem")
                check(absf(span-coast[species].radius)<.012,key+SUFFIX[level]+" canopy clearance")
                if level==0:check(cones>=100,key+" attached seed cones")
            if key=="sough":check(arch>=20,key+SUFFIX[level]+" arched leaf sprays cross the upper branches")
            if key in ["sough","windthorn"]:
                var leaders=2 if key=="sough" else 3
                var rows=[26,16,9,8,6][level]
                # At minimum a triangular trunk and one copy of the seam
                # run through all rings, including the buried shoulder.
                check(graded>=leaders*rows*4,key+SUFFIX[level]+" continuous bark to the upper fork")
                if level<2:
                    check(branches>179,key+SUFFIX[level]+" mapped branches and collars")
                    check(crowns>44,key+SUFFIX[level]+" shoots cap the leaders")
            check(twig_count>140 and trunks>9,key+SUFFIX[level]+" woody support and canopy")
            if level>=2 or (level>0 and species in ["reedfan","rimepine"]):
                check(tips>64,key+SUFFIX[level]+" individually charted shoots")
            check(tree.indices.size()/3<[20000,4700,2600,1100,460][level],key+SUFFIX[level]+" foliage budget")
            check(tree.indices.size()/3<previous,key+SUFFIX[level]+" descends in cost")
            check(absf(high-coast[species].height)<.013,key+SUFFIX[level]+" canopy height")
            previous=tree.indices.size()/3
    print("Old growth ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
