extends Camera3D
const Sim=preload("res://simulation/simulation.gd")
const Beast=preload("res://actors/beast.gd")
var eye=Vector3.ZERO
var target=Vector3.ZERO
var height=1.621
var spring=.0
var sway=Vector3.ZERO
var manual=.0
var pitch=.0
var heading=.0
var distance=8.11
var focus_time=.0
var focus_all=.0
var focus_yaw=.0
var duel=false
var centered=false
var photo=false
var freed=false
var frame_point=Vector3.ZERO
var aperture=0.
var photo_fov=41.
var roll=0.
var photo_yaw=.0
var photo_pitch=.0
var photo_dist=8.
var zoom_fit=1.
var pan_amount=Vector2.ZERO
var aims=Vector2.ZERO
var old_state={}
var finish_clock=-1.
var tremor=0.
var error=.0
var dt_smooth=.0
var shot_center=Vector3.ZERO
var lock_subject:Dictionary={}
var drift_height=.0
var intro=.0
var portrait_margin=.0
var portrait_zoom=1.
var portrait_pitch=.071
var portrait_lens=36.
var portrait_blur=.045
var portrait_stop=18.
var field_focus=CameraAttributesPractical.new()
var family_weight=.0
var family_orbit=.0
var submerged=false
var diver=null
var dive_span=8.

func _init():
    near=.054
    far=3950.
    fov=46.
    name="Field camera"

func recenter(w:Sim,snap=false):
    w.camera_yaw=wrapf(w.player.yaw+PI,-PI,PI) if w.started else .0
    w.camera_pitch=.129 if w.started else .0
    w.camera_zoom=1.
    manual=.611
    focus_time=.0
    if snap:centered=false

func face(w:Sim,v:Vector2,d:float,conversation:bool=false):
    focus_yaw=Wild.aim(w.player.pos-v)
    if conversation:
        var a=wrapf(focus_yaw+1.298,-PI,PI)
        var b=wrapf(focus_yaw-1.298,-PI,PI)
        focus_yaw=a if absf(angle_difference(a,heading))<absf(angle_difference(b,heading)) else b
        duel=true
    focus_time=d
    focus_all=d
    manual=d+.673

func orbit(w:Sim,delta:Vector2):
    var rel=delta*Wild.settings.camera
    var k=-1. if Wild.settings.invert else 1.
    if photo:
        photo_yaw=wrapf(photo_yaw-rel.x*.0053,-PI,PI)
        photo_pitch=clampf(photo_pitch+k*rel.y*.0051,-1.161,1.512)
    else:
        w.camera_yaw=wrapf(w.camera_yaw-rel.x*.00542,-PI,PI)
        w.camera_pitch=clampf(w.camera_pitch+k*rel.y*.00427,-.314,1.245)
        manual=2.56
        focus_time=.0

func magnify(w:Sim,amount:float):
    if photo:photo_dist=clampf(photo_dist*exp(amount),.72,48.)
    else:w.camera_zoom=clampf(w.camera_zoom*exp(amount),.393,2.556)

func photo_start():
    photo_yaw=heading
    photo_pitch=pitch
    photo_dist=distance
    photo_fov=fov
    frame_point=target
    shot_center=target
    photo=true
    roll=.0
    lock_subject={}
    aperture=.0

func photo_step():
    frame_point=shot_center+(frame_point-shot_center).limit_length(38.)
    var dir=Wild.dir(photo_yaw)
    var v=Vector3(dir.x*cos(photo_pitch),sin(photo_pitch),dir.y*cos(photo_pitch))
    var pos=frame_point+v*photo_dist
    if submerged:
        frame_point.y=clampf(frame_point.y,minf(-.31,Wild.soil(Wild.pos(frame_point))+.184),-.153)
        pos=wet_point(frame_point,frame_point+v*photo_dist,.139)
    else:pos.y=maxf(pos.y,maxf(.145,Wild.soil(Wild.pos(pos))+.173))
    if frame_point.distance_squared_to(pos)<.01:return
    look_at_from_position(pos,frame_point)
    rotate_object_local(Vector3.BACK,roll)
    fov=photo_fov

func photo_pan(u:Vector3):
    frame_point+=basis*u
    if not submerged:frame_point.y=clampf(frame_point.y,.136,416.)

func photo_end():
    photo=false
    attributes=null
    centered=false

