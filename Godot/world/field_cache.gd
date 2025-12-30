extends RefCounted
# Geometry is shared within one lineage. This queue only sees copied recipes.
# A recipe revision is checked again before publishing any pending result.
const Sculpt=preload("res://actors/sculpt.gd")
var cache={}
var versions={}
var sizes={}
var stamps={}
var stamp=0
var vertices=0
var ceiling=1950000
var pending={}
var hot={}
var obsolete=0
var queued=0
var total=0
var hit_count=0
var thread_mesh=true
var upload_time=0
var max_publish=0
var longest_build=0
var main_build=0
var evictions=0
var working={}
var thread:Thread
var disabled=false
var native=""
var native_job={}
var async_native=true
var rig_thread:Thread
var native_ready=0
var longest_fit=0

# Spread distant limb solves over the whole cycle. An anchored clock
# preserves the cadence when a frame is long or several members of the
# same flock come into view together. Camera cuts still pose immediately.
static func next_pose(now:float,interval:float,offset:float)->float:
    if interval<=.0:return now
    # Bias by one nanosecond so round-off at a phase boundary cannot
    # schedule the same stride twice on high-refresh displays.
    var phase=floor((now+.000000001)/interval-offset)+1.+offset
    return phase*interval-.000000001

static func key(kind:String,lod:int,build:int)->String:
    return kind+"_"+str(lod)+("_relative"+str(build) if build else "")

func discard(id:String):
    pending.erase(id)
    if not cache.has(id):return
    vertices-=sizes[id]
    sizes.erase(id)
    stamps.erase(id)
    cache.erase(id)

func sync(stock,kind:String)->int:
    var revision=stock.turn(kind) if stock else 0
    if revision!=versions.get(kind,0):
        for index in 3:
            for group in 3:discard(key(kind,index,group))
        versions[kind]=revision
    return revision

func accessed(id:String):
    stamp+=1
    stamps[id]=stamp

func trim():
    if vertices<=ceiling:return
    var ids=cache.keys()
    ids.sort_custom(func(a,b):return stamps[a]<stamps[b])
    for id in ids:
        if vertices<=ceiling*.854 or cache.size()<2:break
        # A large close group can exceed the target briefly. The bodies
        # already own these meshes, avoid building them again at this spot.
        if id in hot:continue
        discard(id)
        evictions+=1

# One weak entry per distinct paint layout, independent of mesh detail.
# An actor or a cached model owns its own reference. Disappearing species
# can release these 10 MiB textures even while this lineage stays loaded.
var coats={}
var coat_uploads=0
const Coat=preload("res://actors/coat_canvas.gd")

func existing(marks:Array):
    if not marks:return null
    var signature=hash(marks)
    var slot=coats.get(signature)
    if not slot:return null
    var saved=slot.get_ref()
    if saved and saved.committed==marks:return saved
    coats.erase(signature)
    return null

static func paint(data:Dictionary,needed:bool):
    var marks=data.rig.g.marks
    if needed and marks:
        var image=Coat.new()
        image.imprint(marks)
        data.ink=image

func dress(body:Dictionary,source:Dictionary):
    var marks=body.rig.g.marks
    if marks.is_empty():return
    var saved=existing(marks)
    if not saved:
        if not source.has("ink"):paint(source,true)
        saved=source.ink
        saved.publish()
        coat_uploads+=1
        if coats.size()>24:
            for k in coats.keys():
                if not coats[k].get_ref():coats.erase(k)
        coats[hash(marks)]=weakref(saved)
    body.coat_canvas=saved

func install(id:String,source:Dictionary)->Dictionary:
    if cache.has(id):return cache[id]
    var v=source.mesh.surface_get_array_len(0)
    # Interactive picking data is private to the builder. The animation
    # rig, rest coordinates and skin weights are in the mesh and rig.
    var body={"mesh":source.mesh,"lod":source.lod,"rig":source.rig}
    dress(body,source)
    cache[id]=body
    sizes[id]=v
    vertices+=v
    pending.erase(id)
    accessed(id)
    return body

static func bake(recipe:Dictionary,lod:int,resource)->Dictionary:
    if resource and resource.get_meta("blueprint","")==Wild.recipe_key(recipe):
        return {"mesh":resource,"lod":lod,"rig":Sculpt.new().rig_only(recipe,lod)}
    return {}

