extends "res://tests/survey.gd"
# Sample difficult high banks while looking back at an animal from either
# side. Both the character scale on screen and the root-to-eye sightline
# matter. A safe camera cannot silently choose a different control bearing.
var checks=0
var failed=0
var longest=.0
var lowest=1e8
var above=0
var crowded=0
var clipped=0
var lost=0
var near_crest=0
var behind_eye=0
var worst_angle=.0

func check(test:bool,title:String):
    checks+=1
    if test:return
    failed+=1
    push_error(title)

func point(point_id:String,at:Vector2,yaw:float,pitch_hint:float,reach:float,print_result=false):
    var lens=view.cam
    lens.manual=10.
    w.camera_yaw=yaw
    w.camera_pitch=pitch_hint
    w.camera_zoom=reach
    w.settle(Wild.resolve(at,.5,Wild.floor_at(at)))
    w.player.yaw=wrapf(yaw+2.26,-PI,PI)
    view.actors.player(w,1./60.,true)
    lens.move(w,view.actors.hero,1./60.,true)
    measure(yaw,point_id,print_result)

func measure(yaw:float,point_id:String,print_result:bool=false):
    var lens=view.cam
    var chest=view.actors.hero.global_position+Vector3.UP*1.25
    var eye=lens.global_position
    var gap=eye.distance_to(chest)
    var angle=asin(clampf((eye.y-chest.y)/gap,-1.,1.))
    var margin=eye.y-Wild.height(eye.x,eye.z)
    var worst=INF
    for i in range(4,34):
        var a=chest.lerp(eye,i/33.)
        worst=minf(worst,a.y-Wild.height(a.x,a.z))
    var screen=lens.unproject_position(chest)/get_viewport().get_visible_rect().size
    var factor=gap/lens.distance
    if print_result:print("Bank ",point_id," lift=",snappedf(eye.y-chest.y,.01)," ratio=",snappedf(factor,.01)," pitch=",snappedf(angle,.01)," margin=",snappedf(margin,.01)," sight=",snappedf(worst,.01)," viewport=",screen)
    if factor>1.4:above+=1
    if factor<.44:crowded+=1
    if worst<-.08:clipped+=1
    if margin<.16:near_crest+=1
    if lens.is_position_behind(chest):behind_eye+=1
    if not Rect2(.08,.062,.84,.876).has_point(screen):lost+=1
    longest=maxf(factor,longest)
    lowest=minf(margin,lowest)
    worst_angle=maxf(worst_angle,angle)
    check(eye.is_finite() and screen.is_finite() and lens.target.is_finite(),"nonfinite")
    check(absf(angle_difference(w.camera_yaw,yaw))<.0001,"input axis")
    if print_result and "--baseline" not in OS.get_cmdline_user_args():
        check(factor<1.37 and gap>3.05,"frame distance "+point_id)
        check(worst>-.033,"line of sight "+point_id)

func _ready():
    var args=OS.get_cmdline_user_args()
    w=Sim.new()
    w.started=true
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    var cases=0
    for p in POINTS:
        if p[0] in ["current","channel"]:continue
        point(p[0],p[1],p[2],p[4],p[5],true)
        cases+=1
    var rng=RandomNumberGenerator.new()
    rng.seed=1542
    for i in 25000:
        var pt=Vector2(rng.randf_range(-1162.,1162.),rng.randf_range(-1250.,901.))
        var y=Wild.soil(pt)
        if y<.35:continue
        var incline=Vector2(Wild.soil(pt+Vector2.RIGHT)-Wild.soil(pt+Vector2.LEFT),Wild.soil(pt+Vector2.DOWN)-Wild.soil(pt+Vector2.UP))*.5
        if incline.length()<.61:continue
        var turn=Wild.aim(incline)
        for angle in [0.,-.71,.62,1.736,-2.149,PI]:
            point(str(i),pt,wrapf(turn+angle,-PI,PI),rng.randf_range(-.191,.222),rng.randf_range(.871,1.36))
            cases+=1
        if cases>870:break
    print("Difficult views ",cases," longest ",snappedf(longest,.01)," over ",above," close ",crowded," occluded ",clipped," low ",near_crest," behind ",behind_eye," lost ",lost," min ",snappedf(lowest,.01)," steepest ",snappedf(worst_angle,.01))
    if "--baseline" not in args:
        check(above==0 and near_crest==0 and lost==0 and behind_eye==0,"steep bank angles")
        check(clipped==0,"steep bank line of sight")
    if "--static" not in args:switchbacks("--baseline" in args)
    print("Headroom ",checks," checks, ",failed," failures")
    get_tree().quit(int(failed>0))


