extends RefCounted
const Legacies=preload("res://simulation/legacies.gd")
const MASTERY_SECONDS=11
const MASTERY_DNA=40
const TONES=[Color("eec07c"),Color("e59e9c"),Color("83d1c7")]
const NOTES=["Chirp","Trill","Hum"]
const PATH_GIFTS={
    "fossil":["Shell sense","Sense lasts longer and recharges 35% sooner."],
    "events":["Nest gifts","One sunfruit per new wild nest if your pouch has room."],
    "practice":["Sure footing","Keep more speed and stamina on climbs outside trials."]
}
const SENSE_LENGTH=6.1
const SHELL_LENGTH=8.2
const SHELL_RECOVERY=.65
const CLIMB_RELIEF=.4
const CHALLENGE={
    "grove":["Echo the grove","Listen to the violet bloom. Sing back three phrases in order.","music"],
    "ember":["Face Crownfang","Offer three sunfruit and answer its call, or dodge the charge and fight.","flame"],
    "tide":["Run the tide","Sprint through nine gates at Opal Shallows. Each gate restores Dash.","waves"],
    "star":["Awaken Auralis","Bring four sunfruit for a peaceful meeting, or challenge Auralis on the plateau.","star"]
}
const OBJECTIVES=[
    [
        ["food","Eat sunfruit",2,"Go to an orange fruit and press F. You can also click it to walk over and eat.","fruit"],
        ["meet","Meet a creature",1,"Approach a wild animal to add its species and body plan to your guide.","paw"]
    ],[
        ["friend","Befriend or hunt",1,"Press 2 near a wild adult to sing back its call. To hunt, close in and press 1.","heart"],
        ["adapt","Buy a body part",1,"Press V, drag a new part onto your animal, then apply. Each part type costs DNA once.","dna"],
        ["nursery","Hatch a yearling",1,"Keep one sunfruit. At your home nest, press E to rest and hatch your first young.","hatch","optional"],
        ["study","Take a field photo",1,"Press P, frame a wild animal, then press Enter. Each new field study earns DNA.","camera","optional"]
    ],[
        ["discover","Discover species",5,"Approach unfamiliar animals. Look for long bills at the coast and hunters in the hills.","paw"],
        ["fossil","Unearth fossils",3,"Use Q to reveal spirals in the grass, then E to dig. A lantern tail spots fossils for you.","shell","choice"],
        ["events","Help a wild nest",1,"Press E at a wild nest. Answer a lost yearling or help with today’s request.","nest","choice"],
        ["practice","Use two body moves",2,"Fit a part with a move in V. Use X to catch fish, land a pounce or draw another animal in.","claw","choice"]
    ],[
        ["shelters","Make a shelter",1,"Feed a wild brood or complete its request. Spend 35 DNA there to travel between nests.","nest","optional"],
        ["epic","Read the riverbank",1,"Use Q at Longwater and inspect the broken scutes. Watch for the giant in the river.","claw","optional"]
    ],[
        ["passage","Lead a family",1,"Listen for a yearling near a crossing. Press Y to guide the family between nests.","route","optional"],
        ["special","Meet a wanderer",1,"Find a roaming giant or rogue. Bring two sunfruit for a duet, or challenge it.","crown","optional"]
    ],[
        ["return","Gather your kin",1,"Press E at your home nest. You can keep exploring after your brood hatches.","home"],
        ["glide","Glide 25 m",25,"Fit wings from Auralis. Hold Space over an updraft, then steer away to glide.","feather","optional"],
        ["homeward","Fly the currents",6,"Return to Starfall and press E. Catch six rising currents on your flight home for 36 DNA.","wind","optional"]
    ],[
        ["discover","Find all species",0,"Meet the residents of each habitat, including the two guardians and the wanderers.","paw"],
        ["events","Help five nests",5,"Complete an encounter at five different nesting grounds. A new request appears each day.","nest"],
        ["practice","Prove all six moves",6,"Use different moves successfully in the wild. Three moves cut recovery by 10%, six by 20%.","claw"],
        ["epic","Meet the Colossus",1,"Follow the tracks beside Longwater. Calm the Colossus or defeat it in the river.","claw"],
        ["passage","Lead six families",6,"Guide each family through Safe passage. A starberry patch grows wherever they settle.","route"],
        ["studies","Fill the field album",8,"See Studies in your field guide for the subjects and locations. Press P to frame a photo.","camera"],
        ["glide","Glide 80 m",80,"Look for circling birds. Hold Space to rise with them, then steer downhill without landing.","feather"],
        ["special","All four wanderers",4,"Befriend or defeat Ravel, Sirocco, Breakwater and Mossback.","crown"],
        ["bonds","Befriend species",10,"Listen from cover, offer a hunter fruit or wear lyre antlers. Answer with a duet.","heart"],
        ["shelters","Link five shelters",5,"Help five different families, then build a shelter at each nest. Use M to travel.","nest"],
        ["visits","Visit every nest",0,"Look for nest markers on the map. Approach the clutch and press E to visit.","nest"],
        ["collect","Find every fossil",0,"Look beyond the trails. A lantern tail reveals fossils and earns extra DNA.","shell"],
        ["traits","Unlock all traits",0,"Try new traits. You pay once for each, and guardians grant rare adaptations.","dna"],
        ["homeward","Fly the currents",6,"At Starfall, fit wings and fly home through six currents in one trip for a one-time 36 DNA.","wind"],
        ["time","Run the tide in 22 s",1,"Return to Opal Shallows. Try the course with fins and a plume.","timer"],
        ["shells","Find all shell gardens",8,"Look for a trio feeding at a fan of shells. Echo its rhythm to learn a new coat in the builder.","shell","optional"],
        ["voices","Learn six field calls",6,"Hold Q. Approach an adult from behind. Stop nearby and listen through the last note.","voice","optional"],
        ["coldlight","Call a Veilray",1,"Swim near a spotted ray after dark. Press Y, then float still to earn a luminous coat.","fish","optional"],
        ["lessons","Teach three yearlings",3,"At home, press O for an outing. Show your young how to forage, swim or greet another family. Teach each one your call and lead it back.","hatch","optional"],
        ["reefs","Reunite nine shoals",9,"Hold Q in deep water. Call the young with E, then lead them back to the reef. Nine rescues give you water breathing.","fish","optional"],
        ["bells","Learn the deep songs",3,"Meet three Deepbell families beyond the reefs. Dive close and answer the calves with matching high and low calls.","waves","optional"],
        ["canopies","Rise above nine crowns",9,"Fit wings or a membrane. Open Updrafts on the map and follow a tree. Hold Space without steering in the swirling leaves.","tree","optional"]
    ]
]

