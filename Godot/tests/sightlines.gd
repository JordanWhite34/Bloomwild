extends "res://tests/field_stream.gd"
# Verify the moving set against exhaustive projection at the borders,
# camera cuts, entrances and rotations. Carry the same simulated weather.
func survey(at:Vector2,t:int):
    var near=view.actors
    near.gather(w,at,1./60.,false)
    var cover={}
    for a in near.near_population:cover[a.id]=true
    var complete=true
    for a in w.animals:
        if a.id in cover:continue
        var span=near.distance*(2.58 if a.role=="giant" else clampf(.58+.36*a.size,.644,1.43))
        if a.pos.distance_squared_to(at)<=span*span:
            complete=false
            break
    check(complete,"complete field at "+str(at))
    var eye=Wild.point(at,.654+sin(t*.177)+t%13)
    view.cam.position=eye
    var signs=view.signs
    signs.atmos()
    var haze=true
    for c in signs.air:
        if c.kind in [0,1,4] or c.get("job",false):continue
        var span=34. if c.kind==2 else 97. if c.kind==3 else 89. if c.kind==6 else 49. if c.kind in [7,8] else 36.
        var inside=eye.distance_squared_to(c.pos)<span*span
        if inside and c.kind==2 and signs.pollinators:
            var d=minf(c.pos.distance_to(eye),Wild.pos(c.pos).distance_to(signs.pollinators.garden.observation))
            inside=smoothstep(9.,16.,d)*(1.-smoothstep(.21,.66,signs.weather.rain))>.12
        if c.obj.visible!=inside:
            haze=false
            print("Air mismatch ",c.pos," ",eye," ",c.kind," ",inside)
            break
    check(haze,"microclimate match at "+str(at))

func _ready():
    w=Sim.new()
    w.started=true
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    var peak=.0
    var peak_air=.0
    var samples=0
    var reductions=0
    var weather=0
    var origin=Wild.Continent.ENTRY
    for quality_id in ["High","Performance","Balanced"]:
        Wild.settings.quality=quality_id
        view.actors.quality()
        for i in 134:
            if i in [27,59,93,117]:
                origin=Wild.at(Wild.book.sites[Wild.book.sites.keys()[i%Wild.book.sites.size()]])
            var at=origin+Wild.dir(i*.23)*5.
            w.update(1./60.,Wild.dir(i*.21))
            survey(at,i)
            reductions+=int(view.actors.near_population.size()<w.animals.size())
            weather+=int(view.signs.near_air.size()<view.signs.air.size())
            peak=maxf(peak,float(view.actors.near_population.size())/w.animals.size())
            peak_air=maxf(peak_air,float(view.signs.near_air.size())/view.signs.air.size())
            samples+=1
    check(reductions==samples,"field is smaller than the island")
    check(weather==samples,"only local climate cells")
    survey(origin,0)
    var newcomer=w.make_animal({"kind":"puffle","x":origin.x,"z":origin.y,"yaw":.41,"size":.93,"seed":.18,"timer":1.,"id":"test_newcomer"})
    survey(origin,1)
    check(newcomer in view.actors.near_population,"visible immediately after birth")
    w.animals.erase(newcomer)
    w.actors.erase(newcomer.id)
    w.flock_revision+=1
    survey(origin,2)
    check(newcomer not in view.actors.near_population,"invisible immediately after departure")
    print("Camera samples ",samples," largest fraction of roster ",peak," air ",peak_air)
    print("Sightlines ",checks," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)

