extends RefCounted
# The map has only nine titan trees. The source list is a small selection
# of leaf tips and wood from the three full-size Blender meshes, sampled by
# Audio/highwood.py. It stays available when the renderer drops to a lower
# level of detail or the tree moves behind the camera.
const PATH="res://sound/landscape/highwood.dat"
const ANCHORS="res://sound/branches.json"
const REACH=51.7
const CUES=["wood_air0","wood_air1","wood_air2"]
var clips=preload("res://sound/foley_bank.gd").new()
var spans={}
var origin=Vector2.INF
var branch=[]
var nearest=Vector3.INF
var vein=0
var pressure=.0
var wash=.0
var interval=.0
var breeze={}
var ready=.0
var over=""
var next=.0
var leaf=true

func setup():
    if not clips.open(PATH):push_error("Can't open the highwood recordings")
    var parsed=JSON.parse_string(FileAccess.get_file_as_string(ANCHORS))
    if parsed is Dictionary:spans=parsed
    if spans.size()!=3:push_error("Missing crown positions")

func reset():
    interval=.0
    pressure=.0
    wash=.0
    branch.clear()
    origin=Vector2.INF
    nearest=Vector3.INF
    vein=0
    over=""
    breeze.clear()
    ready=.0
    next=.0
    leaf=true

func close():
    reset()
    spans.clear()
    clips.close()

func locate(p:Vector3,w):
    nearest=Vector3.INF
    pressure=.0
    if w.b.jump<3.:return
    var best=INF
    var site={}
    for q in w.wind.canopy.sites.values():
        if p.y<q.ground+q.height*.171 or p.y>q.top+16.:continue
        var distance=q.center.distance_squared_to(Wild.pos(p))
        if distance<best and distance<(q.radius+REACH)*(q.radius+REACH):
            best=distance
            site=q
    if not site or not spans.has(site.kind):return
    if origin!=site.center:
        branch.clear()
        origin=site.center
        # The same transform as Foliage.transform_at, in metres.
        var move=Transform3D(Basis(Vector3.UP,site.angle).scaled(Vector3.ONE*site.scale),
            Vector3(origin.x,site.ground,origin.y))
        for a in spans[site.kind]:
            branch.append([move*Vector3(a[0],a[1],a[2]),int(a[3])])
    var target=2 if leaf else 4
    var d=REACH*REACH
    for row in branch:
        if row[1]!=target:continue
        var gap=p.distance_squared_to(row[0])
        if gap<d:
            d=gap
            nearest=row[0]
            vein=row[1]
    pressure=1.-smoothstep(12.,REACH,sqrt(d))

func clearing(m,w,bed:float):
    var q=w.wind.canopy.cue(w)
    if not q or w.battle or w.down:
        over=""
        return
    if q.key==over or not w.has_wings() or w.player.pos.distance_to(q.point)>8.75:return
    over=q.key
    if m.timer<ready or w.clock<w.contact_call.quiet_until:return
    ready=m.timer+15.
    var clip=clips.variant("wood_swirl",2)
    var sender=m.play_clip(clip,.991,1.15*bed,q.point,"Chorus",1,q.base+.28)
    if not sender:return
    breeze=m.habitat.exposure.drift(sender,Vector2(.22,-.144))
    breeze.move.y=3.14

func step(m,dt:float,climate,bed:float,active:bool):
    var w=m.field
    m.habitat.exposure.advance(breeze,dt)
    var quiet=not active or not w.started or w.down or w.battle or w.epic.music or w.duet or w.trial or w.outing.active or w.ranges.job or w.nacre.active or w.tailwind.active
    if quiet:
        if breeze:breeze.sender.stop()
        breeze.clear()
        wash=move_toward(wash,.0,dt*1.7)
        return
    # Walk into the rising leaves to hear their direction. Hysteresis on
    # the exit and a cooldown prevent hovering there from retriggering it.
    interval-=dt
    if interval<=.0:
        interval=.176 if w.b.jump>=3. else .232
        if w.b.jump<.43:clearing(m,w,bed)
        var here=Vector3(w.player.pos.x,w.b.y,w.player.pos.y)
        locate(here,w)
    var call=w.clock<w.contact_call.quiet_until
    var weight=pressure*(.487 if call else 1.)*clampf(.69+.393*climate.breeze,.61,1.279)
    wash=lerpf(wash,weight,1.-exp(-dt*3.12))
    if call or not nearest.is_finite() or pressure<.046 or next>m.timer:return
    var voice=clips.variant("wood_leaf" if leaf else "wood_flex",3)
    var pitch=m.rng.randf_range(.841,1.116)
    var gain=bed*minf(1.92,.891+1.079*pressure)
    var sender=m.play_clip(voice,pitch,gain,Wild.pos(nearest),"Chorus",1,nearest.y)
    next=m.timer+m.rng.randf_range(1.473,2.78)
    if sender:
        # The sound comes from a whole stand of leaves or a limb tens of
        # metres long. Carry that breadth to the opposite bank of the turn.
        sender.unit_size=15.3
        sender.max_distance=77.
        leaf=not leaf