static func mastery_time(t:float)->bool:
    # Allow for tiny rounding errors when summing individual frame times.
    return t>0. and t<=MASTERY_SECONDS+.000001

static func fresh()->Dictionary:
    return {"stage":0,"level":1,"met":0,"eaten":0,"defeated":0,"friends":0,"bestTime":0.0,"tideMastered":false,"windBest":0,"cairn_cover":false,
        "instincts":["","","","",""],"skills":[],"lesson":-1,"saved_day":0,"songBest":0,"earned":0,"mutations":0,"distance":0.0,"rescued":0,"finished":false,
        "seen":[],"friendships":[],"past_bonds":[],"past_requests":[],"rivals":[],"zones":["meadow"],"fossils":[],"blooms":[],"shells":[],"canopies":[],"bells":[],"reefs":[],"reef_young":{},"coldlight":false,"voices":{},"voice_prizes":[],"lessons":[],
        "history":[],"hunted":[],"songs":0,"cadences":[],"elapsed":0.,"kin":[],"milestones":{},"first_route":"","tracked_goal":-1,"suggested_trial":"","shelters":[],"travelTime":.0,"nightHunts":0,"nursery":0,"gatherDay":0,
        "glided":0.,"longestGlide":0.,"practiced":[],"colossus":0,"danger":0,"catches":0,"wake":false,"shoal_rest":{},"records":[],"visits":[],"events":0,"stories":[],"trophies":[],"studies":{},"moments":{},"nemesis":{},"feuds":0,"feats":[]}

static func completed(row:Dictionary)->bool:
    return row.have>=row.total

# A retired family leaves the active map, but the request still counts
# toward the first path. Older lineages may have only individual stories.
static func first_request(p:Dictionary)->bool:
    return p.events>0 or not p.stories.is_empty() or not p.get("past_requests",[]).is_empty()

# The first path is a memory. Gifts belong to the current lineage and
# can be earned later, even when its old chapter still shows a skip.
static func path_gift(p:Dictionary,key:String)->bool:
    if p.level<3:return false
    match key:
        "fossil":return p.fossils.size()>=3
        "events":return first_request(p)
        "practice":return p.practiced.size()>=2
    return false

static func announce_paths(w,learned:Array):
    if not learned:return
    var names=PackedStringArray()
    for key in learned:names.append(PATH_GIFTS[key][0])
    var icon="shell" if learned[0]=="fossil" else "nest" if learned[0]=="events" else "claw"
    var title="Learned "+", ".join(names)
    w.record(title,icon)
    w.toast(title if names.size()==1 else "Learned %d gifts   ·   See Journey"%names.size(),icon,w.GOLD)

