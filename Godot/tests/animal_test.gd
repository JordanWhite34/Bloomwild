extends Node
const Animal=preload("res://actors/sculpt.gd")
func _ready():
    for plan in Wild.book.plans:
        for i in 3:
            var now=Time.get_ticks_usec()
            var sculpt=Animal.new()
            var shape=sculpt.run(plan.model,i)
            if not shape:get_tree().quit(2);return
            var errors=0
            for j in range(0,sculpt.verts.size(),5):
                if not sculpt.verts[j].is_finite() or not sculpt.normals[j].is_finite():errors+=1
            print([plan.name,shape.verts,shape.polys,"ms",(Time.get_ticks_usec()-now)/1000.,"invalid",errors])
    get_tree().quit()

