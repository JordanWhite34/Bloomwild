extends RefCounted
# Place handles on the actual skinned surface. Most anchors can be
# computed from cross sections. The irregular tips of beaks, pincers,
# ears and fans are sampled from the current sculpt instead.
const KIT=preload("res://ui/kit.gd")

var samples={}
var near=0
var flank=-1
var side=1.
var context
var a
var g
var r

func landmarks(s,section:String):
    context=s
    a=s.actor
    r=a.r
    g=s.model
    near=1 if sin(s.yaw)>0 else 0
    flank=1 if near==1 else -1
    side=-1. if near==1 else 1.
    match section:
        "Head":head()
        "Face":face()
        "Jaws":mouth()
        "Tail":tail()
        "Paws":feet()
        "Crest":crest()
        _:torso()
    context=null
    a=null
    r=null
    g=null

func point(zone:String,u:float,angle:float)->Vector3:
    return a.bound(r.point_on(zone,u,angle),r.binding(zone,u,angle))

func eye()->Vector3:
    if not r.orbits:return a.pose[1]*r.eyes
    var socket=r.orbits[1 if flank>0 and r.orbits.size()>1 else 0]
    return a.pose[socket.bone]*socket.pupil

func tip(surface:String,direction:Vector3,fallback:Vector3,limb=-1,lower=false)->Vector3:
    var id=surface+str(limb)+str(lower)+str(direction)
    if samples.has(id):
        var sample=samples[id]
        return a.bound(sample[0],sample[1])
    var sculpt=a.sculpt
    if not sculpt.has("data"):return fallback
    for info in sculpt.surfaces:
        if not info.has("organ"):continue
        var site=info.organ
        if site.surface!=surface or site.leg!=limb:continue
        var vertices:PackedVector3Array=sculpt.data.verts
        var joints:PackedInt32Array=sculpt.data.bones
        var weights:PackedFloat32Array=sculpt.data.weights
        var index=-1
        var far=-INF
        for k in range(site.base,site.base+site.count):
            if lower and joints[k*4] not in [3,45]:continue
            var d=vertices[k].dot(direction)
            if d<=far:continue
            far=d
            index=k
        if index==-1:continue
        var b=Vector3(joints[index*4],joints[index*4+1],weights[index*4+1])
        samples[id]=[vertices[index],b]
        return a.bound(vertices[index],b)
    return fallback

# Each mutation travels one full slider range per factor * viewport height.
func handle(anchor:Vector3,name:String,axis:Vector2,offset:Vector2,other:String="",factor=.318,title=""):
    var base=context.mapped(anchor)
    if not base.is_finite() or not Rect2(Vector2(-62,-62),context.size+Vector2(124,124)).has_point(base):return
    var vector=axis.normalized()
    var at=base+offset
    var rect=Rect2(22.,104.,maxf(10,context.size.x-44.),maxf(10,context.size.y-236.))
    var original=at
    var best=INF
    # Keep all controls reachable around small or narrow skulls. Avoid
    # neighbouring handles, stats and the animation transport.
    for k in 22:
        var delta=Vector2.ZERO if k==0 else Vector2.from_angle(2.4*k)*sqrt(float(k))*18.
        var q=(original+delta).clamp(rect.position,rect.end)
        var score=delta.length()
        for pin in context.pins:
            score+=maxf(0.,45.-pin.point.distance_to(q))*12.
        if score<best:
            best=score
            at=q
            if best<.01:break
    var tip_name=title if title else Wild.book.limits[name][0]
    if other and not title:tip_name+="  ·  "+Wild.book.limits[other][0]
    var field={"key":name,"axis":vector,"other":other,"point":at,"type":"morph","index":-1,
        "scale":maxf(132.,minf(348.,context.size.y*factor)),"posed":anchor,"base":base,"tip":tip_name,
        "label":"~","on":context.dragging=="morph" and context.grip.key==name}
    context.pins.append(field)
    if base.distance_to(at)>12. and context.overlay.is_inside_tree() and DisplayServer.get_name()!="headless":
        var drawn=context.overlay
        drawn.draw_line(base,at,Color("051014b9"),4,true)
        drawn.draw_line(base,at,Color("f7d8aaba"),1.4,true)
        drawn.draw_circle(base,3.42,Color("091616cc"),true,-1,true)
        drawn.draw_circle(base,2.,KIT.GOLD,true,-1,true)

