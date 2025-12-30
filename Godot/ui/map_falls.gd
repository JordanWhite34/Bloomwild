extends RefCounted

const Streams=preload("res://simulation/streams.gd")
const GLASS=Color("102628")
const PALE=Color("e2f0e4")
const TINT=Color("9fd8d1")

# The detailed courses are printed through river_chart.gd. Pin the actual
# overlook to one dry vantage outside each plume, never to a cliff edge.
const DESCRIPTIONS={
    "dunveil":"From this shingle bank, watch six terraces spill 74 metres into the firth.",
    "lorn":"Two white curtains descend 44 metres through a cleft above the reeds."}

static func overlook(site:Dictionary)->Dictionary:
    var p:Vector2=site.lookout
    return {"title":site.title,"description":DESCRIPTIONS.get(site.id,""),"pos":p,"icon":"pin","type":"Waterfall overlook","color":TINT}

static func symbol(book,at:Vector2,hovered:bool):
    var tone=book.AU if hovered else TINT
    book.circle(at+Vector2(.5,1.5),12.,Color("07111682"))
    book.circle(at,11.3,GLASS)
    book.arc(at,10.8,tone,1.,1.26)
    if hovered:book.arc(at,13.1,PALE,1.,1.11)
    for i in 3:
        var x=-2.51+2.51*i
        var jet=PackedVector2Array([at+Vector2(x-2.148,-4.74),at+Vector2(x,-4.14),
            at+Vector2(x+.52,-2.77),at+Vector2(x+.52,1.71 if i==1 else 2.8)])
        book.draw_polyline(jet,PALE,1.41,true)
    var wake=PackedVector2Array()
    for i in 13:wake.append(at+Vector2(i-6.,4.36+.57*sin(1.314*i)))
    book.draw_polyline(wake,tone,1.33,true)

static func paint(book):
    var px:float=book.meters/book.unit
    if px>.819:return
    if not Streams.runs:Streams.setup()
    var frame:Rect2=book.map_box
    var world=Rect2(book.world_coord(frame.position),frame.size*book.meters)
    for site in Streams.falls:
        if not world.intersects(site.bounds.grow(15.)):continue
        var at:Vector2=book.map_coord(site.lookout)
        if not frame.grow(-14.).has_point(at):continue
        if at.y>book.dims.y-86. and (at.x<frame.position.x+523. or at.x>book.dims.x-188.):continue
        if at.distance_to(Vector2(book.dims.x-80.,165.))<59.:continue
        var key="poi:waterfall:"+site.id
        var dz=Wild.soil(site.path[0])-Wild.soil(site.path[-1])
        var tip=site.title+"   ·   "+book.metric(book.w.player.pos.distance_to(site.lookout))
        tip+="   ·   %.0f m drop"%dz
        var hover=book.hit(key,Rect2(at-Vector2.ONE*14.,Vector2(28.,28.)),tip,overlook(site))
        symbol(book,at,hover)
