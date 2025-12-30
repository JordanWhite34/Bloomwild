extends RefCounted
# Each profile is swept once along its own centreline. Reuse this frame
# for skin, attachments, tip, pose and the handles in the editor.
const TYPES={"taper":"Taper","whip":"Whip","brush":"Brush","rudder":"Rudder","curl":"Curl","none":"None"}
const SETTINGS={"caudalWidth":["Breadth",.473,2.157,1.],"caudalDepth":["Fin depth",.371,2.42,1.],
    "tailArc":["Tail lift",-.738,.811,.0],"tipTurn":["Tip angle",-1.463,1.463,.0]}
var g:Dictionary
var base:Vector4
var kind:String
var stub:bool
var length:float
var bend:float
var brush_turn:=1.
var fin_pitch:=.0
var fin_sweep:=.0
var fin_relief:=1.
var web_bind:=Vector4.ZERO
var gradient:=Vector3.ZERO
const Myology=preload("res://actors/myology.gd")
# Shared with Physique so the skin, ornaments, hit tests and drags use
# the same displacement field even on newly opened founder genomes.
const Relief=preload("res://simulation/sculpt_field.gd")
var contours:Relief

# The rudder is a blade on the tail. Breadth thickens the base. Length,
# blade depth and the distance it sweeps determine how much water it moves.
# A swimming undulation can use more of the blade than walking hips.
static func thrust(model:Dictionary)->float:
    if model.get("caudal")!="rudder":return .0
    var span=smoothstep(.36,1.493,model.form.tailSize)
    var fin=smoothstep(.37,1.931,model.get("caudalDepth",1.))
    var sway=smoothstep(.12,1.24,model.get("tailSway",1.))
    var stroke=(.286+.714*span)*(.617+.383*sway)*(.489+.511*fin)
    var swimming=preload("res://simulation/appendages.gd").groupless(model)
    return stroke*(.654 if swimming else .313)

static func register(book:Dictionary):
    for id in SETTINGS:book.limits[id]=SETTINGS[id].slice(0,3)
    for m in [book.base]+book.plans.map(func(q):return q.model)+book.bestiary.values().map(func(q):return q.look):
        m.caudal="taper"
        for id in SETTINGS:m[id]=SETTINGS[id][3]
    book.structuralGroups.Tail=["tailSize","tailArc","tailCurl","tailBase","caudalWidth","caudalDepth","tailSway","fanSize","tipTurn"]

func _init(model:Dictionary,rump:Vector4):
    g=model
    base=rump
    kind=g.get("caudal","taper")
    stub=kind=="none"
    length=g.form.tailSize*1.937
    if kind=="brush":length*=.811
    elif kind=="whip":length*=1.372
    elif kind=="curl":length=maxf(.611+base.x,.65*length+.449)
    bend=(2.748+.723*g.tailCurl)
    if kind=="brush" and maxf(g.caudalDepth,g.caudalWidth)>1.01:
        # A tall, broad brush growing on a short shaft must not pivot
        # over its own leading edge. Keep the original centreline while
        # gradually raking the sections back towards the sacrum.
        var radius:=maxf(profile(.45).length()*.87,profile(.487).y)
        var exposed:=smoothstep(.301,.554,radius/length)
        var sway:=smoothstep(.39,1.399,absf(g.tailCurl)+absf(g.tailArc))
        var bend_room:=smoothstep(.418,.733,radius/length)
        var breadth:=smoothstep(1.01,1.26,maxf(g.caudalDepth,g.caudalWidth))
        # Foreshortened tufts follow the steeper root tangent so
        # the last few rings do not turn back through their base.
        var allowance:=smoothstep(.522,.739,length)
        var amount:=maxf(bend_room,exposed*sway)
        brush_turn=1.-.978*amount*smoothstep(.018,.16,amount)*allowance*breadth
    if kind=="rudder":
        # A deep web does not wrap around the inside of a tail bend.
        # Its rods share the mean pitch between the peduncle and tip.
        # Align the web more nearly vertical on a short, broad tail.
        var room:=smoothstep(.718,2.654,length/maxf(.41,base.w+.224*g.caudalDepth))
        fin_pitch=(.091+.34*room)*atan2(curve(1.).y-base.y,length)
        fin_sweep=.161+.744*room
        # On a broad, flattened paddle the rib heights must approach
        # zero. The markings and leading edge of the fin remain intact.
        fin_relief=smoothstep(.249,.659,g.caudalDepth/g.caudalWidth)
        # An unusually tall blade attached to a short stem distributes
        # the bend farther along the spine, especially at the root of a
        # heavy tail. The anchors always lie in their original order.
        var depth:float=base.w+.131*g.tailBase+.293*g.caudalDepth
        var cramped:=smoothstep(.618,1.032,depth/length)
        var girth:=smoothstep(.278,.831,base.x/length)
        web_bind=Vector4(.22+.14*cramped*girth,.52+(.034*girth-.045)*cramped,
                .84+.113*cramped,-1.+(.631+.268*girth)*cramped)

