extends RefCounted
const Games=preload("res://simulation/nest_games.gd")
const Design=preload("res://simulation/designs.gd")
# Each nesting ground has its own adult population, building material and young.
const Outer=preload("res://simulation/far_shores.gd")
const FIRST_RANGES=[
    ["puffle",-10.5,9.,"Rushbank","warren"],
    ["puffle",8.,-20.,"Hollow Reed","warren"],
    ["mippit",15.,5.,"Sunspoke","bower"],
    ["brist",-9.,22.,"Two Stones","ring"],
    ["brist",14.,-20.,"The Shelf","ring"],
    ["nautil",-29.5,9.,"Brinepool","reef"],
    ["nautil",-45.,45.5,"Pearl Strand","reef"],
    ["glint",-71.,17.5,"Shell Bed","reef"],
    ["glint",-32.,56.5,"Last Sand","bower"],
    ["pipkin",-34.,-17.,"Lichen Hill","brood"],
    ["pipkin",-66.5,-50.5,"The Nursery","brood"],
    ["vesper",-26.,-53.5,"Widow’s Ledge","lair"],
    ["vesper",-82.5,-6.,"The Gullet","lair"],
    ["cinder",33.5,-23.,"Red Teeth","lair"],
    ["cinder",74.5,-6.5,"Ash Throat","lair"],
    ["grazer",28.,-9.,"Stonehorn","ring"],
    ["grazer",58.,13.,"White Fern","ring"],
    ["zephyr",-25.,-86.5,"Windward","eyrie"],
    ["zephyr",11.5,-75.5,"East Aerie","eyrie"],
    ["brist",-8.,72.,"Broken Antler","ring"],
    ["glint",28.,69.,"Siltwater","reef"],
    ["grazer",77.,-86.,"Red Scree","ring"],
    ["cinder",92.,-36.,"Ashen Mouth","lair"],
    ["pipkin",-98.,-77.,"Hanging Cap","brood"],
    ["zephyr",8.,-121.,"The Divide","eyrie"],
    ["mippit",38.,107.,"River’s End","bower"],
    ["puffle",-130.,16.,"Tangle Isle","warren"]
]
const HOMES=FIRST_RANGES+Outer.DENS
const DEN_INFO={
    "warren":"Reedhares line these shallow warrens with dry stems. Young hares flatten their ears when a hunter passes.",
    "bower":"Woven branches bend around a cradle of dry petals. The adults bring fruit to the brood at first light.",
    "ring":"A family moves heavy stones into a ring to shelter its hatchlings from the wind.",
    "reef":"Small shells and blood coral hold warmth as the tide falls. The young learn to swim here.",
    "brood":"Warm gills beneath the cap keep an even temperature through the night. Spores mark the entrance.",
    "lair":"The scrape is littered with old bones. A hunter returns to this den between patrols.",
    "eyrie":"An exposed platform faces into the wind. The first flight begins here."
}
const ENCOUNTER_RESET=66.
const TITANS={
    "sentinel":{
        "name":"Mossback","base":"grazer","role":"giant","habitat":"meadow","temper":"wary","color":"#b9cc79",
        "size":3.247,"health":421,"power":34,"speed":2.81,"notes":6,
        "description":"A solitary browser tall enough to strip the canopy. Ripe sunfruit tumble from the branches as it feeds. Approach its flank with two fruit or stand back when it stamps.",
        "gift":"Your pack recovers 50% more health while resting.",
        "palette":["#4e5540","#b4a57d","#94754b"],"prize":"branch",
        "route":[[17.,-29.],[12.,-13.],[-1.,-15.],[-7.,-35.],[9.,-38.],[22.,-31.]],
        "tuning":{"bulk":1.322,"height":1.372,"length":1.413,"head":.881,"neck":1.672,"shoulder":1.143,"haunch":1.154,"limb":1.334,"crownSize":1.287,"patternScale":.862,"motif":"saddle","back":"plates","tail":"club","mouth":"snout","coatType":"hide"},
        "display":[["bristles","neck",.561,.611,.863],["branch","head",.128,.368,.661],["gills","neck",.665,1.384,.724],["armor","body",.713,.971,.821]],
    },
    "leviathan":{
        "name":"Breakwater","base":"glint","role":"giant","habitat":"coast","temper":"wary","color":"#77e1cd",
        "size":3.644,"health":477,"power":36,"speed":2.1,"notes":6,
        "description":"This coastal giant filters tiny swimmers through its throat folds. Its forefeet rake scallops from the lagoon bed. Two sunfruit win its attention.",
        "gift":"An extra 8 food from every meal while it follows.",
        "palette":["#344e54","#9c978a","#318c80"],"prize":"gills",
        "route":[[-62.,32.],[-54.,15.],[-38.,13.],[-31.,24.],[-39.,34.],[-53.,39.],[-69.,36.]],
        "tuning":{"bulk":1.378,"height":.751,"length":1.436,"head":1.178,"neck":.713,"tailBase":1.42,"tailSize":1.232,"patternScale":.761,"motif":"marble","crown":"frills","back":"fins","feet":"six","coatType":"hide","snout":1.149,"jaw":1.178},
        "display":[["gills","neck",.446,1.282,1.149],["fins","body",.494,.58,1.146],["flippers","body",.71,1.583,1.11],["lure","head",.17,.535,.716]]
    },
    "drifter":{
        "name":"Ravel","base":"vesper","role":"rogue","habitat":"glade","temper":"hunter","color":"#df9386",
        "size":1.387,"health":184,"power":21,"speed":4.619,"notes":5,
        "description":"Ravel hides meat beneath the mooncaps near the black pools. A low growl is your warning to sidestep. Offer a sunfruit before it closes in.",
        "gift":"Your dash takes 15% less time to recharge.",
        "palette":["#342f38","#9b8472","#d06343"],"prize":"fang",
        "route":[[-23.,-9.],[-34.,-13.],[-45.,-23.],[-36.,-36.],[-24.,-39.],[-18.,-32.]],
        "tuning":{"motif":"rosettes","length":1.382,"height":.883,"crown":"ears","back":"smooth","earType":"swept","neck":.962,"brow":1.29,"jaw":1.226,"snout":1.167,"legAngle":1.314,"coatType":"fur","furLength":.64},
        "display":[["fang","head",.724,2.162,.719],["earfin","neck",.89,.698,.581],["barbs","body",.873,.443,.582]]
    },
    "redwind":{
        "name":"Sirocco","base":"zephyr","role":"rogue","habitat":"ridge","temper":"hunter","color":"#ffae59",
        "size":1.467,"health":214,"power":22,"speed":4.833,"notes":6,
        "description":"A ground hunter with vast copper wings. Look for shed flight feathers where it scatters the Highhorn herds. Watch for its charge and strike just after it lands.",
        "gift":"Every successful Bite restores 6 stamina.",
        "palette":["#934325","#d1ae75","#283338"],"prize":"talon",
        "route":[[32.,-41.],[37.,-12.],[41.,4.],[54.,3.],[68.,-19.],[63.,-34.],[46.,-55.]],
        "tuning":{"motif":"bands","posture":"raptor","height":1.237,"head":1.028,"neck":1.257,"back":"wings","crown":"horn","crownSize":.771,"legAngle":1.153,"gaze":1.212,"eyes":.791,"mouth":"beak","tailSize":1.316,"feet":"claws"},
        "display":[["feather","head",.136,.593,.882],["plumes","neck",.31,.74,.641],["spikes","body",.353,.391,.597]]
    }
}

