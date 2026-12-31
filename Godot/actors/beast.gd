extends Node3D
const Sculpt=preload("res://actors/sculpt.gd")
const Frame=preload("res://actors/physique.gd")
const Coat=preload("res://actors/coat_canvas.gd")
const Motion=preload("res://actors/limb_motion.gd")
const WeightShift=preload("res://actors/weight_shift.gd")
const Attention=preload("res://actors/attention.gd")
const Gait=preload("res://actors/stride.gd")
const Paddle=preload("res://actors/paddling.gd")
const Growth=preload("res://actors/growth.gd")
const PELT=preload("res://shaders/pelt.gdshader")
const BODY=0
const HEAD=1
const EYES=2
const JAW=3
const EAR=4
const UPPER=6
const LOWER=12
const TOE=18
const TAIL=24
const MID=25
const WING=26
const TIP=28
const PELVIS=29
const CHEST=30
const NECK=31
const ANKLE=32
var pose:Array[Transform3D]=[]
var skeleton=RID()
var allocated=0
var draw_skin=DisplayServer.get_name()!="headless"
var body:MeshInstance3D
var material:ShaderMaterial
var r:Frame
var g:Dictionary
var sculpt:Dictionary
const ContactVolumes=preload("res://actors/contact_volumes.gd")
var volumes:ContactVolumes
var canvas:Coat
var juvenile=.0:
    set(value):
        var weight=clampf(value,.0,1.)
        if is_equal_approx(juvenile,weight):return
        juvenile=weight
        if body:body.set_instance_shader_parameter("juvenile",juvenile)
var walking=0.
var run=0.
var phase=0.
var glance=0.
var aim_offset=Vector2.ZERO
var darkness=.0
var close_lids=.0
var iris_shift=Vector2.ZERO
var aperture=1.
var eye_override=-1.
var nod=0.
var forage=.0
var browser=preload("res://actors/forage.gd").new()
var bite=0.
var call_amt=0.
var rear_up=.0
var paw_brace=.0
var slam_down=.0
var display_amt=.0
var guard_amt=.0
var wing_beat=.0
var braking=.0
var landing=.0
var leg_tuck=.0
var leg_load=1.
var animation_phase=.0
var hurt=0.
var air=0.
var glide=false
var spread=.0
var wing_time=-1.
var swimming=false
var asleep=false
var joy=0.
var lean=0.
var prowl=.0
var listening:Attention
var balance:WeightShift
var ground_enabled=false
var slope_angles=Vector2.ZERO
var slope_rise=.0
var weight_on_legs=.0
var surface_y=0.
var yaw=0.
var speed=1.
var wetness=0.
var sense_amount=0.
var clearance=preload("res://actors/tail_clearance.gd").new()
var contact_patch=preload("res://actors/plant.gd").new()
var travelling=false

func _init(render_skin=true):
    for i in Wild.BONE_NAMES.size():pose.append(Transform3D.IDENTITY)
    # Simulation probes never enter the scene or upload a mesh.
    if not render_skin:return
    body=MeshInstance3D.new()
    body.name="Living skin"
    body.skeleton=NodePath()
    add_child(body)
    body.tree_entered.connect(rebind)
    body.tree_exiting.connect(release_skin)
    body.extra_cull_margin=2.9
    material=ShaderMaterial.new()
    material.shader=PELT
    material.set_shader_parameter("noise_tile",Wild.noise_map())
    material.set_shader_parameter("relief",preload("res://assets/materials/coat_relief.png"))
    material.set_shader_parameter("dermis",preload("res://assets/materials/dermis.png"))
    body.material_override=material

# The rig produces full skinning matrices in model space. Decomposing
# those into a quaternion and XYZ scales loses shear on stretched legs
# and on anatomical axes rotated relative to the body (pupils, wings).
# Submit the matrices directly, just as the editor uses them for picking.
func rebind():
    if not draw_skin:return
    if not skeleton.is_valid():skeleton=RenderingServer.skeleton_create()
    if allocated!=pose.size():
        allocated=pose.size()
        RenderingServer.skeleton_allocate_data(skeleton,allocated,false)
    RenderingServer.instance_attach_skeleton(body.get_instance(),skeleton)
    apply_pose()

func release_skin():
    if not skeleton.is_valid():return
    RenderingServer.instance_attach_skeleton(body.get_instance(),RID())
    RenderingServer.free_rid(skeleton)
    skeleton=RID()
    allocated=0

func apply_pose():
    if not skeleton.is_valid():return
    for i in allocated:RenderingServer.skeleton_bone_set_transform(skeleton,i,pose[i])
    if volumes:volumes.upload(material,pose)

func rebuild(genome:Dictionary,level:int=0):
    var model=Sculpt.new().run(genome,level)
    install(model)

func install(model:Dictionary):
    contact_patch.clear()
    balance=null
    sculpt=model
    wing_time=-1.
    r=model.rig
    g=r.g
    browser.fit(r)
    var extra=r.joint_count
    for i in range(pose.size(),Wild.BONE_NAMES.size()+extra):pose.append(Transform3D.IDENTITY)
    body.mesh=model.mesh
    volumes=null
    if model.lod!=Sculpt.LOW:
        volumes=ContactVolumes.new()
        volumes.fit(r)
    material.set_shader_parameter("occluder_count",volumes.radii.size() if volumes else 0)
    if body.is_inside_tree():rebind()
    material.set_shader_parameter("anatomy",Vector4(r.half,r.slope,g.form.bulk,r.head.z))
    material.set_shader_parameter("center_y",r.core.y)
    material.set_shader_parameter("wild_root",Vector4.ZERO)
    # Match the four longitudinal sections of the paint atlas in rest units.
    # A long neck or an abbreviated tail should keep the same scale pitch.
    var tail_length=.0
    for j in range(1,r.tail.size()):tail_length+=r.tail[j].distance_to(r.tail[j-1])
    var front=r.section(1.)
    var base=r.skull(.088)
    var neck_end=r.head+Vector3(0.,base.y,base.x)
    var neck_length=neck_end.distance_to(Vector3(0.,front.y,front.z))
    var spans=Vector4(tail_length,2.*r.half,neck_length,r.skull(1.).x-base.x)
    material.set_shader_parameter("coat_length",spans)
    # Each pair can be given its own sole. Reset all fields on install
    # so choosing another animal never carries a shank or fin across.
    var bare:=8 if r.caudal.kind=="rudder" else 0
    for i in range(0,r.legs.size(),2):
        if r.exposed(r.legs[i]):bare|=1<<(i/2)
    material.set_shader_parameter("exposed_skin",bare)
    material.set_shader_parameter("simple",model.lod==2)
    paint_style()
    if g.marks.size():
        # The portrait and yearlings share their parent's baked atlas.
        var baked=model.get("coat_canvas")
        if baked and baked.committed==g.marks:
            canvas=baked
        else:
            if not canvas or canvas.shared:canvas=Coat.new()
            canvas.update(g.marks)
            model.coat_canvas=canvas
    elif canvas:
        canvas=null
        material.set_shader_parameter("ink_texture",null)
    apply_paint()

