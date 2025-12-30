extends Node3D
# Headless QA, or rendered studies via +ford +splash +bank +after +crest +breaker.
const Terrain=preload("res://world/terrain.gd")
const Climate=preload("res://world/climate.gd")
const Beast=preload("res://actors/beast.gd")
const Colossus=preload("res://actors/colossus.gd")
const Stampede=preload("res://world/stampede.gd")
const Streams=preload("res://simulation/streams.gd")
var giant=Beast.new()
var sky=Climate.new()
var lens=Camera3D.new()
var ground=Terrain.new()
var marks=Stampede.new()
var reports=[]
var checks=0
var failures=0

func verify(ok:bool,msg:String):
    checks+=1
    if ok:return
    failures+=1
    push_error("Stampede  "+msg)

func on_strike(at:Vector3,force:float,wet:bool):
    reports.append({"at":at,"power":force,"wet":wet})

func face(p:Vector2):
    giant.position=Wild.point(p)
    giant.surface_y=giant.position.y
    giant.rotation.y=PI
    giant.walking=.0
    giant.run=.0
    giant.phase=.0
    giant.animate(.0)

func steps():
    verify(marks.batches.is_empty(),"No resources before encounter")
    marks.step(.1,null)
    verify(marks.batches.is_empty(),"No effect on ordinary travel")
    for fps in [17,30,60]:
        face(Vector2(-28.,28.))
        giant.walking=1.
        giant.run=.279
        reports.clear()
        marks.step(4.,null)
        for frame in fps*5:
            var t=frame/float(fps)
            giant.phase=t*PI
            giant.animate(t)
            marks.step(1./fps,giant)
        var wet=0
        var dry=0
        for hit in reports:
            if hit.wet:wet+=1
            else:dry+=1
        print("Walking ",fps," fps, wet ",wet,", dry ",dry)
        verify(wet>3 and dry>3,"Both wet and dry contacts")
        verify(wet+dry>=12 and wet+dry<=15,"One strike per planted foot at "+str(fps))
    var triangles=0
    verify(marks.batches.size()==3,"Three draw groups for the full herd")
    for group in marks.batches:
        var count=group.multimesh.mesh.surface_get_array_index_len(0)/3
        verify(count>0,group.name+" has geometry")
        triangles+=count
    print("One complete wet impact ",triangles," triangles")
    verify(triangles<8200,"Geometry budget")
    marks.step(4.,null)
    face(Vector2(-28.,28.))
    for i in 24:
        giant.animate(i*.067)
        marks.step(.067,giant)
    verify(marks.trail.is_empty(),"A breathing animal has planted feet")
    var meadow=ground.reed
    var envelope=meadow.get_shader_parameter("tread_area")
    var soles=meadow.get_shader_parameter("heavy_paws")
    verify(envelope.z>36. and soles.size()==6,"Six feet influence grass")
    for i in 6:
        var sole=soles[i]
        var pad=marks.paw(giant,i)
        var location=Wild.pos(pad*Vector3(.0,.0,.113))
        verify(Vector2(sole.x,sole.y).distance_to(location)<.012 and sole.w>.74,"Resting pad "+str(i))
        verify(Vector2(sole.x,sole.y).distance_squared_to(Wild.pos(giant.position))<envelope.z,"Pad inside the broad phase")
    for j in 16:
        giant.phase=j*.424
        giant.walking=1.
        giant.visible=false
        giant.animate(j*.13)
        marks.step(.13,giant)
    verify(marks.trail.is_empty(),"A hidden encounter makes no strikes")
    verify(meadow.get_shader_parameter("tread_area")==Vector3.ZERO,"Hidden feet leave no depression")
    giant.visible=true
    face(Vector2(-28.,28.))
    reports.clear()
    for i in 30:
        var t=i/30.
        giant.rear_up=smoothstep(.073,.766,t)*(1.-smoothstep(.876,1.,t))
        giant.animate(t)
        marks.step(.062,giant)
        if i==24:
            var lifted=meadow.get_shader_parameter("heavy_paws")
            verify(lifted[5].w<.01 and lifted[4].w<.01,"Grass rises below lifted forefeet")
            verify(lifted[0].w>.74 and lifted[1].w>.74,"Rear legs stay planted")
    verify(reports.is_empty(),"A raised forepaw waits for the slam")
    giant.rear_up=.0
    giant.animate(1.)
    marks.slam(giant,1.35,.31)
    verify(reports.size()==2,"A slam uses both forefeet")
    verify(reports[0].wet and not reports[1].wet,"Longwater slap and bank grit")
    var splash=reports[0]
    var ground_mark=reports[1]
    var p=Wild.pos(splash.at)
    verify(is_equal_approx(Streams.waterline(p),splash.at.y),"Wave starts at actual surface")
    verify(splash.at.y>Wild.soil(p),"Surface is above riverbed")
    verify(is_equal_approx(ground_mark.at.y,Wild.soil(Wild.pos(ground_mark.at))),"Dry land height")
    for batch in marks.batches:
        verify(batch.multimesh.custom_aabb.grow(-10.).has_point(splash.at),"First impact includes flying spray "+batch.name)
    verify(marks.batches[1].multimesh.visible_instance_count==1,"Dry paws have no water sheets")
    verify(marks.batches[2].multimesh.visible_instance_count==2,"Both paws displace matter")
    for quality in ["Performance","Balanced","High"]:
        Wild.settings.quality=quality
        sky.quality()
        sky.photo_time=.531
        sky.apply(.369,1,5.231,"meadow")
        marks.step(.0,giant)
        verify(is_equal_approx(marks.trail[0].age,.31),quality+" frozen photo")
        for obj in marks.batches:
            verify(obj.material_override.get_shader_parameter("detail")==sky.advanced,quality+" preset "+obj.name)
    sky.photo_time=-1.
    marks.step(.18,giant)
    verify(is_equal_approx(marks.trail[0].age,.49),"Resume impact flight")
    verify(reports.size()==2,"Stance does not repeat landing")
    marks.step(.62,null)
    verify(marks.batches[1].multimesh.visible_instance_count==0,"Broken sheets vanish")
    verify(marks.batches[0].multimesh.visible_instance_count==2,"Foam and tracks persist")
    marks.step(3.,null)
    for group in marks.batches:verify(group.multimesh.visible_instance_count==0,"Empty "+group.name)
    var location=Wild.point(Vector2(-19.561,17.234))
    marks.impact(location,1.,true)
    marks.step(.18,null)
    verify(marks.trail.size()==1 and is_equal_approx(marks.trail[0].age,.18),"Timed direct water contact")
    for i in Stampede.CAPACITY+10:
        marks.impact(ground_mark.at,.972,false)
    verify(marks.trail.size()==Stampede.CAPACITY,"Bounded strike pool")
    verify(marks.batches[1].multimesh.visible_instance_count==0,"Oldest wash recycled")
    marks.step(4.,null)
    verify(marks.trail.is_empty(),"No lingering effects outside the encounter")
    verify(marks.pressure==null,"Crest loaded only for shockwaves")
    marks.front(Vector2(-28.,20.),9.7,.261)
    verify(marks.pressure.visible,"Visible wave")
    var gust=meadow.get_shader_parameter("shock_gust")
    verify(is_equal_approx(gust.z,9.7) and gust.w>.1,"Culms follow the same radius")
    var front_mesh=marks.pressure.mesh
    verify(front_mesh.surface_get_array_index_len(0)<30000,"Front budget")
    var course=marks.pressure.material_override.get_shader_parameter("course").get_image()
    for z in [-4.4,1.6,9.6,17.6,29.3,35.4,41.3]:
        var flow=course.get_pixel(int((z+12.)*10.),0)
        var free=Streams.waterline(Vector2(flow.r,z))
        verify(flow.g>.1 and absf(free-flow.b)<.021,"Flow section "+str(z))
    marks.front(Vector2(-27.,19.),22.,.6)
    verify(marks.pressure.mesh==front_mesh,"Wave geometry reused")
    marks.front()
    verify(not marks.pressure.visible,"No front after encounter")
    verify(meadow.get_shader_parameter("shock_gust")==Vector4.ZERO,"Gust releases with the wave")