static func register(book:Dictionary):
    for id in TITANS:
        var profile=TITANS[id].duplicate(true)
        var g=book.bestiary[profile.base].look.duplicate(true)
        g.form.coat=profile.palette[0]
        g.form.belly=profile.palette[1]
        g.form.accent=profile.palette[2]
        for key in profile.tuning:
            if key in g.form:g.form[key]=profile.tuning[key]
            else:g[key]=profile.tuning[key]
        g.iris="#e7a048" if id!="leviathan" else "#4dd4c4"
        g.decorations=[]
        for q in profile.display:
            var part=Design.ornament(q[0],true,g.decorations.size())
            part.zone=q[1]
            part.u=q[2]
            part.angle=q[3]
            part.size=q[4]
            part.tilt=-.413 if q[0] not in ["fang","lure"] else .203
            g.decorations.append(part)
        profile.look=g
        book.bestiary[id]=profile
        book.species.append(id)


const INCIDENTS={
    "stray":{
        "title":"A call in the grass","icon":"paw","task":"Find the yearling. Press Y to call.",
        "hint":"Stay within 11 m on your way back. Call the yearling if it stops to listen.",
        "brief":"A youngster is calling from the grass. Listen for its reply, then lead it home at a walk.",
        "reward":12,"seconds":93.},
    "defend":{
        "title":"Raided nest","icon":"shield","task":"Bite raiders or offer fruit with R.",
        "hint":"Bite the raiders or approach each one and offer a sunfruit. The clutch has four shells left.",
        "brief":"Two hunters are circling this nest. The adults cannot hold them off for long. You can use fruit to lure each intruder away.",
        "reward":17,"seconds":86.},
    "bloom":{
        "title":"A drift of wings","icon":"feather","task":"Walk through three pollen clouds.",
        "hint":"Walk through the hovering insects to collect their pollen.",
        "brief":"The seed flies are gathering. Catch their pollen in your coat and carry it to a nest to help the young through the night.",
        "reward":14,"seconds":64.},
    "fall":{
        "title":"Stone rain","icon":"star","task":"Press E at all three fallen stones.",
        "hint":"Follow the thin shafts of amber light and press E at each impact.",
        "brief":"Three burning fragments have landed near the nest. Cool air hardens the outer shell quickly. Dig them up before they go cold.",
        "reward":18,"seconds":83.},
    "passage":{
        "title":"Safe passage","icon":"route","task":"Lead the family to a second nest.",
        "hint":"Sing to the family. Call the hunter away or drive it back.",
        "brief":"A hunter has cut off the route to a neighboring nest.",
        "reward":20,"seconds":72.},
    "pace":{
        "title":"Running mates","icon":"paw","task":"Follow the leader out of the nest",
        "hint":"Stay within 8 m. Follow the turns and leave Dash for later.",
        "brief":"This family takes turns leading the run. Cover 40 m alongside the leader. If you fall behind it will wait for you.",
        "reward":16,"seconds":64.},
    "hush":{
        "title":"A timid greeting","icon":"sing","task":"Let the shy one find a clearing",
        "hint":"Move only while its head is down. Answer its final call with Y.",
        "brief":"Approach in three steps. Move into range while it grazes and freeze when it looks up. Answer with Y to earn its trust.",
        "reward":15,"seconds":59.}
}
const PATHS=[
    ["mippit",11,[[19.,20.],[1.,8.],[-5.,-11.],[3.,-17.],[21.,-22.],[23.,-4.]]],
    ["nautil",14,[[-47.,44.],[-35.,26.],[-42.,9.],[-64.,13.],[-71.,26.],[-58.,33.]]],
    ["grazer",9,[[49.,-58.],[31.,-47.],[32.25,-39.5],[19.,-38.],[29.,-8.],[47.,7.],[69.,11.],[67.,-39.]]],
    ["pipkin",9,[[-40.,-44.],[-64.,-52.],[-72.,-30.],[-51.,-17.],[-28.,-23.]]],
    ["zephyr",7,[[-34.,-96.],[-19.,-72.],[2.,-64.],[14.,-81.],[27.,-101.],[-4.,-111.]]],
    ["glint",12,[[16.,84.],[23.,63.],[30.,66.],[40.,74.],[25.,101.],[4.,127.],[7.,100.]]],
    ["brist",8,[[94.,-42.],[115.,-32.],[118.,-25.],[99.,-12.],[97.,-21.]]],
    ["vesper",4,[[-98.,-56.],[-71.,-71.],[-89.,-89.],[-103.,-95.],[-99.,-67.]]]
]+Outer.CIRCUITS
const TITAN_COL=Color("edbc7a")
const DANGER=Color("e79979")
const WILD_GREEN=Color("98dbc0")
var dens:Dictionary={}
var rares:Dictionary={}
var tracks=preload("res://simulation/rare_tracks.gd").new()
var passage=preload("res://simulation/passage.gd").new()
var inlets=preload("res://simulation/inlets.gd").new()
var migration=preload("res://simulation/migration.gd").new()
var flocks:Array=[]
var job:Dictionary={}
var offer:Dictionary={}
var stream:RandomNumberGenerator=RandomNumberGenerator.new()
var age=0.
var next=14.
var pulse=.0
var season=0
var last_seen=""
var revealed={}
var trail_blips=[]
var stampede=.0
var surge:Dictionary={}
var comet:Dictionary={}
var migrate_time=0.
var giant_clock=.0
var status_days={}
var young_count=0
var nearest_den:Dictionary={}
var ids=[]
var available_jobs={}
var history=[]
var overnight=""

