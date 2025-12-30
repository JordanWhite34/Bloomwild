extends Control
const Beast=preload("res://actors/beast.gd")
const Frame=preload("res://actors/physique.gd")
const Design=preload("res://simulation/designs.gd")
const View=preload("res://ui/specimen.gd")
const Builder=preload("res://actors/sculpt.gd")
const Relatives=preload("res://simulation/breeding.gd")
var checks=0
var failures=0
var view
func verify(ok:bool,label:String):
    checks+=1
    if ok:return
    if failures<12:push_error("Browse: "+label)
    failures+=1
func render(key:String,g:Dictionary,tag:String):
    view.show_model(Builder.new().run(g,0),false,-1.366,.137)
    view.subject.forage=1.
    view.subject.animate(1.815)
    view.point_camera()
    view.render_target_update_mode=SubViewport.UPDATE_ONCE
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    view.get_texture().get_image().save_png(Wild.captures+tag+"-"+key+".png")

func examine(key:String,g:Dictionary,cohort:int):
    var b=Beast.new()
    var mesh=Builder.new().run(g,2)
    b.install(mesh)
    var r=b.r
    var browser=b.browser
    b.animate(.0)
    var start=browser.lowest_point(b)
    var min_tip=INF
    var max_tip=-INF
    var min_skull=INF
    var max_jump=.0
    var previous=start
    for i in 101:
        b.forage=smoothstep(.0,26.,i)*(1.-smoothstep(74.,100.,i))
        b.animate(.037*i)
        var tip=browser.lowest_point(b)
        max_jump=maxf(max_jump,previous.distance_to(tip))
        previous=tip
        if i in [0,50,100]:
            for bone in b.pose:verify(bone.is_finite(),"finite "+key)
        if b.forage>=.999:
            min_tip=minf(min_tip,tip.y)
            max_tip=maxf(max_tip,tip.y)
            min_skull=minf(min_skull,(b.pose[1]*r.head).y)
            for j in r.legs.size():
                var leg=r.legs[j]
                if leg.off or leg.hand:continue
                var foot=b.pose[18+j]*leg.foot
                verify(absf(foot.y-leg.foot.y)<.003,"planted "+key)
    if not cohort:print(key,"   tip  %.3f … %.3f   skull %.3f   start %.3f    stride %.3f"%[min_tip,max_tip,min_skull,start.y,max_jump])
    verify(min_tip>-.165,"mouth under ground "+key+" "+str(min_tip))
    verify(min_skull>.136,"skull under ground "+key)
    verify(max_jump<.596,"jump "+key)
    verify(max_tip<start.y*.88,"dip "+key)
    if key=="grazer":verify(min_tip<.38 and max_tip<.598,"reachable grass "+key+" "+str(min_tip))
    b.relax()
    verify(b.forage==.0,"return to standing")
    b.free()

func _ready():
    var tag="feed"
    var serial=[]
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("tag="):tag=arg.trim_prefix("tag=")
        if arg.begins_with("+"):serial.append(arg.substr(1))
    if DisplayServer.get_name()!="headless":
        view=View.new()
        add_child(view)
        view.setup()
        view.size=Vector2i(560,338)
        view.transparent_bg=false
        view.world.environment.background_color=Color("38413f")
    for id in ["hero"]+Wild.book.bestiary.keys():
        if serial and id not in serial:continue
        var g=Wild.book.base if id=="hero" else Wild.book.bestiary[id].look
        if view:await render(id,g,tag)
        else:
            for family in 3:examine(id,Relatives.relative(g,family),family)
    print("Feeding motion ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))