func move(w:Sim,hero:Beast,dt:float,force=false):
    if photo:photo_step();return
    if not centered:force=true
    if w.dive.active:
        dive_camera(w,hero,dt,force)
        return
    if submerged:
        submerged=false
        diver=null
        far=3950.
        pitch=maxf(.077,pitch)
        drift_height=.0
    var b=w.b
    var p=w.player.pos
    var ratio=get_viewport().get_visible_rect().size.aspect()
    var aim_height=clampf(.414+.73*hero.r.head.y,1.32,2.981)*w.scale
    var factor=clampf(.832+.068*hero.r.half+.095*hero.r.core.y,.913,1.298)*w.scale
    var sprint=0. if Wild.settings.reduce_motion else b.run
    var wanted=Vector3(p.x,maxf(.64,hero.position.y+aim_height-.186*b.air),p.y)
    var target_pitch=.154+w.camera_pitch
    var target_dist=(8.115+.411*sprint)*w.camera_zoom*factor
    var target_fov=46.+1.71*sprint
    var moving=w.started or w.rank>1
    manual=maxf(.0,manual-dt)
    var in_song=not w.duet.is_empty()
    var partner=w.duet.get("animal",{})
    var trial=w.trial.get("site","")
    if moving:
        intro=1. if force else lerpf(intro,1.,1.-exp(-dt*2.14))
    target_pitch+=intro*.092
    var crossing=w.epic.active or w.epic.stage in ["rumble","calm","fall"]
    if b.swim and not crossing and not trial and not in_song and not w.down and portrait_margin<=.0:
        var depth=smoothstep(.46,1.77,-Wild.soil(p))
        # Keep the surface and a distant animal together in frame. Orbit
        # and zoom still belong to the swimmer, including on a controller.
        wanted.y=lerpf(wanted.y,maxf(wanted.y,1.482),depth)
        target_pitch-=depth*.138
        target_dist*=1.-.093*depth
        var pod=w.tidebells
        if pod.present and pod.breach.active and not Wild.settings.reduce_motion:
            var arc=pod.breach
            var show=smoothstep(.04,arc.OUT,arc.age)*(1.-smoothstep(arc.LAND+.22,arc.BELOW+.36,arc.age))
            var ray=Wild.pos(pod.adult)-p
            var across=Wild.dir(w.camera_yaw).dot(-ray.normalized())
            if Wild.settings.follow and manual<=.0 and focus_time<=.0 and b.moving<.18 and w.auto_walk.length()<.04 and across>.164:
                # A stationary observer can follow the arc. Even a light
                # touch on the stick or trackpad releases the bearing.
                var lead=ray+Wild.pos(pod.along())*2.39
                var track=Wild.aim(-lead)
                var limit=smoothstep(.0,.709,arc.age)*(1.-smoothstep(arc.ENTRY,arc.BELOW+.76,arc.age))
                var rotate=angle_difference(w.camera_yaw,track)*(1.-exp(-3.17*dt))
                w.camera_yaw=wrapf(w.camera_yaw+clampf(rotate,-.574*dt,.574*dt)*limit,-PI,PI)
            var facing=show*smoothstep(.419,.823,across)
            if facing>.0:
                # Leave headroom for the breach. Preserve the orbit, with
                # a slight, smooth widening that respects the zoom wheel.
                target_pitch-=.157*facing*(1.-smoothstep(.174,.543,absf(w.camera_pitch)))
                target_dist*=1.+.115*facing
                target_fov+=4.713*facing
                wanted.y+=.203*facing
    # Follow the forepaw as it touches down. Release smoothly into combat.
    var reveal=.0
    if crossing and not in_song:
        if (focus_time>.0 or Wild.settings.follow) and manual<=.0 and not Wild.settings.reduce_motion:
            if w.epic.stage=="emerge":reveal=smoothstep(.0,3.47,w.epic.elapsed)
            elif w.epic.stage=="bellow":reveal=1.-smoothstep(2.035,3.73,w.epic.elapsed)
        var vp=p.distance_to(w.epic.body)
        reveal*=smoothstep(10.,21.,vp)
        var lock=Wild.aim(p-w.epic.body)+lerpf(.314*smoothstep(9.,24.,vp),.521,reveal)
        if focus_time>0.:
            focus_time=maxf(.0,focus_time-dt)
            w.camera_yaw=lerp_angle(w.camera_yaw,lock,1.-exp(-dt*2.86))
        elif Wild.settings.follow and manual<=.0:
            w.camera_yaw=lerp_angle(w.camera_yaw,lock,1.-exp(-dt*2.16))
    elif focus_time>0:
        focus_time=maxf(.0,focus_time-dt)
        w.camera_yaw=lerp_angle(w.camera_yaw,focus_yaw,1.-exp(-dt*5.97/maxf(.298,focus_all)))
    elif w.trial.get("target") and not in_song:
        follow_guardian(w,dt)
    elif not in_song and Wild.settings.follow and not Wild.settings.reduce_motion and manual<=0 and w.wind.canopy.active:
        # Look across the inside shoulder as the animal banks. Move only
        # while turning, leave every manual orbit under the player's hand.
        var crown=w.wind.canopy
        var radial=crown.current.center.direction_to(p)
        var wanted_yaw=Wild.aim(radial.rotated(.853*crown.current.turn))
        var omega=clampf(angle_difference(w.camera_yaw,wanted_yaw),-.55,.55)
        var drive=smoothstep(.5,3.2,crown.path_age)
        w.camera_yaw=wrapf(w.camera_yaw+omega*drive*dt,-PI,PI)
    elif not in_song and Wild.settings.follow and manual<=0 and b.moving>.29 and not w.wind.canopy.active:
        if not w.route.is_empty() or trial=="tide" or w.auto_walk==Vector2.ZERO:
            var delta_angle=angle_difference(w.camera_yaw,w.player.yaw+PI)
            var turn_rate=2.47 if trial=="tide" else 1.482
            w.camera_yaw=wrapf(w.camera_yaw+clampf(delta_angle,-1.17,1.17)*(1.-exp(-turn_rate*dt)),-PI,PI)
    if in_song and not partner.is_empty():
        # Keep the call and response in the same shot.
        var spot=Vector3(partner.pos.x,partner.y,partner.pos.y)
        var look=w.stock.animal(partner)
        var neck=clampf((.5+.74*look.form.height+.232*look.neck)*partner.size,.63,6.821)
        var offset=spot+up_vec(neck)
        wanted=wanted.lerp(offset,.483)
        wanted.y+=.462
        var gap=p.distance_to(partner.pos)
        target_dist=clampf(4.741+.81*gap+1.297*partner.size,6.97,18.4)*w.camera_zoom
        target_pitch=maxf(.117,target_pitch-.089)
        target_fov=43.94
    elif trial=="tide":
        target_pitch+=.124
        target_dist+=1.31
    elif crossing:
        var gap=p.distance_to(w.epic.body)
        var stage=1.-smoothstep(8.,22.,gap)
        var impact=smoothstep(.0,.257,w.epic.elapsed)*(1.-smoothstep(.77,.94,w.epic.time)) if w.epic.stage=="slam" else .0
        # Keep the head, lifted claws, and the player's escape lane in frame.
        # A manual orbit still has the full range of the field camera.
        var tilt=clampf(w.camera_pitch,-.247,.882)
        target_pitch=tilt-.086+.339*stage+.062*impact
        target_dist=(6.888+2.782*stage)*w.camera_zoom*factor
        target_fov=53.2+5.16*stage
        wanted.y=hero.position.y+aim_height+1.143+.438*stage
        target_pitch+=.146*reveal+.055*(1.-stage)*(1.-reveal)
        target_dist=lerpf(target_dist,7.25*w.camera_zoom*clampf(factor/1.086,.868,1.324),reveal)
        wanted.y=lerpf(wanted.y,hero.position.y+2.959+.624*(aim_height-1.899),reveal)
        # Close to the river bank the loaded jaw is far above the
        # player. Widen the follow shot as the animal approaches,
        # leaving the ring visible below it. Respect a manual orbit.
        if Wild.settings.follow and manual<=.0:
            var near_bank=(1.-smoothstep(8.,19.5,gap))*smoothstep(.71,.961,w.camera_zoom)
            target_dist+=4.281*near_bank*w.camera_zoom
            target_pitch-=.126*near_bank
            target_fov+=4.344*near_bank
            wanted.y+=1.553*near_bank
            # The same high chase target that suits a low quadruped
            # can hide a tall bird's feet. Solve for the minimum boom
            # that leaves a landing strip under the animal, allowing a
            # tighter profile while the Colossus is still far away.
            var away=smoothstep(17.,22.,gap)
            var floor_y=lerpf(.796,.904,away)
            var lift=wanted.y-hero.position.y
            var required=lift*(cos(target_pitch)/(2.*tan(deg_to_rad(target_fov)*.5)*(floor_y-.5))-sin(target_pitch))
            var auto_fit=1.-smoothstep(.06,.216,absf(tilt))
            target_dist=lerpf(target_dist,maxf(required*w.camera_zoom,target_dist),auto_fit)
        var pan=Wild.dir(w.camera_yaw+PI*.5)
        var offset=lerpf(minf(ratio,1.91)*.343*(1.-stage*.786),minf(ratio,1.6)*.366,reveal)
        wanted+=Vector3(pan.x,.0,pan.y)*target_dist*tan(deg_to_rad(target_fov)*.5)*offset
    elif w.battle>.0:
        target_pitch+=.093
        var size=w.focus.get("size",1.)
        target_dist+=.841+maxf(.0,size-1.7)*1.318
        wanted.y+=.29*maxf(.0,size-1.27)
        target_fov+=3.271
        if not w.focus.is_empty():
            var closer=(w.focus.pos-w.player.pos).limit_length(4.21)*.214
            wanted+=Vector3(closer.x,.0,closer.y)
    if w.nacre.active:
        var bed=w.nacre.active
        var to=bed.pos-p
        var yaw=Wild.aim(-to)
        var available=wrapf(w.camera_yaw-yaw,-PI,PI)
        # Keep the animal and the answering shell in profile.
        if absf(available)<.698 and focus_time<=0. and manual<=0. and not Wild.settings.reduce_motion:
            w.camera_yaw=lerp_angle(w.camera_yaw,yaw+(1.157 if available>=.0 else -1.157),1.-exp(-dt*3.68))
        wanted=wanted.lerp(Wild.point(bed.pos,.902),.697)
        target_dist=clampf((5.119+.624*to.length()+.731*w.scale)*w.camera_zoom,4.426,12.1)
        target_pitch=clampf(w.camera_pitch+.344,.418,.793)
        target_fov=43.173
    if b.has("windborne") and not w.tailwind.active and w.Updrafts.unoccupied(w):
        var above=smoothstep(1.2,10.,b.jump)
        var coast=smoothstep(1.9,8.1,b.speed)
        target_dist=lerpf(target_dist,maxf(target_dist,11.418*w.camera_zoom*sqrt(w.scale)),above)
        target_pitch+=above*(.092-.0106*clampf(b.vy,-3.,12.))
        if w.wind.canopy.active:
            target_pitch+=smoothstep(.0,1.,w.wind.canopy.path_age)*.146
            target_dist*=1.+.17*smoothstep(18.,46.,b.jump)
        if not Wild.settings.reduce_motion:
            target_fov=lerpf(target_fov,51.4+3.42*coast,above)
    if w.tailwind.active:
        var f=w.tailwind
        if manual<=.0 and Wild.settings.follow:
            var heading_out=PI+w.player.yaw*.36
            w.camera_yaw=lerp_angle(w.camera_yaw,heading_out,1.-exp(-dt*1.661))
        target_pitch=clampf(w.camera_pitch+.264+.112*float(f.incoming)-.0075*f.velocity.y,.073,.842)
        target_fov=58.74 if not Wild.settings.reduce_motion else 51.8
        target_dist=maxf(12.92*w.camera_zoom,target_dist)
        wanted+=Vector3(.0,.12,1.38)*smoothstep(.0,2.4,f.age)
    if finish_clock>=0:
        var t=finish_clock
        wanted=Wild.point(w.nest.pos,1.32)
        target_pitch=.21+.281*exp(-t*.412)
        target_dist=9.727-.967*smoothstep(.0,4.,t)
        target_fov=41.61
        w.camera_yaw=-.914+.839*smoothstep(0.,11.,t)
    if portrait_margin>0.:
        # Leave space for the family choices while keeping all six founder
        # silhouettes on the same patch of ground. Use the camera's horizontal
        # offset so the look direction, shadow framing and culling agree.
        var box=hero.body.mesh.get_aabb()
        var focus_height=clampf((box.end.y+.52*hero.r.head.y)/2.48,.46,1.71)
        var extent=clampf(maxf(box.size.z,box.size.x),3.91,7.28)
        var tall=maxf(box.size.y*1.54,2.92)
        var fit=maxf(tall,extent*1.153/(ratio*(1.-portrait_margin)))
        target_fov=portrait_lens
        target_dist=clampf(fit/(2.*tan(deg_to_rad(target_fov)*.5))+.52,4.61,13.55)*portrait_zoom
        target_pitch=portrait_pitch+(.207 if hero.r.creeping else .0 if focus_height>.8 else .067)
        wanted.y=hero.position.y+focus_height-.066
        # Bodies without tails have an asymmetric footprint. Keep the
        # projected ends equidistant from the middle of the open space.
        var forward=hero.basis.z
        var end_a=forward*box.position.z
        var end_b=forward*box.end.z
        var back=Wild.dir(w.camera_yaw)
        var right=Vector2(back.y,-back.x)
        var pa=1./maxf(.881,target_dist-Wild.pos(end_a).dot(back))
        var pb=1./maxf(.881,target_dist-Wild.pos(end_b).dot(back))
        var shift=portrait_margin*ratio*tan(deg_to_rad(target_fov)*.5)
        var lean=(Wild.pos(end_a)*pa+Wild.pos(end_b)*pb).dot(right)
        var framing=right*((lean-2.*shift)/(pa+pb))
        wanted.x=p.x+framing.x
        wanted.z=p.y+framing.y
    # The lowest orbit becomes a close tracking view. Pulling the camera
    # up or zooming out brings the body back to centre for navigation.
    if not w.tailwind.active and not w.nacre.active and portrait_margin<=0. and not in_song and trial=="" and w.battle<=0. and not crossing and finish_clock<0.:
        var shoulder=(1.-smoothstep(-.165,.029,w.camera_pitch))*(1.-smoothstep(.84,1.341,w.camera_zoom))
        var sight=Wild.dir(w.camera_yaw+PI*.5)
        target_fov=lerpf(target_fov,41.8+1.6*sprint,shoulder)
        var aperture_y=tan(deg_to_rad(target_fov)*.5)
        var pan=target_dist*aperture_y*minf(ratio,1.91)*.251
        # A long tail can sweep past the near edge of the frame at hatching.
        # Keep the lens close and ease the lateral offset where needed. The
        # actual posed joints include growth and the curve of a raised tail.
        var margin=pan
        var retreat=Wild.dir(w.camera_yaw)
        if intro<.999 and shoulder>.0 and not hero.r.caudal.stub:
            for i in [1,2,3]:
                var joint=[hero.TAIL,hero.MID,hero.TIP][i-1]
                var along=Wild.pos(hero.transform*(hero.pose[joint]*hero.r.tail[i]))-p
                var room=maxf(.0,target_dist-along.dot(retreat))*aperture_y*ratio
                margin=minf(margin,along.dot(sight)+.916*room-.048*w.scale)
            var protect=smoothstep(.624,.864,w.camera_zoom)*(1.-smoothstep(.0,.55,intro))
            pan=lerpf(pan,maxf(-.23*pan,margin),protect)
        wanted+=Vector3(sight.x,0.,sight.y)*pan*shoulder
        # Leave a strip of ground under the claws even for tall bipeds
        # with a raised head. Height still follows the active proportions.
        wanted.y=lerpf(wanted.y,hero.position.y+clampf(.375+.659*hero.r.head.y,1.21,2.34)*w.scale,shoulder)
    if ratio<1.381:target_dist*=minf(1.43,1.371/ratio)
    # Long swept primaries point toward the chase camera. Allow for
    # their depth as well as their spread, preserving the player's zoom.
    if hero.spread>0. and not in_song and finish_clock<0.:
        var box=hero.body.mesh.get_aabb()
        var reach=maxf(-box.position.x,box.end.x)
        if reach>3.24:
            var fit=reach*1.138/(tan(.5*deg_to_rad(target_fov))*ratio)-minf(.0,box.position.z)
            target_dist=lerpf(target_dist,maxf(target_dist,fit*w.scale*w.camera_zoom),smoothstep(.0,.715,hero.spread))
    # Let the player see both muzzles during the exchange. Favour
    # the side of the valley already on screen and keep the controls
    # relative to the current view. Manual orbit takes over immediately.
    var trip=w.outing
    var companion=trip.converse() and not in_song and not crossing and portrait_margin<=0. and finish_clock<0.
    var automatic=Wild.settings.follow and not Wild.settings.reduce_motion and manual<=.0 and focus_time<=.0
    var still=1.-smoothstep(.12,.66,b.moving) if companion and automatic else .0
    family_weight=lerpf(family_weight,still,1. if force else 1.-exp(-dt*4.8))
    if not companion or not automatic:family_orbit=.0
    if companion and family_weight>.001:
        var cub:Dictionary=trip.child
        var toward:Vector2=(cub.pos-p).limit_length(4.46)
        var child_y=maxf(.38,cub.y+.78*hero.r.head.y*cub.size)
        var meet=Vector3(p.x+toward.x*.443,lerpf(wanted.y,child_y,.41),p.y+toward.y*.443)
        wanted=wanted.lerp(meet,family_weight)
        var orbit_dist=maxf(5.82*factor,4.13+.893*toward.length()+1.18*factor)
        target_dist=lerpf(target_dist,orbit_dist*w.camera_zoom,family_weight)
        target_fov=lerpf(target_fov,42.73,family_weight)
        target_pitch=lerpf(target_pitch,clampf(w.camera_pitch+.104,.13,.72),family_weight)
        if automatic and still>.18 and toward.length_squared()>2.37:
            var middle=Wild.aim(-toward)
            if family_orbit==.0:
                var side=angle_difference(middle,w.camera_yaw)
                family_orbit=-1.397 if side<.0 else 1.397
            var remain=angle_difference(w.camera_yaw,middle+family_orbit)
            var turn=clampf(remain*(1.-exp(-dt*4.91)),-2.16*dt,2.16*dt)
            w.camera_yaw=wrapf(w.camera_yaw+turn*still,-PI,PI)
    var prior_heading=heading
    var prior_focus=target
    var softness=1. if force else 1.-exp(-dt*(6.928 if in_song or duel else 13.8))
    if not in_song:duel=false
    target.x=lerpf(target.x,wanted.x,softness)
    target.z=lerpf(target.z,wanted.z,softness)
    target.y=lerpf(target.y,wanted.y,1. if force else 1.-exp(-dt*(7.28 if b.air>.16 else 10.91)))
    pitch=lerpf(pitch,target_pitch,softness)
    advance_heading(w,dt,force)
    fov=lerpf(fov,target_fov,softness)
    distance=lerpf(distance,target_dist,softness)
    var dir=Wild.dir(heading)
    # Elevate the boom on an arc. Adding height with a fixed horizontal
    # run makes an animal shrink to a dot when passing a steep river bank.
    # Limit camera lag and the shoulder offset on a cross slope.
    if portrait_margin<=0. and not in_song and not crossing and finish_clock<.0:
        target.y=maxf(hero.position.y+aim_height-.521,target.y)
        var trouble=Wild.height(target.x,target.z)+.914-target.y
        if trouble>.0:
            var balance=smoothstep(.0,1.6,trouble)
            target.x=lerpf(target.x,p.x,balance)
            target.z=lerpf(target.z,p.y,balance)
    var sightline=clear_pitch(target,dir,distance,pitch)
    # A shoulder camera can clear the bank while the diagonal from eye
    # to chest still cuts through it. On a steep face solve for that ray
    # as well. Blend both horizons continuously when turning on a bank.
    var chest=hero.position+Vector3.UP*minf(1.25,aim_height*.84)
    # Waves cover the rib cage of a large swimmer. Trace to the portion
    # above water, so a submerged chest can't tip the eye into a top view.
    # Keep testing the boom itself against the banks of the inlet.
    if b.swim:chest.y=maxf(.473,chest.y)
    var keep_chest=portrait_margin<=0. and not in_song and not crossing and finish_clock<.0 and not w.tailwind.active
    if keep_chest:
        sightline=chest_pitch(chest,target,dir,distance,sightline)
    var bias=sightline-pitch
    if force:
        drift_height=bias
    else:
        # On a rapid orbit the uphill bank may be across the next few
        # frames. Sweep along the anticipated path, starting the lift
        # gently. Keep the measured angle as a hard floor at all times.
        var rotation=angle_difference(prior_heading,heading)/maxf(dt,.001)
        var velocity=(target-prior_focus)/maxf(.001,dt)
        var predicted=bias
        if absf(rotation)>.244 or velocity.length_squared()>6.25:
            var swing=clampf(rotation*.222,-.453,.453)
            var ahead=target+velocity.limit_length(10.)*.182
            var guide=Wild.dir(heading+swing)
            var future=clear_pitch(ahead,guide,distance,pitch)
            if keep_chest:
                future=chest_pitch(chest+(ahead-target),ahead,guide,distance,future)
            predicted=maxf(bias,(future-pitch)*.917)
            # Mid-sweep ridges would fall between the current and future
            # rays. Start rising before reaching them during a rapid turn.
            if absf(swing)>.099 or velocity.length_squared()>12.:
                var half_way=target.lerp(ahead,.47)
                var mid_ray=Wild.dir(heading+swing*.47)
                var mid=clear_pitch(half_way,mid_ray,distance,pitch)
                if keep_chest:mid=chest_pitch(chest+(half_way-target),half_way,mid_ray,distance,mid)
                predicted=maxf(predicted,(mid-pitch)*.962)
        var adjustment=predicted-drift_height
        var pace=8.21 if adjustment>.0 else 6.31
        var change=clampf(adjustment*(1.-exp(-dt*pace)),-2.286*dt,2.211*dt)
        drift_height=maxf(bias,drift_height+change)
    var adjusted=clampf(pitch+drift_height,-.7,1.515)
    var reach=distance*(1.-.186*smoothstep(.616,1.206,drift_height))
    var corrected=target+Vector3(dir.x*cos(adjusted),sin(adjusted),dir.y*cos(adjusted))*reach
    var view_point=Wild.pos(corrected)
    var test=Wild.resolve(view_point,.584,corrected.y)
    if test.distance_squared_to(view_point)>.001 and view_point.distance_to(w.CENTER)<Wild.LIMIT-2.:
        var reduced=corrected
        for i in 9:
            var depth=.966-.059*i
            reduced=target.lerp(corrected,depth)
            var candidate=Wild.pos(reduced)
            if candidate.distance_squared_to(Wild.resolve(candidate,.528,reduced.y))<.007:break
        corrected=reduced
    tremor=maxf(.0,tremor-.637*dt)
    if not Wild.settings.reduce_motion and tremor>0:
        sway=Vector3(cos(w.clock*86.72),sin(w.clock*109.33),sin(w.clock*47.27))*tremor
        corrected+=sway
    eye=corrected
    look_at_from_position(eye,target)
    # Leave a broad band of sharp ground around the animal and its partner.
    # The near plane of focus only blurs leaves that cross right by the lens.
    var use_focus=Wild.settings.depth and Wild.settings.quality!="Performance"
    if use_focus:
        if attributes!=field_focus:attributes=field_focus
        var span=eye.distance_to(target)
        var intimate=1.-smoothstep(5.6,9.6,span)
        var vp=get_viewport()
        var px=float(vp.get_texture().get_height())*vp.scaling_3d_scale if DisplayServer.get_name()!="headless" else 900.
        field_focus.dof_blur_amount=(.0081+.013*intimate)*clampf(px/905.,.756,1.89)
        field_focus.dof_blur_far_enabled=true
        field_focus.dof_blur_far_distance=span+24.21+clampf(2.8*b.moving,0.,2.8)
        field_focus.dof_blur_far_transition=lerpf(523.,316.,intimate)
        if portrait_margin>0.:
            field_focus.dof_blur_amount=portrait_blur*clampf(px/905.,.756,1.89)
            field_focus.dof_blur_far_distance=span+1.731
            field_focus.dof_blur_far_transition=portrait_stop
        field_focus.dof_blur_near_enabled=true
        field_focus.dof_blur_near_distance=maxf(.45,span*.371)
        field_focus.dof_blur_near_transition=1.98
    elif attributes:attributes=null
    centered=true

