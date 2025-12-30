extends RefCounted

# Break the projected route only at the edge of deep water. Sampling the
# same surface as the player leaves shallow, wadeable streams on foot.
# Run once per choice. Panning and zooming reuse the world coordinates.
const GOLD=Color("ffde90")
const BLUE=Color("96eff5")
var points=PackedVector2Array()
var swimming=PackedByteArray()
var foot=.0
var sea=.0

func build(route:PackedVector2Array):
    points.clear()
    swimming.clear()
    foot=.0
    sea=.0
    if route.size()<2:return
    points.append(route[0])
    var water=Wild.soil(route[0])<-.249
    for i in range(1,route.size()):
        var a=route[i-1]
        var b=route[i]
        var d=a.distance_to(b)
        if d<.0001:continue
        var n=ceili(d/.88)
        var dir=(b-a)/n
        var before=a
        for j in range(1,n+1):
            var at=a+dir*j
            var wet=Wild.soil(at)<-.249
            if wet==water:continue
            var left=at-dir
            var right=at
            for k in 5:
                var mid=(left+right)*.5
                if (Wild.soil(mid)<-.249)==water:left=mid
                else:right=mid
            var cross=(left+right)*.5
            section(cross,water,before.distance_to(cross))
            before=cross
            water=wet
        section(b,water,before.distance_to(b))

func section(point:Vector2,wet:bool,length:float):
    points.append(point)
    swimming.append(int(wet))
    if wet:sea+=length
    else:foot+=length

func legend(book,x:float,y:float,span:float)->bool:
    if sea<3. or span<102.:return false
    var on_land=book.metric(foot)
    var in_water=book.metric(sea)
    var land_px=book.width(on_land,15)+54.
    var swim_px=book.width(in_water,15)+54.
    var paired=foot>3. and span>=land_px+swim_px-2.
    var width=swim_px+(land_px if paired else .0)
    if width>span:return false
    book.slab(x,y,width,40.,Color("132020ed"),Color("c9dfde40"),17)
    if paired:
        book.glyph("paw",x+21.,y+20.,17.,GOLD)
        book.align_text(on_land,x+38.,y+10.,15,GOLD)
        x+=land_px
        book.draw_line(Vector2(x,y+11.),Vector2(x,y+29.),Color("ddebe938"),1.,true)
    book.glyph("waves",x+21.,y+20.,17.,BLUE)
    book.align_text(in_water,x+38.,y+10.,15,BLUE)
    return true

