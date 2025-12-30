extends Control
const Sim=preload("res://simulation/simulation.gd")
const Founders=preload("res://simulation/founders.gd")
const Panels=preload("res://ui/panels.gd")
const Archive=preload("res://simulation/archive.gd")
var w
var book=Panels.new()
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    failures+=1
    if failures<11:push_error("Crossings • "+label)

func shot(tag:String):
    if DisplayServer.get_name()=="headless":return
    for i in 3:await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image=get_viewport().get_texture().get_image()
    image.save_png(Wild.captures+"crossing-"+tag+".png")

func chart(id:String):
    var target=w.sites[id]
    book.choose_point({"pos":target.pos,"title":target.title,"color":book.JADE,"icon":"flower","type":"Ancient bloom","id":id})
    book.frame_route(target.pos)
    var trace=book.crossing
    check(trace.swimming.size()+1==trace.points.size() and trace.points.size()>1,"route samples")
    var distance=.0
    for i in range(1,book.route.size()):distance+=book.route[i].distance_to(book.route[i-1])
    check(absf(trace.foot+trace.sea-distance)<.071,"sample length")
    var count=0
    var errors=0
    for i in trace.swimming.size():
        var a=trace.points[i]
        var b=trace.points[i+1]
        var n=ceili(a.distance_to(b)/.58)
        for k in n:
            var point=a.lerp(b,(k+.5)/n)
            count+=1
            if (Wild.soil(point)<-.249)!=bool(trace.swimming[i]):errors+=1
    check(count>200 and errors<.01*count,"map follows the real shoreline")
    check(trace.points[-1].distance_to(target.pos)<.42,"every route reaches the goal")
    return trace.sea

func walk(test:String,sprint:bool):
    var goal=w.sites.grove.pos
    var start=w.player.pos
    var trace=book.crossing
    var planned=trace.foot+trace.sea
    var expected=trace.sea
    w.player.stamina=100.
    w.approach(goal)
    check(PackedVector2Array([start]+w.route)==book.route,test+" preview and actual path")
    var time=.0
    var actual=.0
    var water=.0
    var slowest=2.
    var dt=1./60.
    var last=start
    w.auto_walk=Vector2.ZERO
    w.sprinting=sprint
    for i in 14700:
        if not w.route:break
        w.clock+=dt
        w.move(dt)
        var moved=last.distance_to(w.player.pos)
        if w.b.swim:water+=moved
        actual+=moved
        time+=dt
        slowest=minf(slowest,moved)
        last=w.player.pos
        w.events.clear()
    print("Reaching the grove ",test," %.1f s %.1f m · swim %.1f m (chart %.1f m)"%[time,actual,water,expected])
    check(w.player.pos.distance_to(goal)<.45 and not w.route,test+" arrived")
    check(absf(planned-actual)<8. and absf(expected-water)<4.,test+" close to planned")
    return time

func equip(id:String,legs:String="paws"):
    w.player.model=Founders.design(id)
    w.player.model.form.feet=legs
    w.refresh_stats()
    w.settle(Vector2.ZERO)
    w.events.clear()

func tail():
    var base=Founders.design("littoral")
    var quadruped=Founders.design("stalker")
    quadruped.caudal="rudder"
    quadruped.form.tailSize=base.form.tailSize
    quadruped.tailSway=base.tailSway
    var fin=w.Design.Caudal.thrust(quadruped)
    var tail=w.Design.Caudal.thrust(base)
    var preview=w.dive.performance(base,4)
    var wading=w.swim_rate()
    var p=base.duplicate(true)
    p.caudal="taper"
    w.player.model=p
    w.refresh_stats()
    check(w.swim_rate()<wading*.89,"tail propels at surface")
    check(0.<fin and fin<tail and tail<.66,"gain scales with how the animal moves")
    var plain=w.dive.performance(p,4)
    check(preview.pace>plain.pace and preview.air==plain.air,"tail propels on a dive")
    for key in ["caudalDepth","tailSway","tailSize"]:
        p=base.duplicate(true)
        if key=="tailSize":p.form.tailSize=.486
        else:p[key]=.437
        check(w.Design.Caudal.thrust(p)<tail and w.dive.performance(p,4).pace<preview.pace,key+" matters")
    p=base.duplicate(true)
    p.form.back="fins"
    p.form.feet="webbed"
    p.caudalDepth=2.42
    p.form.tailSize=1.31
    w.player.model=p
    w.refresh_stats()
    check(w.swim_rate(true)<=2.44 and w.dive.performance(p,4).pace<=5.93,"specialists stay within caps")
    print("Viper water speed %.3f → %.3f m/s submerged, rudder %.1f%%"%[plain.pace,preview.pace,tail*100.])

func _ready():
    w=Sim.new()
    w.started=true
    w.p.level=4
    w.p.stage=3
    equip("stalker")
    add_child(book)
    book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    book.setup(w,1)
    book.show_page("map")
    await get_tree().process_frame
    var ash=chart("grove")
    var plain=book.route.duplicate()
    await shot("ash")
    var time=walk("Ash stalker",true)
    equip("stalker")
    w.player.model.form.back="fins"
    w.refresh_stats()
    var swimmer=chart("grove")
    await shot("fins")
    check(swimmer>ash+85. and plain!=book.route,"swimmer can take the inlet")
    check(walk("Fins",true)<time,"revise the route after a body change")
    equip("stalker")
    chart("grove")
    check(plain==book.route,"same path on switching back")
    equip("littoral")
    var mon=chart("grove")
    await shot("rudder")
    walk("Tide viper",false)
    check(mon>=ash,"native aquatic path")
    tail()
    book.choose_point({})
    check(book.crossing.sea==.0 and book.crossing.points.is_empty(),"no lingering legend")
    print("Crossings ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

