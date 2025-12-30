extends RefCounted
# Original habitat and creature coordinates are cartographic metres.
# The larger survey keeps physical metres for shores, brooks and dens.
const MAGNIFICATION=8.
const CENTER=Vector2(0.,-192.)
const ENTRY=Vector2(-13.12,1.61)
# Surveyed launch sites. The previous island coordinates put several of
# these directly under new crowns and two underwater. Keep order for saves.
const LIFTS=[
    Vector2(-99.,-253.),Vector2(119.5,-471.5),Vector2(159.,100.),Vector2(-391.,-404.),
    Vector2(-118.,-635.),Vector2(354.,-192.),Vector2(27.12,-520.8),Vector2(-18.,-36.5),
    Vector2(-34.,71.),Vector2(75.,143.),Vector2(33.5,204.5),Vector2(-118.5,-20.5),
    Vector2(138.5,-234.5),Vector2(-298.,-404.),Vector2(-419.,-561.5),Vector2(247.,335.5),
    Vector2(674.,-369.),Vector2(-131.5,-694.),Vector2(157.,-828.),
    # Sea breezes on the outer headlands, then the high inland saddles.
    Vector2(804.,560.),Vector2(960.,-56.),Vector2(344.,688.),Vector2(892.,-764.),
    Vector2(-56.,800.),Vector2(1200.,-556.),Vector2(-868.,-624.),Vector2(-116.,-1156.),
    Vector2(-712.,-52.),Vector2(-660.,780.),Vector2(-552.,-1172.),Vector2(520.,-756.),
    Vector2(-184.,-1568.),Vector2(656.,836.),Vector2(-1268.,-512.),Vector2(-600.,-828.),
    Vector2(-1164.,276.),Vector2(1192.,200.),Vector2(1256.,-104.),Vector2(520.,-1268.),
    Vector2(652.,100.),Vector2(-344.,-944.),Vector2(-212.,428.),Vector2(904.,272.),
    Vector2(748.,-592.),Vector2(-768.,348.),Vector2(-24.,564.),Vector2(120.,1132.),
    Vector2(1092.,-232.),Vector2(800.,-208.)]
# Height above each launch. Allow a banked 18 m turn over the surveyed
# upper crowns and leave room for the outstretched wing on the low side.
const PLUMES=[
    34,43,25,44,44,42,42,29,25,44,49,25,
    25,28,51,58,55,37,34,32,22,24,20,20,
    20,29,27,30,20,31,21,29,20,27,20,20,
    27,29,50,35,25,24,32,25,22,20,28,32,
    20]
const GLIDING_SLOPE=4
const BAY=Vector2(-294.,140.)
const PATH="res://art/highlands/"
const RIVERS={
    "rush":Vector2.ZERO,"longwater":Vector2.ZERO,"burn":Vector2.ZERO,
    "glen":Vector2(80.,-198.),"gorge":Vector2(-573.,-236.),
    "highland":Vector2(-302.,-485.),"divide":Vector2(-548.,-532.),
    "basalt":Vector2(798.,-115.),"fen":Vector2(-18.,654.),"scree":Vector2(154.,647.)}
const BURROWS={0:Vector2(-7.1,24.8),1:Vector2(54.,-136.),2:Vector2(32.,-32.),
    3:Vector2(-46.,82.),4:Vector2(116.,-140.)}
const FOREST=["redvault","mistwood","mossdrake"]
const TREE_NAMES=["sough","rimepine","windthorn","reedfan"]
const CLANS=["grazer","puffle","brist","cinder","mippit","nautil","glint","pipkin","vesper","zephyr"]
const NURSERY_FOOD={
    0:Vector2(3.239,-1.719),1:Vector2(.5,-6.6),2:Vector2(-3.4,-2.),
    3:Vector2(-11.8,-2.92),4:Vector2(-7.05,2.37),5:Vector2(-4.8,8.5),
    6:Vector2(-3.1,-3.64),7:Vector2(-7.3,8.8),8:Vector2(-20.7,-3.1),
    9:Vector2(17.,-11.5),10:Vector2(-13.51,-5.75)}
