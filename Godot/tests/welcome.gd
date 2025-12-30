extends Control
const HUD=preload("res://ui/hud.gd")
const Opening=preload("res://ui/opening.gd")
const K=preload("res://ui/kit.gd")
const Sim=preload("res://simulation/simulation.gd")
var intro=Opening.new()
var hud=HUD.new()
var backdrop=TextureRect.new()
var checks=0
var errors=0

func test(yes:bool,text:String):
    checks+=1
    if yes:return
    errors+=1
    push_error("Welcome   "+text)

func photo(name:String):
    await get_tree().process_frame
    await get_tree().process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        test(get_viewport().get_texture().get_image().save_png(Wild.captures+"welcome-"+name+".png")==OK,"save "+name)

func _ready():
    add_child(intro)
    K.fill(intro)
    intro.completion=.56
    intro.shown=.5
    await photo("opening")
    get_viewport().transparent_bg=true
    intro.title_only=true
    await photo("title")
    intro.queue_free()
    get_viewport().transparent_bg=false
    if "--title" in OS.get_cmdline_user_args():
        hud.free()
        get_tree().quit()
        return
    backdrop.texture=Wild.plate("journey-0")
    backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
    add_child(backdrop)
    K.fill(backdrop)
    var w=Sim.new()
    w.started=true
    hud.w=w
    w.start_song({},"Echo Grove",4,3)
    add_child(hud)
    K.fill(hud)
    w.update(1.41)
    hud.tick(.06)
    await photo("listen")
    var d=w.duet
    w.update(4.)
    test(d.phase=="echo","echo")
    w.answer(d.notes[0])
    w.update(d.interval)
    w.answer(d.notes[1])
    w.update(.2)
    for zoom in [.8,1.,1.25]:
        Wild.settings.ui_scale=zoom
        for active in [false,true]:
            hud.pad=active
            hud.tick(.06)
            await photo(("pad" if active else "keys")+str(zoom))
            test(hud.hits.size()==5,"actions")
            for row in hud.hits:
                test(Rect2(Vector2.ZERO,hud.dims).encloses(row[1]),"bounds "+row[0])
                test(hud.key_at(row[1].get_center()*hud.unit)==row[0],"button "+row[0])
                for next in hud.hits:
                    if row[0]!=next[0]:test(not row[1].intersects(next[1]),"nearby "+row[0])
    hud.pad=false
    w.answer((d.notes[d.reply]+1)%3)
    hud.tick(.06)
    await photo("oops")
    test(d.phase=="oops","mistake")
    w.update(.8)
    w.replay()
    w.update(4.)
    for i in d.notes.size():
        if i:w.update(d.interval)
        w.answer(d.notes[i])
    hud.tick(.06)
    await photo("cheer")
    test(d.phase=="cheer" and d.earned,"reward")
    print("Welcome ",checks," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)