const Markings=preload("res://simulation/markings.gd")
func paint_style():
    material.set_shader_parameter("mark_detail",Markings.pattern(g))
    material.set_shader_parameter("mark_zones",Markings.regions(g))
    material.set_shader_parameter("mark_flecks",Markings.flecks(g))
    material.set_shader_parameter("coldlight",g.get("markings",{}).get("glow",.0))
    material.set_shader_parameter("iridescence",g.get("markings",{}).get("sheen",.0))
    material.set_shader_parameter("eye_station",Vector3(r.eyes.z,r.eyes.y,r.size))
    material.set_shader_parameter("marking_scale",g.patternScale)
    material.set_shader_parameter("pattern",Wild.book.patterns.find(g.form.motif))
    material.set_shader_parameter("surface_type",Wild.book.coats.find(g.coatType))
    material.set_shader_parameter("saddle",Wild.color3(g.form.accent))
    material.set_shader_parameter("under_color",Wild.color3(g.form.belly))
    material.set_shader_parameter("hair_length",g.furLength)

func apply_paint():
    if canvas:canvas.upload()
    material.set_shader_parameter("painted",canvas!=null and canvas.painted)
    if canvas and canvas.texture:material.set_shader_parameter("ink_texture",canvas.texture)

func pivot(index:int,parent:int,anchor:Vector3,rot:Vector3,shift=Vector3.ZERO,stretch=Vector3.ONE):
    var basis=Basis.from_euler(rot).scaled_local(stretch)
    var t=Transform3D(basis,anchor+shift-basis*anchor)
    pose[index]=pose[parent]*t if parent>=0 else t

func bone(i:int,o:Vector3,to:Vector3,a:Vector3,b:Vector3):
    var start=to-o
    var length=maxf(.0001,start.length())
    start/=length
    var distance=b-a
    var extension=distance.length()/length-1.
    # A toe passing through neutral can turn by less than .02
    # degrees. The shortest-arc constructor can round this to zero.
    var ray:Vector3=distance.normalized()
    var dot:float=start.dot(ray)
    var swing:Quaternion
    if dot>.99994:
        var axis:Vector3=start.cross(ray)
        swing=Quaternion(axis.x,axis.y,axis.z,1.+dot).normalized()
    else:swing=Quaternion(start,ray)
    var mat=Basis(swing)
    var scale_matrix=Basis.IDENTITY
    scale_matrix.x+=extension*start*start.x
    scale_matrix.y+=extension*start*start.y
    scale_matrix.z+=extension*start*start.z
    mat*=scale_matrix
    pose[i]=Transform3D(mat,a-mat*o)

func bound(p:Vector3,b:Vector3)->Vector3:
    return (pose[int(b.x)]*p).lerp(pose[int(b.y)]*p,b.z)

func relax():
    walking=0;run=0;phase=0;glance=0;nod=0;bite=0;air=0;call_amt=0;hurt=0;joy=0;lean=0
    rear_up=.0;slam_down=.0;paw_brace=.0
    glide=false;swimming=false;asleep=false
    aim_offset=Vector2.ZERO
    darkness=.0
    display_amt=.0
    guard_amt=.0
    wing_beat=.0
    prowl=.0
    listening=null
    balance=null
    braking=.0
    landing=.0
    leg_tuck=.0
    leg_load=1.
    animation_phase=.0
    eye_override=-1.
    forage=.0

# Estimate the support plane under the pelvis and shoulders. Tilt the spine
# into the climb before solving each hock against the actual terrain.
func brace():
    weight_on_legs=(1.-air) if ground_enabled and not swimming and not asleep and scale.y>.003 else .0
    slope_rise=.0
    slope_angles=Vector2.ZERO
    if weight_on_legs<=.001:return
    var width=maxf(.177,.451*r.width+.18)
    var depth=maxf(.177,r.half*.596)
    var fore=ground_at(Vector3(0.,.0,depth))
    var rear=ground_at(Vector3(0.,.0,-depth))
    var left=ground_at(Vector3(-width,.0,0.))
    var right=ground_at(Vector3(width,.0,0.))
    var pitch=atan2(rear-fore,depth*2.)
    var bank=atan2(right-left,width*2.)
    var longitudinal=.684 if r.biped else .909
    slope_angles=Vector2(clampf(pitch*longitudinal,-.846,.812),clampf(bank*.537,-.469,.469))*weight_on_legs
    var change=(fore+rear)*.348+(left+right)*.152
    slope_rise=clampf(change,-.277,.311)*weight_on_legs

func ground_at(local:Vector3)->float:
    var p=transform*local
    return (Wild.height(p.x,p.z)-surface_y)/maxf(.033,scale.y)