func torso():
    var shoulders=point("body",.793,flank*.331)
    handle(shoulders,"shoulder",Vector2.UP,Vector2(0,-33))
    handle(point("body",.21,flank*.17),"haunch",Vector2.UP,Vector2(0,-39))
    handle(point("body",.521,flank*2.8),"bulk",Vector2.DOWN,Vector2(0,26))
    handle(point("neck",.639,0),"neck",Vector2.UP,Vector2(13*side,-38))
    handle(point("body",0,1.669*flank),"length",Vector2.LEFT*side,Vector2(-41*side,0))
    if absf(cos(context.yaw))>.47:handle(point("body",.69,flank*1.51),"mass",Vector2.RIGHT*flank,Vector2(46*flank,0))

func head():
    handle(point("head",.196,.1*flank),"dome",Vector2.UP,Vector2(0,-43))
    var muzzle=tip("organ" if r.custom_jaw else "lips",Vector3(flank*.033,0,1),point("head",.86,flank*.94))
    handle(muzzle,"snout",Vector2.RIGHT*side,Vector2(48*side,-12),"profile",.365,"Snout length  ·  Slope")
    var cheek=tip("cheeks",Vector3(flank,-.16,.08),point("head",.318,flank*2.011))
    handle(cheek,"cheek",Vector2.DOWN,Vector2(-22*side,41))
    handle(point("head",.233,flank*1.422),"skullWidth",Vector2.LEFT*side,Vector2(-48*side,-2))
    handle(point("head",.51,.089*flank),"nasalArc",Vector2.UP,Vector2(31*side,-49))
    var width=tip("organ" if r.custom_jaw else "lips",Vector3(flank,.118,.297),point("head",.656,flank*1.63))
    handle(width,"muzzleWidth",Vector2.LEFT*side,Vector2(14*side,51))

func face():
    if g.vision!="blind":
        var p=eye()
        handle(p,"eyes",Vector2.UP,Vector2(-34*side,-54))
        if g.vision!="cyclops":
            handle(p,"gaze",Vector2.LEFT*side,Vector2(35*side,-45),"browSpace",.256,"Eye position")
            handle(p,"eyeCant",Vector2(-side,-1),Vector2(-54*side,25))
        else:
            handle(p,"browSpace",Vector2.UP,Vector2(36*side,-44))
    if g.earType!="none":
        var far=tip("ears",Vector3(.42*flank,.62,-.51),a.pose[4+near]*r.ears[near])
        handle(far,"earTilt",Vector2.RIGHT*side,Vector2(-26*side,-43),"ear",.345,"Ear angle  ·  Size")
    if g.nose!="none":
        var nose=tip("nose",Vector3(flank*.639,.592,.56),point("head",.74,.839*flank))
        handle(nose,"organScale",Vector2.UP,Vector2(39*side,-44))
    var beard=point("head",.47,2.142*flank)
    handle(beard,"whiskers",Vector2.LEFT*side,Vector2(-13*side,58))

func mouth():
    var end=tip("organ" if r.custom_jaw else "lips",Vector3(.035*flank,0,1),point("head",.9,flank))
    var at=tip("organ" if r.custom_jaw else "jaw",Vector3(.321*flank,-.916,.371),point("head",.488,2.945),-1,true)
    var wide=tip("organ" if r.custom_jaw else "lips",Vector3(flank,.1,.28),point("head",.611,1.563*flank))
    var f=point("head",.478,flank*.329)
    handle(end,"mouthDepth",Vector2.RIGHT*side,Vector2(52*side,3))
    handle(wide,"lipSize",Vector2.LEFT*side,Vector2(-47*side,24))
    handle(f,"ceres",Vector2.UP,Vector2(0,-37))
    handle(at,"jaw",Vector2.DOWN,Vector2(-19*side,52))
    var jaw=tip("organ" if r.custom_jaw else "jaw",Vector3(.032*flank,-.186,1.),end,-1,true)
    handle(jaw,"jawOpen",Vector2.DOWN,Vector2(40*side,48),"",.342,"Gape  ·  Preview bite")
    if r.custom_jaw:
        var at_tip=tip("organ",Vector3(.149*flank,-.164,.83),end)
        var pincer=g.form.mouth in ["shears","raker"]
        var swipe=Vector2(-side,.251) if pincer else Vector2.DOWN
        handle(at_tip,"fangLength",swipe,Vector2(-24*side,81),"",.318,Wild.Faces.dental_label(g)+"  ·  Preview bite")
    else:
        var tusks=g.form.mouth=="tusks"
        var teeth=tip("tusks" if tusks else "teeth",Vector3(.251*flank,-1.,.147),at)
        handle(teeth,"fangLength",Vector2.DOWN,Vector2(-36*side,71))

