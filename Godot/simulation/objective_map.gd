extends RefCounted
# One set of destinations for the field compass and the Journey screen.
# Rows are read-only: a lookup never starts an encounter or a hunt.
const Studies=preload("res://simulation/studies.gd")
const Shelters=preload("res://simulation/shelters.gd")
const BANK=Vector2(-4.702946,-7.987073)

static func home(w)->Dictionary:
    return {"pos":w.nest.pos,"id":"nest","title":"Home nest","icon":"nest","color":w.SAGE}

static func foraging(w,kind:String)->Dictionary:
    var f=w.closest_food(Wild.SPAN,kind)
    if not f:return {}
    return {"pos":f.pos,"title":w.FOODS[kind],"icon":w.ALL_FOOD[kind],"color":w.GOLD,"id":f.id}

static func den_at(w,den:Dictionary,tag:String="Nesting site")->Dictionary:
    if not den:return {}
    return {"pos":den.pos,"id":den.id,"title":den.title,"type":tag,"icon":"nest","color":w.SAGE}

# Choose once on chapter entry or a first clear. Keep the suggestion when
# the player wanders away, reloads, tries another route or hides directions.
# The memory challenge is a gentler opening for a player setting out from home.
static func suggest_trial(w)->String:
    if w.p.stage!=3:return ""
    var trials=["grove","tide","ember"]
    if w.p.suggested_trial in trials and not w.p.suggested_trial in w.p.blooms:return w.p.suggested_trial
    if w.player.pos.distance_to(w.nest.pos)<90. and not "grove" in w.p.blooms:return "grove"
    var result=""
    var best=INF
    for id in trials:
        if id in w.p.blooms:continue
        var d=w.player.pos.distance_squared_to(w.sites[id].pos)
        if d>=best:continue
        best=d
        result=id
    return result

static func bloom(w,id:String)->Dictionary:
    if id not in w.sites:return {}
    var site=w.sites[id]
    return {"pos":site.pos,"id":id,"title":site.title,"icon":"bloom","color":site.tint}

static func animal_at(w,a:Dictionary)->Dictionary:
    if not a or not w.tracked_animal(a.id):return {}
    var rare=a.role in ["giant","rogue"]
    var title=w.fauna[a.kind].name if w.known(a.kind) else a.role.capitalize() if rare else "Wild creature"
    var icon="crown" if a.role=="giant" else "claw" if a.role=="rogue" else "paw"
    return {"pos":a.pos,"title":title,"icon":icon,"color":w.GOLD,"id":a.id,"actor_id":a.id}

static func nearby(w,kind:String)->Dictionary:
    var filter="unknown" if kind=="discover" else "new_friend" if kind in ["bonds","friend"] else "wild"
    var a=w.closest_beast(Wild.SPAN,filter)
    if a and w.tracked_animal(a.id) and not (kind in ["bonds","friend"] and w.Skills.charm_gap(w,a)) and not (kind=="bonds" and a.kind in w.p.past_bonds):return animal_at(w,a)
    # A near raider, crossing adult or skybound animal must not obscure
    # another approachable species. Never send the player to a stale pin.
    var best=INF
    var alternate={}
    for b in w.animals:
        if not w.tracked_animal(b.id):continue
        if filter=="unknown" and w.known(b.kind):continue
        if filter=="new_friend" and (b.kind in w.p.friendships or w.Skills.charm_gap(w,b)):continue
        if kind=="bonds" and b.kind in w.p.past_bonds:continue
        var d=b.pos.distance_squared_to(w.player.pos)
        if d<best:
            best=d
            alternate=b
    return animal_at(w,alternate)

# A fresh family in an already credited slot can still be recorded in
# the studio. It cannot advance the six-call objective again.
static func voice_needed(w,kind:String)->bool:
    return kind not in w.p.voices and kind not in w.p.voice_prizes

# A moving animal stays the active subject during the final approach.
# Ignore sleeping and occupied adults and avoid steering through open water.
static func new_voice(w)->Dictionary:
    var best=INF
    var choice={}
    for a in w.animals:
        if not voice_needed(w,a.kind) or a.mode=="sleep" or a.swim or not w.prowl.eligible(a):continue
        var d=a.pos.distance_squared_to(w.player.pos)
        if d<best and w.tracked_animal(a.id):
            best=d
            choice=a
    var result=animal_at(w,choice)
    if result:result.icon="voice"
    return result

static func wanderer(w)->Dictionary:
    var best=INF
    var chosen={}
    for a in w.ranges.rares.values():
        if a.kind in w.p.trophies or not w.tracked_animal(a.id):continue
        var d=a.pos.distance_squared_to(w.player.pos)
        if d<best:
            chosen=a
            best=d
    return animal_at(w,chosen)

