extends Control
# Rivercourses, mesh integrity, crossing, lighting and paper chart assertions.
const Sim=preload("res://simulation/simulation.gd")
const Streams=preload("res://simulation/streams.gd")
const Cascades=preload("res://world/cascades.gd")
const Climate=preload("res://world/climate.gd")
const Panels=preload("res://ui/panels.gd")
var checks=0
var failures=0
var w:Sim
var ford:Vector2

func verify(condition:bool,message:String):
    checks+=1
    if condition:return
    failures+=1
    push_error(message)

func shot(label:String):
    for i in 2:await get_tree().process_frame
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var image=get_viewport().get_texture().get_image()
        image.save_png(Wild.captures+label+".png")

func chart():
    var book=Panels.new()
    var all=0
    var matched=true
    for key in Wild.tree_cells:
        var rows=Wild.tree_cells[key]
        all+=rows.size()
        if not rows or Vector2i((Wild.at(rows[0])/Wild.TREE_CELL).floor())!=key:matched=false
    verify(matched and all==Wild.island.trees.size(),"Unique forest cells match the island")
    verify(book.Woodcuts.STAMPS.get_size()==Vector2(512.,384.),"All twelve woodcuts imported")
    if Wild.tree_giants:
        var tree=Wild.tree_giants[0]
        var point=Wild.at(tree)
        var key=Vector2i((point/Wild.TREE_CELL).floor())
        verify(Wild.tree_cells[key].any(func(row):return is_same(tree,row)),"Giant points to the original canopy")
        var site=book.Woodcuts.landmark(w.player.pos,{"tree":tree,"title":"Grove"})
        verify(site.is_empty() or (site.pos.distance_to(point)>=tree.get("radius",1.)+1.24 and Wild.soil(site.pos)>.0),"Safe landmark approach")
    add_child(book)
    book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    book.setup(w,1)
    book.show_page("map")
    await shot("catchments")
    for region in book.MAP_TEXT:
        var place=book.MAP_TEXT[region]*(book.chart_span/400.)
        verify(Wild.habitat(place)==region,region+" printed within its own habitat")
    # Route crosses the name at a busy marker. Try close by or leave blank.
    var label_at=book.map_coord(book.MAP_TEXT.meadow*(book.chart_span/400.))
    var label_size=Vector2(134.,30.)
    var blocked:Array[Rect2]=[Rect2(label_at-Vector2(9,9),Vector2(18,18))]
    var label=book.region_space("meadow",label_at,label_size,blocked,[])
    verify(label.has_area() and book.map_box.encloses(label) and not blocked[0].intersects(label,true),"Region name avoids marker")
    var road=[label.get_center()-Vector2(80,0),label.get_center()+Vector2(80,0)]
    label=book.region_space("meadow",label_at,label_size,blocked,[road])
    verify(label.has_area() and book.visible_leg(road[0],road[1],label).is_empty(),"Region name avoids route")
    verify(Wild.habitat(book.world_coord(label.get_center()))=="meadow","Offset name remains inside habitat")
    var caption_at=book.map_box.get_center()
    blocked[0]=Rect2(caption_at-Vector2(15,60),Vector2(30,30))
    var track=[caption_at,caption_at+Vector2(0,80)]
    var caption=book.pin_caption(caption_at,86.,blocked,[track])
    verify(caption.has_area() and not blocked[0].intersects(caption,true) and book.visible_leg(track[0],track[1],caption).is_empty(),"Map pin text avoids nearby marker and route")
    blocked[0]=book.map_box
    verify(not book.pin_caption(caption_at,86.,blocked,[]).has_area(),"Crowded map leaves pin name to side panel")
    verify(not book.region_space("meadow",label_at,label_size,blocked,[]).has_area(),"Crowded map suppresses region name")
    verify(book.chart.get_child_count()==Streams.waterways.size(),"Map uses site index")
    for i in Streams.waterways.size():
        var run=Streams.waterways[i]
        var layer=book.chart.get_child(i)
        if run.zone=="cataract":
            verify(run.id in book.Channels.plates,run.title+" cached local print")
            verify(layer.material.get_shader_parameter("cataract"),run.title+" whitewater etching")
            verify(book.Channels.wash(run).get_width()>32,run.title+" radar print")
        var actual=book.chart.position+layer.position+layer.size*.5
        var expected=book.map_coord(run.bounds.get_center())*book.unit
        verify(actual.distance_to(expected)<.125,run.title+" chart location")
    book.chart_focus=ford
    book.zoom=book.local_zoom(6.56)
    book.queue_redraw()
    await shot("catchments-zoom")
    var point=ford+Vector2(1.13,.0)
    book.pointer_motion(book.map_coord(point)*book.unit)
    await shot("catchments-hover")
    book.choose_here(point)
    verify(book.selected_point.get("title")=="Longwater","Select Longwater on the paper map")
    verify(book.selected_point.pos.distance_to(point)<.001,"Spot selection keeps exact coordinates")
    verify(book.route.size()>1,"Automatic route is available to the same spot")
    var at=book.map_box.get_center()+Vector2(5.,15.)
    var anchor=book.world_coord(at)
    book.zoom_by(1.227,at)
    verify(book.world_coord(at).distance_to(anchor)<.001,"Zoom follows the cursor")
    book.zoom_by(32.,at)
    verify(is_equal_approx(book.zoom,book.local_zoom(10.)),"Local reach zoom")
    verify(book.scale_length()/book.meters<=160.01,"Local scale is legible")
    await shot("catchments-mark")
    book.choose_here(ford+Vector2(13.473,7.189))
    verify(book.selected_point.get("type") in ["Water","Landmark"],"Unchanged ordinary markers")
    # Exercise extended navigation even with the original island fixture.
    var original_span=book.chart_span
    book.chart_span=3200.
    book.map_input("reset",at)
    book.zoom_by(.1,at)
    verify(is_equal_approx(book.zoom,1.) and book.chart_focus==Sim.CENTER,"Continental reset")
    verify(book.scale_length()/book.meters>=63.99,"Continental scale is legible")
    var remote=Sim.CENTER+Vector2(-1063.,873.)
    book.route=PackedVector2Array([w.player.pos,Sim.CENTER+Vector2(-321.,-253.),remote])
    book.frame_route(remote)
    for sample in book.route:
        verify(book.map_box.has_point(book.map_coord(sample)),"Frame full route")
    var edge=book.visible_leg(at+Vector2(0,53433),at-Vector2(0,53179))
    verify(edge.size()==2 and book.map_box.has_point(edge[0]) and book.map_box.has_point(edge[1]),"Clip distant legs")
    verify(book.visible_leg(Vector2.ZERO,Vector2(0,99011)).is_empty(),"Cull invisible legs")
    book.map_input("home",at)
    verify(book.zoom>20. and book.chart_focus==w.player.pos,"Player-centred regional zoom")
    book.chart_span=original_span
    for fall in Streams.falls:
        book.choose_point({})
        book.chart_focus=fall.lookout
        book.zoom=book.local_zoom(2.93)
        book.queue_redraw()
        await shot("catchments-"+fall.id)
        var key="poi:waterfall:"+fall.id
        var overlook=book.map_coord(fall.lookout)*book.unit
        verify(key in book.commands and key in book.tips,fall.title+" local mark")
        verify(book.key_at(overlook)==key,fall.title+" hit region")
        book.pointer_motion(overlook)
        book.map_input(key,overlook/book.unit)
        verify(book.selected_point.get("title")==fall.title,fall.title+" named destination")
        verify(book.route.size()>1 and book.route[-1].distance_to(fall.lookout)<.17,fall.title+" route")
        book.chart_focus=fall.path[fall.path.size()>>1]
        book.zoom=book.local_zoom(9.65)
        book.queue_redraw()
        await shot("catchments-"+fall.id+"-close")
    book.dismiss()
    book.queue_free()

