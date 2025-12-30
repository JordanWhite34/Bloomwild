extends "res://ui/ink.gd"
# Render the same living specimen used by the game at print resolution.
const View=preload("res://ui/specimen.gd")
const Sculpt=preload("res://actors/sculpt.gd")
var view:View
var ready_to_print=false
var art_only=false
var tokens=[]
var icon=false
func _ready():
    if DisplayServer.get_name()=="headless":
        get_tree().quit()
        return
    get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
    get_viewport().transparent_bg=true
    view=View.new()
    add_child(view)
    view.setup()
    view.size=Vector2i(1650,1650)
    var g=Wild.book.bestiary.solstice.look.duplicate(true)
    var artist=Sculpt.new().run(g,0)
    view.show_model(artist,true,-1.072,.176)
    view.lights[1].light_energy=1.61
    view.lights[1].light_color=Color("79e0f5")
    view.lights[0].light_energy=1.707
    view.lights[0].look_at(Vector3(.11,-.83,-.25))
    view.lights[2].light_color=Color("ffa967")
    view.lights[2].light_energy=.842
    view.world.environment.ambient_light_energy=.312
    var rng=RandomNumberGenerator.new()
    rng.seed=1238
    for i in 460:
        var a=Vector2(rng.randf()*1200,rng.randf()*1200)
        tokens.append([a,rng.randf_range(.4,2.2),rng.randf_range(.133,.77)])
    for mode in ["Starfall","Emblem","AppIcon"]:
        art_only=mode!="Starfall"
        icon=mode=="AppIcon"
        ready_to_print=true
        for i in 3:
            view.render_target_update_mode=SubViewport.UPDATE_ONCE
            queue_redraw()
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
        var frame=get_viewport().get_texture().get_image()
        if icon:
            frame.convert(Image.FORMAT_RGBA8)
            frame.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
            frame.fix_alpha_edges()
        var error=frame.save_png(Wild.captures+mode+".png")
        print("Printed ",frame.get_size()," ",error_string(error))
    print("done")
    get_tree().quit()

func _draw():
    if not ready_to_print:return
    var c=Vector2(600.,494. if not art_only else 600.)
    var pad=Rect2(0,0,1200,1200)
    if icon:
        app_icon(c)
        return
    draw_rect(pad,Color("091414"))
    draw_texture_rect(Wild.plate("starfall"),Rect2(-314,-381,1828,1828),false,Color(.34,.72,.74,.284))
    for d in tokens:draw_circle(d[0],d[1],Color(AU,d[2]*.67),true,-1.,true)
    if art_only:
        draw_set_transform(Vector2(-225.,-225.),0.,Vector2.ONE*1.375)
    for i in range(6,0,-1):
        var radius=334.+i*39.
        arc(c,radius,Color(AU,.23-.016*i),1.,1.61)
    arc(c,452.,Color("9587649c"),.697,2.,2.576)
    arc(c,427.,Color("ceb27c69"),.324,3.13,-.692)
    var radius=362.
    var deep=Color("0e2829")
    circle(c,radius,deep)
    disc(Wild.plate("starfall"),c,radius,Vector2(.496,.5),.417,-.23,Color(.832,.9,.76,.667))
    circle(c,radius,Color("0a383850"))
    for j in 120:
        var n=Vector2.UP.rotated(j*TAU/120.)
        draw_line(c+n*369.,c+n*(384. if j%5 else 394.),Color(AU,.513 if j%5 else .817),1.9,true)
    arc(c,radius,Color("ecc582"),1.,3.)
    arc(c,402.,Color("e2b476"),1.,1.7)
    for j in 4:
        var n=Vector2.UP.rotated(j*TAU/4.)
        tile(c+n*402.,10.,AU,VOID,1.56)
    var photo=view.get_texture()
    disc(photo,c,radius-4.,Vector2(.499,.5),.466,.0,Color.WHITE)
    if art_only:return
    var base=Color("0a1919")
    for j in 48:
        draw_rect(Rect2(0.,780.+8.75*j,1200.,9.12),Color(base,clampf((j-9)*.042,0.,.953)))
    for side in [-1.,1.]:
        var p=c+Vector2(0,-411.)*side
        draw_line(p,p-Vector2(0,19.)*side,Color(AU,.61),1.47,true)
        var q=Vector2(600.,1087.)
        draw_line(q+Vector2(235.*side,0.),q+Vector2(377.*side,0.),Color("cea96b"),1.8,true)
        tile(q+Vector2(235.*side,0.),5.,AU)
    spread("BLOOMWILD",600.,890.,119,IV,TITLE,8.21,1,6)
    spread("MUSIC  OF  STARFALL",600.,1061.,34,AU,NARROW,7.74,1,4)

func app_icon(c:Vector2):
    # Keep the artwork inside the macOS content area, leaving room for its shadow.
    for h in range(20,0,-1):
        slab(120-h,148-h,960+h*2,960+h*2,Color("0000000c"),Color.TRANSPARENT,224+h,0)
    for i in 12:
        var t=i/11.
        var d=i*2.17
        slab(120+d,120+d,960-d*2,960-d*2,Color("08161a").lerp(Color("194043"),t),Color.TRANSPARENT,224-i*2,0)
    var rim=style(Color.TRANSPARENT,Color("d1ead99c"),224,5,false)
    draw_style_box(rim,Rect2(120,120,960,960))
    circle(c,451,Color("071619"))
    circle(c,438,Color("ac7440"))
    circle(c,434,AU)
    circle(c,421,Color("071619"))
    circle(c,402,Color("245557"))
    disc(Wild.plate("starfall"),c,398.,Vector2(.496,.5),.417,-.23,Color(.7,.84,.8,.36))
    for j in 4:
        var n=Vector2.UP.rotated(j*PI*.5+PI*.25)
        tile(c+n*514.,42.,Color("da9b56"),Color("ffebb9"),6.)
    disc(view.get_texture(),c,398.,Vector2(.489,.492),.429)
    arc(c,401.,Color("d3a163"),1.,7.)
    arc(c,430.,Color("fff0c1"),.513,8.,-PI*1.23)

