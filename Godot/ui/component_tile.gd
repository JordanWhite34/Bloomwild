extends Button

# A click equips the part at the default mount. The studio handles drags in
# canvas coordinates, independent of the window scale and SubViewport input.
signal grabbed(tile:Button,at:Vector2)
var component:String
var carried=false
var assembly:Array=[]
var record=-1
var organ=false

func _gui_input(event:InputEvent):
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
        carried=false
        grabbed.emit(self,get_global_transform()*event.position)

func equip(editor):
    if carried:return
    if organ:editor.act("organ:"+component)
    elif record>=0:editor.act("place_craft:"+str(record))
    else:editor.act("detail:"+component)
