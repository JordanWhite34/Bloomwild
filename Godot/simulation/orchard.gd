extends RefCounted

# The first entries in foods are the island's permanent plants and
# fossils. Loose meat, rare finds and new settlement gardens are appended
# afterwards and may vanish on any frame. Only index the permanent part.
const WIDTH=32.
const MAX_CACHED=16
var permanent=0
var cells:Dictionary[Vector2i,Array]={}
var by_id={}
var patches:Dictionary[Rect2i,Array]={}
var waiting={}
var species={}
var compass={}

func plant(items:Array):
    cells.clear()
    by_id.clear()
    waiting.clear()
    patches.clear()
    species.clear()
    compass.clear()
    permanent=items.size()
    for i in permanent:
        var item:Dictionary=items[i]
        by_id[item.id]=item
        if item.type not in species:species[item.type]=[]
        species[item.type].append(item)
        var cell=Vector2i((item.pos/WIDTH).floor())
        if cell not in cells:cells[cell]=[]
        cells[cell].append(i)
        if item.timer>0.:regrow(item)

# A quest pointer can search the entire island every frame. For this cell
# find a live plant nearest its centre. A runner inside the cell can be at
# most half a cell diagonal closer to one food and farther from another.
# Any plant beyond the winner plus one diagonal therefore cannot win.
# Retain unripe plants inside that bound and rebuild when the winner is
# picked. This also preserves exact ties along the edges of adjacent cells.
func bearing(center:Vector2,kind:String)->Array:
    var cell=Vector2i((center/WIDTH).floor())
    if kind not in species:return []
    if kind in compass:
        var cache=compass[kind]
        if cache.cell==cell and cache.witness.timer<=.0:return cache.plants
    var point=(Vector2(cell)+Vector2(.5,.5))*WIDTH
    var best=INF
    var witness={}
    for a:Dictionary in species[kind]:
        var d=point.distance_squared_to(a.pos)
        if d<best and a.timer<=.0:
            witness=a
            best=d
    if witness.is_empty():return species[kind]
    var edge=sqrt(best)+WIDTH*1.415
    var plants=[]
    for a:Dictionary in species[kind]:
        if point.distance_squared_to(a.pos)<=edge*edge:plants.append(a)
    compass[kind]={"cell":cell,"witness":witness,"plants":plants}
    return plants

# Conservative candidate list. The caller applies its own visibility,
# radius and cooldown tests. Keep the original array order to resolve ties
# and preserve the same priority for labels when several plants overlap.
func nearby(items:Array,center:Vector2,radius:float)->Array:
    if radius>96.:return items
    var reach=Vector2.ONE*radius
    var start=Vector2i(((center-reach)/WIDTH).floor())
    var end=Vector2i(((center+reach)/WIDTH).floor())+Vector2i.ONE
    var rect=Rect2i(start,end-start)
    if rect not in patches:
        var indices=[]
        for x in range(start.x,end.x):
            for y in range(start.y,end.y):
                var k=Vector2i(x,y)
                if k in cells:indices.append_array(cells[k])
        indices.sort()
        var patch=[]
        for i in indices:patch.append(items[i])
        if patches.size()>=MAX_CACHED:patches.clear()
        patches[rect]=patch
    return with_drops(items,patches[rect])

func with_drops(items:Array,found:Array)->Array:
    if permanent==items.size():return found
    var combined=found.duplicate()
    for i in range(permanent,items.size()):combined.append(items[i])
    return combined

func named(items:Array,id:String)->Dictionary:
    if id in by_id:return by_id[id]
    for i in range(permanent,items.size()):
        if items[i].id==id:return items[i]
    return {}

# A companion delivers a duplicate of the picked fruit which keeps its
# parent's id. Always follow the timer on the rooted plant after delivery.
func regrow(item:Dictionary):
    if item.timer>0. and is_finite(item.timer) and item.id in by_id:
        waiting[item.id]=by_id[item.id]

func step(items:Array,dt:float):
    if waiting:
        for id in waiting.keys():
            var item=waiting[id]
            if is_finite(item.timer):item.timer=maxf(.0,item.timer-dt)
            if item.timer<=.0 or not is_finite(item.timer):waiting.erase(id)
    for i in range(items.size()-1,permanent-1,-1):
        var item:Dictionary=items[i]
        if item.temporary:
            item.life-=dt
            if item.timer>0. or item.life<=0.:items.remove_at(i)
        if item.timer>0. and is_finite(item.timer):item.timer=maxf(.0,item.timer-dt)

