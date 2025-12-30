extends RefCounted
# The dimensions of the mouth tool differ greatly between a pincer and a
# browsing proboscis. Choose the terminal feeding point in its own geometry.
# The feeding pose is solved in the current chest frame, including the slope.
const TIPS={
    "sip":Vector3(0.,-.719,.913),
    "pick":Vector3(0.,-.081,1.367),
    "shears":Vector3(0.,-.136,.808),
    "beak":Vector3(0.,-.113,.898),
    "sieve":Vector3(0.,-.129,.973),
    "borer":Vector3(0.,-.184,.803),
    "nut":Vector3(0.,-.173,.843),
    "croc":Vector3(0.,-.137,1.113),
    "raker":Vector3(0.,-.094,.899)}
var terminal:Vector3
var tip_bone=1
var head_tilt:float
var neck_range:float
var tuck:float
var sink:float
var shoulder:float
var stance:float
var head_y:float
var demand=.0
var terrain=.0
var weight=.0
var shift=.0
var angle=Vector2.ZERO
var swing=.0
var chew=.0
var counter=.0
var pace=.0
var twitch=.0

func fit(r):
    var mouth=r.form.mouth
    var local=TIPS.get(mouth,Vector3(0,-.168,.701))
    var tip=r.snout_point(local,r.custom_jaw)*r.size+r.mouth_shift
    terminal=r.head+tip
    tip_bone=44 if mouth=="sip" else 1
    head_tilt=clampf(1.316+atan2(tip.y,tip.z),.397,1.412)
    # Limit flexion at each of the weight-bearing joints. Animals with
    # higher shoulders bow through their ribcage before reaching forward.
    var vertebra:Vector3=r.head-r.neck
    neck_range=clampf(.889+.69*atan2(vertebra.y,vertebra.z),.668,1.392)
    var source=r.neck-r.core
    var gap=r.neck.y-vertebra.length()*.899-tip.length()*.881
    var down=clampf((gap+.046)/maxf(.5,source.z+.167),.025,.544)
    tuck=minf(.378,.067+.557*down)
    shoulder=minf(.253,.041+.39*down)
    sink=clampf(.266*r.half*tuck+.204*down,.017,.297)
    stance=clampf(.19+.423*down,.194,.387)
    if r.biped or r.ground_pairs==1:
        tuck=clampf(.272+.276*down,.223,.495)
        sink=.104+.072*down
        shoulder=.064
    elif r.creeping:
        tuck=.041
        shoulder=.15
        sink=.017
    head_y=r.head.y

func start(b,t:float):
    weight=b.forage*(1.-b.air)*(1.-b.call_amt)*(1.-b.hurt)*(1.-b.bite*.423)*(1.-b.walking*.91)
    if b.swimming or b.asleep or b.glide:weight=.0
    weight=clampf(weight,.0,1.)
    shift=.0
    chew=.0
    swing=.0
    counter=.0
    demand=.0
    if weight<.0001:return
    # Small lateral arcs crop the neighbouring stems. The jaw works
    # in uneven groups with a short pause as the head goes up to chew.
    var nibble=t*1.949+.563*sin(t*.731)
    var rate=t*7.73+.64*sin(t*1.817)
    var gather=.5+.5*sin(rate)
    var sweep=sin(nibble*.521)+.37*sin(nibble*1.413)
    shift=weight*.081*sweep
    swing=.164*sweep*weight
    chew=(.062+.171*gather)*weight
    twitch=.042*cos(rate+.9)*weight
    pace=.5+.5*cos(nibble)
    demand=.097+.045*pace+.068*gather
    counter=.082*sin(nibble*.507)*weight
    if tip_bone==44:demand+=.044

func lowest_point(b)->Vector3:
    return b.pose[tip_bone]*terminal

func solve(b,neck:Vector3,skull:Vector3):
    if weight<.0001:return
    var r=b.r
    var chest=b.pose[b.CHEST]
    var neck_base=chest*r.neck
    var chord=r.head-r.neck
    var head_vector=terminal-r.head
    if b.juvenile>.0:head_vector*=b.Growth.cranium(r,b.juvenile)
    var tilt=chest.basis.get_euler().x
    var head_pitch=head_tilt-tilt+.061*pace
    var look=swing-.083*b.glance
    var head_rotation=Basis.from_euler(Vector3(head_pitch,look,-.22*swing))
    var lip=chest.basis*head_rotation*head_vector
    var maximum=neck_range+.08
    var yaw=Basis(Vector3.UP,swing)
    var pivot=chest.basis*yaw
    var end=neck_base+pivot*Basis(Vector3.RIGHT,maximum)*chord+lip
    terrain=.0
    if b.weight_on_legs>.0:
        var level=b.ground_at(end)
        terrain=clampf(level,-.81,.91)
    var target=demand+terrain
    # Solve for the neck angle that brings the lower lip to the ground.
    # Keep a rest orientation for the skull so the eyes look forward.
    var lower=.0
    var upper=maximum
    for i in 8:
        var mid=(lower+upper)*.5
        var y=neck_base.y+(pivot*(Basis(Vector3.RIGHT,mid)*chord)).y+lip.y
        if y>target:lower=mid
        else:upper=mid
    var incline=minf(maximum,(lower+upper)*.5)
    var fine=target-neck_base.y-(pivot*(Basis(Vector3.RIGHT,incline)*chord)).y-lip.y
    # Very long legs and short beaks can reach low foliage only.
    var extension=clampf(fine,-.135,.091)
    angle=Vector2(incline,clampf(head_pitch-incline,-.952,.681))
    var out=Vector3(incline,swing,-swing*.113)
    var head_goal=Vector3(angle.y,-.34*swing+.096*sin(.83*pace),.36*swing-twitch)
    var head_movement=Vector3(.0,extension*.51,.023*pace)
    var throat=Vector3(shift*.427,.62*extension,.047*pace)
    b.pivot(b.NECK,b.CHEST,r.neck,neck.lerp(out,weight),Vector3(0,.083*b.bite*.15,.083*b.bite)+throat*weight)
    b.pivot(b.HEAD,b.NECK,r.head,skull.lerp(head_goal,weight),Vector3(0,0,.058*b.bite)+head_movement*weight)

func feet(leg:Dictionary)->Vector3:
    if weight<.0001 or leg.rear or leg.hand:return Vector3.ZERO
    var side=leg.side
    # Move into a staggered brace as the shoulders dip, with a lift
    # halfway through each change. Avoid sliding feet during each bite.
    var spread=smoothstep(.036,.631,weight)
    return Vector3(side*.416*stance*spread,.127*sin(spread*PI),((.724 if side>0 else -.364)*stance)*spread)