func inspect_reaches():
    Streams.setup()
    var count=Streams.runs.size()
    verify(count>=10,"All ten reaches loaded")
    var kinds={}
    var original=JSON.parse_string(FileAccess.get_file_as_string(Streams.FIELD))
    var shifts=preload("res://simulation/continent.gd").RIVERS
    for run in Streams.runs:
        var label=run.title+"  "
        var source=original[kinds.size()].course[0]
        var shift=Vector2(shifts.get(run.id,Vector2.ZERO))
        var expected=Vector2(source[0],source[1])+shift
        verify(expected.distance_to(run.path[0])<.001,label+"translated source knot")
        verify(is_equal_approx(run.course[0][4],source[4]),label+"preserve initial height")
        verify(run.path.size()==run.course.size() and run.path.size()>12,label+"usable course")
        verify(run.path.size()==run.radii.size(),label+"matching bank radii")
        verify(run.course[0][4]-run.course[-1][4]>1.,label+"drains downhill")
        verify(run.course[-1][4]<.1,label+"merges near sea level")
        verify(run.id not in kinds,label+"distinct river")
        kinds[run.id]=true
        var continuous=true
        var broad=true
        var middle=run.path[run.path.size()>>1]
        for j in run.path.size():
            var p=run.path[j]
            var info=run.course[j]
            if not p.is_finite() or info[2]<=0 or not is_finite(info[4]):broad=false
            if j>0:
                var distance=run.path[j-1].distance_to(p)
                if distance>.411 or distance<.001:continuous=false
                if info[4]-run.course[j-1][4]>.232:continuous=false
            if not Streams.wet(p) or not run.bounds.has_point(p):continuous=false
        verify(continuous,label+"continuous and graded")
        verify(broad,label+"finite positions and positive widths")
        verify(Streams.site(middle).get("title")==run.title,label+"site coordinates")
        verify(Streams.ambience(middle)>.34,label+"local sound")
        verify(is_finite(Streams.waterline(middle)),label+"local water surface")
        var field=PackedByteArray()
        field.resize(9*9*4)
        field.fill(255)
        var bank=Streams.banks_for(field,middle-Vector2(2.,2.),Vector2i(9,9))
        verify(bank[(9*4+4)*4+3]==0,label+"clear channel in translated tile")
        verify(field[(9*4+4)*4+3]==255,label+"preserve source tile")
    verify("longwater" in kinds,"Lowland river")
    var channels=preload("res://ui/river_chart.gd")
    channels.open_plates()
    for run in Streams.runs:
        var wash=channels.wash(run)
        verify(wash and wash.get_size()==channels.tile(run).get_size(),run.title+" radar coverage")
        verify(wash==channels.wash(run),run.title+" radar texture reuse")
    var far=Vector2(-9999.,-9999.)
    verify(not Streams.wet(far) and Streams.ambience(far)==.0,"No distant wading or sound")
    verify(Streams.site(far).is_empty(),"Unrelated points are unmarked")
    var outer=PackedByteArray()
    outer.resize(64)
    outer.fill(255)
    verify(Streams.banks_for(outer,far,Vector2i(4,4))==outer,"No marks outside the river tile")