func demo():
    face(Vector2(-28.,28.))
    marks.step(4.,null)
    marks.slam(giant,1.35,.31)
    for row in marks.trail:print("Foot ",row.transform.origin," wet ",row.wet," force ",row.force)

func shot(title:String,p:Vector3,look:Vector3,fov:float):
    lens.fov=fov
    lens.look_at_from_position(p,look)
    sky.apply(.372,1,5.71,"meadow")
    ground.update(p,PackedVector3Array(),0.)
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image=get_viewport().get_texture().get_image()
    image.save_png(Wild.captures+"stamp-"+title+".png")
    print("Shot ",title," at ",p)

func _ready():
    var args=OS.get_cmdline_user_args()
    var quality="High" if "--high" in args else "Performance" if "--lite" in args else "Balanced"
    Wild.settings.quality=quality
    add_child(lens)
    lens.near=.054
    lens.far=2100.
    add_child(sky)
    sky.setup()
    add_child(ground)
    ground.setup(sky)
    add_child(giant)
    giant.rebuild(Colossus.genome(),0 if DisplayServer.get_name()!="headless" else 1)
    giant.scale=Vector3.ONE*4.32
    giant.ground_enabled=true
    add_child(marks)
    marks.setup(sky)
    marks.reeds=ground.reed
    marks.strike.connect(on_strike)
    steps()
    Wild.settings.quality=quality
    sky.quality()
    marks.serial=0
    demo()
    if DisplayServer.get_name()!="headless":
        sky.quality()
        ground.quality()
        var studies=[
            ["ford",Vector3(-14.,3.31,1.68),Vector3(-24.8,5.3,23.9),52.],
            ["splash",Vector3(-18.74,1.391,10.83),Vector3(-17.76,1.83,18.99),52.],
            ["bank",Vector3(-33.31,3.964,11.52),Vector3(-38.,3.32,18.14),47.],
            ["crest",Vector3(-16.28,2.87,7.5),Vector3(-24.,3.4,19.52),54.],
            ["breaker",Vector3(-22.3,9.16,4.55),Vector3(-23.7,1.37,18.52),67.],
            ["after",Vector3(-20.31,5.393,12.94),Vector3(-17.282,1.43,18.13),48.]]
        var selected=Array(args).any(func(a):return a.begins_with("+"))
        for study in studies:
            if not selected or "+"+study[0] in args:
                if study[0] in ["crest","breaker"]:
                    marks.front(Vector2(-28.,20.413),13.64,.362)
                else:marks.front()
                if study[0]=="after":marks.step(.77,null)
                await shot(study[0],study[1],study[2],study[3])
    print("Stampede ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