func point(pair:Array)->Vector2:
    return Vector2(pair[0],pair[1])*8.

func spawn(w,kind:String,id:String,pos:Vector2,k:float,role:String)->Dictionary:
    var a=w.make_animal({"id":id,"kind":kind,"x":pos.x,"z":pos.y,"yaw":stream.randf_range(-PI,PI),
        "size":k,"seed":stream.randf(),"timer":stream.randf_range(.374,3.76)})
    a.role=role
    return a

func setup(w):
    stream.seed=837264
    # Reserve the existing random draws for the old dens, wanderers and
    # migration routes so each original resident retains its size and coat.
    var after_first:int=0
    for i in HOMES.size():
        if i==FIRST_RANGES.size():
            after_first=stream.state
            stream.seed=9043791
        var src=HOMES[i]
        var k=src[0]
        var id="den"+str(i)
        ids.append(id)
        var p=Wild.Continent.home(i,src)
        var a=stream.randf_range(0,TAU)
        var den={"id":id,"pos":p,"kind":k,"tag":"den","variant":src[4],"title":src[3],"angle":a,"adults":[],"young":[],"born":.0}
        dens[id]=den
        var info=w.fauna[k]
        if info.temper=="hunter":den.carnivore=true
        for beast in w.animals:
            if beast.kind!=k or beast.role!="wild" or beast.den!="":continue
            var d=p.distance_to(beast.home)
            if d<8.85:
                beast.den=id
                den.adults.append(beast.id)
        for j in maxi(1,3-den.adults.size()):
            var origin=p+Wild.dir(a+j*2.43)*stream.randf_range(2.301,3.866)
            var parent=spawn(w,k,id+"p"+str(j),Wild.resolve(origin,.66,.1),info.size*stream.randf_range(.853,1.171),"wild")
            parent.den=id
            den.adults.append(parent.id)
        for j in (2 if info.temper=="gentle" or i%3==0 else 1):
            var origin=p+Wild.dir(a+j*2.431)*1.91
            var chick=spawn(w,k,id+"y"+str(j),Wild.resolve(origin,.297,0),info.size*stream.randf_range(.396,.504),"young")
            chick.den=id
            chick.order=j
            den.young.append(chick.id)
            young_count+=1
    stream.state=after_first
    for k in TITANS:
        var data=TITANS[k]
        var a=spawn(w,k,"roam_"+k,point(data.route[0]),data.size,data.role)
        # Mossback begins within reach of a laden rosewood and Ravel
        # picks up a scent a few paces short of a mooncap. Their feeding
        # ranges remain in metres as the survey grows.
        if k=="sentinel" or k=="drifter":
            a.pos=Vector2(6.42,-38.264)*8. if k=="sentinel" else Vector2(-181.785,-67.632)
            a.home=a.pos
            a.y=Wild.floor_at(a.pos)
            a.ground=a.y
        a.goal=point(data.route[1])
        a.route_index=1
        a.yaw=-.317 if k=="sentinel" else -2.72 if k=="drifter" else Wild.aim(a.goal-a.pos)
        a.timer=8.21 if k=="sentinel" else .0
        a.patrol=0.
        rares[k]=a
    var after_routes:int=0
    for route in PATHS:
        if flocks.size()==PATHS.size()-Outer.CIRCUITS.size():
            after_routes=stream.state
            stream.seed=12794993
        var flock={"kind":route[0],"path":route[2],"size":route[1],"units":[],"mid":point(route[2][0]),"heading":0.,
            "start":stream.randf_range(0.,89.),"rate":stream.randf_range(.36,.548),"flee_time":0.,"mood":"drift"}
        if route[0]=="mippit":flock.start=53.41
        # On the first crossing the Highhorns pass below Sirocco's perch.
        if route[0]=="grazer":
            var pass_point=point(flock.path[1])
            flock.start=point(flock.path[0]).distance_to(pass_point)+pass_point.distance_to(point(flock.path[2]))-.84
        flock.band=flocks.size()
        flock.length=total_length(flock.path)
        flock.origin=flock.start
        flock.trip={}
        flock.rest=.0
        flock.watch=.0
        var info=w.fauna[route[0]]
        for j in route[1]:
            var a=spawn(w,route[0],"migration_"+str(flocks.size())+"_"+str(j),flock.mid,info.size*stream.randf_range(.681,1.072),"migrant")
            a.order=j
            var spacing=Vector2(2.799,2.843)*maxf(.913,info.size)
            var across=j%4
            var along=floori(j/4.)
            a.offset=Vector2(across-1.5,along-1.)*spacing+Vector2(stream.randf_range(-.867,.871),stream.randf_range(-.817,.897))
            a.band=flocks.size()
            flock.units.append(a.id)
        flocks.append(flock)
    stream.state=after_routes
    position_flocks(w,.0,true)
    inlets.populate(w)
    init_offers(w)

