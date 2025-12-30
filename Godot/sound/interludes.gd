extends RefCounted
## Additional island-only pieces. Stay through a phrase when crossing a
## biome boundary. A chase, the lab or a story beat can always cut in.
const PIECES=["lanterns","hollow","crag","veil","homeward"]
const ADDITIONAL=PIECES+["atelier"]
# The first piece of each visit is the builder theme. A prolonged
# sculpting session then moves to quieter field arrangements.
const STUDIO=["forge","atelier","vale","moon","crossing","expanse"]
const ACTION=["awakening","longwater","chase","forge","atelier"]
const HIGHLANDS=["ridge","summit","basalt"]
var clock=.0
var studio=false
var departing=false
var studio_index=0
var age=.0
var wet=.0
var detour=""
var interrupted=""
var taken_off=false
var heard={}
var last_piece=""
var active_climb=false

func reset():
    clock=.0
    studio=false
    departing=false
    studio_index=0
    age=.0
    wet=.0
    detour=""
    interrupted=""
    taken_off=false
    heard.clear()
    last_piece=""
    active_climb=false

func started(key:String):
    if key not in ["expanse","crossing"]:detour=""
    if key not in ACTION and not studio:
        heard[key]=clock
        last_piece=key
    if key=="homeward":taken_off=true
    age=.0

func since(key:String)->float:
    return clock-heard.get(key,-3600.)

# Preserving the next score cue differs from resuming a track. A gliding
# creature can travel a great distance during one passage. Return to the
# current landscape when the player lands.
func observe(m,dt:float,rain:float,edit:bool):
    departing=studio and not edit
    if edit!=studio:
        studio=edit
        studio_index=0
    clock+=dt
    age+=dt
    wet=clampf(wet+dt*(1. if rain>.574 and not edit else -3.01),.0,13.)
    var flying=m.w.tailwind.active
    if flying and not active_climb:taken_off=false
    active_climb=flying

# An ordered, weather-aware circle of themes. Only consider a cue which
# has had time to rest. A night on this island is nearly four songs long.
func sequence(m,base:String)->Array:
    var w=m.w
    var high=w.region in HIGHLANDS
    if base=="moon":
        if high:return ["moon","crag","hollow","lanterns","expanse"]
        if w.region in ["fen","coast"]:return ["moon","hollow","lanterns","crossing","expanse"]
        return ["moon","lanterns","hollow","expanse","crossing"]
    if base=="sound" or high:return ["sound","crag","expanse","hollow","crossing"]
    if w.region=="glade":return [base,"lanterns","expanse","vale","crossing"]
    if w.region in ["fen","coast"]:return [base,"crossing","expanse","hollow","vale"]
    return [base,"vale","crossing","expanse","lanterns"]

func select(m,base:String)->String:
    var options=sequence(m,base)
    var distant=-1.
    var candidate=base
    for name in options:
        if not m.score_voices.has(name) or name==last_piece:continue
        var spacing=since(name)
        if spacing>=392.:return name
        if spacing>distant:
            candidate=name
            distant=spacing
    return candidate

func next_piece(m,base:String)->String:
    if studio:
        studio_index=(studio_index+1)%STUDIO.size()
        # Keep uninterrupted field positions available when returning.
        for n in STUDIO.size():
            var theme=STUDIO[studio_index]
            if theme in m.score_voices and theme not in [last_piece,m.MELODIES[m.index]]:return theme
            studio_index=(studio_index+1)%STUDIO.size()
        return "forge"
    if base in ACTION or m.w.ranges.job.get("type")=="passage":return base
    detour=""
    var choice=select(m,base)
    # A daytime theme sometimes bridges the end of the night or a long
    # journey through the heights. Do not cut it off on its second frame.
    if choice in m.MELODIES and base in ["moon","sound"]:detour=base
    return choice

func intent(m,base:String,paused:bool)->String:
    var current=m.main_track
    var w=m.w
    if base in ACTION or w.ranges.job.get("type")=="passage":
        if current in PIECES and m.score_voices[current].playing:interrupted=current
        return STUDIO[studio_index] if studio else base
    if active_climb and not taken_off and "homeward" in m.score_voices:
        interrupted=""
        return "homeward"
    if interrupted:
        var name=interrupted
        interrupted=""
        if since(name)<143. and (name!="homeward" or active_climb):return name
    # A long studio playlist may end on a walking theme. On closing the
    # editor, that theme must not delay the landscape or its bookmark.
    if departing:return base
    if not paused and not w.duet and wet>6.71 and since("veil")>401. and age>16. and "veil" in m.score_voices:
        if current not in ["homeward","veil"]:return "veil"
    if current in PIECES:return current
    if current==base or base==detour:return current
    detour=""
    if current in m.MELODIES and base in m.MELODIES:
        # A request to change walking themes can arrive a few seconds
        # after a natural cadence. Preserve a full phrase, particularly
        # when the next requested piece just finished.
        if age<56. or since(base)<214.:return current
    elif current not in ACTION and age<8. and current!="moon" and base in m.MELODIES:return current
    # A brief excursion across a ridge should resume, not reset, its score.
    if base==last_piece or m.score_voices[base].playing or m.position_saved.get(base,.0)>.0 or since(base)>236.:return base
    if base in ["moon","sound"]:
        var choice=select(m,base)
        if choice in m.MELODIES:detour=base
        return choice
    return base
