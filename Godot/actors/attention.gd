extends RefCounted

# The player listens on a prowl or a family outing. Advance from the simulation
# clock so a paused view, including the instant of a call, holds still.
var stamp:=-1.
var gaze:=Vector2.ZERO
var neck:=Vector2.ZERO
var tracking:=.0
var focus:=.0
var pricked:=.0
var heard:=-1.
var side_at_call:=.0
var inhale:=.0
var dilation:=.0

func seek(a,w):
    var p=w.prowl
    var t:float=w.clock
    var dt:=clampf(t-stamp,.0,.2) if stamp>=.0 else .0
    stamp=t
    var outing=w.get("outing")
    var family:bool=not p.active and outing!=null and outing.active and a.prowl<=.001
    var target:Dictionary=outing.child if family else p.subject
    var watching:=.0
    if target and (p.active or family):
        var calling:bool=not p.phrase.is_empty() and p.remaining>.0
        if family:calling=target.has("vocal") and t-target.vocal_at<target.vocal.duration
        var blocked:bool=not family and p.readings.get(target.id,{}).get("blocked",false)
        if calling or not blocked:
            # Resolve the bearing at the listener's eyes. Use the same
            # location as the animal's voice, even at another mesh level.
            var source:=Vector3(target.pos.x,target.y+1.27*target.size,target.pos.y)
            var eye:Vector3=a.transform*a.r.eyes
            var local:Vector3=a.basis.orthonormalized().transposed()*(source-eye)
            var yaw:=atan2(local.x,local.z)
            var pitch:=atan2(-local.y,maxf(.4,Vector2(local.x,local.z).length()))
            # Fade the turn near the tail, keeping the ears up without
            # snapping left to right as the subject passes behind us.
            var bearing:=clampf(yaw,-.91,.91)*(1.-smoothstep(2.17,PI,absf(yaw)))
            var goal:=Vector2(bearing,clampf(pitch,-.32,.31))
            var reach:float=5.12 if family else p.range_m
            watching=1.-smoothstep(reach,reach+2.47,w.player.pos.distance_to(target.pos))
            if family:
                var forward=1.-smoothstep(1.29,2.37,absf(yaw))
                watching*=forward*(1.-smoothstep(.14,.81,a.walking))*(1. if outing.converse() else .631)
            if calling and heard!=target.vocal_at:
                heard=target.vocal_at
                side_at_call=sin(yaw)
            # Eyes lead the heavier skull. Limit the turn rate on an
            # abrupt change of subject, independent of frame rate.
            if watching>.0:
                gaze+=((goal-gaze)*(1.-exp(-dt*24.))).limit_length(11.91*dt)
                neck+=((goal-neck)*(1.-exp(-dt*6.13))).limit_length(4.38*dt)
    if p.active or family:tracking=lerpf(tracking,watching,1.-exp(-dt*10.))
    # Release the neck promptly if an action interrupts the low gait.
    var busy:=maxf(maxf(a.bite,a.call_amt),maxf(a.forage,a.air))
    var ready:=.0 if a.swimming or a.asleep else float(a.prowl)*(1.-clampf(busy,.0,1.))
    if family and not a.asleep:
        ready=(.79 if a.swimming else 1.)*(1.-clampf(busy,.0,1.))
    focus=ready*tracking
    pricked=ready*((.46+.54*tracking) if not family else .83*tracking)
    # The ear moves first. A quick intake of breath raises the nose,
    # then the iris opens more gradually and returns to ambient size.
    inhale=.0
    dilation=.0
    if heard>=.0 and not Wild.settings.reduce_motion:
        var age:=stamp-heard
        inhale=focus*smoothstep(.108,.247,age)*(1.-smoothstep(.261,.573,age))
        dilation=focus*smoothstep(.207,.526,age)*(1.-smoothstep(.587,1.293,age))

# Share the turn between atlas and neck. A thick collar has little
# room under the jaw. Carry more of that turn from the shoulders.
func bend(r)->Vector2:
    var travel:=clampf(.811*neck.x,-.56,.56)
    var shift:=.74*(1.-smoothstep(.725,.946,r.skull_mobility))
    return Vector2(.32+.68*shift*r.skull_mobility,.68*(1.-shift))*travel

func head(a,upper:Vector3,yaw:float,ordinary:Vector3)->Vector3:
    var shoulder:Vector3=a.pose[a.CHEST].basis.z.normalized()
    var pitch:=clampf(.623*neck.y+asin(shoulder.y)-upper.x,-.186,.153)
    var goal:=Vector3(pitch,yaw,.051*neck.x)
    return ordinary.lerp(goal,focus)+Vector3(-.029,.0,.049*neck.x)*inhale

# Counter the actual skull turn and the slope before moving the pupils.
func eyes(head_pose:Transform3D,ordinary:Vector2,wander:Vector2)->Vector2:
    var forward:=head_pose.basis.z.normalized()
    var residual:=gaze-Vector2(atan2(forward.x,forward.z),-asin(forward.y))
    return ordinary.lerp(residual+.117*wander,focus)

func ear(side:float,ordinary:Vector3,placed:bool)->Vector3:
    var flex:=.0
    if heard>=.0 and not Wild.settings.reduce_motion:
        # The nearer pinna turns first. Let the cartilage rebound once.
        var age:=stamp-heard-.087*clampf(.5-.95*side_at_call*side,.0,1.)
        flex=smoothstep(.044,.12,age)*(1.-smoothstep(.126,.284,age))
        flex-=.23*smoothstep(.191,.281,age)*(1.-smoothstep(.284,.52,age))
    var yaw:=clampf(.359*gaze.x-.063*neck.x,-.27,.27)
    # The Lynx ear's outward tilted mount needs more lift than a native
    # ear. Work locally so a moved or mirrored socket stays planted.
    var alert:=Vector3(.207+.163*flex,-.123*side+yaw,side*(.051+.086*flex))
    if placed:alert=Vector3(.211+.168*flex,-.143*side+yaw,side*(.214+.118*flex))
    return ordinary.lerp(alert,.91*pricked)