func crest():
    if g.form.crown!="bare":
        var crown=tip("ears" if g.form.crown=="ears" else "crown",Vector3(.469*flank,1,0),point("head",.206,.414))
        handle(crown,"crownSize",Vector2.UP,Vector2(13*side,-31))
    if g.form.back=="wings":
        var shoulder=a.pose[26+near]*r.wings[near]
        var outer=tip("wings",Vector3(flank,0.,0.),shoulder)
        var axis=(context.mapped(outer)-context.mapped(shoulder)).normalized()
        if axis.length_squared()<.1:axis=Vector2.RIGHT*flank
        handle(outer,"backSize",axis,axis*35.,"",.42,"Wingspan")
        var trail=tip("wings",Vector3(.081*flank,0.,-1.),shoulder)
        handle(trail,"wingSweep",Vector2.RIGHT,Vector2(0,-37),"wingChord",.39,"Sweep  ·  Width")
        if r.patagia:
            var wing=r.patagia[near]
            var hand=a.pose[wing.start+1]*(wing.mount*wing.wrist)
            var web=a.pose[wing.start+4]*(wing.mount*wing.rays[2])
            handle(hand,"webClaw",Vector2.UP,Vector2(0,41),"webTension",.39,"Thumb claw  ·  Tension")
            handle(web,"webFingers",axis,Vector2(side*29,-28),"webNotch",.39,"Finger length  ·  Scallop")
    else:handle(point("body",.502,.062*flank),"backSize",Vector2.UP,Vector2(0,-65))
    handle(point("body",.239,.213*flank),"maneDensity",Vector2.LEFT*side,Vector2(-28*side,-53))
    var mane=tip("nape",Vector3(.4*flank,.94,-.516),point("neck",.421,.14))
    handle(mane,"quills",Vector2.UP,Vector2(-20*side,-43))

func feet():
    var index=context.active_pair*2+(context.focus_side if context.focus=="Foot" else near)
    if index>=r.legs.size() or r.legs[index].off:return
    var limb=r.legs[index]
    flank=limb.side
    side=-flank
    var paw=a.pose[18+index]*limb.foot
    var spread=a.pose[18+index]*r.paw_point(index,.424,flank*1.531)
    handle(paw,"pawSize",Vector2.UP,Vector2(-57*side,-31))
    handle(spread,"toeSpread",Vector2.LEFT*side,Vector2(-41*side,36))
    if limb.sole!="hoof" and limb.nails!="bare":
        var claws=tip("digits",Vector3(.028*flank,0,1.),paw,index)
        handle(claws,"clawSize",Vector2.RIGHT*side,Vector2(48*side,-12))

func tail():
    if r.caudal.stub:return
    var tip_pos=a.pose[28]*r.tail[3]
    var fan=tip("tailtip",Vector3(.198*flank,.77,-.77),tip_pos)
    handle(tip_pos,"tailSize",Vector2.LEFT*side,Vector2(-41*side,22),"tailCurl",.43,"Tail length  ·  Curl")
    handle(point("tail",.606,0),"tailBase",Vector2.UP,Vector2(0,-42))
    handle(fan,"fanSize",Vector2.UP,Vector2(-7*side,-48),"tipTurn",.51,"Tip size  ·  Angle")
    handle(point("tail",.41,flank*PI*.5),"caudalDepth",Vector2.UP,Vector2(34*side,-31),"caudalWidth",.465,"Fin depth  ·  Breadth")
    handle(point("tail",.259,PI),"tailSway",Vector2.RIGHT*side,Vector2(28*side,52))
