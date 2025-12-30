extends RefCounted

# A stock lives only in this lineage. The journal, type gallery, food
# carrying sockets and world population all use its current blueprint.
# No anatomy from one save may leak into another.
const Design=preload("res://simulation/designs.gd")
const Colossus=preload("res://actors/colossus.gd")
const Epic=preload("res://simulation/epic.gd")

static func entry(id:String)->Dictionary:
    if id==Epic.ID:
        return {"look":Colossus.genome(),"name":Epic.TITLE,"habitat":"meadow","color":"#bd8c57",
            "health":462,"role":"epic","temper":"territorial","power":39,"notes":3,
            "description":"A six-legged grazer with a double shoulder girdle. It crosses Longwater when it hears a shell break. Jump the wave or sidestep its stone spit. Answer the low call when it rests."}
    return Wild.book.bestiary[id]

static func recorded(w,id:String)->bool:
    return w.epic.known if id==Epic.ID else id in w.fauna and w.known(id)

var introduced={}
func profile(id:String)->Dictionary:
    if id in introduced:return introduced[id]
    return entry(id)

var drawings={}
var thumbs={}
var versions={}
var census={}
var snapshots={}
var face_images={}
var faces={}
var relatives={}
var families={}
const Lineage=preload("res://simulation/lineage.gd")
const Lift=preload("res://simulation/flight.gd")
const Breeding=preload("res://simulation/breeding.gd")

# Fit the same, repeatable family to the editor, wildlife, its footfalls,
# food carrying and close-up cameras, with a single per-lineage cache.
static func cohort(seed_value:float)->int:
    return Lineage.choose({},Lineage.sample(seed_value))

func build_for(id:String,seed_value:float)->int:
    return Lineage.choose(families.get(id,{}),Lineage.sample(seed_value))

func customized(id:String,build:int)->bool:
    return id in drawings or (build!=0 and id in families and families[id].has(str(build)))

func member(id:String,build:int)->Dictionary:
    var parent=appearance(id)
    if not build:return parent
    if not relatives.has(id):relatives[id]={}
    if not relatives[id].has(build):relatives[id][build]=Lineage.member(parent,families.get(id,{}),build)
    return relatives[id][build]

func refit(specimen:Dictionary):
    var model=animal(specimen)
    specimen.gait=preload("res://actors/physique.gd").stride_for(model)
    specimen.aero=Lift.wild_fit(model,specimen.size)
    specimen.winged=model.form.back=="wings" or "membrane" in Wild.Parts.types(model)

func common(id:String)->int:
    return Lineage.representative(families.get(id,{}),census.get(id,[]))

func animal(a:Dictionary)->Dictionary:
    return member(a.kind,a.get("build",0))

func appearance(id:String)->Dictionary:
    if id in drawings:return drawings[id]
    return profile(id).look

func photo(id:String,close:bool,fallback:String)->Texture2D:
    var cache=faces if close else thumbs
    var data=face_images if close else snapshots
    if id in cache:return cache[id]
    if id in data:
        var s=data[id]
        var raw=Marshalls.base64_to_raw(s.substr(5))
        var image=Image.new()
        # Only decode a bounded preview. All meshes come from saved
        # anatomy, never from the camera thumbnail.
        if raw.size()>16 and raw.slice(8,12).get_string_from_ascii()=="WEBP" and image.load_webp_from_buffer(raw)==OK and image.get_width()<=768 and image.get_height()<=768:
            cache[id]=ImageTexture.create_from_image(image)
            return cache[id]
        data.erase(id)
    if close and id in snapshots:return plate(id)
    return Wild.plate(fallback)

func plate(id:String,fallback:String="")->Texture2D:
    if id in introduced and id not in snapshots:return Wild.plate("plan0")
    return photo(id,false,"fauna-"+id if fallback=="" else fallback)

func face(id:String)->Texture2D:
    if id in introduced and id not in face_images:return plate(id)
    return photo(id,true,"face-"+id)

func turn(id:String)->int:
    return versions.get(id,0)

func assign(w,id:String,design:Dictionary,thumbnail="",restoring=false,family={})->bool:
    if not recorded(w,id):return false
    if design:
        var g=Design.clean(design)
        if g.is_empty():return false
        g.foundation=id
        drawings[id]=g
    else:drawings.erase(id)
    var branches=Lineage.clean(id,family) if id!=Epic.ID else {}
    if branches:families[id]=branches
    else:families.erase(id)
    var changed=not design.is_empty() or not branches.is_empty()
    var head=""
    if thumbnail is Dictionary:
        head=thumbnail.get("face","")
        thumbnail=thumbnail.get("preview","")
    if head is String and head.length()<145000 and head.begins_with("RIFF_") and changed:face_images[id]=head
    else:face_images.erase(id)
    if thumbnail is String and thumbnail.length()<145000 and thumbnail.begins_with("RIFF_") and changed:snapshots[id]=thumbnail
    else:snapshots.erase(id)
    thumbs.erase(id)
    faces.erase(id)
    relatives.erase(id)
    versions[id]=turn(id)+1
    census[id]=[]
    for specimen in w.animals:
        if specimen.kind==id:
            census[id].append(Lineage.sample(specimen.seed))
            var build=build_for(id,specimen.seed)
            specimen.build=build
            # Apply a redesign at the perch. A moved family already has
            # a new home, so never restore its old launch coordinates.
            if specimen.has("flight"):specimen.flight.finish(w,specimen,specimen.mode!="soar")
            refit(specimen)
    if not changed:census.erase(id)
    if not restoring:w.save_pending=true
    return true

func document(w,id:String)->Dictionary:
    if not recorded(w,id):return {}
    var draws=[]
    for animal_row in w.animals:
        if animal_row.kind==id:draws.append(Lineage.sample(animal_row.seed))
    return {"name":profile(id).name,"model":appearance(id).duplicate(true),"dna":0,
        "family":families.get(id,{}).duplicate(true),"samples":draws,
        "owned":Wild.book.parts.keys(),"wild":id}

func pack()->Dictionary:
    var records={}
    for id in drawings:
        records[id]={"model":drawings[id],"preview":snapshots.get(id,""),"face":face_images.get(id,"")}
    for id in families:
        if id not in records:records[id]={"preview":snapshots.get(id,""),"face":face_images.get(id,"")}
        records[id].family=families[id]
    return records

func restore(w,record):
    if not record is Dictionary:return
    for id in Wild.book.species+[Epic.ID]:
        var record_row=record.get(id)
        if not record_row is Dictionary:continue
        var genome=record_row.get("model")
        if genome is Dictionary and genome.get("form") is Dictionary:
            assign(w,id,genome,record_row,true,record_row.get("family"))
        elif record_row.has("family"):
            assign(w,id,{},record_row,true,record_row.family)