func sacrum(flank:Vector4):
    # Inherit the cross section and slope of the last ring of the rump.
    var dz:=maxf(.0001,flank.z-base.z)
    gradient=Vector3(base.x-flank.x,base.y-flank.y,base.w-flank.w)/dz
    gradient=gradient.clamp(Vector3(-.54,-.48,-.53),Vector3(.137,.51,.197))

func point(t:float)->Vector3:
    var target:=curve(t)
    if t>=.163:return target
    var forward:float=maxf(.11,.686*base.x)*PI*.498 if stub else length
    var run:=t*forward
    var origin:=Vector3(.0,base.y+gradient.y*run,base.z-run)
    return origin.lerp(target,smoothstep(.0,.163,t))

func curve(t:float)->Vector3:
    var z=base.z
    var y=base.y
    if stub:
        var roll=t*PI*.498
        return Vector3(0,y-.026*t,z-maxf(.11,.686*base.x)*sin(roll))
    if kind=="curl":
        var rad=length/bend
        var u=bend*t
        var v=Vector3(.0,rad*(1.-cos(u)),-rad*sin(u))
        v=Basis(Vector3.RIGHT,g.tailArc*smoothstep(.0,.68,t)*.42)*v
        return Vector3(0,y,z)+v
    var sag=(.26+.136*g.tailCurl)*sin(t*PI*.96)*smoothstep(-.08,.46,t)
    var ty:float=y-.007-sag+g.tailCurl*.68*t*t*t-.112*t
    ty+=g.tailArc*t*t*(3.-2.*t)*minf(1.2,.639*length)
    if kind=="brush":ty+=.179*t
    if kind=="rudder":ty+=.069*t
    var floor_y=.18+.19*t+.142*g.form.tailSize*t
    ty+=log(1+exp((floor_y-ty)*12))/12*smoothstep(0,.42,t)
    var swing=.168 if kind!="whip" else .171*cos(t*4.24)
    return Vector3(length*swing*t*t,ty,z-.025-length*t+.14*length*t*t*t*t)

func axes(t:float)->Basis:
    if stub:return Basis.IDENTITY
    if kind=="curl" and absf(g.tailArc)<.00001:return Basis(Vector3.RIGHT,bend*t)
    var d=point(t-.007)-point(t+.007)
    if kind=="curl":
        # A lifted curl inherits a short run of the animal's spinal
        # slope. Start on the last transverse plane of the pelvis, then
        # turn into the tangent of the independently raised tail.
        var turn:float=-atan2(d.y,d.z)
        if t<.163:turn=lerp_angle(bend*t,turn,smoothstep(.0,.163,t))
        return Basis(Vector3.RIGHT,turn)
    var bias=smoothstep(0,.41,t)*brush_turn
    if kind=="rudder":
        return Basis.from_euler(Vector3(fin_pitch*bias,atan2(d.x,d.z)*bias*fin_sweep,.0))
    return Basis.from_euler(Vector3(-atan2(d.y,d.z)*bias,atan2(d.x,d.z)*bias,0.))

func radii(t:float)->Vector2:
    var target:=profile(t)
    if t>=.164 or stub:return target
    var run:=t*length
    var radius:=Vector2(base.x+gradient.x*run,base.w+gradient.z*run)
    return radius.max(Vector2(base.x,base.w)*.62).lerp(target,smoothstep(.0,.164,t))

func profile(t:float)->Vector2:
    t=clampf(t,.0,1.)
    if stub:
        return Vector2(base.x,base.w)*cos(t*PI*.498)
    var x=base.x*(1.-.94*pow(t,.821))*lerpf(1.,g.tailBase,smoothstep(.0,.443,t))
    var shape=smoothstep(.071,.565,t)
    var y=x*lerpf(base.w/base.x,1.063,smoothstep(.0,.27,t))
    if kind=="brush":
        var fur=sin(t*PI)*smoothstep(.0,.27,t)
        x+=.22*fur
        y+=.248*fur
    elif kind=="rudder":
        # Keep a muscular peduncle ahead of the fin. The longer dorsal
        # lobe rises past a shallow saddle and falls away into the tip.
        var spread:=smoothstep(.321,.786,t)
        var taper:=1.-smoothstep(.816,.964,t)
        var web:=.337*spread*taper+.053*Myology.hill((t-.821)*20.71)
        web+=.061*Myology.hill((t-.948)*21.)-.019*Myology.hill((t-.57)*17.)
        x*=1.-.216*smoothstep(.061,.487,t)-.338*smoothstep(.469,.861,t)
        y*=1.-.181*smoothstep(.137,.418,t)
        y+=web
    elif kind=="whip":
        var thin=lerpf(1.,.238,smoothstep(.013,.514,t))
        x*=thin
        y*=thin
    elif kind=="curl":
        var segment=1.-.156*pow(cos(PI*7.*t),6.)*shape
        x=minf(x,lerpf(base.x,length/bend*.66,smoothstep(.0,.31,t)))*segment
        y=minf(y,lerpf(base.w,length/bend*.66,smoothstep(.0,.21,t)))*segment
    # A heavy display or striking club needs a tendon bed. Blend it
    # gradually into thin profiles and preserve breadth and depth edits.
    var fan_size:float=g.fanSize*sqrt(g.form.tailSize)
    if fan_size>.02 and t>.229:
        var club:bool=g.form.tail=="club"
        var solid:bool=g.form.tail in ["sting","lantern"]
        var socket:float=(.081 if club else .051 if solid else .036)*fan_size
        var root:float=smoothstep(.229,.658,t)
        var flare:float=1.+.43*smoothstep(.822,.983,t)
        var support:float=socket*root*flare
        x=sqrt(x*x+support*support)
        y=sqrt(y*y+.847*support*support)
    x*=lerpf(1.,g.caudalWidth,shape)
    y*=lerpf(1.,g.caudalDepth,shape)
    var seal=Wild.smooth(1.011,.939,t)
    return Vector2(maxf(.005,x*seal),maxf(.005,y*seal))