func crossing(point:Vector2):
    w.settle(point)
    w.move(.033)
    verify(not w.b.swim and w.b.wet>.639,"River crossing is wading")
    verify(w.player.pos.distance_to(point)<.01,"No displacement when standing still")
    verify(is_equal_approx(w.b.y,Wild.floor_at(point)),"Footing follows the terrain")
    w.settle(point)
    w.b.jump=1.719
    w.move(.021)
    verify(w.b.wet<.01,"Jumping above water keeps the character dry")
    w.settle(point)
    w.events.clear()
    w.b.jump=.029
    w.b.vy=-3.
    w.move(.034)
    var sound=false
    var splash=false
    var surface=.0
    for e in w.events:
        if e.event=="sound" and e.id=="splash":sound=true
        if e.event=="burst" and e.kind=="splash":
            splash=true
            surface=Wild.floor_at(e.at)+e.h
    verify(sound and splash,"Landing produces a splash and water sound")
    verify(surface>=Streams.waterline(point)-.055,"Particles start at the free surface")

func render_check(point:Vector2):
    var weather=Climate.new()
    add_child(weather)
    weather.setup()
    var renderer=Cascades.new()
    add_child(renderer)
    renderer.setup()
    verify(renderer.loaded==Streams.runs.size(),"All render batches loaded")
    verify(renderer.triangles>350000,"Terrain detail present")
    var upstream=0
    verify(renderer.benches.size()==2,"Longwater flood ledges and shingle")
    for shelf in renderer.benches:
        var triangles=shelf.mesh.surface_get_array_index_len(0)/3
        verify(triangles>3000,"Substantial bank geometry")
        upstream+=triangles
        var points=shelf.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        var clearance=INF
        var exposure=.0
        var wet=0
        for j in range(0,points.size(),17):
            var pt=points[j]
            var q=Wild.pos(pt)
            clearance=minf(clearance,q.distance_to(Vector2(-13.87,8.71)))
            exposure=maxf(exposure,pt.y-Wild.soil(q))
            if Streams.waterline(q)>pt.y:wet+=1
        verify(clearance>2.47,"Landmark stays clear")
        verify(exposure<.79,"Low shelves along the path")
        verify(wet>0,"Shoreline crosses the water")
    verify(upstream<120000,"Two-bank geometry budget")
    var i=0
    for batch in renderer.batches:
        var run=Streams.runs[i]
        i+=1
        verify(batch.size()==Cascades.LAYERS.size(),"Layer count for "+run.title)
        var origin=batch[1].get_parent().global_position
        verify(origin.distance_to(Vector3(run.shift.x,.0,run.shift.y))<.001,run.title+" mesh placement")
        for id in [0,1,2]:
            var layer=batch[id]
            if not layer:
                verify(false,"Missing main material in "+run.title)
                continue
            var shape=layer.mesh
            verify(shape.get_surface_count()==1,run.title+" single surface "+str(id))
            verify(shape.get_aabb().size.is_finite(),run.title+" finite bounds "+str(id))
            var verts=shape.surface_get_array_len(0)
            var indices=shape.surface_get_array_index_len(0)
            verify(verts>0 and indices>0 and indices%3==0,run.title+" valid mesh "+str(id))
        if run.zone=="valley":
            verify(batch[1].material_override==renderer.river,"Lowland water material")
        else:
            verify(batch[5]!=null,"Mouth spray at "+run.title)
    var initial=Wild.settings.quality
    var reduced=Wild.settings.reduce_motion
    Wild.settings.reduce_motion=false
    var last=.0
    for mode in ["Performance","Balanced","High"]:
        Wild.settings.quality=mode
        weather.quality()
        renderer.quality(weather)
        var reach=renderer.batches[0][0].visibility_range_end
        verify(reach>last,"Increasing detail distance on "+mode)
        last=reach
        verify(renderer.river.get_shader_parameter("reflection")==weather.advanced,"Reflections on "+mode)
        verify(renderer.flow.get_shader_parameter("reflection")==weather.high_quality,"Falls on "+mode)
    var center=Wild.point(point)
    var h=Streams.waterline(point)
    var leg=Vector3(point.x,h+.094,point.y)
    weather.preset="Clear"
    weather.apply(.414,1,7.13,"meadow")
    renderer.advance(weather,center,.0,PackedVector3Array([leg]))
    leg.y-=.147
    weather.apply(.414,1,7.193,"meadow")
    renderer.advance(weather,center,.0,PackedVector3Array([leg]))
    verify(renderer.river.get_shader_parameter("tracks")==true,"Paw enters water")
    var stamp=renderer.prints[0]
    weather.preset="Rain"
    weather.apply(.414,1,7.193,"meadow")
    renderer.advance(weather,center,.0,PackedVector3Array([leg+Vector3.RIGHT]))
    verify(renderer.river.get_shader_parameter("rain")>.95,"Rain hits the surface")
    verify(is_equal_approx(renderer.spray.get_shader_parameter("clock"),7.193),"Fixed spray clock in photo mode")
    verify(renderer.prints[0]==stamp,"No new step while paused")
    weather.apply(.852,1,9.73,"meadow")
    renderer.advance(weather,center,.0)
    verify(renderer.river.get_shader_parameter("tracks")==false,"Wake expires")
    verify(renderer.river.get_shader_parameter("night")>.91,"Darkened water at night")
    Wild.settings.reduce_motion=true
    renderer.advance(weather,center,.0)
    verify(renderer.river.get_shader_parameter("clock")<weather.clock,"Reduced motion respects the game setting")
    Wild.settings.quality=initial
    Wild.settings.reduce_motion=reduced
    renderer.queue_free()
    weather.queue_free()


func _ready():
    w=Sim.new()
    inspect_reaches()
    var lowland=Streams.runs.filter(func(row):return row.id=="longwater")[0]
    ford=lowland.path[lowland.path.size()>>1]
    crossing(ford)
    await chart()
    render_check(ford)
    await get_tree().process_frame
    print("Headwaters ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