static func unlinked(w)->Dictionary:
    var best=INF
    var next={}
    for den in w.ranges.dens.values():
        if den.id in w.p.shelters or den.get("planted",false):continue
        var d=den.pos.distance_to(w.player.pos)
        # Give a nearby family whose trust we have earned first refusal.
        if Shelters.trusted(w.p,den.id):d-=121.
        if d<best:
            best=d
            next=den
    return den_at(w,next,"Shelter site")

static func crossing(w)->Dictionary:
    var best=INF
    var next={}
    var passage=w.ranges.passage
    for id in passage.TRAILS:
        if id in passage.settlers or id+"_passage" in w.p.stories:continue
        var den=w.ranges.dens[id]
        var d=den.pos.distance_to(w.player.pos)
        if w.ranges.available_jobs.get(id)=="passage":d-=115.
        elif id not in w.ranges.available_jobs:d+=4000.
        elif not passage.family(w,id):d+=2000.
        if d<best:
            best=d
            next=den
    var ready=next and next.id in w.ranges.available_jobs
    return den_at(w,next,"Family crossing" if ready else "Crossing tomorrow")

static func updraft(w)->Dictionary:
    var target=w.thermals[Wild.Continent.GLIDING_SLOPE]
    return {"id":target.id,"pos":target.pos,"title":"Summit updraft","icon":"wind","color":w.ICE}

static func practice(w)->Dictionary:
    var move=w.special.active
    # The goal can point to any unproven fitted move. Z cycles through
    # the same list in the field, without a visit to the builder.
    if move in w.p.practiced:
        move=""
        for key in w.special.choices:
            if key not in w.p.practiced:
                move=key
                break
    if not move:return {}
    var mark={}
    var defense=""
    match move:
        "rise":mark=updraft(w)
        "scoop":mark={"pos":BANK,"title":"Reed pool","icon":"fish","color":w.ICE}
        _:
            var best=INF
            var chosen={}
            for a in w.animals:
                if not w.tracked_animal(a.id) or w.special.should_ignore(w,a,move=="dance"):continue
                if move=="brace":
                    if Wild.settings.difficulty=="Story" or a.den in w.p.kin or w.fauna[a.kind].temper!="hunter":continue
                var d=a.pos.distance_squared_to(w.player.pos)
                if d>=best:continue
                best=d
                chosen=a
            mark=animal_at(w,chosen)
            # A peaceful lineage may already be allied with every species.
            # Raids remain available daily, even after finishing the album.
            if not mark and move in ["brace","pounce","spit"]:
                var location=Studies.defense_target(w)
                mark=den_at(w,location.den)
                defense=location.task
                mark.title=defense+"   ·   "+location.den.title
    if mark:
        var label=w.Moves.INDEX[move][0]
        mark.type=label+"   ·   X" if move==w.special.active else "Z to switch to "+label
        mark.description=w.Moves.INDEX[move][2]
        if defense:
            mark.description="Press E to help at this nest. "+("Face a raider and brace as it bites the eggs." if move=="brace" else "Use your move on a raider.")
    return mark

static func lookup(w,row:Dictionary)->Dictionary:
    match row.get("kind"):
        "food":return foraging(w,"sunfruit")
        "meet","friend","discover","bonds":return nearby(w,row.kind)
        "bloom":return bloom(w,row.site)
        "time":return bloom(w,"tide")
        "fossil","collect":return foraging(w,"fossil")
        "nursery":return home(w) if w.player.fruits else foraging(w,"sunfruit")
        "return":return home(w)
        "study","studies":
            for key in Studies.GUIDE:
                if key not in w.p.studies:return Studies.target(w,key)
        "events","visits":return den_at(w,w.Journal.nearest_nest(w,row.kind=="events"))
        "shelters":return unlinked(w)
        "practice":return practice(w)
        "passage":return crossing(w)
        "special":return wanderer(w)
        "epic":return w.epic.marker()
        "homeward":return bloom(w,"star")
        "shells":return w.nacre.marker(w)
        "voices":return new_voice(w)
        "lessons":return w.outing.goal if w.outing.active and w.outing.goal else home(w)
        "bells":return w.tidebells.pin(w.tidebells.closest(w,true))
        "reefs":return w.dive.pin(w.dive.closest(w,INF,true))
        "coldlight":return {"pos":w.coldlight.NURSERY,"title":"Veilray pool" if w.coldlight.dark(w.day) else "Veilray pool   ·   After dark","icon":"fish","color":w.coldlight.TINT}
        "canopies":return w.wind.canopy.goal(w)
        "glide":return updraft(w)
    return {}

