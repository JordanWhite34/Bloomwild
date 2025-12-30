extends "res://tests/pilot.gd"
var original_dna=0
var image0:Image
var expected=0

func point_lens(at:Vector3,yaw:float,pitch:float,distance:float,fov=39.):
    var cam=view.cam
    cam.frame_point=at
    cam.photo_yaw=yaw
    cam.photo_pitch=pitch
    cam.photo_dist=distance
    panels.photo_mods.photo_fov=fov
    update_photo()

func center(a)->Vector3:
    return Vector3(a.pos.x,a.y+1.12*a.size,a.pos.y)

func prepare(at:Vector2,ticks=0):
    if page=="photo":go_back()
    if page:recover_view()
    w.settle(at)
    w.started=true
    w.b.safe=0.
    for i in ticks:w.update(1./30.)
    w.events.clear()
    view.move(.01,true)
    begin_photo()
    panels.sky_cycle="Clear"

func select(ident:String):
    panels.journal.reviewing=ident
    finder.requested=ident
    update_photo()
    check("in frame "+ident,panels.journal.entry().get("id")==ident)
    if panels.journal.entry().get("id")!=ident:
        print("Choices ",finder.best.keys(),"  subjects ",finder.subjects.map(func(q):return q.subject))
        return
    var shot=panels.journal.entry()
    var before=w.player.dna
    print("compose ",ident," relative to ",view.cam.frame_point," yaw ",view.cam.photo_yaw)
    if ident in ["shoal","play","giant","defense","flight","home","rogue"]:await snap("camera-"+ident)
    if visual:
        key(KEY_ENTER)
        for i in 16:
            await get_tree().process_frame
            if not capturing:break
        check("saved PNG "+ident,not capturing and FileAccess.file_exists(last_photo_path))
    else:Research.file(w,shot,image0)
    expected+=Research.GUIDE[ident].pay
    var increase=Research.GUIDE[ident].pay
    if w.p.studies.size()==8:increase+=20;expected+=20
    check("paid once "+ident,ident in w.p.studies and w.player.dna==before+increase)
    check("small print "+ident,not w.p.studies.get(ident,{}).get("print","").is_empty())
    check("double shutter "+ident,Research.file(w,shot,image0)==0 and w.player.dna==before+increase)
    check("change print "+ident,Research.file(w,shot,null,true)==0 and w.player.dna==before+increase)

func test_prizes():
    var data=Archive.pack(w)
    var encoded=JSON.stringify(data)
    var reload=Archive.unpack(JSON.parse_string(encoded))
    check("eight studies",reload and reload.p.studies.size()==8)
    check("export ceiling",encoded.length()<1000000)
    for id in Research.GUIDE:
        check("portable "+id,panels.journal.photo_print(reload.p.studies.get(id,{}))!=null)
    var fake={"portrait":{"day":2,"region":"meadow","subject":"puffle","print":"UklGR"+"f".repeat(90120)},"other":123,"rogue":{"day":999,"subject":[]}}
    var clean=Research.sanitize(fake)
    check("discard arbitrary tags",clean.size()==1 and clean.portrait.print.is_empty())
    var encoded0=Research.print_photo(image0)
    var raw=Research.read_thumb(encoded0)
    if raw.size()>31:
        raw.encode_u16(26,7300)
        check("discard oversized",Research.read_thumb(Marshalls.raw_to_base64(raw)).is_empty())
    else:check("expected WebP",false)
    check("legacy saves",Research.sanitize(3)=={} and Research.sanitize({})=={})
    check("single award total",expected==100)