static func item(kind:String,title:String,have:int,total:int,hint:String,site:String=""):
    return {"kind":kind,"label":title,"have":mini(total,have),"total":total,"hint":hint,"site":site,"optional":false,"choice":false,"chosen":false,"icon":"paw","gift":"","perk":"","unlocked":false}

# Retiring a managed family removes its live relationships. Remember
# distinct territories for permanent gifts, even if their slots are reused.
static func bonds(p:Dictionary)->int:
    var n=p.friendships.size()
    for id in p.get("past_bonds",[]):
        if id not in p.friendships:n+=1
    return n

# Each custom territory counts once even if the family retires.
# Regular species keep their field recording when their appearance changes.
static func calls_heard(p:Dictionary)->int:
    # A recorded family can be rehoused in another territory. Moving
    # its sample between slots never grants or removes a field encounter.
    var n=p.get("voice_prizes",[]).size()
    for kind in p.get("voices",{}):
        if kind in Wild.book.bestiary:n+=1
    return n

static func helped(p:Dictionary)->Dictionary:
    var ids={}
    for den in p.get("past_requests",[]):ids[den]=true
    for token in p.stories:
        ids[token.get_slice("_",0)]=true
    return ids

static func nearest_nest(w,encounter:bool)->Dictionary:
    var prior=helped(w.p) if encounter else w.p.visits
    var best=INF
    var next={}
    for den in w.ranges.dens.values():
        if den.id in prior or (not encounter and den.get("planted",false)):continue
        if encounter and den.id not in w.ranges.available_jobs:continue
        var d=den.pos.distance_squared_to(w.player.pos)
        if d>=best:continue
        best=d
        next=den
    return next

static func current(rows:Array)->Dictionary:
    # Chapter 3 has one shared objective and three equal alternatives.
    # A solved alternative never appears as another required task.
    var choice={}
    var paid=false
    for row in rows:
        if row.optional:continue
        if row.choice:
            if completed(row):paid=true
            elif not choice:choice=row
        elif not completed(row):return row
    return {} if paid else choice

# A route can be earned before the fifth species (even in a previous
# chapter). Record the very first one so changing goals doesn't erase it.
static func note_route(p:Dictionary):
    if p.stage>2 or p.first_route:return
    if p.fossils.size()>=3:p.first_route="fossil"
    elif first_request(p):p.first_route="events"
    elif p.practiced.size()>=2:p.first_route="practice"

static func freeze(p:Dictionary,rows:Array):
    var counts={}
    for row in rows:
        var key=row.site if row.site else row.kind
        counts[key]=int(p.finished) if key=="return" else row.have
    p.milestones[str(p.stage)]=counts

static func restore(p:Dictionary,raw:Dictionary,owned:Array,fossils:int):
    var route=raw.get("first_route")
    var archive=raw.get("milestones")
    if archive is Dictionary:
        # Only closed chapters can have historical values. An unfinished
        # chapter always evaluates the real world, also after an old save.
        var prior=p.duplicate()
        for stage in range(p.stage):
            var counts=archive.get(str(stage))
            if not counts is Dictionary:continue
            prior.stage=stage
            var rows=goals(prior,owned,fossils)
            var valid=true
            for row in rows:
                var n=counts.get(row.site if row.site else row.kind)
                if not (n is float or n is int) or not is_finite(n) or n<0 or n>row.have:
                    valid=false
                    break
                row.have=int(n)
            if valid and not current(rows):freeze(prior,rows)
    if route is String and route in ["fossil","events","practice"]:
        var page=p.duplicate()
        page.stage=2
        for row in goals(page,owned,fossils):
            if row.kind==route and completed(row):p.first_route=route
    note_route(p)

