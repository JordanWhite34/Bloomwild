extends Node3D
# Run with res://tests/scoop.tscn -- --qa. Saved games round-trip in memory.
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Start=preload("res://simulation/founders.gd")
const Climate=preload("res://world/climate.gd")
const Ground=preload("res://world/terrain.gd")
const Shoals=preload("res://world/shoals.gd")
const Population=preload("res://world/population.gd")
const BANK=Vector2(-4.702946,-7.987073)
const WADE=Vector2(-53.21,20.566)+Wild.Continent.BAY
var cam=Camera3D.new()
var sky=Climate.new()
var land=Ground.new()
var w:Sim
var shoals:Shoals
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error(label)

func change(detail:String):
    Wild.settings.quality=detail
    sky.quality()
    shoals.quality()

func install(world:Sim):
    if shoals:shoals.free()
    w=world
    shoals=Shoals.new()
    add_child(shoals)
    shoals.setup(w,sky,cam,land)
    w.special.scoop=shoals.try_scoop

func cast_from(at:Vector2,site:int):
    w.settle(at)
    w.player.yaw=Wild.aim(shoals.sites[site].home-at)

func top(site:int):
    var p=shoals.sites[site].home
    cam.look_at_from_position(Vector3(p.x,8.,p.y+1.4),Vector3(p.x,-.33,p.y))
    shoals.step(.0,true)

func reach():
    var s=shoals.sites[0]
    cast_from(BANK,0)
    w.player.model=Start.design("piper")
    w.refresh_stats()
    w.act("technique")
    check(w.special.active=="" and w.p.catches==0,"Starter bill needs level 2")
    w.p.stage=1
    w.p.level=2
    w.refresh_stats()
    check(w.special.active=="scoop","Level 2 bill equips Scoop")
    check(Wild.soil(BANK)>.0 and not w.b.swim,"Dry bank fixture")
    w.b.jump=.58
    w.act("technique")
    w.b.jump=.0
    check(w.cooldown.technique==.0 and not w.p.catches,"No midair cast")
    w.b.glide=true
    w.act("technique")
    w.b.glide=false
    check(w.cooldown.technique==.0 and not w.p.catches,"No gliding cast")
    w.settle(Vector2.ZERO)
    w.act("technique")
    check(w.cooldown.technique==.0 and not w.p.catches,"No out-of-range charge")
    check(not shoals.clear_cast(Vector3(-.5,-.1,.0),Vector3(.5,-.2,.0)),"Reject solid terrain")
    var checked=false
    for o in Wild.island.obstacles:
        var at=Wild.at(o)
        var y=o.top-.04
        if o.r<.44 or Wild.soil(at)>y-.6:continue
        var center=Vector3(at.x,y,at.y)
        check(not shoals.clear_cast(center-Vector3.RIGHT,center+Vector3.RIGHT),"Reject blocked sightline")
        checked=true
        break
    check(checked,"Obstacle fixture")
    cast_from(BANK,0)
    top(0)
    var active=s.count
    s.count=s.rays
    check(not shoals.try_scoop() and not w.p.catches,"Never take a Veilray")
    s.count=active

func reel():
    var s=shoals.sites[0]
    var ray=s.members[0]
    var count=s.count
    var before=s.members.slice(0,count)
    var dna=w.player.dna
    var earned=w.p.earned
    w.player.food=41.375
    # Point the lens away from the school. Neither rendering nor a
    # lucky feeding frame may be required for a stationary fisher.
    cam.look_at_from_position(Vector3(-8.,11.,-13.),Vector3(-8.,14.,-12.))
    shoals.step(.08,true)
    check(not s.active and shoals.visible_count==0,"Camera away")
    var head=shoals.mouth()
    var nearest=-1
    var optimum=Shoals.REACH
    for i in range(s.rays,s.count):
        var at=shoals.fish_point(s,i)
        if head.distance_to(at)>optimum or not shoals.clear_cast(head,at):continue
        optimum=head.distance_to(at)
        nearest=i
    check(nearest>=s.rays,"Shoreline target")
    var source=shoals.fish_point(s,nearest)
    w.act("technique")
    var spray=shoals.spray
    check(w.p.catches==1 and w.cooldown.technique==6.,"A single stationary catch")
    check("scoop" in w.p.practiced,"Proved scoop")
    check(w.player.food==63.375 and w.player.dna==dna+3 and w.p.earned==earned+3,"Meal and DNA")
    check(not w.p.eaten and not w.player.fruits and w.p.studies.is_empty(),"No sunfruit or study credit")
    check(spray.source==source and spray.style==before[nearest].style,"Same live Opalfin")
    check(s.count==count-1 and s.members.back()==before[nearest],"Remove only that swimmer")
    check(s.members[0]==ray and ray.ray,"Ray unchanged")
    check(s.resting and s.alarm==1. and s.members[s.rays].alert==1.,"Scatter remaining Opalfins")
    check(not shoals.try_scoop() and w.p.catches==1,"No duplicate during catch")
    top(0)
    shoals.step(.187)
    check(spray.hooked.visible and spray.wash.visible and w.b.eat>0,"Flight, water and bite")
    var age=spray.age
    shoals.observe=true
    shoals.step(.0,true)
    check(spray.age==age,"Photos freeze the catch")
    check(shoals.opalfins.size()==count-s.rays-1 and shoals.veilrays.size()==s.rays,"Live study subjects only")
    shoals.observe=false
    for detail in ["Performance","Balanced","High"]:
        change(detail)
        var opals=maxi(3,roundi((s.members.size()-s.rays)*shoals.density))
        check(s.count==s.rays+opals-1 and opals>=3,"Study reserve on "+detail)
        check(not s.members.slice(0,s.count).has(before[nearest]),"Catch stays absent on "+detail)
    for i in 14:shoals.step(.1)
    check(not spray.hooked.visible and not spray.wash.visible,"Spray dissipates")
    check(not shoals.try_scoop() and w.player.dna==dna+3,"No repeat on resting school")

