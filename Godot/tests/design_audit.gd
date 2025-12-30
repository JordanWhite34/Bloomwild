extends Node
func _ready():
    var f=FileAccess.open(Wild.captures+"specimens.json",FileAccess.WRITE)
    var set={"original":Wild.book.base}
    for a in Wild.book.plans:set[a.mode]=a.model
    for k in Wild.book.bestiary:
        set[k]=Wild.book.bestiary[k].look
    for k in preload("res://simulation/templates.gd").FORMS:
        set[k]=preload("res://simulation/templates.gd").sculpt(k)
    f.store_string(JSON.stringify([set,Wild.book.limits,Wild.book.parts,Wild.book.noses,Wild.book.earTypes,Wild.book.patterns,Wild.book.coats,Wild.book.partNames,Wild.book.postureNames,Wild.Faces.FORMS,Wild.book.pupils]))
    f.close()
    print("Captured ",set.size()," body plans.")
    get_tree().quit()