# A foot on a steep slope plants a little closer to the body. This keeps
# the leg within reach and leaves the sole tangent to the rock below it.
func foot_contact(target:Vector3,paw:float,lift:float,shoe=null)->Array:
    var pt=target
    var h=ground_at(pt)
    var extent=pt.length()
    var grade=absf(h)/maxf(.1,extent)
    if grade>.316:
        var k=lerpf(1.,maxf(.613,1./sqrt(1.+grade*grade)),weight_on_legs)
        pt=Vector3(pt.x*k,pt.y,pt.z*k)
        h=ground_at(pt)
    # An outstretched wader can cross a ledge even after the slope
    # adjustment. Draw that foot inward until there is ground in reach.
    if weight_on_legs>.99 and (h < -1.42 or h>1.36):
        var edge=pt
        var base=Vector3(0.,pt.y,0.)
        for index in 6:
            var probe=base.lerp(edge,.5)
            var height=ground_at(probe)
            if height < -1.42 or height>1.36:edge=probe
            else:base=probe
        pt=base
        h=ground_at(pt)
    var angle:=Vector2.ZERO
    if shoe:
        angle=shoe.normal_at(self,pt,h)
    else:
        var span=paw*.164
        var fore=ground_at(pt+Vector3.BACK*span)
        var side=ground_at(pt+Vector3.RIGHT*span)
        angle.x=clampf(atan2(h-fore,span),-.911,.911)
        angle.y=clampf(atan2(side-h,span),-.737,.737)
    angle*=weight_on_legs*maxf(.0,1.-.864*lift)
    pt.y+=weight_on_legs*clampf(h,-1.46,1.38)
    return [pt,angle]

# Fixations last longer than the saccades between them. The gaze shifts
# before an ear turns, then settles while the head is still following.
func fixation(t:float)->Vector2:
    if asleep:return Vector2.ZERO
    var frame=t*1.356+.136*sin(t*1.789)+.34
    var f=floorf(frame)
    var blend=smoothstep(.0,.084,frame-f)
    var a=Vector2(sin(f*2.27-1.914),sin(f*3.984-2.773))
    var b=Vector2(sin((f+1.)*2.27-1.914),sin((f+1.)*3.984-2.773))
    var wander=a.lerp(b,blend)*Vector2(.148,.091)*(1.-.74*walking)*(1.-.83*bite)
    var follow=Vector2(.36*glance,-.082*nod+.063*call_amt)
    var look=follow+wander+aim_offset
    if listening:look=listening.eyes(pose[HEAD],look,wander)
    return look.clamp(Vector2(-.313,-.218),Vector2(.313,.184))

func blink_amount(t:float)->float:
    if eye_override>=0:return clampf(eye_override,.0,1.)
    if asleep:return 1.
    var phase_time=fposmod(t+1.23+.26*sin(t*.872),13.13)
    var u=phase_time-4.48
    for gap in [7.211,7.54,11.881]:
        if absf(phase_time-gap)<absf(u):u=phase_time-gap
    var blink=smoothstep(-.065,.002,u)*(1.-smoothstep(.04,.168,u))
    return clampf(blink+.26*hurt+.123*bite+.094*call_amt,.0,1.)

func glance_at(t:float):
    pose[EYES]=pose[HEAD]
    if not r.orbits and not r.placed_eyes:return
    close_lids=blink_amount(t)
    iris_shift=fixation(t)
    aperture=clampf(1.+darkness*.713+.129*absf(glance)+.086*call_amt+.038*sin(t*2.741),.779,1.847)
    if listening:aperture=minf(1.847,aperture+.078*listening.dilation)
    if not r.orbits:return
    var contraction=Vector3(aperture,.976+.024*aperture,1.)
    if g.pupil=="horizontal":contraction=Vector3(1.,lerpf(1.,aperture,.603),1.)
    elif g.pupil=="round":contraction=Vector3.ONE.lerp(Vector3(aperture,aperture,1.),.436)
    for eye in r.orbits:
        var i=eye.bone
        var aux=i>=54
        var radius=eye.radius
        var axis:Basis=eye.axis
        var gaze=iris_shift
        if aux:
            gaze=iris_shift.lerp(Vector2(.179*sin(t*3.11+eye.side),.143*sin(t*2.34+i)),.37)
        var convergence=.061*eye.side if r.orbits.size()>1 else .0
        var turn=Basis.from_euler(Vector3(gaze.y,(gaze.x-convergence),0.))
        var close=close_lids if not aux or asleep or eye_override>=0 else blink_amount(t-.016*(i-52))
        # The optical axis is authored in the animal's head frame. Turn
        # around the eye center, keeping left/right convergence independent.
        var m=axis*turn*axis.transposed()
        var center:Vector3=eye.center
        var retreat=axis.z*.028*radius*close
        pose[i]=pose[HEAD]*Transform3D(m,center-m*center-retreat)
        var size=axis*Basis.IDENTITY.scaled(contraction)*axis.transposed()
        var point:Vector3=eye.pupil
        pose[i+1]=pose[i]*Transform3D(size,point-size*point)
        var upper=axis*Vector3(.0,-.069*close,.037*close+.009*sin(PI*close))*radius
        var lower=axis*Vector3(.0,.052*close,.036*close+.009*sin(PI*close))*radius
        pose[i+2]=pose[HEAD]*Transform3D(Basis.IDENTITY,upper)
        pose[i+3]=pose[HEAD]*Transform3D(Basis.IDENTITY,lower)

