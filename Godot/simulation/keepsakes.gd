extends RefCounted
# The founder and the animal that earned each chapter. These are ordinary
# genomes, never receipts for parts, advancement flags or live rig references.
const Design=preload("res://simulation/designs.gd")
const Studies=preload("res://simulation/studies.gd")
const FOUNDER=-1
var entries:Dictionary={}
var family=""

func mark(w,chapter:int):
    if chapter<FOUNDER or chapter>=6 or entries.has(chapter):return
    entries[chapter]={"day":w.days,"name":w.player.name,"model":w.player.model.duplicate(true),"region":w.region,"photo":""}
    w.emit("keepsake",{"chapter":chapter})

func pack()->Dictionary:
    var shots={}
    for n in entries:shots[str(n)]=entries[n]
    if family:shots.family=family
    return shots

static func photograph(data)->String:
    if not data is String or Studies.read_thumb(data).is_empty():return ""
    return data

func read(saved,stage:int):
    family=""
    entries.clear()
    if not saved is Dictionary:return
    for n in range(FOUNDER,mini(stage,6)):
        var item=saved.get(str(n))
        if not item is Dictionary or not item.get("model") is Dictionary:continue
        var g=Design.clean(item.model)
        if not g:continue
        var location=item.get("region")
        entries[n]={"model":g,"day":int(Design.number(item.get("day"),1,99999,1)),
            "region":location if location is String and location in Wild.regions else "meadow",
            "name":Design.label(item.get("name")),"photo":photograph(item.get("photo"))}
    if stage==6:family=photograph(saved.get("family"))

static func print_texture(data:String)->Texture2D:
    if not data:return null
    var raw=Studies.read_thumb(data)
    if raw.is_empty():return null
    var img=Image.new()
    if img.load_webp_from_buffer(raw)!=OK:return null
    return ImageTexture.create_from_image(img)

static func location(item:Dictionary)->String:
    return "Day %d   ·   %s"%[item.day,Wild.book.regions[item.region].name]

func frames()->Array:
    var result=[]
    for n in range(FOUNDER,6):
        if n not in entries:continue
        var item=entries[n]
        var stage="First design" if n==FOUNDER else "Level %d   ·   %s"%[n+1,Wild.book.levelNames[n]]
        result.append({"chapter":n,"model":item.model.duplicate(true),"name":stage,
            "subject":item.name,"tip":location(item),"icon":"egg" if n==FOUNDER else "dna","source":"","regions":{},"photo":item.photo})
    return result

