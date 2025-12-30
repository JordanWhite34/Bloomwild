extends Node
const World=preload("res://simulation/simulation.gd")

func _ready():
    var w=World.new()
    var data={"dens":[],"island":[],"roamers":[],"migrations":[],"terrains":Wild.regions,"food":[],"sites":[]}
    for den in w.ranges.dens.values():data.dens.append([den.pos.x,den.pos.y,den.kind,den.id])
    for a in w.animals:
        if a.role=="wild":data.island.append([a.pos.x,a.pos.y,a.kind,a.id])
    for flock in w.ranges.flocks:
        data.migrations.append(flock.path)
    for id in w.ranges.TITANS:data.roamers.append(w.ranges.TITANS[id].route)
    for f in w.foods:data.food.append([f.pos.x,f.pos.y,f.type])
    for s in w.sites.values():data.sites.append([s.pos.x,s.pos.y,s.id])
    if Wild.test_run:
        for arg in OS.get_cmdline_user_args():
            if arg.begins_with("study="):
                var fp=FileAccess.open(arg.trim_prefix("study="),FileAccess.WRITE)
                if fp:
                    fp.store_string(JSON.stringify(data))
                    fp.close()
    print("Land survey ",data.island.size(),"  ",data.terrains,"  ",w.animals.size())
    get_tree().quit()