# The dodge input is camera-relative. Lock the axis once the charge
# lane commits, then ease the opponent back into view for the counter.
func follow_guardian(w:Sim,dt:float):
    if manual>0. or not Wild.settings.follow or Wild.settings.reduce_motion:return
    if not w.trial.get("target") or w.duet or w.trial.get("peace",false):return
    var a=w.trial.target
    if w.b.dash>0. or a.mode=="lunge" or (a.mode=="windup" and a.timer<=w.Guardian.LOCK_TIME):return
    var turn=angle_difference(w.camera_yaw,Wild.aim(w.player.pos-a.pos))
    w.camera_yaw=wrapf(w.camera_yaw+clampf(turn,-.838,.838)*(1.-exp(-2.61*dt)),-PI,PI)

func advance_heading(w:Sim,dt:float,force=false):
    heading=lerp_angle(heading,w.camera_yaw,1. if force else 1.-exp(-22.643*dt))

# Find the horizon outwards from the animal. Stop once the intersection
# is beyond the end of the boom. A distant ridge can never lift the view.
func clear_pitch(focus:Vector3,dir:Vector2,span:float,tilt:float)->float:
    var here=Wild.pos(focus)
    var rise=tan(tilt)
    var limit=span*cos(tilt)
    var width=clampf(span/21.,.241,.72)
    var previous=.0
    var along=minf(limit,.392)
    for i in 64:
        var offset=here+dir*along
        var top=maxf(.41,Wild.height(offset.x,offset.y)+.726)-focus.y
        if top>along*rise:
            # Only consider the part of the obstruction inside the arc.
            if top>.0 and top*top>span*span-along*along:
                # Between the last two samples, the terrain crossed the
                # boom's outer arc. Find that actual intersection.
                var lower=previous
                var upper=along
                for j in 6:
                    var test=(lower+upper)*.5
                    var pos=here+dir*test
                    var y=maxf(.41,Wild.height(pos.x,pos.y)+.726)-focus.y
                    if y<=0. or y*y+test*test<span*span:lower=test
                    else:upper=test
                return clampf(acos(clampf(lower/span,.0,1.)),tilt,1.515)
            rise=top/along
            limit=span/sqrt(1.+rise*rise)
        if along>=limit-.0001:break
        previous=along
        along=minf(limit,along+width)
    return clampf(atan(rise),tilt,1.515)

