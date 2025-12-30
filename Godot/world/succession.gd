extends RefCounted
# One texel per 4 m, centred on the metre samples at each end of the
# survey. Moisture, canopy shelter, exposure and stand maturity all
# travel together. Alpha is ecological data, never image transparency.
const SIZE=801
const ANCHOR=Vector2(1600,1792)
static var planting:Image
static var atlas:ImageTexture

static func prepare():
    if planting:return
    var data=Wild.Continent.load_table("succession",SIZE*SIZE*4)
    planting=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,data)

static func texture()->ImageTexture:
    if not atlas:
        prepare()
        planting.generate_mipmaps()
        atlas=ImageTexture.create_from_image(planting)
    return atlas

static func site(p:Vector2)->Color:
    if not planting:prepare()
    var q=(p+ANCHOR)*.25
    var x=clampi(floori(q.x),0,SIZE-2)
    var z=clampi(floori(q.y),0,SIZE-2)
    var v=clampf(q.x-x,.0,1.)
    var a=planting.get_pixel(x,z).lerp(planting.get_pixel(x+1,z),v)
    var b=planting.get_pixel(x,z+1).lerp(planting.get_pixel(x+1,z+1),v)
    return a.lerp(b,clampf(q.y-z,.0,1.))

# The same stems occur on both sides of a biome boundary. The dominant
# colony changes at the forest edge or where the drainage line turns.
# Keep a few other plants, pollinator landing sites and young trees.
static func lower_storey(p:Vector2,env:Color,biome:String,normal:String,dice:float)->String:
    var edge=.087*sin(p.x*.611+.443*p.y)+.042*cos(p.y*.39-.16*p.x)
    if dice<.25 or dice>.762:return normal
    if env.b+edge>.637:
        if biome=="basalt":return "ashbrush" if env.a<.61 else "coalblossom"
        if biome=="coast":return "saltwort" if env.a>.291 else "wrack"
        return "stonecrop" if env.a<.421 else "heath"
    if env.g+.617*edge>.568 and env.r>.301:
        if biome=="basalt":return "ashbrush" if env.a<.392 else "sorrel"
        if biome=="glade":
            if env.a>.791:return "mushrooms"
            return "fern" if env.a<.321 else "fieldfern"
        if biome=="fen" and env.r>.679:return "cascade" if env.a>.36 else "cradle"
        return "sorrel" if env.a<.39 else "fieldfern"
    if env.r+edge>.619:
        if biome=="coast":return "saltwort"
        if biome=="fen":return "sedge" if env.a>.286 else "curls"
        if biome in ["glade","meadow"]:return "fieldfern" if env.a>.584 else "sorrel"
    if env.r+edge<.283:
        if biome=="basalt":return "stonecrop" if env.a<.313 else "ashbrush"
        if biome in ["meadow","ridge","summit"]:return "oats" if env.a>.327 else "heath"
    return normal