func flight():
    await entered_world
    manual_mode=true
    image0=Image.create(838,554,false,Image.FORMAT_RGBA8)
    image0.fill(Color("5e836d"))
    original_dna=w.player.dna
    tick(.024)
    key(KEY_J)
    await get_tree().process_frame
    hit_key(panels,"list:Studies")
    await snap("studies")
    check("open studies",page=="journal" and panels.listing=="Studies")
    for id in Research.GUIDE:
        var place=Research.target(w,id)
        check("on map "+id,place.pos.is_finite() and place.title!="")
    hit_key(panels,"study:play")
    await get_tree().process_frame
    hit_key(panels,"locate-study")
    await snap("study-map")
    check("warren map",panels.page=="map" and panels.selected_point.pos.is_equal_approx(w.ranges.dens.den0.pos))
    recover_view()
    prepare(w.ranges.dens.den0.pos+Vector2(4.6,-4.4),97)
    var young=w.animals.filter(func(a):return a.mode=="play" and a.den=="den0")
    check("sibling chase",young.size()>=2)
    if young.size()>=2:
        var mid=center(young[0]).lerp(center(young[1]),.5)
        var yaw=Wild.aim(young[1].pos-young[0].pos)+PI/2.
        for offset in [PI,-.55,.55,2.6,3.6,.0,PI]:
            point_lens(mid,yaw+offset,.432 if offset!=.0 else .81,4.035,40.)
            if "play" in finder.best:break
        for a in young.slice(0,2):
            var q=view.actors.models[a.id].beast
            var c=q.transform*(q.pose[0]*q.r.core)
            var head=q.transform*(q.pose[1]*q.r.head)
            print("hare ",a.id," at ",c," ",head," screen ",finder.screen(c)," ",finder.screen(head)," size ",finder.projected(c,q.scale.x*q.r.size)," sight ",finder.clear_ray(c)," ",finder.clear_ray(head))
        print("photo LOD ",view.actors.portrait_count," ",view.actors.models[young[0].id].lod," ",view.actors.models[young[1].id].lod)
        check("both siblings detailed",view.actors.portrait_count in [2,3] and view.actors.models[young[0].id].lod==0 and view.actors.models[young[1].id].lod==0)
        var day=w.day
        panels.photo_mods.photo_time=.96
        update_photo()
        check("pupils read photo light",view.actors.hero.darkness>.99 and view.actors.models[young[0].id].beast.darkness>.99 and w.day==day)
        panels.photo_mods.photo_time=day
        update_photo()
        await select("play")
        if visual:await snap("filed-play")
        await select("portrait")
        panels.journal.reviewing="play"
        key(KEY_G)
        var target=panels.journal.entry().at
        var pick=panels.journal.entry().id
        key(KEY_F)
        check("F focus",view.cam.frame_point.distance_to(mid)<6.)
        check("focus uses G selection",pick!="play" and view.cam.frame_point.distance_to(target)<.01)
    key(KEY_J)
    await get_tree().process_frame
    check("photo to journal",page=="journal" and not view.cam.photo and panels.listing=="Studies")
    hit_key(panels,"study:play")
    await snap("study-album")
    if panels.journal.picture:
        hit_key(panels,"enlarge")
        await snap("study-print")
        check("enlarge",panels.journal.inspecting)
        key(KEY_ESCAPE)
        check("close loupe",not panels.journal.inspecting and page=="journal")
    await get_tree().process_frame
    hit_key(panels,"study-camera")
    await get_tree().process_frame
    check("guided photo",view.cam.photo and finder.requested=="play")
    key(KEY_ESCAPE)
    check("return to guide",page=="journal")
    prepare(Vector2(-5.42,-8.25))
    var pool=view.shoals.sites[0].home
    print("pool ",pool)
    point_lens(Vector3(pool.x,-.43,pool.y),.33,1.25,7.44,48.)
    await select("shoal")
    point_lens(Vector3(pool.x,-.43,pool.y),.0,.02,23.)
    check("reject glancing water","shoal" not in finder.best)
    for id in ["giant","rogue"]:
        var a=w.ranges.rares["sentinel" if id=="giant" else "drifter"]
        prepare(a.pos+Vector2(2.,8.))
        var aim=center(a)+Vector3.UP*.238*a.size+Vector3(sin(a.yaw),0.,cos(a.yaw))*.48*a.size
        var actor=view.actors.models[a.id].beast
        var torso=actor.transform*(actor.pose[0]*actor.r.core)
        var muzzle=actor.transform*(actor.pose[1]*actor.r.head)
        # Try both sides of the actual species, from the opposite side of
        # tall grass, then from a higher angle when it feeds on the bank.
        for angle in [.193,.322,.527,.763,.944]:
            for k in [1.62,1.24,1.86,-1.26,1.57,-1.84,-1.03,.772,-.49,.31,-2.2,2.43,2.97]:
                point_lens(aim if angle==.193 else torso.lerp(muzzle,.413),a.yaw+k,angle,7.94*a.size)
                if id in finder.best:break
            if id in finder.best:break
        if not id in finder.best:
            print("Study viewpoint ",a.pos," ",actor.position," ",actor.visible," ",a.mode," ",actor.r.g.foundation)
            for at in [torso,muzzle]:
                print(at," on screen ",finder.screen(at)," clear ",finder.clear_ray(at,false,actor)," ground ",Wild.soil(Wild.pos(at))," rock ",Wild.resolve(Wild.pos(at),-.11,at.y)," leaves ",finder.garden.trace_foliage(finder.eye,at))
        await select(id)
        point_lens(center(a)+Vector3(26.,28.,.0),-.1,-.82,6.)
        check("reject empty sky "+id,not finder.best)
    w.p.level=2
    w.p.stage=1
    w.p.nursery=1
    w.refresh_stats()
    prepare(w.nest.pos+Vector2(-1.,3.))
    for j in 39:w.update(1./30.)
    view.move(.04,true)
    var cub=view.actors.family[0]
    point_lens(cub.position+Vector3.UP*.71,1.9,.345,4.15)
    print("at home ",cub.position," ",cub.visible," ",finder.clear_ray(cub.position+Vector3.UP*.6))
    await select("home")
    var eyrie=w.ranges.dens.den24
    prepare(eyrie.pos+Vector2(4.,17.))
    w.b.safe=60.
    w.actors[eyrie.adults[1]].next_flight=.0
    for i in 130:w.update(.0333333)
    var skies=w.animals.filter(func(a):return a.mode=="soar" and a.y-a.ground>1.2)
    check("natural flight",not skies.is_empty())
    if skies:
        skies.sort_custom(func(a,b):return a.pos.distance_squared_to(w.player.pos)<b.pos.distance_squared_to(w.player.pos))
        var a=skies[0]
        point_lens(center(a),a.yaw-1.26,.315,13.778)
        print("flight ",a.id," ",a.size," ",a.pos," ",center(a)," ",finder.screen(center(a))," ",finder.projected(center(a),a.size)," ",finder.clear_ray(center(a)))
        await select("flight")
    if page=="photo":go_back()
    var prev=w.p.studies
    var fresh=World.new()
    fresh.p.studies=prev
    fresh.player.dna=w.player.dna
    load_world(fresh)
    prepare(w.ranges.dens.den15.pos+Vector2(7.5,1.9),103)
    var danger=w.animals.filter(func(a):return a.mode=="guard" and a.den=="den15")
    check("nest defense",danger.size()>0)
    if danger:
        var a=danger[0]
        var aim=center(a)+Vector3.UP*.41+Vector3(sin(a.yaw),0.,cos(a.yaw))*1.148
        for angle in [-1.22,1.176,1.996,-1.794,.78,1.47]:
            point_lens(aim,a.yaw+angle,.212,10.82)
            if "defense" in finder.best:break
        await select("defense")
    test_prizes()
    key(KEY_J)
    await snap("studies-complete")
    await shutdown_test()