func recovery():
    var state=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    install(Archive.unpack(state))
    var s=shoals.sites[0]
    top(0)
    check(w.p.catches==1 and w.cooldown.technique==6.,"Count and technique recovery survive reload")
    check(s.resting and s.count==s.members.size()-1 and s.glint<0,"Reload keeps the vacancy")
    w.p.elapsed+=6.
    w.cooldown.technique=.0
    w.act("technique")
    check(w.cooldown.technique==.0 and w.p.catches==1,"A reloaded school still needs time")
    cast_from(WADE,1)
    check(Wild.soil(WADE)<.0,"Wading fixture")
    w.player.food=95.
    w.act("technique")
    check(w.p.catches==2 and w.player.food==100. and w.p.shoal_rest.size()==2,"Separate grounds and capped food")
    cast_from(BANK,0)
    shoals.step(.03,true)
    check(not shoals.spray.hooked.visible,"No airborne fish after teleport")
    w.p.elapsed=Shoals.RECOVERY
    top(0)
    check(not s.resting and s.count==s.members.size() and not w.p.shoal_rest.has("0"),"First school replenishes")
    check(shoals.sites[1].resting,"Second school still resting")
    var back=s.members.back()
    check(back.previous==back.pos and shoals.room(back.pos)>=back.clearance,"Safe re-entry")
    check(shoals.try_scoop() and w.p.catches==3,"Catch after recovery")

func anatomy():
    var herd=Population.new()
    add_child(herd)
    herd.hero=Population.Beast.new()
    herd.add_child(herd.hero)
    herd.footprint.resize(6)
    for id in ["beak","sieve","pick","croc","sip","raker","beaklet"]:
        install(Sim.new())
        w.p.level=2
        var kind={"beak":"piper","sieve":"littoral","sip":"dust"}.get(id,"stalker")
        w.player.model=Start.design(kind)
        if id=="beaklet":w.player.model.decorations.append(w.Design.ornament(id,false,0))
        else:w.player.model.form.mouth=id
        w.player.model.technique="scoop"
        w.refresh_stats()
        check(w.special.active=="scoop","Equip "+id)
        cast_from(BANK,0)
        herd.hero.rebuild(w.player.model,1)
        herd.player(w,.0,true)
        shoals.fisher=herd.hero
        top(0)
        var mouth=shoals.mouth()
        var rig=herd.hero.r
        var head=herd.hero.transform*(herd.hero.pose[1]*rig.head)
        check(mouth.distance_to(head)<rig.size*rig.head_span*w.scale*1.45,"Real bill placement on "+id)
        w.act("technique")
        check(w.p.catches==1 and shoals.spray.source.distance_to(mouth)<=Shoals.REACH,"Rigged catch on "+id)
        w.b.eat=.172
        herd.player(w,.02,true)
        shoals.step(.509)
        var held=shoals.spray.hooked
        check(held.visible and w.b.eat>0. and held.position.distance_to(shoals.mouth())<.025,"Moving mouth on "+id)

func _ready():
    for node in [cam,sky,land]:add_child(node)
    cam.current=true
    sky.setup()
    sky.apply(.433,1,8.23,"meadow")
    land.relief=Wild.relief_texture()
    install(Sim.new())
    change("High")
    reach()
    reel()
    recovery()
    anatomy()
    print("Scoop %d checks, %d failures"%[checks,failures])
    get_tree().quit(1 if failures else 0)