func scheduled(id:String,cycle:int)->String:
    var i=HOMES.size()+int(id.trim_prefix("settlement")) if id.begins_with("settlement") else int(id.trim_prefix("den"))
    var idx=posmod(i*7+cycle,4)
    if cycle==0 and i in [0,1,2]:idx=[0,2,1][i]
    var type=INCIDENTS.keys()[idx]
    if (dens[id].kind in ["cinder","vesper"] or dens[id].get("carnivore",false)) and type=="defend":type="fall"
    return Games.scheduled(id,cycle,type)

func init_offers(w):
    available_jobs.clear()
    for id in dens:
        if status_days.get(id,-1)!=w.days:available_jobs[id]=scheduled(id,season)

# A request accepted before midnight is still playable when its time
# runs out. Keep that family's request until it is solved or day changes
# again. Overnight saves restore the offer, never a half-spawned encounter.
func new_day(w):
    season=w.days-1
    history.clear()
    last_seen=""
    offer={}
    overnight=""
    init_offers(w)
    if job:resume_request(w,job.id,job.type)

func resume_request(w,id,type):
    if season<1 or not id is String or not type is String or id not in available_jobs:return
    if type=="passage":
        if w.p.stage<1 or id not in passage.TRAILS or id in passage.settlers:return
    elif type!=scheduled(id,season-1):return
    overnight=id
    available_jobs[id]=type

func locate(f:Dictionary,t:float):
    var left=fposmod(t,f.length)
    var a=point(f.path[0])
    for j in f.path.size():
        var v=point(f.path[(j+1)%f.path.size()])
        var d=a.distance_to(v)
        if left<d:
            f.mid=a.move_toward(v,left)
            f.heading=Wild.aim(v-a)
            break
        left-=d
        a=v

func position_flocks(w,dt:float,force=false):
    migrate_time+=dt
    var at:Vector2=w.player.pos
    var active=w.ACTIVE_RADIUS*w.ACTIVE_RADIUS
    var outside=w.orders.UNSEEN*w.orders.UNSEEN
    migration.joined=-1
    migration.welcome=maxf(.0,migration.welcome-dt)
    for f in flocks:
        f.rest=maxf(.0,f.rest-dt)
        if force and dt>.0:
            if f.trip:f.rest=migration.REST
            f.trip={}
            f.watch=.0
        if f.trip:
            f.start=fposmod(f.start-dt*f.rate,f.length)
        elif f.flee_time>0.:
            f.start=fposmod(f.start+3.41*minf(f.flee_time,dt),f.length)
        f.flee_time=maxf(.0,f.flee_time-dt)
        f.mood="bolt" if f.flee_time>0. else "drift"
        var t=f.start+migrate_time*f.rate
        locate(f,t)
        if f.trip or (not force and f.rest<=.0 and at.distance_squared_to(f.mid)<migration.NEAR*migration.NEAR):
            migration.advance(w,f,dt,force)
        else:f.watch=.0
        var danger=not force and (w.b.dash>0. or w.b.bite>0.) and at.distance_squared_to(f.mid)<42.
        if danger and f.flee_time<=0.:
            scatter(w,f)
        for id in f.units:
            var animal=w.actors[id]
            if animal.ally or animal.mode=="dead":continue
            var pt:Vector2
            if f.trip:pt=migration.target(f,animal)
            else:
                var phase=animal.seed*14.12
                pt=f.mid+animal.offset.rotated(-f.heading)+Vector2(cos(t*.319+phase),sin(t*.523+phase))*.882
            animal.home=pt
            # Only move an animal directly while both positions are
            # out of view. In the outer band, plan one short stride.
            var d:float=animal.pos.distance_squared_to(at)
            if force or (d>outside and animal.pos.distance_squared_to(pt)>6.25 and at.distance_squared_to(pt)>outside):
                animal.pos=Wild.resolve(pt,.431*animal.size,Wild.floor_at(pt)+.16)
                animal.y=Wild.floor_at(animal.pos)
                animal.ground=animal.y
                animal.yaw=f.heading
                animal.erase("far_step")
            elif d>active and (d<=outside or at.distance_squared_to(pt)<=outside):
                migration.far_stride(w,animal,pt,f)
            if animal.mode not in ["bolt","stalk"]:animal.goal=pt

func total_length(path:Array)->float:
    var length=.0
    for j in path.size():length+=point(path[j]).distance_to(point(path[(j+1)%path.size()]))
    return length

func scatter(w,f:Dictionary):
    migration.scatter(f)
    f.mood="bolt"
    f.flee_time=6.138
    if f.mid.distance_squared_to(w.player.pos)>270:return
    stampede=4.5
    w.sound("herd",.893,.624,f.mid)
    w.toast(w.fauna[f.kind].name+" herd is running","run",TITAN_COL)
    for id in f.units:
        var x=w.actors[id]
        if x.mode=="dead" or x.ally:continue
        x.alert=1.34
        x.sing=stream.randf_range(0.,.75)

