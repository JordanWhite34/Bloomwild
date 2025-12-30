extends RefCounted

const Parts=preload("res://simulation/parts.gd")
const Markings=preload("res://simulation/markings.gd")
const Gait=preload("res://actors/stride.gd")
const Calls=preload("res://sound/call.gd")
const Integument=preload("res://simulation/integument.gd")
const Caudal=preload("res://simulation/caudal.gd")
const PATH="designs.json"
const MAX_DETAILS=32
const Grafts=preload("res://simulation/grafts.gd")
const LIMIT_MARKS=144
const LIMIT_COORDS=14400
const MAX_DESIGNS=32
# A design can carry seven sculpted sheets, paint samples and a portrait.
const LIBRARY_BYTES=32*1024*1024
const TONES=["coat","belly","accent"]
const EYE_TONES=["coat","belly","accent","iris"]
const EYE_PARTS=["eyes","stalk"]
const Spine=preload("res://simulation/spine.gd")
const Shape=preload("res://simulation/part_shape.gd")
const CONTROLS={
    "size":["Size",.151,2.181],"width":["Width",.334,2.52],"stretch":["Length",.329,2.52],
    "tilt":["Tilt",-1.414,1.414],"twist":["Rotation",-PI,PI],"offset":["Inset",-.123,.117],
    "roll":["Side tilt",-1.731,1.731],"u":["Position",.001,.999],"angle":["Around body",-PI,PI],
    "depth":["Depth",.377,2.34],"bend":["Joint bend",.106,1.83],"stride":["Stride",.29,1.627],
    "splay":["Leg splay",-.363,.841],"phase":["Step timing",-PI,PI]
}

static func number(x,a,b,d):
    if (x is float or x is int) and is_finite(x):return clampf(float(x),a,b)
    return float(d)

static func label(s)->String:
    if not s is String:return "Veyr"
    var result=s.validate_filename().replace("[","").replace("]","").replace("\n"," ").strip_edges().left(18)
    return result if result.length()>0 else "Veyr"

static func pigment(value,fallback):
    if value is String and value.length()==7 and value.begins_with("#") and Color.html_is_valid(value):return value
    return fallback

# Older eyes always inherited the iris, even when their generic tone was
# set. Keep that link unless the player explicitly chooses a different dye.
static func tone_of(item:Dictionary)->String:
    return item.get("eyeTone","iris") if item.type in EYE_PARTS else item.tone

static func part_color(model:Dictionary,item:Dictionary)->String:
    if item.get("tint",""):return item.tint
    var tone=tone_of(item)
    return model.iris if tone=="iris" else model.form[tone]