# A soaring patrol supplies its own flare and bank. Solve the limbs once
# here and let the patrol finish the wings and attachments before upload.
func animate(t:float,patrol_tuck:float=-1.):
    brace()
    if travelling:contact_patch.sample(self,t)
    elif contact_patch.live:contact_patch.clear()
    browser.start(self,t)
    # Let the forearm open before the feather fan. Scrubbing a paused
    # preview or installing a new rig should show the requested pose now.
    var goal=1. if glide else .0
    if patrol_tuck<.0:
        if wing_time<0. or t<=wing_time or t-wing_time>.4 or Wild.settings.reduce_motion:spread=goal
        else:spread=move_toward(spread,goal,(t-wing_time)*(4.79 if glide else 3.51))
    wing_time=t
    # Horizontal travel still advances the stride clock. Let the shoulders
    # shed that rhythm as soon as the wing stroke takes the load.
    leg_tuck=patrol_tuck if patrol_tuck>=.0 else spread*air*(1.-braking)
    leg_load=1.-smoothstep(.021,.871,air*spread)
    var walk=walking*leg_load
    var rest=1. if asleep else 0.
    var swing=sin(phase)
    var breath=sin(t*2.241*(1.+.348*juvenile))
    var pace=cos(2*phase)
    var spring=cos(phase+.08)
    var push=sin(phase-.133)
    var dash=run if not r.biped and r.ground_pairs==2 else 0.
    var rise=.014*breath*(1-walk)+(.043+.057*run)*walk*pace+.08*call_amt-.34*rest-.086*bite
    rise+=slope_rise
    var pitch=lerpf(.692*lean,slope_angles.x,.879) if weight_on_legs>0 else .692*lean
    var tilt=.123*push*walk*dash+.133*bite-.167*air-.067*call_amt+pitch
    tilt-=braking*.141
    rise-=.071*minf(1.,r.core.y)*landing
    var bob=.0
    match r.gait:
        "spring":
            var bound=fposmod(phase/TAU,1.)
            var jump=sin(PI*clampf((bound-.654)/.346,0.,1.))
            var spring_scale=clampf(r.core.y*.71,.48,1.)
            jump=jump*jump*spring_scale
            rise=(.011*breath+.012*swing)+(.091*run+.181*jump*(.61+.78*run)-.063*spring)*walk+slope_rise-.34*rest-.086*bite+.08*call_amt
            tilt+=walk*.152*spring_scale*sin(phase-.51)
            bob=.053*walk*spring
        "slink":
            rise-=walk*(.117+.033*pace)
            tilt-=.034*walk*push
        "pace","wade":
            bob=.069*walk*pace
        "lumber":
            rise-=.041*walk*pace
            tilt-=.063*push*walk*dash
            bob=.02*spring*walk
    if swimming:
        tilt=-.104+.03*sin(t*4.27)-.068*bite
        rise=.016*breath
    var rhythm_sway=walk*r.sway
    if not swimming and r.drop>.0 and not r.creeping:
        rise-=walk*r.drop*(1.-air)*clampf(r.core.y,.23,1.49)
    var rock=(.041*swing*walk+.081*hurt)*(1-.64*run)+slope_angles.y
    if not swimming:
        if r.gait=="lumber":rock+=.047*walk*swing
        if r.gait=="pace":rock+=.056*walk*push
    rock=slope_angles.y+(rock-slope_angles.y)*lerpf(1.,r.sway,walk)
    var slide=rhythm_sway if r.creeping else .0
    if r.creeping and not swimming:
        rise+=.014*breath-(.043+.057*run)*walk*pace+.051*walk*run+.23*rest
        rock*=.51
    if balance:
        var room:=clampf(r.core.y-.32,.0,1.)
        tilt-=balance.drive*.094*room
        rise-=(.046*absf(balance.drive)+.074*absf(balance.bank))*room
        rock-=balance.bank*.146*room
    # Lower the shoulders before solving legs. Reserve the player's stance
    # and avoid pressing a long-bellied, short-legged build into the ground.
    var draw_in=prowl*(1.-air)*(1.-rest)*(1.-bite) if not swimming else .0
    if draw_in>.0001:
        var room=clampf(.21*r.core.y-r.drop*.39,.0,.236)
        rise-=draw_in*(.018 if r.creeping else room)
        tilt+=.054*draw_in
        bob+=draw_in*(.044 if r.creeping else .086)
        rock*=1.-.421*draw_in
    var ribbon=display_amt*sin(animation_phase)
    rise+=display_amt*(.022+.052*sin(2.*animation_phase))-.173*guard_amt
    tilt+=.14*guard_amt-.086*display_amt
    rock+=.15*ribbon
    # Plant the rear girdle during a display. Both forefeet clear the soil
    # before the sternum reaches its apex and carry the shoulders on impact.
    rise+=.179*rear_up-.139*slam_down
    tilt+=.094*slam_down-.168*rear_up
    if browser.weight>.0001:
        tilt+=browser.tuck*browser.weight
        rise-=browser.sink*browser.weight
        rock-=browser.shift*.44
    var build=Vector3(1+.015*breath,1+.017*breath,1-.059*spring*walk*dash)
    if juvenile>.0:
        # A narrow barrel on relatively long legs for a calf, with a much
        # smaller change of proportion for a limbless or aquatic youngster.
        var youth=juvenile*(.282 if r.creeping else .792 if r.biped else 1.)
        build*=Vector3(1.-.071*youth,1.-.029*youth,1.-.083*youth)
        if not asleep and not Wild.settings.reduce_motion:
            bob+=.018*juvenile*(.67+walk)*sin(phase*2.+t*.801)
    pivot(BODY,-1,r.core,Vector3(tilt,.122*ribbon,rock),Vector3(.039*swing*rhythm_sway*(1-dash)+browser.shift,rise-.072*walk*run,.173*bite-.071*hurt+.113*browser.weight),build)
    pivot(PELVIS,BODY,Vector3(0,r.core.y,-.46*r.half),Vector3((.036*pace+.051*spring*dash)*walk,-.116*(balance.bank if balance else .0)-.133*swing*rhythm_sway-.266*slide*cos(phase),-.043*swing*walk),Vector3(.136*slide*swing,-.024*walk*spring,0))
    pivot(CHEST,BODY,Vector3(0,r.core.y,.43*r.half),Vector3((-.027*pace-.041*spring*dash)*walk+browser.weight*browser.shoulder,.108*(balance.bank if balance else .0)+.109*swing*rhythm_sway+.259*slide*sin(phase-.72)+browser.counter,.048*swing*walk),Vector3(-.176*slide*cos(phase-.458),.029*walk*spring,0))
    if swimming:Paddle.spine(self)
    Motion.carry(self)
    if r.creeping and clearance.influence(self)>.001:clearance.support(self)
    var neck_turn=Vector3(bob+.155*bite-.274*call_amt-.115*air+.187*rest+.077*walk*run+.354*nod,.271*glance-.066*swing*walk+.197*ribbon,0)
    var skull_turn=Vector3(.646*nod+.023*cos(t*2.13)-.046*pace*walk-.092*push*walk*dash+.219*rest-.167*call_amt+.097*bite,.687*glance+.034*sin(t*1.307)-.043*swing*walk-.263*ribbon,.041*cos(t*1.263)+joy*.078*sin(t*8.71)-rock)
    if listening:
        var bend=listening.bend(r)
        neck_turn.y=lerpf(neck_turn.y,bend.x,listening.focus)
        skull_turn=listening.head(self,neck_turn,bend.y,skull_turn)
    if swimming:
        neck_turn.y=.27*glance-.114*Paddle.drive(self)*swing
        skull_turn.y=.687*glance-.043*Paddle.drive(self)*swing
        neck_turn.x*=.759
    skull_turn.y*=r.skull_mobility
    if browser.weight>.0001:
        browser.solve(self,neck_turn,skull_turn)
    else:
        pivot(NECK,CHEST,r.neck,neck_turn,Vector3(0,.023*breath,.083*bite))
        pivot(HEAD,NECK,r.head,skull_turn,Vector3(0,-.021*breath,.058*bite))
    if juvenile>.0:Growth.skeleton(self)
    glance_at(t)
    r.hyoid.pulse(self,t,breath,listening.inhale if listening else .0)
    var gape=(browser.chew+.521*call_amt+.559*bite+.091*joy+(.067*run+.034*float(swimming))*walk+.008*breath)*g.jawOpen
    var proportion=.322 if g.form.mouth in ["borer","shears"] else .714 if g.form.mouth in ["sip","pick","sieve"] else 1.
    var rest_gap=.012
    if g.form.mouth=="croc":rest_gap+=.078*maxf(.0,g.fangLength-.911)
    pivot(JAW,HEAD,r.jaw,Vector3(rest_gap+gape*proportion,0,0))
    if r.custom_jaw:
        for j in 2:
            var side_j=1. if j else -1.
            var val=sin(t*3.49+.46*j)
            var f=side_j*(gape+.138+.131*val)
            var twist=.134 if g.form.mouth=="borer" else .446 if g.form.mouth=="shears" else .284
            pivot(40+j,HEAD,r.rostral_bones[j],Vector3(.15*gape+.056*val,twist*f,-f*.167))
        if g.form.mouth=="sip":
            for j in 3:
                var soft_twitch=sin(t*2.28-.894*j)
                var nod_down=.061*soft_twitch+.201*nod-.158*browser.weight+.079*walk*sin(phase+.71*j)
                var curl=(.522*call_amt+.267*bite+.22*joy)*g.jawOpen
                pivot(42+j,HEAD if j==0 else 41+j,r.rostral_bones[2+j],Vector3(nod_down-curl,.117*soft_twitch-.03*glance,.048*sin(t*1.7+j)))
        var tongue=.291 if g.form.mouth in ["shears","raker"] else 1.
        pivot(45,JAW,r.rostral_bones[5],Vector3(-gape*.173*tongue,.05*sin(t*5.1)*gape,0),Vector3(0.,0.,gape*.102*r.size*tongue))
    for j in 2:
        var s=1 if j else -1
        var ear=.107*sin(t*3.718+j*.461)+walk*.146*pace
        var twitch=pow(maxf(0,cos(t*1.822+j*3.321)),15)*.28
        var turn=Vector3(-.331*walk+ear-.36*rest-twitch,s*(.058+.112*call_amt+twitch)+.417*iris_shift.x,s*(.109*joy-.118*call_amt+.146*walk))
        if listening:turn=listening.ear(s,turn,false)
        pivot(EAR+j,HEAD,r.ears[j],turn)
        var flap=.037*breath+.046*walk*swing
        if g.form.back=="wings":
            if patrol_tuck<.0:Wild.Wings.glide(self,j,t,flap)
        elif g.form.back=="fins":
            if swimming:
                Paddle.fin(self,s,j)
                continue
            if glide:flap=.214*sin(t*6.412)
            pivot(WING+j,CHEST,r.wings[j],Vector3(.128 if glide else .123,s*(.024 if glide else .164),s*(flap if glide else -.223+flap)))
            pivot(38+j,WING+j,r.wings[j]+Vector3(s*.612,.31,-.02),Vector3(-.017,0.,(.062*cos(t*6.412)-.084)*s if glide else 0.))
    pivot(TAIL,PELVIS if r.creeping else BODY,r.tail[0],Vector3(.054*sin(t*2.1)-.063*run*leg_load+.076*walk*run*sin(phase+.369)+.05*call_amt+.475*display_amt-.211*guard_amt,-.281*(balance.bank if balance else .0)-.525*ribbon+g.tailSway*(.116*sin(1.653*t)+.18*swing*rhythm_sway),0))
    pivot(MID,TAIL,r.tail[1],Vector3(.108*cos(2.29*t)+.115*air,g.tailSway*(.167*sin(t*1.653-1.137)+.173*rhythm_sway*sin(phase-1.06))+.16*joy*sin(t*8)-.249*display_amt*sin(animation_phase-.87),0))
    pivot(TIP,MID,r.tail[2],Vector3(.137*cos(2.247*t-1.457)+.074*walk,g.tailSway*(.224*sin(t*1.653-1.814)+.181*sin(phase-1.814)*rhythm_sway),0))
    if swimming:Paddle.rudder(self)
    if juvenile>.0:Growth.shorten_tail(self)
    clearance.adjust(self)
    var lag:float=.0
    if spread*air>.0:lag=lerpf(sin(t*4.97-.71),sin(animation_phase-.89),wing_beat)
    for i in r.legs.size():
        if not r.legs[i].off:step(i,lag)
    if patrol_tuck<.0:
        for item in r.living:attachment(item,t)
        apply_pose()
    if not body:return
    body.set_instance_shader_parameter("pain",hurt*.63)
    body.set_instance_shader_parameter("wet",wetness)
    body.set_instance_shader_parameter("sense",sense_amount)


