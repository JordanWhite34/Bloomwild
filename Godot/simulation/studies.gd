extends RefCounted
# A study is identified by a real behavior at shutter time. Lighting and
# weather in the camera never affect eligibility or mutate the simulation.
const Design=preload("res://simulation/designs.gd")
const GUIDE={
    "portrait":{"title":"First portrait","detail":"A wild animal","icon":"paw","pay":5,"at":"den0","plate":"puffle",
        "hint":"Frame the head and body of a wild animal. Press P to stop time, F to focus, then Enter to save the photograph."},
    "play":{"title":"Catch me","detail":"Two young at play","icon":"hatch","pay":9,"at":"den0","plate":"puffle",
        "hint":"Wait a few steps outside a busy warren in daylight. When two young start chasing one another, fit both in the shot."},
    "shoal":{"title":"Through the shallows","detail":"A Veilray and its shoal","icon":"fish","pay":8,"at":"pond","plate":"",
        "hint":"Look down into a sheltered pool. Frame a broad Veilray and at least two darting Opalfins. A steeper angle cuts reflections."},
    "home":{"title":"Little footprints","detail":"Your own yearling","icon":"home","pay":7,"at":"home","plate":"",
        "hint":"At rank 2, bring a fruit to your home nest to hatch a yearling. Step outside and photograph it in the open."},
    "giant":{"title":"Above the canopy","detail":"A wandering giant","icon":"crown","pay":10,"at":"giant","plate":"sentinel",
        "hint":"Follow the deep footfalls of Mossback or Breakwater. Back away to keep the giant’s face and chest in the frame."},
    "rogue":{"title":"Lone hunter","detail":"A roaming rogue","icon":"claw","pay":11,"at":"rogue","plate":"drifter",
        "hint":"Watch a trail for Ravel or Sirocco. You can photograph a rogue from a distance or after winning its trust."},
    "flight":{"title":"On the wing","detail":"A Skyshrike in flight","icon":"feather","pay":14,"at":"den17","plate":"zephyr",
        "hint":"Stand 10–35 m from a Skyshrike nest in daylight. Watch for an adult to launch, then photograph it high above the ground."},
    "defense":{"title":"Hold the line","detail":"A nest under threat","icon":"shield","pay":16,"at":"defense","plate":"grazer",
        "hint":"Frame a parent shielding its young. At the marked den, press E and choose Raided nest. Press P as the hunters approach."}
}
# These opportunities are a separate album. A finished field guide
# stays complete when more studies are added to the island.
const MOMENTS={
    "moth":{"title":"Lantern guest","detail":"A jewel comet at a living light","subject":"Jewel comet","icon":"moon","pay":9,"at":"flowers","plate":"",
        "paint":"Verdigris","swatch":["#355657","#9aba84","#26242c"],"sheen":.79,
        "hint":"Fit a lantern tail or angler lure. Stand by flowers on a dry night. Press P as a jewel moth circles the light, then F to focus."},
    "roar":{"title":"The challenge","detail":"A bellow at Longwater","subject":"Ridgeback Colossus","icon":"claw","pay":16,"at":"ford","plate":"",
        "paint":"Garnet","swatch":["#692f29","#bd956a","#331a20"],"sheen":.41,
        "hint":"From rank two, inspect the splintered scutes near the river. As the Colossus roars, press P and frame its head and chest."},
    "wingmates":{"title":"In company","detail":"Two birds answering your call","subject":"Sky companions","icon":"feather","pay":12,"at":"lift","plate":"zephyr",
        "paint":"Starling","swatch":["#383143","#95849c","#182934"],"sheen":.92,
        "hint":"Fit wings and ride an updraft. Press Y when the flock is near. Let the pair catch up and frame both companions in one shot."},
    "breach":{"title":"Clear of the sea","detail":"A Deepbell mid-leap","subject":"Deepbell","icon":"waves","pay":15,"at":"sea","plate":"",
        "paint":"Blue pearl","swatch":["#3e627b","#a5b3b1","#222744"],"sheen":.66,
        "hint":"Answer the calves underwater. Surface after their song. Press P as the mother breaks clear of the water, then frame her from the side."}
}

static func card(id:String)->Dictionary:
    return MOMENTS[id] if id in MOMENTS else GUIDE.get(id,{})

static func ledger(p:Dictionary,id:String)->Dictionary:
    return p.moments if id in MOMENTS else p.studies

static func finish(g:Dictionary,key:String):
    var entry=MOMENTS[key]
    Wild.style(g,entry.swatch)
    var marks=g.get("markings",{}).duplicate(true)
    marks.sheen=entry.sheen
    Design.Markings.store(g,marks)

