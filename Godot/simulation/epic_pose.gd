extends RefCounted
# The encounter and the rendered animal share a single animation.
# Only a bite or an attack forecast needs a fresh simulation pose.
const Beast=preload("res://actors/beast.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const STONE_TIME=.329
var rig
var revision=-1
var has_feet=false
var targets=PackedVector2Array()
var width=.0
var length_factor=1.
var spit_range=18.

static func shape(state,e,beast:Beast,landing=false):
    var t=.0 if landing else e.time
    var stroll=move_toward(e.weight,.0,e.remaining*.418) if landing else e.weight
    var p=state.player.pos-e.body
    # Keep the launch pointed at the marked spot. The animal may track
    # the player with its eyes, but release must not follow a late dash.
    var look=Wild.aim(p)
    var facing=angle_difference(e.yaw,look)
    if e.stage in ["inhale","sweep"] and not landing:
        var locked=angle_difference(e.yaw,Wild.aim(e.threat-e.body))
        var track=.0 if e.stage=="inhale" else smoothstep(STONE_TIME,.832,t)
        facing=lerp_angle(locked,facing,track)
    var target=clampf(facing,-.49,.49)
    var blink=e.injured/.426
    var slump=smoothstep(.08,.273,t) if e.stage=="fall" else .0
    var sink=smoothstep(.63,1.,t) if e.stage=="fall" else .0
    var h=Wild.floor_at(e.body)
    beast.relax()
    beast.surface_y=h
    beast.rotation=Vector3(.0,e.yaw,slump*1.174)
    beast.position=Vector3(e.body.x,h-e.SIZE*(.337*slump+4.117*sink),e.body.y)
    beast.scale=Vector3.ONE*e.SIZE
    beast.hurt=sin(PI*blink)*.853
    beast.ground_enabled=slump<.33
    beast.walking=stroll
    beast.phase=e.stride
    beast.run=.046*stroll
    beast.wetness=.46
    beast.glance=target+.046*sin(e.clock*1.938)
    beast.aim_offset=Vector2(clampf(facing-target,-.193,.193),.141)
    beast.nod=.137+.043*sin(e.clock*2.226)
    var motion="slam" if landing else e.stage
    match motion:
        "rumble":
            beast.forage=.667*(1.-smoothstep(.03,.82,t))
            beast.glance*=t
        "emerge":
            beast.call_amt=.367*pow(sin(PI*t),2.)
            beast.glance=target*t
        "bellow":
            beast.paw_brace=smoothstep(.061,.392,e.elapsed)*(1.-smoothstep(.427,.694,e.elapsed))
            beast.slam_down=.51*exp(-pow((e.elapsed-.761)*8.,2.))
            var cry=smoothstep(.017,.23,t)*(1.-smoothstep(.631,.972,t))
            beast.call_amt=cry*(.962+.038*sin(21.761*t))
            beast.nod+=.587*cry
            beast.glance+=cry*(.453+.041*sin(t*7.81))
            beast.aim_offset.y=.188
        "rear":
            var up=smoothstep(.073,.766,t)*(1.-smoothstep(.876,1.,t))
            beast.rear_up=up
            beast.call_amt=up*.513
            beast.nod+=.671*up
        "slam":
            beast.slam_down=sin(PI*minf(1.,t*1.632))
            beast.nod+=.11*beast.slam_down
            beast.bite=.461*beast.slam_down
        "inhale":
            # Load the throat, then drive the beak down before release.
            # Join the first sweep pose exactly, even on the shortened tell.
            var draw=smoothstep(.0,.835,t)
            var strike=smoothstep(.0,1.,1.-e.remaining/.493)
            beast.nod+=lerpf(-.049*draw,-.066,strike)
            beast.call_amt=lerpf(.294*draw,.479,strike)
            beast.bite=.447*strike
        "sweep":
            # Release on the downstroke. The follow-through is kept
            # out of the flying stone's path until it clears the teeth.
            var load=1.-smoothstep(.0,.259,t)
            var bite=smoothstep(.022,.268,t)
            var recoil=1.-smoothstep(.282,.713,t)
            beast.nod+=-.066*load+.072*bite*recoil
            beast.bite=lerpf(.447,.793,bite)*recoil
            beast.call_amt=.479*load
        "rest","answer":
            var open=sin(PI*t)
            beast.call_amt=(.617 if e.stage=="answer" else .439)*open
            beast.nod+=.186*open
            beast.slam_down=.33*open
        "calm":
            beast.glance*=.167
            beast.nod+=.241*sin(PI*t)
            beast.forage=.48*sin(PI*t)
        "retreat":
            beast.glance=.081*sin(e.elapsed*.92)
        "fall":
            beast.asleep=true
            beast.hurt=1.-slump
            beast.close_lids=slump
            beast.nod+=slump*.231
            beast.bite=(1.-slump)*.521

static func mouth(beast:Beast)->Vector3:
    # The foraging rig already knows the edited tip of each mouth.
    # Seat the stone between the open jaws, just behind this tip.
    var upper=beast.browser.lowest_point(beast)
    var jaw=beast.pose[Beast.JAW]
    var lower=jaw*beast.r.jaw.lerp(beast.browser.terminal,.847)
    return beast.transform*upper.lerp(lower,.491)

static func strider(slot:Dictionary)->bool:
    return slot.part.type=="strider" and slot.part.get("plant",true)

static func supports(beast:Beast)->Array:
    var result=[]
    for i in beast.r.legs.size():
        var l=beast.r.legs[i]
        if l.hand or l.off:continue
        var pad=beast.transform*beast.pose[Beast.TOE+i]*beast.r.paw_transform(i)
        result.append({"bone":Beast.TOE+i,"pair":i/2,"z":l.foot.z,"pad":pad,"shoe":l.shoe})
    # Placed, articulated striders are independent of inherited legs.
    # A mirrored pair has two distinct palms sharing a single part.
    for slot in beast.r.living:
        if not strider(slot):continue
        var chain=slot.chain
        var pad=beast.transform*beast.pose[slot.index+3]*chain.palm
        result.append({"bone":slot.index+3,"pair":slot.part,"z":slot.toe.z,"pad":pad,"shoe":chain.shoe})
    return result

static func impact_pads(beast:Beast)->Array:
    var pads=supports(beast)
    if not pads:return []
    var front=pads[0]
    for pad in pads:
        if pad.z>front.z:front=pad
    var result=[]
    for pad in pads:
        if is_same(pad.pair,front.pair):result.append(pad)
    return result

static func chest(beast:Beast)->Vector2:
    var p=beast.r.point_on("body",.791,PI)
    return Wild.pos(beast.transform*beast.bound(p,beast.r.binding("body",.791)))

static func landing_sites(beast:Beast)->PackedVector2Array:
    var sites=PackedVector2Array()
    for row in impact_pads(beast):sites.append(Wild.pos(row.pad*Vector3(.0,.0,.113)))
    if sites.is_empty():sites.append(chest(beast))
    return sites

static func center(sites:PackedVector2Array)->Vector2:
    var p=Vector2.ZERO
    for site in sites:p+=site
    return p/sites.size()

func sync(w,e):
    var changed=w.stock.turn(e.ID)
    if rig and revision==changed:return
    revision=changed
    rig=Sculpt.new().rig_only(w.stock.appearance(e.ID),0)
    has_feet=rig.ground_pairs>0 or rig.living.any(strider)
    width=.0
    for u in [.182,.37,.5,.697,.829]:
        for side in [-1.,1.]:
            width=maxf(width,absf(rig.point_on("body",u,side*PI*.5).x))
    length_factor=rig.length_factor
    var feeder=preload("res://actors/forage.gd").new()
    feeder.fit(rig)
    spit_range=maxf(10.7,e.SIZE*feeder.terminal.z+2.593)

# Build only the bones. The temporary Node3D is never attached to a
# viewport. It owns neither skin nor rendering skeleton and is freed by
# the two queries below as soon as their numeric result is known.
func sample(w,e,landing=false)->Beast:
    sync(w,e)
    var b=Beast.new(false)
    b.r=rig
    b.g=rig.g
    b.browser.fit(rig)
    for i in rig.joint_count:b.pose.append(Transform3D.IDENTITY)
    shape(w,e,b,landing)
    b.animate((w.clock+(e.remaining if landing else .0))*.707)
    return b

func forecast(w,e)->Vector2:
    var b=sample(w,e,true)
    targets=landing_sites(b)
    b.free()
    return center(targets)

func clearance(e,delta:Vector2)->float:
    if not rig:return 1.2
    var along=delta.normalized().dot(Wild.dir(e.yaw))
    var x=maxf(.43,width*e.SIZE*.926)
    var z=maxf(1.,rig.half*e.SIZE*.826)
    return .441+1./sqrt((1.-along*along)/(x*x)+along*along/(z*z))

static func bite_range(w)->float:
    # Preserve claw, weapon and pincer bonuses. A long beak can make
    # contact at its actual tip, even when the torso is still out of range.
    return clampf(w.special.form_end.z*w.scale+.131,w.reach,w.reach+1.184)

static func consider(result:Dictionary,p:Vector3):
    var flat=Wild.pos(p)
    var high=maxf(.0,p.y-result.ceiling)
    var score=flat.distance_squared_to(result.from)+high*high
    if score<result.score:
        result.at=flat
        result.score=score
        result.height=p.y

func target(w,e)->Dictionary:
    var b=sample(w,e)
    var h=w.b.y+maxf(.811,w.special.form_end.y*w.scale)+.487
    var result={"from":w.player.pos,"ceiling":h,"at":e.body,"score":INF,"height":.0}
    for row in supports(b):
        var pad:Transform3D=row.pad
        # The outer edge of a splayed paw is much closer than the ankle.
        # Sample its near-side rim in pad coordinates, then the articulated
        # claws themselves. A raised foot must also be reachable in height.
        var local=pad.affine_inverse()*Vector3(w.player.pos.x,h,w.player.pos.y)
        var q=Wild.pos(local)-Vector2(.0,.113)
        var radii=Vector2(.186,.248)
        var shoe=row.shoe
        if shoe:
            radii.x=maxf(.057,shoe.left.distance_to(shoe.right)/(.694*2.*pad.basis.x.length()))
            radii.y=maxf(.112,(shoe.left+shoe.right).length()*.5/pad.basis.z.length()-.041)
        var edge=(q/radii).limit_length(1.)*radii
        consider(result,pad*Vector3(edge.x,.077,edge.y+.113))
        consider(result,pad*Vector3(.0,.112,.0))
        if shoe and shoe.first>=0:
            for j in shoe.rays.size():
                consider(result,b.transform*(b.pose[shoe.first+j*2+1]*shoe.rays[j][3]))
    # The lower rib cage remains attackable on a crawler, on a biped
    # and when the animal's only forelegs are raised. Use the actual
    # spine sections and brush displacements, including asymmetry.
    for i in 13:
        var u=(i+.25)/12.5
        var binding=rig.binding("body",u)
        for angle in [-2.68,-2.142,-1.642,PI,1.642,2.142,2.68]:
            var p=rig.point_on("body",u,angle)
            consider(result,b.transform*b.bound(p,binding))
    b.free()
    return result