static func recipe_for(stock,kind:String,build:int)->Dictionary:
    if stock:return stock.member(kind,build)
    if kind in Wild.book.bestiary:return Wild.book.bestiary[kind].look
    return preload("res://simulation/stock.gd").entry(kind).look

func exact(stock,kind:String,lod:int,build:int=0)->Dictionary:
    sync(stock,kind)
    var id=key(kind,lod,build)
    if id in cache:
        accessed(id)
        return cache[id]
    if working.get("id")==id:
        collect(stock,true)
        if id in cache:return cache[id]
    if native_job.get("id")==id:
        finish_native(stock,true)
        if id in cache:return cache[id]
    var recipe=recipe_for(stock,kind,build)
    var path="res://art/population/"+id+".res"
    var source={}
    if (not stock or not stock.customized(kind,build)) and ResourceLoader.exists(path):
        source=bake(recipe,lod,load(path))
    if not source:
        total+=1
        source=Sculpt.new().run(recipe,lod)
    return install(id,source)

func request(stock,kind:String,lod:int,build:int,priority:float):
    if disabled:return
    var revision=sync(stock,kind)
    var id=key(kind,lod,build)
    if id in cache or working.get("id")==id or native_job.get("id")==id:return
    if id in pending:
        pending[id].score=minf(priority,pending[id].score)
        return
    pending[id]={"id":id,"kind":kind,"lod":lod,"build":build,"revision":revision,
        "score":priority,"wild":not stock.customized(kind,build)}

func choose(stock,kind:String,lod:int,build:int)->int:
    sync(stock,kind)
    var id=key(kind,lod,build)
    if id in cache:return lod
    # An animal that walks behind the camera may have a different visible
    # relative. A replacement must be for this exact genotype.
    for test_lod in ([1,2] if lod==0 else [2,0] if lod==1 else [1,0]):
        if key(kind,test_lod,build) in cache:
            request(stock,kind,lod,build,-142.+lod*8.)
            hot[id]=true
            hit_count+=1
            return test_lod
    if not disabled and lod!=2:
        request(stock,kind,lod,build,-156.)
        hot[id]=true
        return 2
    return lod

func survey(stock,animals:Array,focus:Vector3,span:float,close:float):
    if disabled:return
    pending.clear()
    hot.clear()
    for a in animals:
        if a.mode=="dead" and a.dead_time>=1.419:continue
        var region=Vector3(a.pos.x,a.y+a.size*1.1,a.pos.y)
        var d=focus.distance_to(region)
        if d>maxf(268.,span*2.1) and a.role!="giant":continue
        var k=a.kind
        var b=a.build
        var custom=stock.customized(k,b)
        var reach=span*(2.58 if a.role=="giant" else clampf(.58+.36*a.size,.644,1.43))
        if d>reach+(119. if custom else 28.):continue
        var body=close*clampf(.412+.681*a.size,.631,4.17)
        var face=maxf(14.,12.*a.size)
        var known=key(k,2,b) in cache or key(k,1,b) in cache or key(k,0,b) in cache
        if d>body-.5 or not known:request(stock,k,2,b,d-reach-(43. if not known else .0))
        if d<body+(64. if custom else 18.) or a.boss:
            request(stock,k,1,b,d-body-21.)
            if d<body+5.:hot[key(k,1,b)]=true
        if d<face+(22. if custom else 9.):
            request(stock,k,0,b,d-face-11.)
            if d<face+3.:hot[key(k,0,b)]=true
        if d<reach+14.:hot[key(k,2,b)]=true

static func run(model:Dictionary,lod:int,background:bool,ink=true)->Dictionary:
    # Each worker is the sole owner of a new, isolated resource. Scene
    # tree nodes and live mesh resources remain on the main thread.
    var t=Time.get_ticks_usec()
    var result=Sculpt.new().run(model,lod,false,true)
    paint(result,ink)
    result.build_us=Time.get_ticks_usec()-t
    if background:
        t=Time.get_ticks_usec()
        result=Sculpt.assemble(result)
        result.upload_us=Time.get_ticks_usec()-t
        result.erase("data")
    return result