func steer(w,a:Dictionary,d:float,info:Dictionary,dt:float)->bool:
    if a.role=="wild":return (a.has(&"inlet") or a.has(&"wading")) and inlets.steer(w,a,d,dt)
    if a.role=="young":
        var home=dens.get(a.den)
        if not home:return false
        var active=job.get("chick")==a.id
        var goal=home.pos
        if active:
            Games.lead_young(w,job,a,d,dt)
            return true
        if home.adults.size():
            var mother=w.actors.get(home.adults[a.order%home.adults.size()],{})
            if w.live(mother) and not mother.ally and mother.pos.distance_to(home.pos)<6.27 and not w.night:
                goal=mother.pos
        var offset=Wild.dir(a.seed*9.232+sin(age*.42+a.seed))*(1.132+1.013*a.seed)
        if w.night:offset*=.467
        goal+=offset
        if a.pos.distance_to(goal)>1.082:
            a.mode="walk"
            w.walk(a,Wild.aim(goal-a.pos),minf(3.741,info.speed*(1.451 if a.pos.distance_to(goal)>3.6 else .719)),dt)
        else:
            a.mode="sleep" if w.night else "graze"
            w.idle(a,dt)
        return true
    if a.role=="migrant":
        var f=flocks[a.band]
        if f.trip:
            migration.steer(w,a,f,dt)
            return true
        var sprint=f.flee_time>0.
        var follow=a.pos.distance_to(a.goal)
        if follow>1.13 or sprint:
            a.mode="migrating"
            w.walk(a,Wild.aim(a.goal-a.pos),minf(5.129 if sprint else 3.737,follow*(.927 if sprint else .714)+.079),dt)
        else:
            a.mode="graze" if not w.night else "idle"
            w.idle(a,dt)
        return true
    if a.role in ["giant","rogue"]:
        if tracks.steer(w,a,d,info,dt):return true
        a.patrol+=dt
        var path=TITANS[a.kind].route
        if a.pos.distance_to(a.goal)<2.128 or a.stuck>.465 or a.patrol>32.:
            # Clear the last leg's obstruction. Otherwise each idle frame
            # rolls another waypoint and the resting timer never runs out.
            a.stuck=.0
            a.yaw=wrapf(a.yaw,-PI,PI)
            a.route_index=(a.route_index+1)%path.size()
            a.goal=point(path[a.route_index])
            a.timer=stream.randf_range(2.414,8.611)
            a.patrol=.0
        a.home=a.pos
        if a.timer>0 or d<a.size*1.48 and a.role=="giant":
            a.mode="graze" if a.role=="giant" and d>4.7 else "idle"
            w.idle(a,dt)
            if d<9.:a.yaw=lerp_angle(a.yaw,Wild.aim(w.player.pos-a.pos),1.-exp(-dt*.792))
        else:
            a.mode="migrating"
            var old=floori(a.stride/PI)
            w.walk(a,Wild.aim(a.goal-a.pos),info.speed*(.613 if a.role=="giant" else .684),dt,1.769)
            if a.role=="giant" and old!=floori(a.stride/PI) and d<34.:
                var location=a.pos+Wild.dir(a.yaw)*a.size*.61
                w.pop(location,"dust",9,.254)
                w.sound("giant",1.-a.seed*.19,clampf(1.-d/38.,.25,1.),location)
                if d<10.:w.emit("shake",{"force":.043})
                if d<8.41:w.ring(location,Color("e5b982"),a.size*.794,1.056)
        return true
    if a.role=="raider":
        if a.has("ambush"):
            passage.stalk(w,a,dt)
            return true
        var nest=job.get("home",{})
        if nest.is_empty():return false
        var delta=a.pos.distance_to(nest.pos)
        if delta<1.691:
            a.mode="raid"
            w.idle(a,dt)
            if a.hit_cd<=0:
                a.hit_cd=6.16
                a.bite=.381
                # A guardian at the clutch can turn away a raider without
                # hunting it, even after befriending every native hunter.
                if w.player.pos.distance_squared_to(nest.pos)<=3.*3. and w.special.block(w,a.pos):
                    w.calm(a)
                    a.retreat=5.15
                    a.mode="bolt"
                    a.goal=nest.pos
                    w.toast("Egg protected","shield",WILD_GREEN)
                    return true
                job.shells-=1
                w.pop(nest.pos,"hit",7)
                w.sound("chomp",1.1,.53,nest.pos)
        else:
            a.mode="walk"
            w.walk(a,Wild.aim(nest.pos-a.pos),.916,dt)
        return true
    return false


func visit(w,den:Dictionary):
    if job.get("type")=="stray" and job.started and den.id==job.id:
        Games.call_young(w,job)
        return
    if job.get("type")=="passage" and den.id in [job.id,job.dest.id]:
        passage.call_family(w)
        return
    if not w.trial.is_empty() or w.battle>0:
        w.toast("Clear the danger to inspect this nest","alert",DANGER)
        return
    w.reached_object(den)
    var first=not den.id in w.p.visits
    var gift=false
    w.announce(den.kind)
    if first:
        w.p.visits.append(den.id)
        if w.colony.honor(den.kind):w.gain(3,den.pos)
        # A first visit counts with a full pouch too. A managed herd's
        # reusable slot can never mint fruit by moving or resettling.
        if w.player.fruits<9 and w.Shelters.permanent(w,den.id) and w.Journal.path_gift(w.p,"events") and not den.id in w.Journal.helped(w.p):
            gift=true
            w.player.fruits+=1
            w.toast("Nest gifts   ·   +1 sunfruit","fruit",w.GOLD)
        w.record(den.title+"   ·   Found a "+w.fauna[den.kind].name+" nest","nest")
        w.ring(den.pos,WILD_GREEN,3.16,.937)
        w.sound("reveal")
        w.save()
        w.refresh_goals()
    w.emit("den",{"id":den.id,"first":first,"nest_gift":gift})