# These residents and edible clumps were within walking distance of a
# brood before the survey expanded. Retain metre-scale excursions from
# the nest, so a parent can still return with food or ward off a hunter.
const NEST_HUNTERS={
    "a49":[15,Vector2(-13.77,-7.95)],
    "a105":[23,Vector2(5.267,-3.041)]}
const NEST_PLANTS={
    "f565":[0,Vector2(-.19,-4.176)],
    "f560":[15,Vector2(-3.02,2.7)],
    "f44":[23,Vector2(-.552,-4.454)]}
const ENTRY_WILDLIFE={0:Vector2(-3.0,-5.3),1:Vector2(-9.2,6.8),2:Vector2(5.,-7.8),
    3:Vector2(11.3,-4.7),4:Vector2(13.3,7.7)}
const MIGRATING=[[18.,41.],[28.,85.],[15.,137.],[-26.,128.],[-36.,68.],[-28.,39.],[-14.,25.]]
const WIDTH=3201
const MICRO_DIM=1032
const CELLS=50
const TOTAL=WIDTH*WIDTH
const SCHOOL_COUNT=970

static func move_to(row:Dictionary,p:Vector2):
    row.x=p.x
    row.z=p.y

static func point(row:Dictionary)->Vector2:
    return Vector2(row.x,row.z)

static func home(i:int,row:Array)->Vector2:
    return BURROWS.get(i,Vector2(row[1],row[2])*MAGNIFICATION)

static func previous(p:Vector2)->Vector2:
    if p.length_squared()<100.:return p
    if p.distance_to(Vector2(-54.,26.))<22.:return p+BAY
    return p*MAGNIFICATION

static func load_table(key:String,size:int)->PackedByteArray:
    var bytes=FileAccess.get_file_as_bytes(PATH+key+".dat")
    var data=bytes.decompress(size,FileAccess.COMPRESSION_ZSTD)
    if data.size()!=size:push_error("Invalid field survey "+key)
    return data

static func terrain(wild):
    wild.tiles=load_table("relief",TOTAL*4).to_float32_array()
    var field=load_table("field",TOTAL*5)
    wild.colors=field.slice(0,TOTAL*4)
    wild.biomes=field.slice(TOTAL*4)
    var patches=load_table("micro",CELLS*CELLS+4*MICRO_DIM*MICRO_DIM)
    wild.micro_cells=patches.slice(0,CELLS*CELLS)
    wild.micro=patches.slice(CELLS*CELLS).to_float32_array()
    wild.horizon=FileAccess.get_file_as_bytes(PATH+"horizon.dat").to_vector2_array()

static func canopy(wild):
    var map=JSON.parse_string(FileAccess.get_file_as_string(PATH+"canopy.json"))
    var landmarks=JSON.parse_string(FileAccess.get_file_as_string(PATH+"locales.json")).trees
    var trees=[]
    var solids=[]
    var numbers=load_table("canopy",int(map.trees)*32+int(map.obstacles)*16).to_float32_array()
    var j=0
    for n in int(map.trees):
        var k=map.kinds[int(numbers[j])]
        var row={"kind":k,"x":numbers[j+1],"y":numbers[j+2],"z":numbers[j+3],
            "scale":numbers[j+4],"angle":numbers[j+5],"radius":numbers[j+6],"height":numbers[j+7]}
        if n<landmarks.size():
            row.name=landmarks[n].name
            row.giant=true
        if k=="starTree":row.name="The first crown"
        trees.append(row)
        j+=8
    for n in int(map.obstacles):
        solids.append({"x":numbers[j],"z":numbers[j+1],"r":numbers[j+2],"top":numbers[j+3]})
        j+=4
    wild.island.trees=trees
    wild.island.obstacles=solids