func step(i:int,lag:float=.0):
    var leg:Dictionary=r.legs[i]
    var hip:Vector3=leg.hip
    var knee:Vector3=leg.knee
    var heel:Vector3=leg.heel
    var foot:Vector3=leg.foot
    var side:int=leg.side
    var rear:bool=leg.rear
    var root=PELVIS if rear else CHEST
    var origin=pose[root]*hip
    var cycle=Gait.cycle(r,i,phase,walking*leg_load,run)
    var b=cycle.w
    var tuck=leg_tuck
    if leg.hand:
        var idle=1.-tuck
        var wrist=walking*leg_load
        pivot(UPPER+i,root,hip,Vector3(-.163+.314*wrist*cos(b)-.416*bite+tuck*(.901-.051*lag),0,side*.041))
        pivot(LOWER+i,UPPER+i,knee,Vector3(.147*wrist*sin(b)-.112*call_amt-.373*tuck,0,0))
        pivot(ANKLE+i,LOWER+i,heel,Vector3(.226*wrist*sin(b-.73)+.063*sin(phase*2.526)*idle+.642*tuck,0,0))
        pivot(TOE+i,ANKLE+i,foot,Vector3(.083*sin(b*.71)*idle+.191*tuck,0,0))
        if leg.has("fingers"):
            var grasp=.93*bite+.147*call_amt+.079*wrist*sin(b-.91)+.051*guard_amt
            grasp+=.421*tuck*(1.-clampf(grasp,.0,1.))
            Sculpt.Fit.close_fingers(pose,TOE+i,leg.fingers,leg.palm,leg.knuckle,leg.joints.curl,grasp)
        return
    var swim=1. if swimming else 0.
    var pulse=sin(b)*walking
    var lift=cycle.y
    var step_h=clampf((hip.y-foot.y)*.221,.124,.295)
    var reach=lerpf(cycle.x,-.187 if rear else .276,air)
    if swimming:
        # A short recovery leg tucked close to the flank, followed by a
        # longer power stroke. The rear limbs steer behind the belly.
        var oar=phase+side*.5*PI+(.871 if rear else 0.)
        reach=sin(oar)*.366*(.492+.508*walking)-(.431 if rear else -.044)
        lift=.631+.48*cos(oar)
    # A folded, heavily loaded leg sweeps close to the ground.
    var brace:float=leg.brace*(1.-air) if not swimming else .0
    step_h*=1.-.718*brace
    var recovery=lift*step_h*(1.+.274*run)*(1.-.617*air)
    if not swimming and air<.05:
        # Fold short legs by turning the hock. Limit vertical travel to
        # what fits under this pelvis, even on wide waders.
        var room=maxf(.052,(origin.y-foot.y)*.249)
        recovery=minf(recovery,room*(1.+.097*minf(lift,1.)))
    var last=foot+Vector3(side*(.05+.042*run)*lift,recovery+.19*air+swim*(.151+.126*sin(b)),reach+swim*.117*pulse)
    if swimming:last=Paddle.paddle(self,leg)
    if balance and balance.urgency>.0:
        var arc=balance.arc(foot,reach)
        last.x+=arc.x
        last.z=foot.z+arc.y
    if browser.weight>.0001:last+=browser.feet(leg)
    if not rear and paw_brace>.0 and side>0:
        var staging=smoothstep(.04,.72,foot.z/r.half)
        last+=Vector3(-side*.195,.49,.063)*staging*paw_brace
        lift+=.81*staging*paw_brace
    if not rear and rear_up>.0:
        var staging=smoothstep(.04,.72,foot.z/r.half)
        last+=Vector3(-side*.093,.92,.491)*staging*rear_up
        lift+=1.74*staging*rear_up
    var contact=Vector2.ZERO
    var bearing=.0
    if weight_on_legs>.001:
        if contact_patch.live and not leg.off:
            var locked=contact_patch.place(self,TOE+i,last,b,lift,hip.y-foot.y,side,foot)
            if balance:lift=maxf(lift,clampf((locked.y-last.y)*5.3,.0,.648))
            last=Vector3(locked.x,locked.y,locked.z)
            bearing=locked.w
        var ground=foot_contact(last,leg.paw,lift,leg.shoe)
        last=ground[0]
        contact=ground[1]
    if lift>.002 and not swimming and air<.05:last=Motion.fold(origin,last,leg.span,lift)
    var extend=heel.y-foot.y
    var flex=(.361 if rear else .344)*cycle.z+.236*air+.176*swim
    var roll=reach*clampf(extend/maxf(.021,hip.y-foot.y),.12,.416)
    var dz=(heel.z-foot.z)*cos(flex)-extend*sin(flex)-roll
    var dy=maxf(.024,extend*cos(flex)+(heel.z-foot.z)*sin(flex))
    # Roll the lifted hock back while the toes pass beneath the body.
    # Without this the proximal segments can scissor right through the calf.
    if rear and not swimming and air<.05 and lift>.04:
        var arm=sqrt(dy*dy+dz*dz)
        var room=origin.y-last.y
        var span_need=clampf((leg.upper+leg.lower)*.558,.172,room)
        var knee_clearance=room-dy
        if knee_clearance<span_need and arm>.034:
            var allowance=clampf(room-span_need,.128*arm,arm)
            var rolled=minf(acos(allowance/arm),atan2(-dz,dy)+.261*minf(1.,lift))
            dy=cos(rolled)*arm
            dz=-sin(rolled)*arm
    var upper:float=leg.upper
    var lower:float=leg.lower
    var aim:=Vector3(heel.x-foot.x,dy,dz)
    if brace>.0:aim=Motion.support(leg,origin,last,aim,brace)
    var ankle=Motion.hock(origin,last,aim,upper,lower,heel.distance_to(foot))
    var span=clampf(origin.distance_to(ankle),absf(upper-lower)+.001,upper+lower-.003)
    var along=(span*span+upper*upper-lower*lower)/(2*span)
    var curve=sqrt(maxf(.000001,upper*upper-along*along))
    var hint=(knee-hip).slide((heel-hip).normalized())
    var fallback=Vector3(side*(.168+.21*lift),0,1 if rear else -1)
    var neutral=(heel-hip).normalized()
    var moving=(ankle-origin).normalized()
    if hint.length_squared()<.000071:hint=fallback.slide(neutral)
    var bend=Quaternion(neutral,moving)*hint.normalized()
    # The shin and the metatarsal cannot fold completely onto one
    # another. Allow a little abduction around the hip to clear a paw.
    var center=origin+along*(ankle-origin).normalized()
    if span<origin.distance_to(ankle):center=origin.lerp(ankle,along/span)
    if rear and curve>.014 and lift>.02:
        var shaft=(last-ankle).normalized()
        var direction=(ankle-origin).normalized()
        var softness=smoothstep(.02,.31,lift)*(1.-brace)
        var tilt=clampf((center+bend*curve-ankle).normalized().dot(shaft),-1.,1.)
        var tone=smoothstep(.364,.917,tilt)*softness
        if tone>.0:
            var bias=Vector3(side,.0,.26).slide(direction).normalized()
            bend=bend.lerp(bias,.465*tone).normalized()
    if leg.abduction>.0 and curve>.014 and not swimming:
        var direction=(ankle-origin).normalized()
        var shaft=(last-ankle).normalized()
        var press=smoothstep(.09,.823,(center+bend*curve-ankle).normalized().dot(shaft))
        if press>.0 and direction.length_squared()>.9:
            bend=Motion.abduct(bend,direction,shaft,side,leg.abduction*press*(1.-air))
    var mid=center+bend*curve
    if tuck>.0:
        var arc:=Motion.flight(knee-hip,heel-knee,foot-heel,rear,lag,leg.paw)
        var thigh:Vector3=(mid-origin).slerp((knee-hip).rotated(Vector3.RIGHT,arc.x),tuck)
        var shank:Vector3=(ankle-mid).slerp((heel-knee).rotated(Vector3.RIGHT,arc.y),tuck)
        var wrist:Vector3=(last-ankle).slerp((foot-heel).rotated(Vector3.RIGHT,arc.z),tuck)
        # Gather the hind feet alongside the tail, rolling the lower
        # links together as the toes sweep past the abdomen.
        var trail:float=-(shank.z+wrist.z)
        if rear and trail>.061:
            var span_needed=leg.paw*.181+.281
            if leg.sole!="bird":span_needed+=minf(.09,r.caudal.base.x*.21)
            var space=side*(origin.x+thigh.x+shank.x+wrist.x)
            var delta=span_needed-space
            var margin=maxf(.0,delta)+minf(.0,delta+.113)*.614
            var limit=1.-smoothstep(.39,.76,absf(shank.x)/maxf(.013,lower))
            var roll_away=-side*clampf(margin/trail,-.121,.223)*tuck*limit*smoothstep(.061,.427,trail)
            shank=shank.rotated(Vector3.UP,roll_away)
            wrist=wrist.rotated(Vector3.UP,roll_away)
        mid=origin+thigh
        ankle=mid+shank
        last=ankle+wrist
    bone(UPPER+i,hip,knee,origin,mid)
    bone(LOWER+i,knee,heel,mid,ankle)
    bone(ANKLE+i,heel,foot,ankle,last)
    # Long toes have less room to roll forward during the recovery step.
    var toe_pitch=minf(cycle.z*.494,lift*step_h*leg.roll_rate)+.231*air+swim*.37
    if swimming:toe_pitch=Paddle.fin_pitch(self,leg)
    else:
        toe_pitch=Motion.toe_rotation(pose[ANKLE+i].basis,foot-heel,leg.paw,toe_pitch,lift+air,tuck)
    if leg.sole=="bird":toe_pitch-=.452*tuck
    pivot(TOE+i,-1,foot,Vector3(toe_pitch+contact.x,side*.061*lift*(1.-tuck)+bearing,contact.y),last-foot)
    if leg.shoe.first>=0:
        if leg.sole=="bird":leg.shoe.gather(self,pose[TOE+i],tuck,lag)
        else:leg.shoe.support(self,pose[TOE+i],lift)


