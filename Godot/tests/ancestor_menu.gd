extends Control
# Render the opening choices without loading the island. This also tests the
# smallest and largest logical sizes allowed by the display menu.
const Menu=preload("res://ui/hatching.gd")
const K=preload("res://ui/kit.gd")
var checks=0
var failed=0
var visual=false
func verify(ok:bool,why:String):
    checks+=1
    if not ok:
        failed+=1
        push_error(why)

func _ready():
    visual=DisplayServer.get_name()!="headless"
    var background=ColorRect.new()
    background.color=Color("353939")
    add_child(background)
    K.fill(background)
    if visual:
        var here=OS.get_environment("BLOOMWILD_LOOKDEV")
        if FileAccess.file_exists(here):
            var backdrop=TextureRect.new()
            backdrop.texture=ImageTexture.create_from_image(Image.load_from_file(here))
            backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
            backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
            add_child(backdrop)
            K.fill(backdrop)
    var menu=Menu.new()
    add_child(menu)
    menu.setup_menu()
    var original=Wild.settings.ui_scale
    for factor in [1.,1.25,.8]:
        Wild.settings.ui_scale=factor
        menu.layout()
        for id in menu.Kin:
            menu.current=id
            menu.editor.text=menu.names[id]
            menu.clock=1.2
            menu.queue_redraw()
            await get_tree().process_frame
            if visual:
                await RenderingServer.frame_post_draw
                if id in ["stalker","veil","dust"] and (factor==1. or id=="stalker"):
                    get_viewport().get_texture().get_image().save_png(Wild.captures+"opening-"+id+"-"+str(factor)+".png")
            if menu.hits.is_empty():
                await get_tree().process_frame
            verify(menu.hits.size()==11,"Opening actions")
            for row in menu.hits:
                var hit:Rect2=row[1]
                verify(hit.has_area() and Rect2(Vector2.ZERO,menu.dims).encloses(hit),"Bounded "+str(row[0]))
                verify(menu.key_at(hit.get_center()*menu.unit)==row[0],"Reachable "+str(row[0]))
                for other in menu.hits:
                    if row[0]!=other[0]:
                        verify(not hit.intersects(other[1].grow(-.25)),"Overlapping "+str(row[0])+" / "+str(other[0]))
            for line in menu.Kin[id][3].split("\n"):
                verify(menu.width(line,17,K.FONT)<=menu.panel,"Description width "+id)
            verify(menu.width("Choose your ancestor",33,K.BOLD)<menu.panel,"Header width")
            verify(menu.width(menu.Kin[id][0],29,K.BOLD)+menu.width("30 DNA left",16)+38.<menu.panel,"Species name width "+id)
    Wild.settings.ui_scale=original
    print("Opening menu ",checks," checks, ",failed," failed")
    get_tree().quit(1 if failed else 0)