static func clean(input)->Dictionary:
    if not input is Dictionary or not input.get("form") is Dictionary:return {}
    var b=Wild.book.base.duplicate(true)
    b.erase("relief")
    b.erase("markings")
    for key in ["colossus","ridgeBill","bracers"]:b.erase(key)
    var p=input.form
    if input.has("markings"):Markings.store(b,input.markings)
    if input.has("motion"):Gait.store(b,input["motion"])
    if input.has("call"):Calls.store(b,Calls.clean(input["call"]))
    var technique=input.get("technique","")
    if technique is String and technique in preload("res://simulation/moves.gd").INDEX:b.technique=technique
    var source=input.get("foundation","")
    if source is String and source.length()<=26 and source.is_valid_identifier():b.foundation=source
    for key in ["coat","belly","accent"]:b.form[key]=pigment(p.get(key),b.form[key])
    b.iris=pigment(input.get("iris"),b.iris)
    for key in Wild.book.slots:
        if p.get(key) in Wild.book.partNames[key]:b.form[key]=p[key]
    var enums={"flightSurface":Wild.Wings.Patagium.SURFACES.keys(),"wingProfile":Wild.Wings.PROFILES.keys(),"wingTips":Wild.Wings.TIPS.keys(),
        "caudal":Caudal.TYPES.keys(),"gait":Parts.Joints.GAITS.keys(),"cranium":Wild.Faces.FORMS.keys(),"vision":Wild.Faces.VISION.keys(),"pupil":Wild.book.pupils,"nose":Wild.book.noses,"earType":Wild.book.earTypes,"coatType":Wild.book.coats,"posture":Wild.book.postureNames.keys()}
    for key in enums:
        if input.get(key) in enums[key]:b[key]=input[key]
    Integument.recover(b,input)
    if b.caudal=="none":b.form.tail="leaf"
    if p.get("motif") in Wild.book.patterns:b.form.motif=p.motif
    for key in Wild.book.limits:
        var bounds=Wild.book.limits[key]
        var dest=b.form if b.form.has(key) else b
        var origin=p if b.form.has(key) else input
        dest[key]=number(origin.get(key),bounds[1],bounds[2],dest[key])
    b.joints=Parts.Joints.clean(input.get("joints"))
    if input.get("colossus")==true and b.form.feet=="six":b.colossus=true
    if input.get("ridgeBill")==true and b.form.mouth=="nut":b.ridgeBill=true
    if input.get("bracers")==true and b.form.back=="plates":b.bracers=true
    if input.get("spine") is Array:
        b.spine=Spine.clean(input.spine)
    if input.get("decorations") is Array:
        for raw in input.decorations.slice(0,MAX_DETAILS):
            if not raw is Dictionary or not raw.get("type") in Wild.book.features:continue
            var d=ornament(raw.type,raw.get("mirrored") is bool and raw.mirrored,b.decorations.size())
            if raw.get("tone") in TONES:d.tone=raw.tone
            if raw.type in EYE_PARTS and raw.get("eyeTone") in EYE_TONES:d.eyeTone=raw.eyeTone
            if raw.get("zone") in Parts.anatomy_zones(b):d.zone=raw.zone
            if raw.get("plant") is bool:d.plant=raw.plant
            if raw.get("tint") is String:d.tint=pigment(raw.tint,"")
            if raw.get("flip") is bool:d.flip=raw.flip
            for k in CONTROLS:d[k]=number(raw.get(k),CONTROLS[k][1],CONTROLS[k][2],d[k])
            if raw.type=="membrane":
                if raw.get("membraneType") in Wild.Wings.Patagium.GRAFTS:d.membraneType=raw.membraneType
                for k in Wild.Wings.Patagium.CONTROLS:
                    var spec=Wild.Wings.Patagium.CONTROLS[k]
                    d[k]=number(raw.get(k),spec[1],spec[2],spec[3])
            if raw.type in Shape.SPANS:
                for k in Shape.LIMITS:
                    var spec=Shape.LIMITS[k]
                    d[k]=number(raw.get(k),spec[1],spec[2],spec[3])
            if raw.type in Parts.MOVING_LIMBS and raw.get("limb") is Dictionary:
                d.limb=Parts.Joints.fitted(raw.limb)
            var site=Grafts.clean(raw.get("site"),b.decorations.size())
            if site:d.site=site
            b.decorations.append(d)
        Parts.Joints.repair(b)
    var relief=preload("res://simulation/sculpt_field.gd").clean(input.get("relief"))
    if relief:b.relief=relief
    var room=LIMIT_COORDS
    if input.get("marks") is Array:
        for item in input.marks.slice(0,LIMIT_MARKS):
            if not item is Dictionary or not item.get("points") is Array:continue
            if not item.get("brush") in ["scar","solid","soft","erase"]:continue
            if room<=0:break
            var coords=item.points.slice(0,mini(room,item.points.size())&~1)
            for j in coords.size():coords[j]=number(coords[j],0,1,.5)
            if coords.is_empty():continue
            room-=coords.size()
            b.marks.append({"points":coords,"ink":pigment(item.get("ink"),"#aa7256"),"brush":item.brush,
                "mirrored":bool(item.get("mirrored",false)),"size":number(item.get("size"),.013,.291,.07),
                "strength":number(item.get("strength"),.05,1,1),"surface":int(number(item.get("surface"),0,6,0))})
    return b

static func ornament(type:String,mirror:bool,idx:int)->Dictionary:
    var face=type in ["horns","branch","ram","eyes","feelers","gills","lure","maw","beaklet","earfin","fang","stalk","proboscis"]
    var size=.551 if type in ["eyes","gills","ram"] else .822 if type in ["branch","horns"] else 1.
    var result={"type":type,"zone":"head" if face else "body","u":.221 if face else .721-.119*(idx%5),
        "angle":.811 if face else .533 if mirror else 0.,"tilt":0.,"twist":0.,"offset":0.,"width":1.,
        "stretch":1.,"mirrored":mirror,"size":size,"tone":"accent","tint":"","roll":0.,"depth":1.,
        "bend":1.,"stride":1.,"phase":0.,"splay":.146,"plant":type=="strider","flip":false}
    if type in Shape.SPANS:Shape.preset(result,"")
    if type in Parts.MOVING_LIMBS:result.limb=Parts.Joints.fitted()
    if type in Wild.Faces.DIETS:result.merge({"zone":"head","u":.318,"angle":1.679,"size":.714,"tilt":.802},true)
    match type:
        "flippers":result.merge({"angle":1.768,"u":.532,"size":1.264,"tilt":-.466,"twist":-.847},true)
        "gills":result.merge({"zone":"neck","u":.571,"angle":1.426,"tilt":-.297,"size":.931},true)
        "lure":result.merge({"zone":"head","u":.401,"angle":.393 if mirror else .0,"tilt":.337,"size":.873},true)
        "strider":result.merge({"angle":1.977,"u":.489,"size":.813,"phase":PI*.5},true)
        "pincer":result.merge({"angle":1.493,"u":.817,"size":.686,"tilt":.313,"roll":.688},true)
        "maw","beaklet","proboscis":result.merge({"u":.497,"angle":1.535,"size":.581,"tilt":.774},true)
        "earfin","stalk":result.merge({"u":.161,"angle":.763,"size":.741,"tilt":-.37},true)
        "membrane":
            result.merge({"u":.772,"angle":1.29,"size":1.11,"membraneType":"plain"},true)
            for k in Wild.Wings.Patagium.CONTROLS:result[k]=Wild.Wings.Patagium.CONTROLS[k][3]
        "fang":result.merge({"u":.693,"angle":2.251,"size":.618,"roll":.684},true)
        "talon","web":result.merge({"zone":"foot0","u":.797,"angle":.341,"size":.579,"tilt":1.014},true)
    return result