func attachment(slot:Dictionary,t:float):
    var id=slot.index
    var k=slot.binding
    var base:Transform3D=pose[int(k.x)]
    if k.z>.00001:base=base.interpolate_with(pose[int(k.y)],k.z)
    if slot.has("paddle"):
        if k.z>.00001:
            var pin=slot.base.origin
            base.origin+=bound(pin,k)-base*pin
        slot.paddle.swing(self,base,t)
        return
    if slot.has("eye"):
        if k.z>.00001:
            # Keep a stalk on the exact interpolated point of a moving skin.
            var pin=slot.base.origin
            base.origin+=bound(pin,k)-base*pin
        slot.eye.pose(self,base,t)
        return
    var m=slot.part
    var root:Transform3D=slot.base
    var axis=root.basis
    var side:float=slot.side
    var origin=root.origin
    if slot.has("chain") and k.z>.00001:
        # Bind to the weighted point on two moving bones. Interpolating
        # only the transforms can lift the pivot out of the shoulder.
        base.origin+=bound(origin,k)-base*origin
    var wave=phase+m.get("phase",.0)+float(slot.ordinal)*PI
    var c=cos(wave)*walking
    var d=sin(wave)*walking
    var secondary=sin(t*3.714+origin.z*2.461+slot.ordinal*2.714)
    var rotate=Vector3.ZERO
    if m.type in Wild.Faces.DIETS:
        var mount=slot.mount
        var gape=.604*bite+.558*call_amt+.029*(1.+secondary)
        pose[id]=base
        var swing=mount.basis.orthonormalized()
        # A mirrored basis reverses handedness. Rotate in local space and
        # conjugate into the creature's axes before skinning the organ.
        var origins=[Vector3(0,-.14,.061),Vector3(-.236,-.036,.298),Vector3(.236,-.036,.298),
                     Vector3(0,.065,.451),Vector3(0,-.039,.714),Vector3(0,-.336,.884),Vector3(0,-.163,.142)]
        for j in 7:
            var par=id
            var pivot_at=mount*origins[j]
            var turn=Vector3.ZERO
            if j==0:turn.x=gape*(.275 if m.type in ["shears","borer"] else .655)
            elif j<=2:
                var sign_j=1 if j==2 else -1
                turn.y=sign_j*(.182*gape+.147+.09*secondary)*(.548 if m.type=="borer" else 1.26)
                turn.z=-sign_j*gape*.217
            elif j<6:
                if j>3:par=id+j
                turn=Vector3(.177*secondary-.469*gape,sin(t*2.7+j)*.128,.0)
            else:
                par=id+1
                turn.x=-gape*.108
            var rot=swing*Basis.from_euler(turn)*swing.inverse()
            pose[id+j+1]=pose[par]*Transform3D(rot,pivot_at-rot*pivot_at)
        return
    match m.type:
        "strider":
            if m.get("plant",true):
                attached_foot(slot,base*origin,wave)
                return
            rotate=Vector3(.284*d-.246*air,.1*c,.047*side)
        "pincer":
            rotate=Vector3(.298*c+.69*bite-.144*rest_factor(),-.216*side*call_amt,.056*secondary)
        "beaklet","maw":
            pose[id]=base
            var pivot_at=root*Vector3(.0,.017*slot.size.y,-.026*slot.size.z)
            var opening=-.47*bite-.62*call_amt-.051*run*walking-.046*(secondary+1.)
            var rot=Basis(axis.x.normalized(),opening)
            pose[id+1]=base*Transform3D(rot,pivot_at-rot*pivot_at)
            return
        "membrane":
            if slot.has("patagium"):
                if k.z>.00001:base.origin+=bound(origin,k)-base*origin
                slot.patagium.glide(self,slot,base,t)
            else:Wild.Wings.web_pose(self,slot,base,t)
            return
        "tendril","proboscis":rotate=Vector3(.173*secondary+.293*nod+.184*bite,.116*glance,.073*cos(t*3.112+origin.z)-.136*d)
        "earfin":
            rotate=Vector3(.127*secondary-.348*walking,.244*glance,side*.061)
            if listening:rotate=listening.ear(side,rotate,true)
            if k.z>.00001:base.origin+=bound(origin,k)-base*origin
    var basis=axis*Basis.from_euler(rotate)*axis.inverse()
    pose[id]=base*Transform3D(basis,origin-basis*origin)
    if m.type in ["strider","pincer"]:
        # Flex around the placed limb's hinge, including a reflected
        # or tilted mount. The hand follows the final turn of the wrist.
        var angles=[.057*secondary+.308*d-.473*bite,.139*c-.167*bite,.073*secondary+.143*d]
        for i in range(1,4):
            var rot=Basis(axis.x.normalized(),angles[i-1])
            if i==2:rot*=Basis(axis.z.normalized(),.096*side*secondary)
            var p=slot.chain.points[i]
            pose[id+i]=pose[id+i-1]*Transform3D(rot,p-rot*p)
        if m.type=="pincer":slot.chain.shoulder(pose,base,bite)
        if slot.chain.grasping:slot.chain.grip_pose(pose,.929*bite+.197*call_amt+.059*d+.029*secondary)
        elif slot.chain.chela:slot.chain.chela_pose(pose,.086+.978*bite+.247*call_amt+.093*d+.036*secondary)

