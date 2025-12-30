extends RefCounted
# These fixed records follow the older island records. Save files use
# their names for cooldowns, and several migration routes end at a fruit.
# Terrain changes should only move the individual sites that need it.
const Channels=preload("res://simulation/streams.gd")
const COMPASS=[Vector2(1,0),Vector2(0,1),Vector2(-1,0),Vector2(0,-1)]

static func plant_orchard(wild):
    var rows=JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog/orchard.json"))
    wild.island.food.append_array(rows)

static func open_ground(wild,p:Vector2)->bool:
    if p.distance_squared_to(wild.Continent.CENTER)>1514.*1514.:return false
    var h=wild.soil(p)
    if h<.173 or Channels.margin(p)<.87:return false
    # Leave a clear approach to the fruit. A tree root or wet rock
    # below the stem will intercept the player's pickup radius.
    if wild.resolve(p,1.127,h+.027).distance_squared_to(p)>.0001:return false
    for d in COMPASS:
        var t=p+d*1.26
        var y=wild.soil(t)
        if y<.067 or absf(y-h)>.594:return false
    return true

