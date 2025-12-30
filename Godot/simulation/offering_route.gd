extends RefCounted
# An optional detour, independent of the Journey selection and personal pin.
# The pouch, rooted plants and guardian still own all costs and rewards.
const SEARCH=245.
const ARRIVE=1.55
var site=""
var plant={}
var blocked={}
var retry=.0

func clear():
    site=""
    plant={}
    blocked.clear()
    retry=.0

static func allowed(w,id)->bool:
    return id is String and id in ["ember","star"] and w.site_available(id) and w.p.stage==(3 if id=="ember" else 4)

func needed(w)->int:
    return maxi(0,int(Wild.book.trials[site].fruit)-w.player.fruits) if site else 0

func begin(w,id:String)->bool:
    if not allowed(w,id) or w.down or w.trial or w.duet or w.ranges.job or w.epic.music:return false
    if w.player.pos.distance_to(w.sites[id].pos)>4.88 or w.player.fruits>=Wild.book.trials[id].fruit:return false
    clear()
    site=id
    if not next_plant(w):
        clear()
        return false
    w.cancel_route()
    w.selected={}
    w.save()
    return true

func picking(w)->bool:
    if not site or not needed(w) or w.outing.active or w.ranges.job or w.orders.runner:return false
    return ripe(w,plant) and w.player.pos.distance_squared_to(plant.pos)<8.1*8.1

func ripe(w,f:Dictionary)->bool:
    return not f.is_empty() and w.orders.bush(f) and f.pos.is_finite() and is_same(w.orchard.by_id.get(f.id),f)

# Keep this plant while the player rounds a bend. A companion may harvest
# it first. Only do path searches when choosing a fresh target.
func next_plant(w)->Dictionary:
    if ripe(w,plant) and plant.pos.distance_squared_to(w.player.pos)<=SEARCH*SEARCH:return plant
    plant={}
    if w.clock<retry:return {}
    var choices=[]
    var here=w.player.pos
    for f in w.orchard.species.get("sunfruit",[]):
        var d=here.distance_squared_to(f.pos)
        if d<=SEARCH*SEARCH and blocked.get(f.id,.0)<=w.clock and ripe(w,f):choices.append([d,f])
    choices.sort_custom(func(a,b):return a[0]<b[0])
    if not w.navigation:w.navigation=w.Paths.new()
    for i in mini(8,choices.size()):
        var f=choices[i][1]
        var path=w.navigation.route(here,f.pos)
        if path and path.back().distance_to(f.pos)<ARRIVE:
            plant=f
            return plant
    retry=w.clock+2.
    return {}

func marker(w)->Dictionary:
    if not site:return {}
    var left=needed(w)
    var price=int(Wild.book.trials[site].fruit)
    if left:
        if w.orders.picked and w.orders.runner:
            return {"offering":site,"id":w.orders.runner.id,"pos":w.orders.runner.pos,"title":"Fruit on its way",
                "icon":"paw","color":w.SAGE,"type":w.fauna[w.orders.runner.kind].name,
                "description":"Stay nearby until your friend brings the fruit."}
        var f=next_plant(w)
        if f:
            return {"offering":site,"id":f.id,"pos":f.pos,"title":"Find %d sunfruit"%left,"icon":"fruit","color":w.GOLD,
                "type":"%s   ·   %d of %d"%[w.sites[site].title,w.player.fruits,price],
                "description":"Press F by the fruit. When you have enough, follow the trail back to the bloom."}
    var home=w.Locations.bloom(w,site)
    home.offering=site
    home.type="Waiting for ripe fruit" if left else "Offering ready"
    home.description="Try another clearing or wait for fruit to ripen." if left else "Press E at the bloom to choose a song or a fight."
    return home

func walk(w,mark:Dictionary):
    var goal=marker(w)
    if not goal or goal.id!=mark.id or goal.icon=="paw":return
    w.approach(goal.pos,{},"offering")
    if not on_course(w):
        obstructed(w)
        w.cancel_route()
        w.toast("Choose a path around this obstacle","flag",w.GOLD)

# Steer manually at any time. A companion taking the fruit or changing
# the amount in the pouch must also cancel the old Walk here command.
func on_course(w)->bool:
    if not w.route or not site:return false
    var point=w.sites[site].pos
    if needed(w):
        if w.orders.picked or not ripe(w,plant):return false
        point=plant.pos
    return w.route.back().distance_squared_to(point)<ARRIVE*ARRIVE

func obstructed(w):
    if plant and needed(w):
        blocked[plant.id]=w.clock+15.
        plant={}
        retry=.0