func rest_factor()->float:
    return 1. if asleep else 0.

func attached_foot(slot:Dictionary,hip:Vector3,wave:float):
    var id:int=slot.index
    var origin:Vector3=slot.base.origin
    var knee:Vector3=slot.knee
    var heel:Vector3=slot.heel
    var toe:Vector3=slot.toe
    var chain=slot.chain
    # Use the same stance, recovery curve and gait as the inherited legs.
    # Its timing dial shifts the pair together. Gait.cycle chooses
    # the second leg's delay for gallops, bounds and alternating walks.
    var cycle=Gait.cycle(r,slot.ordinal,wave-float(slot.ordinal)*PI,walking*leg_load,run)
    var reach=cycle.x*slot.part.get("stride",1.)
    var lift=cycle.y
    var height=clampf((origin.y-toe.y)*.222,.098,.302)*(1.+.65*run)
    var swim=1. if swimming else .0
    var tuck=leg_tuck
    if swimming:
        var oar=wave+1.43
        reach=sin(oar)*.472*(.569+.438*walking)
        lift=.642+.466*cos(oar)
    var planted=toe+Vector3(.046*slot.side*lift,height*lift*(1.-.617*air)+.21*air+.193*swim,
        lerpf(reach,.173,air))
    if balance and balance.urgency>.0:
        var arc=balance.arc(toe,reach)
        planted.x+=arc.x
        planted.z=toe.z+arc.y
    var contact=Vector2.ZERO
    var bearing=.0
    if weight_on_legs>.001:
        if contact_patch.live:
            var locked=contact_patch.place(self,id+3,planted,cycle.w,lift,origin.y-toe.y,signi(int(slot.side)),toe)
            if balance:lift=maxf(lift,clampf((locked.y-planted.y)*5.3,.0,.648))
            planted=Vector3(locked.x,locked.y,locked.z)
            bearing=locked.w
        var ground=foot_contact(planted,maxf(.21,chain.paw),lift,chain.shoe)
        planted=ground[0]
        contact=ground[1]
    var flex=.472*cycle.z+.23*air+.171*swim
    var wrist=Basis(Vector3.RIGHT,-flex)*(heel-toe)
    wrist.z-=reach*clampf((heel.y-toe.y)/maxf(.021,origin.y-toe.y),.114,.418)
    wrist.y=maxf(.002,wrist.y)
    var ank=Motion.hock(hip,planted,wrist,origin.distance_to(knee),knee.distance_to(heel),heel.distance_to(toe))
    var j=chain.knee_at(hip,ank)
    j.y=maxf(j.y,planted.y-height*lift)
    if tuck>.0:
        var arc:=Motion.flight(knee-origin,heel-knee,toe-heel,origin.z<.0,.0,chain.paw)
        var thigh:Vector3=(j-hip).slerp((knee-origin).rotated(Vector3.RIGHT,arc.x),tuck)
        var shank:Vector3=(ank-j).slerp((heel-knee).rotated(Vector3.RIGHT,arc.y),tuck)
        var limb:Vector3=(planted-ank).slerp((toe-heel).rotated(Vector3.RIGHT,arc.z),tuck)
        j=hip+thigh
        ank=j+shank
        planted=ank+limb
    bone(id,origin,knee,hip,j)
    bone(id+1,knee,heel,j,ank)
    bone(id+2,heel,toe,ank,planted)
    var pitch=minf(.547*cycle.z,lift*height*chain.roll_rate)+.217*air+.373*swim
    if not swimming:
        pitch=Motion.toe_rotation(pose[id+2].basis,toe-heel,chain.paw,pitch,lift+air,tuck)
    pivot(id+3,-1,toe,Vector3(pitch+contact.x,.059*lift*slot.side+bearing,contact.y),planted-toe)
