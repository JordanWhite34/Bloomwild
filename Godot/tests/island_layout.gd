extends Node
# Layout hand-off for Blender. Everything uses the live species selectors,
# obstacle positions, growth scales, nest angles and stream elevations.
const World=preload("res://simulation/simulation.gd")
const Forest=preload("res://world/foliage.gd")
var layout={}
var fields={}
var corners=[]
var waterways=[]
var territories=[]
var districts=[]

func vec(a:Vector3)->Array:
    return [a.x,a.y,a.z]

func berth(title:String,kind:String,pos:Vector2,heading:float,personal=false):
    var root=Wild.point(pos,.0 if personal else -.024)
    var dx=Wild.soil(pos+Vector2.RIGHT)-Wild.soil(pos+Vector2.LEFT)
    var dz=Wild.soil(pos+Vector2.DOWN)-Wild.soil(pos+Vector2.UP)
    var normal=Vector3.UP if personal else Vector3(-dx,2.,-dz).normalized()
    territories.append({"label":title,"mesh":kind,"center":vec(root),"axis":vec(normal),"yaw":heading,"size":1. if personal else 1.02})

func _ready():
    var directory=OS.get_environment("BLOOM_STAGE")
    if directory.is_empty():directory=ProjectSettings.globalize_path("res://../work")
    DirAccess.make_dir_recursive_absolute(directory)
    var w=World.new()
    var forest=Forest.new()
    var total=0
    for tree in Wild.island.trees:
        var kind=forest.landmark(tree)
        if not fields.has(kind):fields[kind]=[]
        fields[kind].append([tree.x,tree.y,tree.z,tree.angle,tree.scale])
        if tree.get("giant",false):
            corners.append({"name":tree.name,"type":kind,"height":tree.height,"root":[tree.x,tree.y,tree.z],"scale":tree.scale,"yaw":tree.angle})
        total+=1
    forest.free()
    for id in w.ranges.dens:
        var a=w.ranges.dens[id]
        berth(a.title,"nest_"+a.variant,a.pos,a.angle)
    berth("First nest","nest",w.nest.pos,.391,true)
    var stream=preload("res://simulation/streams.gd")
    stream.setup()
    for row in stream.waterways:
        var shift=row.shift
        waterways.append({"title":row.title,"id":row.id,"delta":[shift.x,shift.y],"falls":row.zone=="cataract"})
    for k in Wild.book.regions:
        var area=Wild.book.regions[k]
        districts.append({"title":area.get("name",k),"id":k,"center":vec(Wild.point(Wild.at(area)))})
    layout={"landmarks":corners,"runs":waterways,"dens":territories,"regions":districts,"groves":fields,
        "entry":vec(Wild.point(Wild.Continent.ENTRY)),"creature":w.player.model,"count":total}
    var file=FileAccess.open(directory.path_join("landscape.json"),FileAccess.WRITE)
    file.store_string(JSON.stringify(layout,"",true,true))
    file.close()
    for values in [["height",Wild.tiles.to_byte_array()],["moisture",Wild.colors],["habitat",Wild.biomes],
            ["detail",Wild.micro.to_byte_array()],["patches",Wild.micro_cells]]:
        var table=FileAccess.open(directory.path_join(values[0]+".flat"),FileAccess.WRITE)
        table.store_buffer(values[1])
        table.close()
    print("Starfall survey ",total," props in ",fields.size()," families, ",territories.size()," nesting grounds, ",waterways.size()," watercourses and ",corners.size()," giant trees.")
    get_tree().quit()

