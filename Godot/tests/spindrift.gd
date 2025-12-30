extends Node3D
# Renderable with --qa, and optional +dunveil +lip +lorn +vista +spray.
# This uses the real wild relief, camera clipping, climate and water shaders.
const Terrain=preload("res://world/terrain.gd")
const Climate=preload("res://world/climate.gd")
const Waterfalls=preload("res://world/spindrift.gd")
const Source=preload("res://sound/waterfalls.gd")
var sky=Climate.new()
var lens=Camera3D.new()
var ground=Terrain.new()
var checks=0
var failures=0

func verify(ok:bool,msg:String):
    checks+=1
    if ok:return
    failures+=1
    push_error("Waterfalls  "+msg)

func geometry():
    var falls=ground.cascades.cataracts
    verify(falls.groups.size()==Waterfalls.Streams.falls.size(),"Both highland falls loaded")
    var total=0
    var distant=0
    for i in falls.groups.size():
        var row=falls.groups[i]
        var site=Waterfalls.Streams.falls[i]
        var title=site.title
        verify(row.size()==6,title+" survey layers")
        var bottom=site.path[-1]
        var crest=site.path[0]
        var drop=Wild.soil(crest)-Wild.soil(bottom)
        verify(drop>41.,title+" real relief")
        verify(row[1].get_aabb().size.y>drop-.67,title+" continuous face")
        var m=0.
        var well=0
        var flies=0
        var data=row[1].mesh.surface_get_arrays(0)
        var points=data[Mesh.ARRAY_VERTEX]
        for j in range(0,points.size(),13):
            var p=points[j]
            var free=p.y-Wild.soil(Wild.pos(p))
            m=maxf(m,free)
            if free>=.019:well+=1
            if free>.97:flies+=1
        verify(well>=floori(points.size()*.056),title+" visible curtain")
        verify(flies>=floori(points.size()*.004) and m<9.,title+" free flights")
        print(title,"   Drop ",snappedf(drop,.01)," m, max. separation ",snappedf(m,.01)," m")
        for j in row.size():
            var obj=row[j]
            verify(obj.mesh and obj.mesh.surface_get_array_len(0)>360,title+" "+obj.name)
            var n=obj.mesh.surface_get_array_index_len(0)/3
            total+=n
            if obj.visibility_range_end>530.:distant+=n
        verify(row[4].visibility_range_begin<row[1].visibility_range_end,title+" connected LOD")
        verify(row[4].visibility_range_end>=610. and row[5].visibility_range_end>=610.,title+" skyline")
        verify(Waterfalls.nearest(crest).distance_to(crest)<.1,title+" audio source")
        var sample=site.path[site.path.size()>>1]
        var channels=Waterfalls.Streams
        verify(channels.wet(sample),title+" paw contact")
        verify(channels.site(sample).get("title")==title,title+" map course")
        verify(absf(channels.waterline(sample)-Wild.soil(sample))<.4,title+" shallow runnel")
        var dry=site.lookout
        verify(Wild.soil(dry)>.01 and not channels.wet(dry),title+" dry overlook")
        verify(Wild.resolve(dry,.69,Wild.soil(dry)).distance_to(dry)<.01,title+" clear approach")
        var pixel=Wild.nearest_cell(sample.x,sample.y)
        verify(channels.banks()[pixel*4+3]==0,title+" no grass under water")
    verify(total<180000 and distant<8500,"Distance budget")
    print("Falls   ",total," triangles across all layers, ",distant," at 530 m")
    for q in ["Performance","Balanced","High"]:
        Wild.settings.quality=q
        sky.quality()
        falls.quality(sky)
        for row in falls.groups:
            verify(row[4].visibility_range_begin<row[1].visibility_range_end,q+" LOD transition")
            verify(row[2].visibility_range_end<row[1].visibility_range_end,q+" shingle range")
        sky.apply(.417,1,23.612,"ridge")
        ground.cascades.advance(sky,Vector3(64.,44.,267.),0.)
        var t=falls.surface.get_shader_parameter("clock")
        verify(t>0. and is_equal_approx(t,falls.drift.get_shader_parameter("clock")),q+" mist clock")
        sky.photo_time=.731
        sky.apply(.417,1,23.612,"ridge")
        ground.cascades.advance(sky,Vector3(65.,42.,268.),0.)
        verify(t==falls.lace.get_shader_parameter("clock"),q+" photo freeze")
    sky.photo_time=-1.

func source():
    var speaker=Source.new()
    add_child(speaker)
    speaker.follow(Vector2(612.,723.),.51,.51,.0)
    verify(not speaker.stream and not speaker.playing,"Audio allocated on approach")
    for i in 4:speaker.follow(Vector2(61.,304.),.22,.5,.17)
    verify(speaker.stream and speaker.stream.loop_end==384000,"Periodic 24 kHz rush")
    verify(speaker.position.distance_to(Wild.point(Vector2(61.,304.),.91))<.2,"Follows the nearest reach")
    verify(speaker.gain>.24 and speaker.playing,"Fade in")
    for i in 19:speaker.follow(Vector2(618.,242.),.24,.5,.0)
    verify(not speaker.playing,"Silence away from the falls")
    speaker.reset_source()
    speaker.queue_free()

func shot(title:String,p:Vector3,look:Vector3,fov:float):
    lens.fov=fov
    lens.look_at_from_position(p,look)
    sky.apply(.372,1,5.71,"meadow")
    ground.update(p,PackedVector3Array(),0.)
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image=get_viewport().get_texture().get_image()
    image.save_png(Wild.captures+"spindrift-"+title+".png")
    print("Shot ",title," at ",p)

func _ready():
    var args=OS.get_cmdline_user_args()
    var quality="High" if "--high" in args else "Performance" if "--lite" in args else "Balanced"
    add_child(lens)
    lens.near=.054
    lens.far=2100.
    add_child(sky)
    sky.setup()
    add_child(ground)
    ground.setup(sky)
    geometry()
    source()
    if DisplayServer.get_name()!="headless":
        Wild.settings.quality=quality
        sky.quality()
        ground.quality()
        var studies=[
            ["dunveil",Vector3(80.,4.11,225.),Vector3(69.,14.,250.),51.],
            ["lip",Vector3(62.,40.1,267.),Vector3(66.,38.8,271.2),62.],
            ["lorn",Vector3(-11.,47.,303.),Vector3(-22.,54.,319.),57.],
            ["vista",Vector3(-15.634,3.38,-8.584),Vector3(2.,-6.2,91.5),42.],
            ["spray",Vector3(59.,57.,284.),Vector3(59.2,59.,292.),52.]]
        var selected=Array(args).any(func(a):return a.begins_with("+"))
        for study in studies:
            if not selected or "+"+study[0] in args:await shot(study[0],study[1],study[2],study[3])
    print("Spindrift ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
