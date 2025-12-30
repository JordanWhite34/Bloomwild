extends "res://tests/living.gd"
# Optional CPU profile. No GPU timings or shader compilation here.
# Use -- --qa steps=600 to collect a longer sample on your target.
const STEP=1./60.
var timing={}
var count=180
var samples=0
var measured=0
var last_time=0

func mark(label:String):
    var now=Time.get_ticks_usec()
    if samples>=0:
        if label not in timing:timing[label]=[]
        timing[label].append(now-last_time)
    last_time=now

func prepare(start:Vector2,yaw:float):
    w.settle(Wild.resolve(start,.485,Wild.floor_at(start)))
    w.player.yaw=yaw
    w.camera_yaw=yaw-PI
    w.camera_pitch=-.146
    w.camera_zoom=.91
    w.context()
    view.cam.manual=6000.
    view.move(.03,true)
    timing.clear()
    measured=0

func report(location:String):
    var line="  %-12s  mean   p50   p90   p99    max     ms"%location
    for k in timing:
        var row=timing[k]
        row.sort()
        var sum=.0
        for x in row:sum+=x
        var n=row.size()
        var scale=.001
        line+="\n  %-12s %5.2f %5.2f %5.2f %5.2f %7.2f"%[k,scale*sum/n,scale*row[int(n*.5)],scale*row[int(n*.9)],scale*row[int(n*.99)],scale*row[-1]]
    print(line,"\n  mean wildlife %.1f  %d frames\n"%[float(measured)/maxi(count,1),count])

func frame(move:Vector2):
    var begin=Time.get_ticks_usec()
    last_time=begin
    w.update(STEP,move,true,false)
    mark("simulation")
    var actors=view.actors
    var ground=view.ground
    var cam=view.cam
    var shoals=view.shoals
    var climate=view.climate
    climate.apply(w.day,w.days,w.clock,w.region)
    actors.hero.body.set_instance_shader_parameter("moonwash",climate.night*.917+climate.dusk*.197)
    actors.exposure=climate.day
    mark("climate")
    actors.player(w,STEP,false)
    cam.move(w,actors.hero,STEP,false)
    ground.under_body(actors.hero)
    mark("hero")
    actors.move(w,cam,STEP,false)
    view.skyflocks.step(w,cam,climate,actors,STEP,false)
    mark("wildlife")
    view.scar.step(w)
    view.crossing.step(STEP,false)
    view.valves.step(w,cam,climate,ground,STEP,false)
    shoals.observe=cam.photo
    shoals.step(STEP,false)
    mark("river")
    ground.update(actors.hero.position,actors.footprint,actors.last_swim,actors.hero.position)
    ground.waves.set_shader_parameter("bearing",Wild.dir(w.player.yaw))
    ground.waves.set_shader_parameter("momentum",w.b.moving*(.718+.351*w.b.run))
    mark("ground")
    view.garden.move(w,cam.position,false,actors.hero,cam)
    mark("garden")
    view.signs.step(STEP,actors)
    mark("effects")
    last_time=begin
    mark("total")
    if samples>=0:measured+=actors.num_visible

func _ready():
    for flag in OS.get_cmdline_user_args():
        if flag.begins_with("steps="):count=clampi(int(flag.substr(6)),30,1800)
        elif flag.begins_with("preset="):Wild.settings.quality=flag.substr(7)
    w=Sim.new()
    w.started=true
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    print("Update time (CPU only) ",Wild.settings.quality," at fixed 60 Hz")
    for row in [["Run",Wild.Continent.ENTRY,.124],["Turn",Vector2(-38.,24.34),2.02],["Idle",Vector2(-52.21,-72.),.36]]:
        prepare(row[1],row[2])
        samples=-26
        for j in range(samples,count):
            if row[0]=="Turn":w.camera_yaw+=.026
            frame(Wild.dir(row[2]) if row[0]=="Run" else Vector2.ZERO)
            samples+=1
            if j%20==0:await get_tree().process_frame
        report(row[0])
    get_tree().quit()