func switchbacks(baseline:bool):
    var lens=view.cam
    var rng=RandomNumberGenerator.new()
    rng.seed=41139
    var tracks=0
    var frames=0
    var run=.0
    var turn_max=.0
    var off=0
    var steep_record=.0
    var high_speed=0
    var floor_gap=1.e6
    var max_angle=.0
    var swift=0
    var worst=0
    var log=[]
    for i in 15000:
        var start=Vector2(rng.randf_range(-1186.,1186.),rng.randf_range(-1054.,804.))
        if Wild.soil(start)<1.:continue
        var incline=Vector2(Wild.soil(start+Vector2.RIGHT)-Wild.soil(start+Vector2.LEFT),Wild.soil(start+Vector2.DOWN)-Wild.soil(start+Vector2.UP))*.5
        if incline.length()<.86:continue
        var dt=1./[30.,60.,90.,24.][tracks%4]
        var sweep=1. if tracks%3>0 else -1.
        var turn=Wild.aim(incline)
        var towards=turn+PI if tracks%4<2 else turn+.641
        var base=turn if tracks%3<2 else turn+1.206
        var pitch_hint=rng.randf_range(-.226,.238)
        var reach=rng.randf_range(.754,1.46)
        point("ridge "+str(i),start,base,pitch_hint,reach)
        var before=-lens.basis.z
        var dt_steps=mini(241,ceili(3.89/dt))
        var last_fault=-21
        var since=0
        var previous=w.player.pos
        for f in dt_steps:
            var t=dt*f
            var yaw=wrapf(base+sweep*(1.-cos(t*2.2)), -PI,PI)
            w.camera_yaw=yaw
            w.auto_walk=Wild.dir(towards+sweep*t*1.58)
            w.sprinting=t<3.12
            w.clock+=dt
            w.move(dt)
            view.actors.player(w,dt,false)
            lens.move(w,view.actors.hero,dt,false)
            var prior=lost+clipped+near_crest+behind_eye+above
            measure(yaw,"run")
            var rot=before.angle_to(-lens.basis.z)/dt
            var jump=absf(asin(clampf(-lens.basis.z.y,-1.,1.))-asin(clampf(before.y,-1.,1.)))
            if jump>.075:swift+=1
            max_angle=maxf(jump,max_angle)
            if rot>7.28:high_speed+=1
            var fault=prior!=lost+clipped+near_crest+behind_eye+above
            if fault and f>last_fault+20 and log.size()<8:
                var chest=view.actors.hero.position+Vector3.UP*1.25
                log.append("track=%d frame=%d gap=%.3f floor=%.2f angle=%.3f screen=%s clip=%d off=%d high=%d low=%d"%[tracks,f,lens.position.distance_to(chest)/lens.distance,lens.position.y-Wild.soil(Wild.pos(lens.position)),rot,lens.unproject_position(chest)/get_viewport().get_visible_rect().size,clipped,lost,above,near_crest])
                last_fault=f
            since=since+1 if fault else 0
            worst=maxi(worst,since)
            if fault:off+=1
            before=-lens.basis.z
            run+=previous.distance_to(w.player.pos)
            previous=w.player.pos
            turn_max=maxf(rot,turn_max)
            steep_record=maxf(steep_record,lens.drift_height)
            floor_gap=minf(floor_gap,lens.position.y-Wild.soil(Wild.pos(lens.position)))
            frames+=1
        tracks+=1
        if tracks==112:break
    for line in log:print(line)
    print("Switchbacks %d climbs  %d frames  %.0fm  worst %.2f rad/s, %.1f deg, %d jump, %d fast, %.2fm clearance. Over %d, crowded %d, lost %d, occluded %d, near %d, behind %d. %d affected. Longest %d."%[tracks,frames,run,turn_max,rad_to_deg(max_angle),swift,high_speed,floor_gap,above,crowded,lost,clipped,near_crest,behind_eye,off,worst])
    if not baseline:
        check(frames>=18000 and run>990.,"crossing varied steep ground")
        check(off==0,"moving headroom and visibility")
        check(max_angle<.114 and turn_max<4.42,"stable tracking")

