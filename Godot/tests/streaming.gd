extends Node
const Shapes=preload("res://world/field_cache.gd")
const Founder=preload("res://simulation/founders.gd")
const Population=preload("res://world/population.gd")
const World=preload("res://simulation/simulation.gd")
var checks=0
var failures=0
var max_frame=0
var sizes=[0,0,0]

func check(value:bool,message:String):
    checks+=1
    if not value:
        failures+=1
        printerr("FAILED ",message)

func warm(opt,stock)->bool:
    var started=Time.get_ticks_msec()
    while opt.native or opt.thread or opt.pending:
        var t=Time.get_ticks_usec()
        opt.pump(stock)
        max_frame=maxi(max_frame,Time.get_ticks_usec()-t)
        if Time.get_ticks_msec()-started>115000:return false
        if opt.native or opt.thread:
            # Yield the core to background workers in this headless benchmark.
            OS.delay_msec(4)
    return true

func _ready():
    var w=World.new()
    var opt=Shapes.new()
    opt.thread_mesh=not "--upload-main" in OS.get_cmdline_user_args()
    var pose=w.player.model.duplicate(true)
    var probes={}
    var at=Vector2(-72.,-3.)
    var folk="herd0"
    var sites=[at,Vector2(184.,171.),Vector2(-208.,43.),Vector2(189.,-393.),Vector2(332.,415.),Vector2(-221.,-364.)]
    var six=Founder.KIN.keys()
    var kin={"1":Founder.design("veil"),"2":Founder.design("piper")}
    var s=w.stock
    for i in 6:
        var id=w.colony.SLOTS[i]
        var aim=w.colony.propose(w,sites[i],id,103.)
        if not aim.is_finite():aim=w.colony.near_player(w,id)
        var body=Founder.design(six[i])
        check(w.colony.commit(w,id,body,"Group "+str(i),aim,{"count":2},kin if i==0 else {}),"family "+id)
        probes[id]=w.animals.filter(func(a):return a.kind==id)
        check(probes[id].size()==10,"full nest "+id)
    var all=probes[folk]
    var near=Wild.point(at)
    var far=near+Vector3(140.,.0,.0)
    opt.survey(s,all,far,131.,35.)
    check(opt.pending.size()==3,"three distant genotypes")
    opt.pump(s)
    var first=opt.working.duplicate()
    check(opt.thread!=null and first.kind==folk,"background mesh in progress")
    check(w.colony.commit(w,folk,Founder.design("littoral"),"Changed",at,{"count":2},kin),"edit while building")
    opt.survey(s,all,far,131.,35.)
    check(warm(opt,s),"complete revised batch")
    check(opt.obsolete==1,"stale result discarded")
    opt.survey(s,all,far,131.,35.)
    check(warm(opt,s),"retry obsolete requests")
    check(opt.cache.size()==3,"one body per morph")
    for b in 3:
        var result=opt.exact(s,folk,2,b)
        check(result.rig.g.cranium==s.member(folk,b).cranium and result.rig.g.form==s.member(folk,b).form,"distant anatomy")
        check(result.lod==2,"low LOD")
        sizes[2]+=result.mesh.surface_get_array_len(0)
        check(opt.choose(s,folk,1,b)==2,"upgrade without synchronous work")
    opt.survey(s,all,near+Vector3(50.,.0,.0),131.,35.)
    check(warm(opt,s),"prefetch middle level")
    for b in 3:
        check(opt.choose(s,folk,1,b)==1,"precise middle level")
        check(opt.choose(s,folk,0,b)==1,"hold transition")
        sizes[1]+=opt.exact(s,folk,1,b).mesh.surface_get_array_len(0)
    opt.survey(s,all,near,131.,35.)
    check(warm(opt,s),"prefetch close range")
    for b in 3:
        check(opt.choose(s,folk,0,b)==0,"full resolution")
        var actual=opt.exact(s,folk,0,b)
        var model=s.member(folk,b)
        var reference=Shapes.Sculpt.new().run(model,0)
        check(actual.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==reference.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],"identical editor vertices")
        sizes[0]+=actual.mesh.surface_get_array_len(0)
        check(actual.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]==reference.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES],"skin binding")
        check(actual.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]==reference.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0],"coat coordinates")
    check(opt.total==0 and opt.queued==9,"no blocking generation while approaching")
    print("Morph sizes ",sizes," vertices. Longest main thread update ",max_frame," us")
    print("Score in us for worker ",opt.longest_build,", worker mesh ",opt.upload_time,", main mesh ",opt.main_build,", publish ",opt.max_publish)
    opt.ceiling=310000
    for i in 6:
        var k=w.colony.SLOTS[i]
        opt.survey(s,probes[k],Wild.point(w.colony.places[k].pos)+Vector3(140.,.0,.0),130.,35.)
        check(warm(opt,s),"all six live households")
        opt.trim()
        for b in 3:
            check(Shapes.key(k,2,b) in opt.cache,"kept current low detail body")
    check(opt.vertices<=opt.ceiling and opt.evictions>0,"bounded cache")
    # Use a resident template that ships as an imported ArrayMesh.
    var native="puffle"
    var present=Shapes.key(native,1,0)
    opt.request(s,native,1,0,-1.)
    opt.pump(s)
    check(warm(opt,s) and present in opt.cache,"background .res")
    check(opt.cache[present].mesh.resource_path.ends_with(present+".res"),"uses matching bake")
    if native not in w.p.seen:w.p.seen.append(native)
    check(s.assign(w,native,Founder.design("veil")),"alter resident")
    opt.request(s,native,1,0,-2.)
    check(present not in opt.cache,"old bake invalidated")
    check(warm(opt,s),"native upgrade")
    check(opt.exact(s,native,1,0).rig.g.form.mouth=="shears","native changes into predator")
    opt.request(s,native,0,0,-1.)
    opt.pump(s)
    opt.stop()
    check(not opt.thread and not opt.native,"stop with generation in flight")
    check(w.player.model==pose,"player stays intact")
    print("Streaming ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))