func nourish(w,id:String):
    if not id in dens or id in w.p.kin or w.player.fruits<1:return false
    var den=dens[id]
    if w.player.pos.distance_to(den.pos)>4.32:return false
    w.player.fruits-=1
    w.p.kin.append(id)
    w.sound("friendly")
    var first=w.colony.honor(den.kind,true)
    if first:w.gain(4,den.pos)
    w.record("Fed the brood at "+den.title,"nest")
    w.pop(den.pos,"hearts",13,1.3)
    for key in den.adults+den.young:
        var a=w.actors[key]
        if a.mode=="dead":continue
        w.calm(a)
        a.tame=92.
        a.sing=.813
    den.born=4.
    w.toast("The brood knows your scent"+("   ·   +9 DNA" if first else ""),"nest")
    w.save()
    w.refresh_goals()
    return true

func find_space(w,base:Vector2,angle:float,r:float)->Vector2:
    var best=base
    var limit=INF
    for j in 22:
        var test=base+Wild.dir(angle+.201*j)*r
        var q=Wild.resolve(test,1.121,Wild.floor_at(test))
        var cost=q.distance_to(test)+.057*j+(.0 if Wild.soil(q)>.113 else 4.)
        for x in w.sites.values():
            if q.distance_to(x.pos)<3.:cost+=4.
        if cost<limit:best=q;limit=cost
        if limit<.05:break
    return best

# The time quoted at the nest is the time the family actually gets.
# Long-distance passages also allow for ground slope and the young's stride.
func allowance(id:String,type:String)->float:
    var seconds=INCIDENTS[type].seconds
    if type=="passage" and id in passage.TRAILS:
        var target=dens[passage.TRAILS[id][0]].pos
        var distance=dens[id].pos.distance_to(target)
        seconds=ceilf(maxf(seconds,32.+distance/3.317))
    return seconds*(1.24 if Wild.settings.difficulty=="Story" else .864 if Wild.settings.difficulty=="Wild" else 1.)

func begin(w,id:String,task="")->bool:
    if id not in dens or not w.trial.is_empty() or not job.is_empty() or w.down or not w.duet.is_empty():return false
    if status_days.get(id,-1)==w.days:return false
    var den=dens[id]
    if den.pos.distance_to(w.player.pos)>5.21:return false
    w.flock_revision+=1
    var type=task if task else available_jobs.get(id,"")
    if not type in INCIDENTS:return false
    var leader={}
    if type in Games.ROUTES:
        leader=Games.resident(w,den,type)
        if not leader:
            w.toast("The family needs time to return","nest")
            return false
    var family=[]
    if type=="passage":
        family=passage.family(w,id)
        if not family:
            w.toast("The family is away from the nest","nest")
            return false
    w.started=true
    w.orders.reset()
    w.cancel_route()
    w.waypoint={}
    w.selected={}
    var info=INCIDENTS[type]
    var time=allowance(id,type)
    if type=="defend" and w.special.active=="brace":
        info=info.duplicate()
        info.task="Face the raider. Brace at the eggs."
    job={"id":id,"type":type,"home":den,"info":info,"time":time,"total":time,
        "shells":4,"actors":[],"sites":[],"started":false,"count":0,"needed":1,"target":{},"grace":2.0}
    offer={}
    if leader:Games.start(w,job,leader)
    elif type=="passage":passage.start(w,job,family)
    elif type=="stray":
        var a=w.actors[den.young[0]]
        job.chick=a.id
        job.target=a
        job.actors.append(a.id)
        job.info=info.duplicate()
        job.needed=2
        job.called=.0
        job.next_turn=.0
        job.trail=[]
        job.reply_at=w.clock+.65
        job.answer=false
        w.contact_call.clear()
        a.pos=Games.lost_spot(w,den)
        a.turn=.0
        a.pace=.0
        a.y=Wild.floor_at(a.pos)
        a.ground=a.y
        a.sing=.823
        a.asleep=false
        a.mode="lost"
    elif type=="defend":
        job.needed=2
        for i in 2:
            var kind="cinder" if Wild.habitat(den.pos) in ["ridge","meadow"] else "vesper"
            var q=find_space(w,den.pos,den.angle+PI*i,14.26+2.138*i)
            var a=spawn(w,kind,"raider"+str(i),q,.876+.121*i,"raider")
            a.den=id
            a.tame=0.
            a.hit_cd=2.414
            a.hp=51.+i*7
            a.yaw=Wild.aim(den.pos-q)
            job.actors.append(a.id)
            if not i:job.target=a
    else:
        job.needed=4 if type=="bloom" else 3
        for i in 3:
            var q=find_space(w,den.pos,den.angle+i*2.119,7.343+i*3.588)
            job.sites.append({"id":"spot"+str(i),"tag":"event","pos":q,"type":type,"found":false})
            if type=="fall":
                w.pop(q,"fire",24,1.2)
                w.ring(q,TITAN_COL,2.44,1.244)
        job.target=job.sites[0]
        if type=="fall":
            comet={"pos":job.sites[2].pos,"time":1.48}
            w.sound("rumble",1.174)
    w.banner(info.title,job.info.task,info.icon)
    w.sound("chime")
    w.context()
    return true

func active_site(q:Dictionary)->bool:
    if q.get("tag")!="event" or q.get("found") or not job:return false
    # Spots share IDs across encounters. An old click must not be credited
    # toward a new request, even if both stones fell at the same location.
    for site in job.sites:
        if is_same(site,q):return true
    return false