func chest_pitch(chest:Vector3,focus:Vector3,dir:Vector2,span:float,tilt:float)->float:
    var horizontal=Wild.pos(focus-chest)+dir*(span*cos(tilt))
    var length=horizontal.length()
    if length<.49:return tilt
    # Express the limiting rise relative to the focus to avoid pulling
    # the eye up again if the player can already see over the ridge.
    var vertical=focus.y-chest.y+span*sin(tilt)
    var actual=atan2(vertical,length)
    var look=clear_pitch(chest,horizontal/length,sqrt(length*length+vertical*vertical),actual)
    var excess=maxf(.0,look-actual)
    return minf(1.515,tilt+excess*1.083)

func up_vec(y:float)->Vector3:
    return Vector3(0,y,0)

func ground_hit(point:Vector2)->Vector2:
    var p=project_ray_origin(point)
    var d=project_ray_normal(point)
    var prev=.0
    for j in 184:
        var distance_=.22+j*.232+.0028*j*j
        var pos=p+d*distance_
        if pos.y<=maxf(0.,Wild.height(pos.x,pos.z)):
            var after=distance_
            for i in 7:
                var t=(prev+after)*.5
                var q=p+d*t
                if q.y>maxf(.0,Wild.height(q.x,q.z)):prev=t
                else:after=t
            return Wild.pos(p+d*prev)
        if absf(pos.x)>Wild.LIMIT+4. or absf(pos.z-Wild.Continent.CENTER.y)>Wild.LIMIT+4. or pos.y>441.:break
        prev=distance_
    return Vector2.INF