static func read_json(path:String,cap=13500000):
    if not FileAccess.file_exists(path):return null
    var fd=FileAccess.open(path,FileAccess.READ)
    if not fd or fd.get_length()>cap:return null
    var json=JSON.new()
    if json.parse(fd.get_as_text())!=OK:return null
    return json.data

static func write_json(path:String,data:Variant,cap=0)->bool:
    var payload=JSON.stringify(data,"",false).to_utf8_buffer()
    if cap and payload.size()>cap:return false
    return write_bytes(path,payload)

static func write_bytes(path:String,payload:PackedByteArray)->bool:
    var temp=path+".writing"
    var fd=FileAccess.open(temp,FileAccess.WRITE)
    if not fd:return false
    var written=fd.store_buffer(payload)
    fd.flush()
    var ok=written and fd.get_position()==payload.size() and fd.get_error()==OK
    fd.close()
    var source=ProjectSettings.globalize_path(temp)
    if ok and DirAccess.rename_absolute(source,ProjectSettings.globalize_path(path))==OK:return true
    DirAccess.remove_absolute(source)
    return false

static func read_designs()->Array:
    var data=read_json(Wild.save_dir+PATH,LIBRARY_BYTES)
    var list=[]
    if data is Array:
        for p in data.slice(0,MAX_DESIGNS):
            if not p is Dictionary:continue
            var model=clean(p.get("model"))
            if model.is_empty():continue
            var thumb=p.get("preview","")
            if not thumb is String or not thumb.begins_with("RIFF_") or thumb.length()>145000:thumb=""
            list.append({"name":label(p.get("name")),"model":model,"preview":thumb})
    return list

static func write_designs(list:Array)->bool:
    return write_json(Wild.save_dir+PATH,list,LIBRARY_BYTES)

# A portable mesh can carry the original editable recipe. Read only
# its bounded JSON chunk. No external URI, geometry or code is loaded.
static func embedded_design(path:String)->Dictionary:
    var fd=FileAccess.open(path,FileAccess.READ)
    if not fd or fd.get_length()<32:return {}
    if fd.get_32()!=0x46546C67 or fd.get_32()!=2:return {}
    if fd.get_32()!=fd.get_length():return {}
    var size=fd.get_32()
    if size<16 or size%4 or size>8000000 or size+28>fd.get_length() or fd.get_32()!=0x4E4F534A:return {}
    var data=fd.get_buffer(size)
    var bytes=fd.get_32()
    if bytes%4 or bytes<4 or bytes+size+28!=fd.get_length() or fd.get_32()!=0x004E4942:return {}
    var j=JSON.new()
    if j.parse(data.get_string_from_utf8())!=OK or not j.data is Dictionary:return {}
    var entry=j.data.get("extras",{})
    if not entry is Dictionary:return {}
    var record=entry.get("Bloomwild",{})
    if not record is Dictionary or record.get("version")!=1:return {}
    return {"model":record.get("model"),"name":record.get("name")}

static func design_from(path:String)->Dictionary:
    var data=embedded_design(path) if path.get_extension().to_lower()=="glb" else read_json(path)
    if not data is Dictionary:return {}
    if data.has("player") and data.player is Dictionary:data=data.player
    var model=clean(data.get("model"))
    if model.is_empty():return {}
    return {"model":model,"name":label(data.get("name"))}

static func mutate(m:Dictionary,token:int):
    preload("res://simulation/breeding.gd").new_shape(m,token)
    var prepared=clean(m)
    m.clear()
    m.merge(prepared)
