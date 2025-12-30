extends Node
const Beast=preload("res://actors/beast.gd")
func _ready():
    var a=Beast.new()
    add_child(a)
    var tested=0
    for design in Wild.book.bestiary.values():
        a.rebuild(design.look,1)
        for run in [0.0,1.0]:
            a.walking=1.
            a.run=run
            for j in 32:
                a.phase=TAU*j/32.0
                a.animate(j*.06)
                for mat in a.pose:
                    if not mat.is_finite():push_error("Invalid pose for "+design.name)
                for i in a.r.legs.size():
                    var leg=a.r.legs[i]
                    var toe=a.pose[18+i]*leg.foot
                    if not leg.hand and not leg.off and toe.y<-.006:push_error("Sinking foot")
                tested+=1
    a.queue_free()
    print(tested," poses tested")
    get_tree().quit()