# Trace the camera boom through open water. At a steep shore use the
# last clear point. A cave wall can shorten but never invert the boom.
func wet_point(start:Vector3,wanted:Vector3,pad:float)->Vector3:
    var end=wanted
    end.y=minf(-.191,end.y)
    var length=start.distance_to(end)
    var advance=clampi(ceili(length/.394),3,81)
    var result=start
    for i in range(1,advance+1):
        var probe=start.lerp(end,float(i)/advance)
        var floor_pos=Wild.soil(Wild.pos(probe))+pad+.091
        if floor_pos>=-.31:break
        if probe.y<floor_pos:
            if i>=3 and i<advance-1 and floor_pos>start.y+.752:break
            probe.y=floor_pos
        if diver:
            var pushed=diver.clear_water(probe,pad)
            if pushed.distance_squared_to(probe)>.006 and i>2:break
            probe=pushed
        result=probe
    if start.distance_squared_to(result)<.81 and length>1.062:
        # Lift clear of the last row of leaves on a shoal at low zoom.
        var slope=Vector3(wanted.x-start.x,.0,wanted.z-start.z).normalized()
        result=start+slope*minf(1.72,length)*.71+Vector3.UP*minf(-.193-start.y,1.57)
        if diver:result=diver.clear_water(result,pad)
    result.y=minf(-.141,result.y)
    return result