static func goals(p:Dictionary,owned:Array,fossil_count:int)->Array:
    var out=[]
    var stage=int(p.stage)
    if stage in [3,4]:
        for id in (["grove","tide","ember"] if stage==3 else ["star"]):
            var c=CHALLENGE[id]
            var task=item("bloom",c[0],int(id in p.blooms),1,c[1],id)
            task.icon=c[2]
            out.append(task)
    var counts={
        "food":p.eaten,"meet":p.met,"friend":p.friends+p.defeated,"adapt":p.mutations,
        "discover":p.seen.size(),"fossil":p.fossils.size(),"return":int(p.finished),
        "bonds":bonds(p),"collect":p.fossils.size(),"traits":owned.size(),
        "visits":p.visits.filter(func(id):return id.begins_with("den")).size(),
        "special":p.trophies.size(),"events":int(first_request(p)) if stage==2 else helped(p).size(),"shells":p.get("shells",[]).size(),
        "canopies":p.get("canopies",[]).size(),"bells":p.get("bells",[]).size(),"reefs":p.get("reefs",[]).size(),"voices":calls_heard(p),"coldlight":int(p.get("coldlight",false)),"lessons":p.get("lessons",[]).size(),
        "homeward":p.get("windBest",0),"time":int(p.bestTime>0. and p.bestTime<=22.000001),"nursery":p.nursery,
        "study":p.studies.size(),"studies":p.studies.size(),"shelters":p.shelters.size(),
        "epic":int(p.colossus>=(2 if stage==6 else 1)),"glide":floori(p.longestGlide),
        "practice":p.practiced.size(),"passage":p.stories.filter(func(s):return s.ends_with("_passage")).size()
    }
    var totals={"visits":Wild.RangeBook.HOMES.size(),"discover":Wild.book.species.size(),
        "collect":fossil_count,"traits":Wild.book.parts.size()}
    for entry in OBJECTIVES[stage]:
        var kind=entry[0]
        var total=entry[2] if entry[2] else totals[kind]
        var task=item(kind,entry[1],counts[kind],total,entry[3])
        task.icon=entry[4]
        if entry.size()>5:
            task.choice=entry[5]=="choice"
            task.optional=entry[5]=="optional"
            if task.choice and kind in PATH_GIFTS:
                task.gift=PATH_GIFTS[kind][0]
                task.perk=PATH_GIFTS[kind][1]
                task.unlocked=path_gift(p,kind)
        out.append(task)
    if stage==6:
        var mastery=item("time","Master Tide Run",int(p.tideMastered),1,
            "Finish in %d s during free roam for +%d DNA. Each gate restores Dash."%[MASTERY_SECONDS,MASTERY_DNA])
        mastery.icon="timer"
        out.append(mastery)
    var snapshot=p.milestones.get(str(stage),{})
    for row in out:
        if snapshot:row.have=snapshot.get(row.site if row.site else row.kind,row.have)
        row.chosen=row.choice and row.kind==p.first_route and completed(row)
        if stage==6:Legacies.describe(p,row)
    return out

# These small, repeatable phrases use the notes the player can answer.
# The first two intervals are a signature. Each additional round keeps
# that opening before branching to a new cadence.
const SONGS={
    "grove":["0121020","mmlmsml"],     "puffle":["0101201","msmlsms"],
    "mippit":["1200121","ssmmsml"],    "brist":["2121022","lmmlsml"],
    "nautil":["2102101","mslmssl"],    "glint":["1012102","smsmsml"],
    "pipkin":["0211120","slssmml"],    "vesper":["1120210","sslssml"],
    "cinder":["2021120","lsslmsl"],    "grazer":["2210021","lmsslml"],
    "zephyr":["1210020","ssmmssl"],    "warden":["2202102","lmslsml"],
    "solstice":["1021012","msmlssl"],  "sentinel":["2110212","lmmlmsl"],
    "leviathan":["2122010","mmlmsml"],"drifter":["1202011","ssmslml"],
    "redwind":["0120021","sslssml"],   "tallow":["2011202","mlmsmsl"],
    "reed":["0112021","ssmlssl"],      "skerry":["2100212","mslmmsl"],
    "scoria":["1002100","smslsml"],    "kite":["1020121","sslmssl"],
    "tor":["2001012","lmslmml"],       "sable":["0201211","smmslml"],
    "cairn":["2211202","lmlmsml"]
}
const BEATS={"s":.458,"m":.542,"l":.713}
const HERD_SONGS=["0102120","1210201","2012120","1121012","1022101","0021202"]

static func tune(token:int)->Array:
    if token<0:return SONGS.grove
    if token<Wild.book.species.size():
        var id=Wild.book.species[token]
        if id in SONGS:return SONGS[id]
    return [HERD_SONGS[posmod(token,HERD_SONGS.size())],"msmssml"]

static func melody(token:int,length:int,round_idx:int)->Array:
    var result=[]
    var pattern:String=tune(token)[0]
    for i in length:
        var source=i
        if round_idx>0 and i>=2:source+=round_idx
        var note=int(pattern[source%pattern.length()])
        if i>=2 and result[i-1]==note and result[i-2]==note:
            note=posmod(note+1+posmod(token+i,2),3)
        result.append(note)
    return result

static func beat(token:int,i:int,length:int,round_idx:int)->float:
    var rhythm:String=tune(token)[1]
    var base:float=BEATS[rhythm[posmod(i+round_idx,rhythm.length())]]
    if i==length-1:base=maxf(.603,base)
    return base+(.042 if Wild.settings.difficulty=="Story" else .0)