func touch(w,q:Dictionary):
    if not active_site(q):return
    if q.type=="bloom":
        w.pop(q.pos,"pollen",17,1.1)
        w.sound("trill",1.+job.count*.133,.736)
    else:
        w.pop(q.pos,"fire",15,1.)
        w.sound("dig",.781)
        w.b.eat=.514
    q.found=true
    job.count+=1
    job.sites.erase(q)
    w.ring(q.pos,WILD_GREEN,2.486,.73)
    w.selected={}
    if not job.sites.is_empty():job.target=job.sites[0]
    elif job.type=="bloom":
        job.started=true
        job.target=job.home
        w.toast("Carry the pollen back to the nest","nest")
    else:finish(w,true)

func distract(w,a:Dictionary):
    if a.role!="raider" or job.get("type") not in ["defend","passage"] or not w.live(a):return
    if w.player.fruits<1:
        w.toast("You need a sunfruit to distract it","fruit",TITAN_COL)
        return
    w.player.fruits-=1
    w.calm(a)
    # A close encounter still counts even if the hunter leaves before the next scan.
    w.p.met=maxi(w.p.met,1)
    w.announce(a.kind)
    a.tame=19.
    a.retreat=5.15
    a.mode="bolt"
    a.goal=job.home.pos
    w.pop(a.pos,"crumb",8)
    w.sound("eat")
    w.toast("The hunter is leaving","fruit",WILD_GREEN)
    w.context()

func step_job(w,dt:float):
    if job.is_empty() or not w.duet.is_empty() or w.down:return
    job.time-=dt
    job.grace-=dt
    if job.type=="passage":
        passage.step(w,job,dt)
        return
    if job.time<=0 or job.home.pos.distance_to(w.player.pos)>41.:
        finish(w,false)
        return
    match job.type:
        "pace","hush":Games.step(w,job,dt)
        "defend":
            if job.shells<=0:finish(w,false);return
            var best=INF
            var active=0
            for id in job.actors:
                var a=w.actors[id]
                if a.mode=="dead" or a.retreat>0:continue
                active+=1
                var d=a.pos.distance_to(w.player.pos)
                if d<best:best=d;job.target=a
            job.count=job.needed-active
            if not active:finish(w,true)
        "stray":Games.rescue(w,job)
        "bloom":
            if job.started:
                if w.player.pos.distance_squared_to(job.home.pos)<8.414:finish(w,true)
                return
            for site in job.sites:
                if w.player.pos.distance_squared_to(site.pos)<3.79:touch(w,site);break

func finish(w,won:bool,notify=true):
    if job.is_empty():return
    w.flock_revision+=1
    var done=job
    var info=done.info
    var den=done.home
    if done.type=="defend":w.broods.end_raid(w,done)
    if done.type in Games.ROUTES:Games.finish(w,done,won)
    if done.type=="passage":
        passage.finish(w,done,won,notify)
        notify=false
    job={}
    w.cancel_route()
    w.selected={}
    var hunt_bonus=0
    for id in done.actors:
        var a=w.actors[id]
        if a.role=="raider":
            if won and a.mode=="dead" and a.has("after_dark"):
                hunt_bonus+=w.credit_hunt(a,a.after_dark)
            if w.focus.get("id")==a.id:w.focus={}
            w.actors.erase(a.id)
            w.animals.erase(a)
            w.flock_revision+=1
            a.mode="dead"
        elif a.role=="young" and not won:
            a.pos=den.pos+Wild.dir(den.angle)*1.754
            a.ground=Wild.floor_at(a.pos)
            a.y=a.ground
            a.mode="idle"
    if not won:
        if notify:w.toast("The moment passed. Return to "+den.title+" to retry.","nest",TITAN_COL)
        w.context()
        return
    status_days[done.id]=w.days
    if done.id==overnight:overnight=""
    available_jobs.erase(done.id)
    var token=done.id+"_"+done.type
    var first=not token in w.p.stories
    if first:w.p.stories.append(token)
    w.p.events+=1
    w.record(info.title+"   ·   "+den.title,info.icon)
    w.heal(24)
    var room=w.player.fruits<9
    w.player.fruits=mini(9,w.player.fruits+1)
    var reward=payment(w,done.type,first)
    w.gain(reward,den.pos)
    w.b.happy=1.67
    w.b.peace=4.18
    w.battle=.0
    w.pop(den.pos,"stars",24,1.241)
    w.ring(den.pos,WILD_GREEN,4.91,1.218)
    w.sound("win")
    var gift="1 sunfruit   ·   " if room else ""
    if done.type=="passage":
        w.banner("Settled at "+den.title,"+%d DNA   ·   %sBoth nests trust you"%[reward,gift],"nest")
    else:
        var headline=den.title+" welcomes you" if done.type in Games.ROUTES else den.title+" is safe"
        w.banner(headline,"+%d DNA   ·   %s%s"%[reward+hunt_bonus,gift,info.title],info.icon)
    w.save()
    w.checkpoint()
    w.context()

# A request pays in full the first time at each nest. The same favor on a
# later day is worth half, and the fruit and healing stay the same.
static func payment(w,type:String,first:bool)->int:
    return ceili(INCIDENTS[type].reward*(1. if first else .5))*(2 if w.instinct("tracker") else 1)

func reveal(w,a:Dictionary,action:String):
    if a.kind not in TITANS or a.kind in w.p.trophies:return
    w.p.trophies.append(a.kind)
    var info=TITANS[a.kind]
    var key="part_"+info.prize
    var reward=32 if a.role=="giant" else 21
    if not key in w.player.owned:
        w.player.owned.append(key)
    else:reward+=int(Wild.book.parts[key].price)
    w.gain(reward,a.pos)
    w.record(info.name+"   ·   "+action,"trophy")
    w.banner(info.name+"   ·   "+action,"+%d DNA   ·   %s available in Parts"%[reward,Wild.book.parts[key].title],"trophy")
    w.refresh_goals()
    w.save()