# Long paired muscles continue the spine, leaving a medial furrow above
# and the narrower chevrons below. The raised links gather at the bend.
func chords(t:float,s:float,c:float)->Vector2:
    var base_weight:=1.-smoothstep(.14,.984,t)
    if stub:base_weight*=1.-smoothstep(.227,.779,t)
    var dorsal:=maxf(.0,c)
    var ventral:=maxf(.0,-c)
    var outer:=absf(s)
    var chord:=c+.084*sin(4.871*t)+.037*t
    var crease:=chord-.323
    var strand:=chord-.531
    var knot:=chord+.164
    var x:=1.+base_weight*(.093*exp(-24.*strand*strand)-.062*exp(-115.*crease*crease)-.034*exp(-107.*knot*knot))
    var track:=outer-.318
    var y:=1.+base_weight*(.069*pow(dorsal,27.)-.051*exp(-169.*track*track)*dorsal+.049*pow(ventral,9.))
    if not stub and kind!="curl":
        var link:=.014*base_weight*cos(99.36*t-2.76*c+.679*sin(11.778*t))
        y+=link*.562
        x+=link
    if kind=="rudder" and t>.226:
        var depth:=absf(c)
        var strength:=smoothstep(.226,.622,t)*(1.-smoothstep(.901,1.,t))
        var web:=smoothstep(.218,.551,depth)*strength
        var primary:=.5+.5*cos(TAU*ray(t,c))
        var rib:=primary*primary
        var groove:=Myology.hill((depth-.397)*16.4)
        var margin:=smoothstep(.861,.997,depth)
        var strand_weight:=Myology.hill((c-.06)*3.378)
        var arch:=Myology.hill((c+.263)*12.371)
        var cable:=.176*Myology.hill((depth-.239)*17.)-.123*groove
        var core:=.176+.881*strand_weight+cable+.044*arch
        var span:=.061*margin+(.053*primary+.111*rib-.038)*web
        x=lerpf(1.,x,.41+.59*fin_relief)*lerpf(1.,core+span,strength*fin_relief)
        var crown:=.224*Myology.hill((t-.793)*9.6)
        var keel:=.071*Myology.hill((t-.773)*11.213)
        var edge:=(.031*(rib-.596)-.026*Myology.hill((t-.856)*47.))*margin
        y*=1.+strength*(edge+crown*c-.076*ventral+keel*ventral)
    return Vector2(x,y)

# The ray insertions lie close together on the vertebral column.
# They fan out towards the long trailing edge, with the shorter anal
# rays leaving the vertebra a little behind the dorsal ones.
static func ray(t:float,c:float)->float:
    var u:=absf(c)
    var run:=t-.181*u-.032*c+.013*c*c
    return 14.72*run+.117*sin(26.163*run)+.859*(t-.637)*c*c

func cross_section(t:float,s:float,c:float)->Vector3:
    # Begin with exactly the pigmented barrel cross section, including
    # the raised crest. Continue the left and right cords into the tail.
    var d:=chords(t,s,c)
    var strand:=Vector3(d.x,d.y,.0)
    if t>=.173:return strand
    return Myology.barrel(.0,s,c).lerp(strand,smoothstep(.0,.173,t))

func surface(t:float,a:float)->Vector3:
    var sn=sin(a)
    var cn=cos(a)
    var d:=radii(t)
    var m:=cross_section(t,sn,cn)
    var offset:=axes(t)*Vector3(sn*d.x*m.x,cn*d.y*m.y+m.z,.0)
    if contours:offset*=1.+contours.sample("tail",1.-t/.931,sn,cn)
    return point(t)+offset

func tip_frame()->Basis:
    # Align the root to the live tangent even on a low tapered tail.
    return axes(.966)*Basis(Vector3.RIGHT,g.tipTurn)