static func gallery_target(w,id:String)->Dictionary:
    var info=MOMENTS[id]
    var place=""
    var loc=Vector2.ZERO
    var description=info.hint
    match info.at:
        "flowers":
            place="Orchard meadow"
            loc=w.nest.pos
            if not w.night:description="Sleep until nightfall at home. "+description
        "ford":
            loc=w.epic.BANK
            place="Longwater"
            if w.epic.present:loc=w.epic.body
            elif w.epic.cooling>.0:description="Tracks return in %d s. "%ceili(w.epic.cooling)+description
        "lift":
            var near=w.wind.canopy.closest(w.player.pos)
            loc=near.point
            place=near.name
            description="Hold Space among the falling leaves. "+description
        "sea":
            var distance=INF
            for path in w.tidebells.SONGS.values():
                var d=path[1].distance_squared_to(w.player.pos)
                if d>=distance:continue
                distance=d
                loc=path[1]
                place=path[0]
    return {"pos":loc,"type":"Rare sighting","title":place,"icon":"camera","color":Color("e5ae76"),"description":description}

const COMPLETE=20
const THUMB_LIMIT=85000

# Wild patrols stop near trusted families. Raided nests still need help
# every day, even after all the settlers and both hunter species are safe.
static func defense_target(w)->Dictionary:
    var r=w.ranges
    var j=r.job
    if j.get("type")=="defend":return {"den":j.home,"task":"Raided nest"}
    if j.get("type")=="passage":
        return {"den":j.home,"task":"Safe passage","pos":j.family[0].pos}
    var patrol=w.broods.patrol
    if patrol and patrol.phase in ["stalk","alarm"]:
        return {"den":r.dens[patrol.den],"task":"Hunter nearby"}
    for tomorrow in [false,true]:
        var best=INF
        var pick={}
        for den in r.dens.values():
            var job=r.scheduled(den.id,w.days) if tomorrow else r.available_jobs.get(den.id)
            if job!="defend":continue
            if not tomorrow and not den.adults.any(func(id):
                var a=w.actors[id]
                return not a.ally and w.live(a) and a.pos.distance_squared_to(den.pos)<196.
            ):continue
            var d=w.player.pos.distance_to(den.pos)
            # A family on a crossing route might ask for an escort on approach.
            if den.id in r.passage.TRAILS and den.id not in r.passage.settlers:d+=500.
            if d<best:
                best=d
                pick=den
        if pick:return {"den":pick,"task":"Raided nest tomorrow" if tomorrow else "Raided nest"}
    return {"den":r.dens.den15,"task":"Field study"}

static func target(w,id:String)->Dictionary:
    if id in MOMENTS:return gallery_target(w,id)
    var q=GUIDE[id]
    var location:Vector2
    var actor_id=""
    var place=""
    var task="Field study"
    var hint=q.hint
    match q.at:
        "defense":
            var site=defense_target(w)
            location=site.get("pos",site.den.pos)
            place=site.den.title
            task=site.task
            if task=="Safe passage":hint="Stay with the family. Press P as the adults turn to face the hunter."
            elif task=="Hunter nearby" or w.ranges.job:hint="Press P and frame an adult standing guard or shielding its young."
            elif task=="Raided nest tomorrow":hint="Return on day %d. Press E to start Raided nest, then press P as the hunters approach."%(w.days+1)
        "home":location=w.nest.pos;place="Your nest"
        "pond":location=Vector2(-7.8,-12.4);place="Reed pool"
        "rogue","giant":
            var gap=INF
            var subject={}
            var returning={}
            for a in w.ranges.rares.values():
                if a.role!=id:continue
                if not w.live(a):
                    if not returning or a.timer<returning.timer:returning=a
                    continue
                var d=a.pos.distance_squared_to(w.player.pos)
                if d<gap:
                    gap=d
                    subject=a
            if subject:
                location=subject.pos
                place=w.fauna[subject.kind].name
                if subject.ally:
                    # The camera accepts these companions. Tracking them
                    # as wild targets would cancel the route immediately.
                    task="In your pack"
                    hint="Press P and frame your companion’s head and body."
                else:actor_id=subject.id
            elif returning:
                location=returning.home
                place=w.fauna[returning.kind].name
                task="Roaming ground"
                hint="Look here again in about %d seconds. Open this study to pick up the trail."%maxi(1,ceili(returning.timer))
            else:
                location=w.ranges.point(Wild.RangeBook.TITANS[q.plate].route[0])
                place="Roaming ground"
        _:
            var den=w.ranges.dens[q.at]
            location=den.pos
            place=den.title
    var mark={"pos":location,"type":task,"title":place,"icon":"camera","color":Color("a5dec3"),"description":hint}
    if actor_id:mark.actor_id=actor_id
    return mark