func marker(w)->Dictionary:
    if job.is_empty():return {}
    var a=job.target
    if a.is_empty():return {}
    var label=job.info.title
    match job.type:
        "stray":label="Return to the nest" if a.tag=="den" else "Lost yearling"
        "fall":label="Star fragment"
        "bloom":label="Deliver pollen" if job.started else "Pollen cloud"
        "defend":label="Nest raider"
        "passage","pace","hush":label=job.label
    return {"pos":a.pos,"id":a.id,"title":label,"icon":job.info.icon,"color":WILD_GREEN}

# A discovery can wait behind several attacks. Keep the advice only
# while this animal is nearby and a peace offering would still help.
func can_introduce(w,kind:String)->bool:
    var a=rares.get(kind,{})
    if not a or a.mode=="dead" or a.ally or a.tame>0 or kind in w.p.friendships:return false
    return a.pos.distance_squared_to(w.player.pos)<=ENCOUNTER_RESET*ENCOUNTER_RESET

func update(w,dt:float):
    age+=dt
    inlets.step(dt)
    migration.breathe(w,dt)
    tracks.update(w)
    pulse-=dt
    stampede=maxf(.0,stampede-dt)
    if not comet.is_empty():
        comet.time-=dt
        if comet.time<=0:comet={}
    for den in dens.values():
        if den.born>0:den.born=maxf(0.,den.born-dt)
    if season!=w.days-1:new_day(w)
    step_job(w,dt)
    if pulse>.0:return
    var interval=.25-pulse
    pulse=.25
    position_flocks(w,interval)
    nearest_den={}
    var dist=INF
    for id in dens:
        var den=dens[id]
        var gap=w.player.pos.distance_squared_to(den.pos)
        if gap<dist:dist=gap;nearest_den=den
    if dist<55. and nearest_den.id not in revealed:
        revealed[nearest_den.id]=true
        if job.is_empty() and w.trial.is_empty():
            w.toast(nearest_den.title+"   ·   "+w.fauna[nearest_den.kind].name+" nest","nest")
    for k in rares:
        var a=rares[k]
        if a.mode=="dead" or a.ally:continue
        var d=w.player.pos.distance_to(a.pos)
        var giant=a.role=="giant"
        if d<(20.6 if giant else 12.31) and not k in revealed and w.trial.is_empty() and can_introduce(w,k):
            revealed[k]=true
            var hint="Offer fruit or evade its charge"
            if giant:hint="Offer two sunfruit or keep your distance"
            elif w.form.crown=="antlers":hint="Sing to it or evade its charge"
            w.banner(TITANS[k].name+"   ·   "+("Giant" if giant else "Rogue"),hint,"mountain" if giant else "alert",k)
            w.sound("giant" if giant else "warn",.719,.614,a.pos)
            w.record("Encountered "+TITANS[k].name,"paw")
        if d>ENCOUNTER_RESET:revealed.erase(k)
        if d>38. or a.tame>0 or a.kind in w.p.friendships:continue
        for f in flocks:
            if f.mid.distance_to(a.pos)<7. and f.flee_time<=0.:scatter(w,f)
    if job or w.trial or w.duet or w.battle>0. or w.epic.active or w.down:
        offer={}
        return
    if not offer.is_empty():
        offer.time-=interval
        var current=available_jobs.get(offer.id,"")
        if not current or offer.title!=INCIDENTS[current].title or offer.time<=0 or offer.pos.distance_to(w.player.pos)>offer.get("reach",70.):offer={}
    next=maxf(.0,next-interval)
    # Let the short departure call finish. An accepted task or a
    # pre-existing invitation is never cancelled by nearby wildlife.
    if migration.welcome<5.4:
        passage.invite(w)
        if not offer and next<=0.:invite(w)

func far_calls(w)->bool:
    return w.p.finished and w.Journal.helped(w.p).size()>=5

func resume_offer(w,id:String,time:float):
    var den=dens[id]
    var type=available_jobs[id]
    var reach=110. if far_calls(w) else 70. if type=="passage" else 86.
    if den.pos.distance_to(w.player.pos)>reach:return
    if type in Games.ROUTES and not Games.resident(w,den,type):return
    var info=INCIDENTS[type]
    offer={"id":id,"title":info.title,"time":time,"pos":den.pos,"icon":info.icon,"reach":reach}
    last_seen=id

# A running player passes most nesting grounds in only a few seconds.
# Keep listening after the cooldown until a suitable brood comes in range.
# The invitation never changes the map pin or starts the encounter.
func invite(w):
    if w.p.stage<1 or w.b.moving<.27 or w.command=="track" or w.contact_call.quiet_until>w.clock:return
    var best=INF
    var pick={}
    var facing=Wild.dir(w.player.yaw)
    var radius=96. if far_calls(w) else 70. if w.p.stage>=2 else 34.
    for id in available_jobs:
        if id==last_seen or id in history:continue
        # The crossing family has its own call and remembers that offer.
        if id in passage.TRAILS and not id in passage.settlers and w.p.elapsed>=passage.next_offer:continue
        var den=dens[id]
        var delta=den.pos-w.player.pos
        var distance=delta.length()
        if distance<=4.17 or distance>radius:continue
        if distance>24. and delta.dot(facing)<-.16*distance:continue
        var type=available_jobs[id]
        if type in Games.ROUTES and not Games.resident(w,den,type):continue
        var score=distance+(32. if id+"_"+type in w.p.stories else 0.)
        if score>=best:continue
        best=score
        pick=den
    if not pick:return
    resume_offer(w,pick.id,22.)
    history.append(pick.id)
    if history.size()>4:history.pop_front()
    next=27.+pick.angle*2.
    var adult=passage.adults(w,pick)
    if adult and adult.pos.distance_to(w.player.pos)<=39.:
        adult.sing=.77
        w.Calls.utter(w,adult,.69)
    else:w.sound("friendly",1.063,.439,pick.pos)