func valid(job:Dictionary,stock)->bool:
    return job.revision==(stock.turn(job.kind) if stock else 0) and job.id not in cache

func collect(stock,force=false):
    if not thread or not force and thread.is_alive():return
    var then=Time.get_ticks_usec()
    var done=working
    working={}
    var value=thread.wait_to_finish()
    thread=null
    if value is Dictionary and (value.has("arrays") or value.has("mesh")) and valid(done,stock):
        longest_build=maxi(longest_build,value.build_us)
        if not value.has("mesh"):
            var start=Time.get_ticks_usec()
            value=Sculpt.assemble(value)
            main_build=maxi(main_build,Time.get_ticks_usec()-start)
        else:upload_time=maxi(upload_time,value.upload_us)
        install(done.id,value)
        queued+=1
    else:obsolete+=1
    max_publish=maxi(max_publish,Time.get_ticks_usec()-then)

static func prepare(recipe:Dictionary,lod:int,ink=true)->Dictionary:
    # Keep ResourceLoader ownership of the resource. The parallel work
    # fits a private copy of the genome, with no access to a live animal.
    var started=Time.get_ticks_usec()
    var data={"signature":Wild.recipe_key(recipe),"lod":lod,
        "rig":Sculpt.new().rig_only(recipe,lod)}
    paint(data,ink)
    data.fit_us=Time.get_ticks_usec()-started
    return data

func finish_native(stock,force=false):
    if not native:return
    if not force:
        if rig_thread and rig_thread.is_alive():return
        if ResourceLoader.load_threaded_get_status(native)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
    var job=native_job
    var then=Time.get_ticks_usec()
    var value=rig_thread.wait_to_finish() if rig_thread else {}
    var resource=ResourceLoader.load_threaded_get(native)
    rig_thread=null
    native=""
    native_job={}
    if not valid(job,stock):
        obsolete+=1
        return
    if not (value is Dictionary and value.has("signature")):
        # Keep the exact same format when worker creation failed.
        value=prepare(recipe_for(stock,job.kind,job.build).duplicate(true),job.lod)
    if resource and resource.get_meta("blueprint","")==value.signature:
        value.mesh=resource
        install(job.id,value)
        native_ready+=1
        longest_fit=maxi(longest_fit,value.fit_us)
    else:
        # The authored silhouette is older than this recipe. Build its
        # replacement, preserving the requested family member and range.
        job.wild=false
        pending[job.id]=job
    if not force:max_publish=maxi(max_publish,Time.get_ticks_usec()-then)

func poll(stock):
    collect(stock)
    finish_native(stock)

func pump(stock):
    poll(stock)
    if disabled or not pending or (native and thread):return
    var best={}
    var fallback={}
    for value in pending.values():
        if value.wild and async_native:
            if not native and (not best or value.score<best.score):best=value
        elif not thread and (not fallback or value.score<fallback.score):fallback=value
    if best:
        pending.erase(best.id)
        if valid(best,stock):
            var path="res://art/population/"+best.id+".res"
            if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"ArrayMesh")==OK:
                native=path
                native_job=best
                var model=recipe_for(stock,best.kind,best.build).duplicate(true)
                native_job.coat=existing(model.marks)
                rig_thread=Thread.new()
                var task=prepare.bind(model,best.lod,native_job.coat==null)
                if rig_thread.start(task,Thread.PRIORITY_LOW)!=OK:rig_thread=null
            else:
                best.wild=false
                pending[best.id]=best
    if fallback:
        pending.erase(fallback.id)
        if not valid(fallback,stock):return
        var recipe=recipe_for(stock,fallback.kind,fallback.build).duplicate(true)
        thread=Thread.new()
        working=fallback
        working.coat=existing(recipe.marks)
        if thread.start(run.bind(recipe,fallback.lod,thread_mesh,working.coat==null),Thread.PRIORITY_LOW)!=OK:
            thread=null
            working={}
            disabled=true

func stop():
    pending.clear()
    if thread:
        thread.wait_to_finish()
        thread=null
        working={}
    if rig_thread:
        rig_thread.wait_to_finish()
        rig_thread=null
    if native:
        ResourceLoader.load_threaded_get(native)
        native_job={}
        native=""

