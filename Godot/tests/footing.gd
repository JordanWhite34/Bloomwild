extends Node
const Beast=preload("res://actors/beast.gd")
const Design=preload("res://simulation/designs.gd")
const PICK=[Vector2.ZERO,Vector2(104,-21),Vector2(-61,-37),Vector2(-31,0),Vector2(36,-18),Vector2(-8,-143)]
func _ready():
    var a=Beast.new()
    add_child(a)
    a.ground_enabled=true
    var tested=0
    var worst=.0
    var exceptions=0
    for design in Wild.book.bestiary.values():
        var g=design.look.duplicate(true)
        g.decorations.append(Design.ornament("strider",true,0))
        a.rebuild(g,1)
        for scale_value in [.71,1.,2.1]:
            a.scale=Vector3.ONE*scale_value
            for at in PICK:
                if Wild.soil(at)<0:continue
                a.position=Wild.point(at)
                a.surface_y=a.position.y
                for j in 12:
                    a.rotation.y=j*PI/6.
                    a.animate(.117*j)
                    for pose in a.pose:
                        if not pose.is_finite():push_error("Non-finite at "+str(at))
                    for i in a.r.legs.size():
                        var l=a.r.legs[i]
                        if l.hand or l.off:continue
                        var toe=a.transform*(a.pose[18+i]*l.foot)
                        var error=absf(toe.y-l.foot.y*scale_value-Wild.soil(Wild.pos(toe)))
                        if error>.051:
                            if exceptions<3:print("Footing ",design.name," ",i," ",at," ",error)
                            exceptions+=1
                        worst=maxf(worst,error)
                        tested+=1
    print(tested," primary contacts, peak error ",worst," m. Above 5 cm ",exceptions)
    if worst>.05:push_error("Foot slip")
    a.queue_free()
    get_tree().quit()