static func settle(wild,p:Vector2,r:float,bottom:float,token:int,maximum=24.)->Vector2:
    var chosen=p
    var best=-INF
    for i in 31:
        var d=0. if i==0 else (.786*i if maximum>20. else maximum*(i/30.))
        var test=p+Vector2.from_angle(i*2.399963+token*.793)*d
        var h=wild.soil(test)
        var safe=wild.resolve(test,r,h+.17)
        var grade=maxf(absf(h-wild.soil(test+Vector2(.57,.34))),absf(h-wild.soil(test+Vector2(-.43,.57))))
        var score=minf(h-bottom,0.)*13.-grade*1.771-safe.distance_to(test)-d*.017
        if score>best:
            best=score
            chosen=safe
            if h>bottom and grade<.41 and test.distance_squared_to(safe)<.001:break
    return chosen

static func populate(wild):
    var island=wild.island
    var book=wild.book
    for site in book.sites.values():move_to(site,point(site)*MAGNIFICATION)
    for r in book.regions.values():move_to(r,point(r)*MAGNIFICATION)
    book.springs.clear()
    for gate in book.course:move_to(gate,point(gate)+BAY)
    # Updrafts around the rising foothills and still, cresting waves above
    # broken cliffs. A player may cross the higher ranges by gliding.
    for p in LIFTS:
        book.springs.append({"x":p.x,"z":p.y})
    var dens=wild.RangeBook.FIRST_RANGES
    for n in island.actors.size():
        var a=island.actors[n]
        var site=point(a)
        var dest=site*MAGNIFICATION
        var best=9.
        for i in dens.size():
            var row=dens[i]
            if row[0]!=a.kind:continue
            var delta=site-Vector2(row[1],row[2])
            var d=delta.length()
            if d<best:
                dest=home(i,row)+delta
                best=d
        if n in ENTRY_WILDLIFE:dest=ENTRY_WILDLIFE[n]
        if a.id in NEST_HUNTERS:
            var post=NEST_HUNTERS[a.id]
            dest=home(post[0],dens[post[0]])+post[1]
            best=0.
        move_to(a,settle(wild,dest,.45*a.size,-1.77 if a.kind in ["nautil","glint"] else .12,n,5.61 if best<9. else 24.))
    # A resident mixed-age herd inhabits the wet meadows on the far bend.
    var near=[Vector2(-16.48,34.39),Vector2(-19.76,36.34),Vector2(-27.86,44.7),Vector2(-23.58,40.8),
        Vector2(-9.25,56.),Vector2(.18,43.4),Vector2(4.67,45.5),Vector2(-11.61,46.87)]
    var rng=RandomNumberGenerator.new()
    rng.seed=100263
    for i in near.size():
        var size=[.944,.619,1.136,1.011,.97,1.033,.641,1.045][i]
        island.actors.append({"kind":"grazer","id":"graze"+str(i),"x":near[i].x,"z":near[i].y,
            "size":size,"yaw":[1.128,-1.314,1.91,-2.106,.097,-.964,-2.785,2.711][i],
            "timer":rng.randf_range(2.7,8.12),"seed":rng.randf(),"graze":[.928,.621,.0,.923,.892,.0,.61,.794][i]})
    wild.RangeBook.Outer.inhabit(wild)
    for n in island.food.size():
        var food=island.food[n]
        var dest=NURSERY_FOOD.get(n,point(food)*MAGNIFICATION)
        if n not in NURSERY_FOOD and dest.distance_to(ENTRY)<38.:dest+=Vector2.RIGHT*44.
        if food.id in NEST_PLANTS:
            var patch=NEST_PLANTS[food.id]
            dest=home(patch[0],dens[patch[0]])+patch[1]
        var site=settle(wild,dest,.4,.23,n,.937 if n in NURSERY_FOOD or food.id in NEST_PLANTS else 21.)
        move_to(food,site)
    # Keep all 17 botanical keys, seed their detailed populations at
    # runtime near the camera. No need to retain the old placement arrays.
    for kind in island.herbs:island.herbs[kind]=[]

