extends RefCounted
# Each channel has its own small distance field. The paper maps can use
# different projections and span any part of the world without a full-size
# texture or introducing a second version of the river path.
const Streams=preload("res://simulation/streams.gd")
const Paint=preload("res://shaders/river_chart.gdshader")
const DENSITY=4.
const BORDER=1.43
const ATLAS="res://art/highlands/reach_ink.dat"
const SPOUTS="res://art/spindrift/ink.dat"
static var plates={}

static func open_plates():
    if not plates.is_empty():return
    for path in [ATLAS,SPOUTS]:read_plates(path)

static func read_plates(path:String):
    if not FileAccess.file_exists(path):return
    var file=FileAccess.open(path,FileAccess.READ)
    if not file or file.get_buffer(4).get_string_from_ascii()!="INK1":return
    var n=file.get_32()
    if n>2048:return
    for i in n:
        var key=file.get_pascal_string()
        var width=file.get_32()
        var height=file.get_32()
        var count=file.get_32()
        var size=Vector2(file.get_float(),file.get_float())
        if width<2 or width>1024 or height<2 or height>1024:return
        var bytes=file.get_buffer(width*height*2)
        if bytes.size()!=width*height*2:return
        plates[key]={"count":count,"size":size,"width":width,"height":height,"ink":bytes}
    file.close()

static func tile(run:Dictionary)->ImageTexture:
    if run.has("print"):return run.print
    var bounds=run.bounds
    var plate=plates.get(run.id)
    if plate and plate.count==run.path.size() and plate.size.distance_to(bounds.size)<.104:
        var cached=Image.create_from_data(plate.width,plate.height,false,Image.FORMAT_RG8,plate.ink)
        run.print=ImageTexture.create_from_image(cached)
        return run.print
    var width=ceili(bounds.size.x*DENSITY)
    var height=ceili(bounds.size.y*DENSITY)
    var ink=PackedByteArray()
    ink.resize(2*width*height)
    var span=bounds.size/Vector2(width,height)
    var mouth=run.path[-1]
    var direction=(mouth-run.path[-3]).normalized()
    var estuary=run.radii[-1]
    for j in run.path.size():
        var origin=run.path[j]
        var radius=run.radii[j]
        var extent=Vector2.ONE*(radius+BORDER)
        var a=Vector2i(((origin-extent-bounds.position)/span).floor()).maxi(0)
        var b=Vector2i(((origin+extent-bounds.position)/span).ceil())
        for y in range(a.y,mini(height,b.y)):
            var id=(width*y+a.x)*2
            for x in range(a.x,mini(width,b.x)):
                var pt=bounds.position+span*(Vector2(x,y)+Vector2(.5,.5))
                var relief=clampi(roundi((BORDER+radius-pt.distance_to(origin))*42.),0,255)
                if relief>ink[id]:
                    ink[id]=relief
                    var last=(pt-mouth).dot(direction)/maxf(.4,estuary)
                    ink[id+1]=roundi(smoothstep(-.46,.96,last)*255.)
                id+=2
    var image=Image.create_from_data(width,height,false,Image.FORMAT_RG8,ink)
    run.print=ImageTexture.create_from_image(image)
    return run.print

static func setup(chart:TextureRect):
    Streams.setup()
    open_plates()
    chart.clip_contents=true
    for run in Streams.waterways:
        var layer=TextureRect.new()
        layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
        layer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
        layer.texture=tile(run)
        layer.name=run.title
        layer.material=ShaderMaterial.new()
        layer.material.shader=Paint
        layer.material.set_shader_parameter("extent",run.bounds.size)
        layer.material.set_shader_parameter("cataract",run.zone=="cataract")
        chart.add_child(layer)

static func place(chart:TextureRect,focus:Vector2,meters:float):
    var viewport=Rect2(Vector2.ZERO,chart.size)
    for i in Streams.waterways.size():
        var bounds=Streams.waterways[i].bounds
        var layer=chart.get_child(i)
        layer.position=chart.size*.5+(bounds.position-focus)/meters
        layer.size=bounds.size/meters
        layer.visible=meters<3.71 and viewport.intersects(Rect2(layer.position,layer.size))

# Paint compact RGBA versions only for channels visited by the player.
# HUD draws them with its existing circular projection and blend order.
# A clear border clamps to transparent black outside each source image.
static func wash(run:Dictionary)->Texture2D:
    if run.has("wash"):return run.wash
    var plate=plates.get(run.id)
    var image:Image
    if not plate or plate.count!=run.path.size() or plate.size.distance_to(run.bounds.size)>.104:
        image=tile(run).get_image()
    var ink:PackedByteArray=image.get_data() if image else plate.ink
    var width:int=image.get_width() if image else plate.width
    var height:int=image.get_height() if image else plate.height
    var rgba=PackedByteArray()
    rgba.resize(width*height*4)
    var palette=PackedByteArray()
    palette.resize(256*4)
    for i in range(46,256):
        # Signed channel depth in units of 1/42 m.
        var depth=i-60
        var color:Color
        if depth < -5:color=Color("162f35").lerp(Color("f0d8a8"),smoothstep(-12.,-5.,depth))
        else:color=Color("f0d8a8").lerp(Color("37999f"),smoothstep(-5.,6.,depth)).lerp(Color("165062"),smoothstep(3.,52.,depth))
        palette.encode_u32(i*4,0xff000000+(color.b8<<16)+(color.g8<<8)+color.r8)
        palette[i*4+3]=roundi(247.*smoothstep(-15.,-8.,depth))
    for y in range(1,height-1):
        for x in range(1,width-1):
            var i=(y*width+x)*2
            if ink[i]<46:continue
            rgba.encode_u32(i*2,palette.decode_u32(ink[i]*4))
            if ink[i+1]:rgba[i*2+3]=roundi(rgba[i*2+3]*(1.-ink[i+1]/255.))
    run.wash=ImageTexture.create_from_image(Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,rgba))
    return run.wash

static func radar(book,center:Vector2,pixels:float,me:Vector2,radius:float,turn:float):
    if not Streams.waterways:Streams.setup()
    if not plates:open_plates()
    for run in Streams.waterways:
        var bounds:Rect2=run.bounds
        if not bounds.grow(radius).has_point(me):continue
        var uv=(me-bounds.position)/bounds.size
        book.disc(wash(run),center,pixels,uv,Vector2.ONE*radius/bounds.size,turn)