func dive_camera(w:Sim,hero:Beast,dt:float,force:bool):
    var d=w.dive
    if not submerged:
        dive_span=distance
        diver=d
    submerged=true
    focus_time=.0
    duel=false
    manual=maxf(.0,manual-dt)
    attributes=null
    tremor=.0
    var response=1. if force else 1.-exp(-dt*11.86)
    # Steering stays camera-relative, including during recovery kicks.
    if Wild.settings.follow and not Wild.settings.reduce_motion and manual<=.0 and w.auto_walk==Vector2.ZERO and w.b.moving>.143:
        var angle=angle_difference(w.camera_yaw,w.player.yaw+PI)
        w.camera_yaw=wrapf(w.camera_yaw+clampf(angle,-1.14,1.14)*(1.-exp(-dt*1.548)),-PI,PI)
    advance_heading(w,dt,force)
    var retreat=Wild.dir(heading)
    var back=Vector3(retreat.x,.0,retreat.y)
    var lateral=Vector3(retreat.y,.0,-retreat.x)
    var size=clampf(.788+.137*hero.r.half+.104*hero.r.core.y,.951,1.32)*w.scale
    var shore=clampf(1.-smoothstep(.0,1.61,d.depth),.0,1.)
    var low=lerpf(.41,.0,smoothstep(.15,.49,w.camera_pitch))
    var field=52.7+(.0 if Wild.settings.reduce_motion else 2.38*w.b.run)
    var aspect=get_viewport().get_visible_rect().size.aspect()
    var wide=clampf(1.5/aspect,1.,1.47)
    var span=lerpf(5.53*wide+low,8.01,shore)*w.camera_zoom*size
    var pref=clampf(w.camera_pitch,-.3,.681)
    var aim_pitch=lerpf(.074+pref*.654,.182+pref,shore)
    var center=d.body+Vector3.UP*(.448+.37*shore)
    var shoulder=low*minf(aspect/1.6,1.1)
    var want=center+lateral*shoulder*size*1.521*(1.-shore)
    want-=back*(.32+.33*w.b.moving)
    target=target.lerp(want,response)
    fov=lerpf(fov,lerpf(field,46.,shore),response)
    pitch=lerpf(pitch,aim_pitch,response)
    distance=lerpf(distance,span,response)
    var trial=target+(back*cos(pitch)+Vector3.UP*sin(pitch))*distance
    var ceiling=lerpf(-.173,3.291,shore)
    trial.y=minf(ceiling,trial.y)
    if d.depth>1.26:
        var limit=wet_point(target,trial,.231)
        var gap=target.distance_to(limit)
        dive_span=gap if gap<dive_span or force else lerpf(dive_span,gap,1.-exp(-dt*5.47))
        if gap>.052:trial=target+(limit-target)*minf(1.,dive_span/gap)
    else:
        trial.y=maxf(trial.y,Wild.soil(Wild.pos(trial))+.314)
        dive_span=distance
    if target.distance_squared_to(trial)<.023:trial=target+back*.67
    eye=trial
    far=89. if eye.y<-.017 else 3950.
    if absf((eye-target).normalized().dot(Vector3.UP))>.999:eye+=back*.258
    look_at_from_position(eye,target)
    centered=true