# Store a small portable print in the lineage file. Accept one plain lossy
# 8-bit VP8 frame, no metadata, animation, nested chunks or oversized canvas.
static func read_thumb(encoded:String)->PackedByteArray:
    if encoded.length()<44 or encoded.length()>THUMB_LIMIT or not encoded.begins_with("UklGR") or encoded.length()%4!=0:return PackedByteArray()
    var raw=Marshalls.base64_to_raw(encoded)
    if raw.size()<32 or raw.decode_u32(4)+8!=raw.size():return PackedByteArray()
    if raw.slice(0,4).get_string_from_ascii()!="RIFF" or raw.slice(8,16).get_string_from_ascii()!="WEBPVP8 ":return PackedByteArray()
    var length=raw.decode_u32(16)
    if length+20+(length%2)!=raw.size() or raw[20]&1 or raw[23]!=157 or raw[24]!=1 or raw[25]!=42:return PackedByteArray()
    var width=raw.decode_u16(26)
    var height=raw.decode_u16(28)
    if width<16 or height<16 or width>640 or height>432:return PackedByteArray()
    return raw

static func print_photo(image:Image)->String:
    if not image or image.is_empty():return ""
    var small:Image=image.duplicate()
    var scale=minf(1.,minf(640./small.get_width(),432./small.get_height()))
    if scale<1.:
        small.resize(maxi(1,roundi(small.get_width()*scale)),maxi(1,roundi(small.get_height()*scale)),Image.INTERPOLATE_LANCZOS)
    if small.get_format()!=Image.FORMAT_RGB8:small.convert(Image.FORMAT_RGB8)
    for quality in [.86,.74,.54,.31]:
        var raw=small.save_webp_to_buffer(true,quality)
        if raw.size()*1.34<THUMB_LIMIT:
            var encoded=Marshalls.raw_to_base64(raw)
            if not read_thumb(encoded).is_empty():return encoded
    return ""

static func sanitize(data,custom:Dictionary={},album=false)->Dictionary:
    var kept={}
    if not data is Dictionary:return kept
    for key in (MOMENTS if album else GUIDE):
        var q=data.get(key)
        if not q is Dictionary or not q.get("day") is float and not q.get("day") is int:continue
        var sp=q.get("subject","")
        if album:
            if sp!=key:continue
        elif not sp is String or (not sp in Wild.book.species and sp not in custom and not sp in ["veilray","yearling","former"]):continue
        if sp=="former" and not q.get("caption") is String:continue
        var zone=q.get("region","meadow")
        if not zone is String or zone not in Wild.regions:zone="meadow"
        var preview=q.get("print","")
        if not preview is String or read_thumb(preview).is_empty():preview=""
        kept[key]={"subject":sp,"day":int(Design.number(q.day,1,999999,1)),"region":zone,"print":preview}
        if sp=="former" or sp in custom:kept[key].caption=Design.label(q.get("caption",subject_name(sp,custom)))
    return kept

static func subject_name(sp:String,custom:Dictionary={})->String:
    if sp in MOMENTS:return MOMENTS[sp].subject
    if sp=="former":return "Former resident"
    if sp in custom:return custom[sp].name
    if sp=="veilray":return "Veilray"
    if sp=="yearling":return "Your yearling"
    return Wild.book.bestiary[sp].name

static func file(w,q:Dictionary,image:Image,replace=false)->int:
    if q.is_empty() or not card(q.id):return 0
    var id=q.id
    var album=id in MOMENTS
    var records=ledger(w.p,id)
    var taken=id in records
    if taken and not replace:return 0
    var print_data=print_photo(image)
    var pay=0
    if taken and not print_data:return 0
    records[id]={"subject":id if album else q.subject,"day":w.days,"region":Wild.habitat(Wild.pos(q.at)),"print":print_data}
    if not album and q.subject in w.stock.introduced:records[id].caption=w.fauna[q.subject].name
    if not taken:
        pay=card(id).pay
        if not album and records.size()==GUIDE.size():pay+=COMPLETE
        w.record("Photographed  ·  "+card(id).title,"camera")
        w.gain(pay,Vector2.INF,false)
        w.refresh_goals()
    w.save()
    return pay

