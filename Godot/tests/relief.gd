extends "res://tests/joints.gd"

const Field=preload("res://simulation/sculpt_field.gd")
const Physique=preload("res://actors/physique.gd")
const World=preload("res://simulation/simulation.gd")
const Builder=preload("res://actors/sculpt.gd")
var checks=0
var failures=0

func verify(ok:bool,what:String):
    checks+=1
    if ok:return
    failures+=1
    push_error("Sculpting: "+what)

func roundtrip(g:Dictionary)->Dictionary:
    var saved=JSON.stringify(g)
    verify(saved.length()<280000,"bounded blueprint")
    var copy=Design.clean(JSON.parse_string(saved))
    verify(copy.get("relief",{}).recursive_equal(g.get("relief",{}),8),"relief persisted")
    return copy

func fields():
    var original=Wild.book.base.duplicate(true)
    original.erase("relief")
    var brush=Field.new()
    brush.load_model(original)
    var g=original.duplicate(true)
    var r=Physique.new(g)
    var uv=Vector2(Field.longitude("body",.53),.25)
    var scale=Field.metric(r,0,uv)
    verify(brush.dab(0,uv,scale),"trunk stamp")
    var amount=brush.sample("body",.53,-1.,0.)
    verify(amount>.082,"trunk raised")
    verify(absf(amount-brush.sample("body",.53,1.,0.))<.0001,"paired shoulders")
    brush.save(g)
    var cloned=roundtrip(g)
    var alt=Physique.new(cloned)
    var base=r.point_on("body",.53,-PI*.5)
    var shaped=alt.point_on("body",.53,-PI*.5)
    verify(shaped.x<base.x-.03,"surface follows brush")
    verify((shaped-alt.mount("body",.53,-PI*.5).origin).length()<.0001,"grafts follow geometry")
    for level in 3:
        var mesh=Builder.new().run(cloned,level)
        var array=mesh.mesh.surface_get_arrays(0)
        var v:PackedVector3Array=array[Mesh.ARRAY_VERTEX]
        var nearest=INF
        for i in mesh.surfaces[0].end:
            nearest=minf(nearest,v[i].distance_to(shaped))
        verify(nearest<[.05,.11,.27][level],"LOD %d sculpted silhouette (%f)"%[level,nearest])
    var loaded=Field.new()
    loaded.load_model(cloned)
    verify(loaded.sheets[0]==brush.sheets[0],"exact samples")
    brush.mode="soften"
    verify(brush.dab(0,uv,scale),"soften")
    verify(brush.sample("body",.53,-1.,0.)<=amount,"smooth peak")
    brush.mode="erase"
    verify(brush.dab(0,uv,scale),"erase")
    verify(brush.sample("body",.53,-1.,0.)<.003,"restored")
    brush.mode="carve"
    brush.mirror=false
    brush.dab(0,uv,scale)
    verify(brush.sample("body",.53,-1.,0.)<-.026 and brush.sample("body",.53,1.,0.)>-.001,"independent side")
    brush.mirror=true
    brush.mode="raise"
    uv=Vector2(.413,.999)
    brush.dab(0,uv,scale)
    verify(absf(brush.sample("body",(.413-.299)/.406,.0001,-1.)-brush.sample("body",(.413-.299)/.406,-.0001,-1.))<.001,"seam")
    verify(brush.sample("body",(.413-.299)/.406,.0,-1.)<=amount+.007,"single pressure on seam")
    for pair in [0,2]:
        uv=Vector2(.423,.218)
        verify(brush.dab(pair+1,uv,Field.metric(r,pair+1,uv)),"limb stamp")
        var a=(uv.y-.5)*TAU
        verify(brush.sample("leg"+str(pair),uv.x,sin(a),cos(a))>.05,"stamped")
        verify(brush.sample("leg"+str(pair+1),uv.x,-sin(a),cos(a))>.05,"paired")
    brush.save(g)
    g=roundtrip(g)
    var fore=g.relief["3"]
    Field.fit_legs(g,false)
    verify(g.relief.has("5") and g.relief["5"]==fore and not g.relief.has("3"),"insert pair")
    Field.fit_legs(g,true)
    verify(g.relief.has("3") and g.relief["3"]==fore and not g.relief.has("5"),"remove pair")
    for zone in ["head","tail","neck"]:
        uv=Vector2(Field.longitude(zone,.53),.2)
        verify(brush.dab(0,uv,Field.metric(r,0,uv)),zone)
    verify(Field.clean({"0":"old","1":9,"4":"h1.AAAA","7":fore}).is_empty(),"invalid input")
    var mutation=g.duplicate(true)
    Design.mutate(mutation,567)
    verify(mutation.get("relief",{}).get("3")==fore,"mutation keeps artwork")
    var world=World.new()
    var species=Wild.book.bestiary.keys()[0]
    if species not in world.p.seen:world.p.seen.append(species)
    verify(world.stock.assign(world,species,g),"wild type")
    for i in 3:
        var member=world.stock.member(species,i)
        verify(member.get("relief",{}).get("3")==fore,"wild family %d"%i)
    var copy=world.stock.pack()
    world.stock.restore(world,JSON.parse_string(JSON.stringify(copy)))
    verify(world.stock.member(species,1).get("relief",{}).get("3")==fore,"family save")

func _ready():
    fields()
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    var profile=Wild.book.base.duplicate(true)
    profile.erase("relief")
    e.setup({"model":profile,"name":"Briar","owned":Wild.book.defaultParts,"dna":83},5)
    var s=e.s
    s.stopped=true
    e.act("group:Sculpt")
    await capture("clay")
    verify(s.modeling and not s.handles,"editing mode")
    var r=s.actor.r
    var u=.53
    var angle=-1.45
    var part=r.point_on("body",u,angle)
    var p=s.rig_point(part,r.binding("body",u))
    var start=s.hit(p,"ink")
    verify(start.get("surface",-1)==0,"brush ray "+str(start))
    var price=e.w.price
    var previous=e.w.prior.size()
    s.begin(p,MOUSE_BUTTON_LEFT,false,false)
    verify(s.dragging=="clay","dab")
    for i in range(1,12):s.move(p+Vector2(i*5.,-i*2.))
    await capture("clay_stroke")
    s.finish()
    await capture("clay_shape")
    verify(e.w.draft.has("relief"),"gesture saved to design")
    verify(s.actor.r.point_on("body",u,angle).distance_to(part)>.02,"point changed after drag")
    verify(e.w.price==price and e.w.prior.size()==previous+1,"one gesture one undo")
    e.act("undo")
    verify(not e.w.draft.has("relief"),"undo")
    e.act("redo")
    verify(e.w.draft.has("relief"),"redo")
    var future=e.w.draft.get("relief",{}).duplicate()
    e.act("clay:mirror")
    verify(not s.clay.tip.mirror,"toggle")
    for tool in Field.TOOLS:
        e.act("clay:"+tool)
        verify(s.clay.tip.mode==tool,"change tool")
    e.act("clay:larger")
    verify(s.clay.tip.radius>.23,"larger")
    e.act("action:Run")
    await capture("clay_run")
    verify(s.actor.r.g.get("relief",{})==future,"animation")
    e.act("clay:clear")
    verify(not e.w.draft.has("relief"),"reset relief only")
    e.act("undo")
    verify(e.w.draft.get("relief",{})==future,"undo reset")
    e.act("group:Frame")
    verify(not s.modeling,"close brush")
    print("Freehand sculpting ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))
