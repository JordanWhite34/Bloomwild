extends Node
## Check the first ten metres of a newly hatched founder, from the
## default camera. Used to spot the exact footfalls in the field shots.
const World=preload("res://simulation/simulation.gd")
const Founders=preload("res://simulation/founders.gd")
const DT=1./30.

func _ready():
    var w=World.new()
    var g=Founders.design("stalker")
    w.player.model=g
    if not Founders.hatch(w,"stalker",g,"Veyr"):push_error("hatch failed")
    w.settle(Wild.Continent.ENTRY)
    w.player.yaw=-.476
    w.camera_yaw=-2.967
    w.camera_pitch=-.152
    w.camera_zoom=.896
    w.b.happy=1.03
    w.b.sing=.0
    w.player.health=w.health_max
    w.started=false
    w.update(.034)
    w.events.clear()
    var contacts=0
    print("Gait ",g.get("gait","base")," speed ",w.movement)
    for i in 124:
        var u=i/123.
        var impulse=smoothstep(.167,.452,u)
        w.update(DT,Vector2(.06,-1.).rotated(-w.camera_yaw)*impulse)
        for e in w.events:
            if e.event=="sound" and e.id in ["step","splash"]:
                print("Contact ",i," ",e.id," ",e.pitch," ",w.player.pos)
                contacts+=1
        w.events.clear()
    print("Foot events ",contacts," distance ",w.player.pos.distance_to(Wild.Continent.ENTRY))
    get_tree().quit(0 if contacts>=6 and contacts==w.steps_taken else 1)

