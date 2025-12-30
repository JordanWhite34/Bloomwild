extends "res://tests/faces.gd"
const Forms=preload("res://simulation/templates.gd")
func _ready():
    view=View.new()
    add_child(view)
    view.setup()
    var bare=Wild.book.base.duplicate(true)
    bare.form.crown="bare"
    bare.quills=.0
    await take("part-bare",bare,true,-1.092,.25)
    for id in Forms.FORMS:
        var shape=Forms.sculpt(id)
        await take("type-"+id,shape,false,-1.246,.171)
    print("done")
    get_tree().quit()
