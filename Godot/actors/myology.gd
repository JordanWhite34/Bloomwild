extends RefCounted
# Rest-pose landmarks evaluated in the animal's own longitudinal coordinates.
# Picker, ornament carrier and skin use the same functions, including limbs
# mirrored to the animal's left. All widths are fractions of local girth.

static func hill(x:float)->float:
    return exp(-x*x)

# X and Y scale, followed by height of the spinous processes. Separate
# bellies for the latissimus, serratus and external oblique converge on the
# flank. Their intervening grooves move round the side, never across the gut.
static func barrel(u:float,s:float,c:float)->Vector3:
    var outer:=absf(s)
    var cage:=hill((u-.56)*5.77)
    var ilium:=hill((u-.197)*7.55)
    var withers:=hill((u-.79)*6.02)
    var tuck:=hill((u-.342)*8.91)
    var waist:=hill((c+.082)*1.866)
    var top:=maxf(.0,c)
    var ventral:=maxf(.0,-c)
    var back:=.66+.194*ilium+.68*withers
    var x:=1.+(.115*withers+.141*ilium-.047*tuck)*top
    x+=.064*(cage-.68*tuck)*waist
    x+=(.122*hill((c-.689)*5.96)-.053*hill((c-.48)*9.22))*back
    var hip:=u-.196-.153*c+.088*c*c
    x+=.121*hill(hip*10.25)*outer
    x-=.076*hill((hip-.101)*23.64)*hill((c-.412)*3.39)
    var blade:=u-.791+.098*c+.074*c*c
    x+=.151*hill(blade*10.67)*waist
    x-=.071*hill((blade+.097)*24.96)*hill((c-.223)*2.14)
    x+=.048*hill((blade+.162)*20.52)*hill((c-.011)*1.67)
    var arch:=c+.472-.667*(u-.321)-.286*sin(PI*(u-.332))
    x-=.047*hill(arch*13.2)*cage
    x+=.047*hill((arch-.13)*6.78)*cage
    # Rib arcs disappear beneath the latissimus before reaching the belly.
    # A change of spacing and inclination keeps the front ribs more erect.
    var rail:=u-.457+.153*c+.037*c*c
    var wave:=52.414*rail+4.087*sin(3.019*rail+.612*c)+.573*s
    var ribs:=cos(wave)+.271*cos(1.962*wave-.69)
    var belt:=hill((c+.064)*2.417)
    x+=.017*cage*belt*ribs
    # The skin forms a single deep, oblique tuck and a shorter broken one
    # immediately forward of the thigh. It stretches smooth on the spine.
    var loose:=hill((c+.123)*2.051)
    var hip_groove:=hip-.146+.123*c-.063*c*c+.012*s
    var triceps:=blade+.119+.038*c-.104*c*c+.009*s
    var fold:=.058*hill((hip_groove+.034)*22.31)-.065*hill(hip_groove*36.83)
    fold+=.041*hill((hip_groove-.029)*27.79)-.029*hill((hip_groove-.064)*44.67)
    fold+=.036*hill((triceps+.024)*24.736)-.062*hill(triceps*36.28)
    fold+=.043*hill((triceps-.039)*19.59)
    x+=.816*fold*loose
    # The saw-toothed edge beneath the ribs gives way to the flank hollow
    # and a narrower muscular band running forward into the chest.
    var furrow:=c+.427+.526*(u-.463)-.126*cos(6.423*u+.211*s)
    var low:=hill((u-.504)*5.03)
    x+=low*(.048*hill((furrow-.151)*7.864)-.054*hill(furrow*13.346))
    var y:=1.+ventral*(.153*cage-.148*tuck+.141*withers+.084*ilium)
    y+=ventral*ventral*(.041*hill((u-.753)*15.62)+.024*hill((u-.651)*17.46))
    y+=.019*loose*fold
    y+=top*top*(.045*withers+.032*ilium)
    var line:=.035*back*pow(top,29.)-.018*back*hill((outer-.175)*15.)*top
    line+=.016*hill((outer-.35)*7.3)*back*top
    line+=.009*ventral*cage*cos((outer+.066*sin(u*15.))*16.)
    return Vector3(x,y,line).lerp(Vector3(1.,1.,0.),smoothstep(.891,1.,u))

# Long oblique cords sweep up from the sternum to the back of the skull.
# The throat gives way to folds of loose skin gathered behind the jaw.
static func neck(u:float,s:float,c:float,giant:bool=false,depth:float=1.)->Vector2:
    var visible:=sin(PI*u)
    if not giant:visible*=.683*visible
    else:visible*=1.-smoothstep(.731,1.,u)
    visible*=depth
    var v:=u-.264*c-.106*c*c
    var flank:=hill((c-.213)*1.483)
    var oblique:=c-.436*u+.194
    var f:=.064*hill((oblique-.2)*6.43)-.047*hill((oblique-.064)*15.66)
    f+=.103*hill((oblique+.12)*7.03)-.064*hill((oblique+.289)*11.22)
    f+=.091*hill((oblique+.442)*5.52)-.034*hill((oblique+.663)*12.2)
    f+=.067*hill((c-.647)*6.398)
    var roll:=v+.068*sin(6.19*v-.214)-.113*s
    var pleat:=.035*cos(33.38*roll+.217)+.014*cos(69.94*roll+2.621)
    f+=pleat*(.515+.659*hill((u-.706)*6.03))*(1.-.961*smoothstep(.331,.991,c))
    f-=.066*hill((v-.843)*19.72)*flank
    # The thinner skin on the exposed flanks folds as it gathers
    # behind the jaw. The crease terminates in the collar at the back.
    var temple:=u-.154*c-.163*c*c+.023*s+.029*sin(3.784*c+8.03*u)
    var loose:=hill((u-.656)*2.467)*hill((c-.139)*1.164)
    var lines:=.029*cos(47.294*temple-.493*s)+.016*cos(81.094*temple+.856*c)
    lines-=.052*hill((temple-.683)*29.)+.031*hill((temple-.734)*44.)
    lines+=.039*hill((temple-.643)*18.)+.027*hill((temple-.702)*39.)
    f+=lines*loose
    var crest:=maxf(c,.0)
    var ventral:=maxf(-c,0.)
    var dewlap:=pow(ventral,9.)*(.051+.077*hill((u-.328)*3.373)+.026*cos(26.6*roll))
    # Longitudinal throat ridges and short overlapping folds just behind
    # the chin. The wider throat of a ridgeback develops a second pouch.
    var tline:=absf(s)+.094*cos(5.325*u)
    var folds:=.032*hill((tline-.216)*11.)-.027*hill((tline-.353)*12.)
    folds+=.027*hill((tline-.453)*15.)-.037*hill((tline-.511)*17.)
    var vfold:=u+.341*s*s+.047*cos(6.39*u)-.08*absf(s)
    var ruga:=.029*cos(29.73*vfold+.537*sin(6.32*u))+.018*cos(48.734*vfold)
    var hinging:=(folds+ruga)*ventral
    if giant:
        dewlap+=.169*pow(ventral,2.17)
        f+=.053*flank-.148*ventral+.087*hinging
        hinging*=2.273
    var dorsal:=.046*pow(crest,6.)+.087*crest*(1.-u)+.63*lines*loose
    return Vector2(1.+visible*(.026+f+.772*hinging),1.+visible*(dewlap+dorsal+hinging))

# Limb axis runs from the acetabulum / shoulder socket down through the
# stifle / elbow and hock / carpus to the foot. Positive sine is rostral.
# Z carries a small bake of the crease occlusion for the artist's palette.
static func limb(t:float,out:float,front:float,rear:bool,span:Vector2,rail:Vector2=Vector2.ZERO,line:Vector2=Vector2.ZERO)->Vector3:
    var side:=maxf(.0,out)
    var face:=maxf(.0,front)
    var back:=maxf(.0,-front)
    var widths:=1.
    var depth:=1.
    var cut:=.0
    if t<.54:
        var deltoid:=hill((t-.194)*9.3)
        var adductor:=hill((t-.266)*11.9)
        var oblique:=front-(.312 if rear else -.151)+(t-.26)*(-2.267 if rear else 2.931)
        # Leading edge of quadriceps or triceps. The smaller group to its
        # rear locks into the groove that runs up to the pelvis / scapula.
        var split:=hill(oblique*6.81)*side*deltoid
        var lead:=hill((oblique-.39)*2.96)*side*deltoid
        var center:=hill((oblique+.355)*3.3)*side*deltoid
        var furrow:=hill((oblique+.777)*7.819)*side*adductor
        var tendon:=hill((oblique+.96)*6.01)*side*adductor
        cut+=.106*split+.081*furrow
        widths+=.129*lead+.111*center+.079*tendon-.074*split-.079*furrow
        var back_line:=hill((front+.839-.174*(t-.24))*13.04)*side*adductor
        widths-=.062*back_line
        widths+=.041*(front*side)*deltoid
        depth+=.087*front*deltoid+.073*adductor*back
        if rear:
            # Let the caudal edge of the gluteus taper below the tail.
            # A full round cap can crush against the root in extension.
            var reach:=hill((t-.109)*9.618)
            depth-=.203*reach*back
        var under:=hill((t-.319-.094*front)*17.7)*side
        widths-=.027*under
        cut+=.054*under
    if t>.236 and t<.533:
        var knee:=hill((t-.391)*17.14)
        var crease:=hill((t-.391-.028*front)*38.4)*(back if rear else face)
        widths+=.057*knee-.035*crease
        depth+=.114*(face if rear else back)*knee-.019*crease
        cut+=.097*crease
    if t>.31:
        var hock:=hill((t-.631)*15.29)
        var shank:=hill((t-.487)*9.183)
        var flex:=hill((t-.697)*23.83)
        var wrist:=hill((t-.75)*13.47)
        var Achilles:=hill((front+.655-.44*(t-.5))*7.36)*shank
        var longus:=hill((front-.314+1.09*(t-.48))*5.06)*(shank+.54*hock)
        var brachial:=hill((front-.012+.39*(t-.473))*7.36)*shank
        widths+=.092*longus-.104*Achilles-.077*brachial
        widths+=.09*hill((front+.817)*6.89)*hock+.121*shank
        widths+=.042*wrist*cos(12.*front+4.*t)
        widths+=.079*hill((front+.11)*4.57)*hock-.031*flex
        cut+=.121*Achilles+.077*brachial+.061*flex
        depth+=.071*shank+.094*hock*back-.036*flex*back
        # Two projecting cords above the fetlock, a furrow between them.
        var gap:=hill(out*10.56)*face*wrist
        var rope:=hill((absf(out)-.271)*7.77)*face*wrist
        depth+=.079*rope-.039*gap
        cut+=.116*gap
    # The gastrocnemius tapers into an elongated heel cord. The pair of
    # extensor tendons turn over the knee and continue to the metatarsals.
    var track:=out+.181*sin(4.181*t)-.131*t
    var tendon:=hill((track-.246)*8.74)*hill((t-.618)*5.411)
    var gather:=hill((track-.47)*11.4)*hill((t-.537)*8.168)
    var flexor:=hill((track-.135)*6.731)*hill((t-.774)*8.)
    var belly:=hill((front-.167*sin(t*6.))*4.872)*hill((t-.374)*6.63)
    depth+=back*(.151*tendon-.067*gather+.118*flexor)
    depth+=face*.092*tendon
    widths+=side*.051*belly
    cut+=.082*back*gather-.043*side*belly
    var mass:=Vector3(widths,depth,cut)
    if rear and span.y>.0 and t>.19 and t<.548:
        # A long, folded tibia needs clearance in the hollow of the
        # stifle. The compression is strongest behind the joint.
        var press:=hill((t-.372)*13.9)*back*span.y
        mass.y-=.114*press
        mass.x-=.083*press
        mass.z+=.048*press
    if span.x>.001:mass+=relief(t,out,front,rear)*span.x
    if rail.y>.001:mass+=hindleg(t,out,front,rail)
    if line.x>.001 and t<.889:
        mass=haunch(t,out,front,line,mass)
    return mass

# A folded knee has less space between the flexors than a straight
# weight-bearing leg. Measure the two clearances independently. This
# also leaves reversed knees, graspers and splayed legs on their own
# profile. Width is measured relative to support, never in world units.
static func carriage(l:Dictionary)->Vector2:
    if l.off or l.hand or not l.rear:return Vector2.ZERO
    var upper:Vector3=l.knee-l.hip
    var lower:Vector3=l.heel-l.knee
    var distal:Vector3=l.foot-l.heel
    var radius:float=.221*l.thickness
    if minf(l.upper,l.lower)<.001:return Vector2.ZERO
    var hip:float=-upper.y/radius
    var knee:float=-lower.y/radius
    var hock:float=-distal.y/radius
    var spread:float=maxf(absf(upper.x)/l.upper,absf(lower.x)/l.lower)
    var scope:=smoothstep(.687,1.471,hip)*smoothstep(.395,1.184,knee)
    scope*=1.-smoothstep(.393,.681,spread)
    scope*=smoothstep(-.119,.161,upper.z/l.upper)*smoothstep(.0,.411,-lower.z/l.lower)
    scope*=1.-smoothstep(1.36,1.721,l.joints.jointScale)
    scope*=1.-smoothstep(2.02,2.357,upper.angle_to(lower))
    var bend:=1.-smoothstep(1.327,2.043,upper.angle_to(lower))
    var free:=smoothstep(.82,1.52,hock)*smoothstep(.678,1.25,knee)
    free*=1.-smoothstep(1.51,1.926,lower.angle_to(distal))
    free*=1.-smoothstep(1.411,1.832,l.joints.tendon)
    return Vector2(scope,bend*free)

# Let the broad face of the pelvis flow into a long diagonal biceps
# femoris. The smaller posterior band descends into the calf instead
# of stopping on the centreline of the stifle. Front is positive Z.
static func haunch(t:float,out:float,f:float,line:Vector2,old:Vector3)->Vector3:
    var side:=maxf(.0,out)
    var front:=maxf(.0,f)
    var back:=maxf(.0,-f)
    var w:=1.
    var h:=1.
    var c:=.0
    var space:=line.y
    if t<.575:
        var high:=hill((t-.124)*12.83)
        var belly:=hill((t-.223)*8.51)
        var long:=hill((t-.263)*7.42)
        var tip:=hill((t-.37)*15.63)
        # The pelvis is broad over the forward half of the upper leg.
        # Give the caudal edge room to slip under the tail.
        var top:=hill((t-.14)*15.34)
        var seat:=hill((f-.397)*2.304)
        w+=.032*high+.023*belly-.112*tip
        w+=side*(.191*top*seat-.071*high)
        w-=.072*hill((t-.145)*14.)*back
        h+=.051*high+.016*belly+.039*front*belly
        h+=back*(-.224*high+.061*belly)
        var arc:=t+.018*hill((t-.196)*33.)-.013*hill((t-.26)*28.)
        var fan:=f+.253-2.908*(arc-.197)
        var ridge:=hill((fan-.399)*3.284)
        var vein:=hill((fan-.041)*4.438)
        var deep:=hill((fan+.243)*3.528)
        var crease:=hill((fan+.538)*4.911)
        var sweep:=hill((f+.732-.794*(arc-.219))*3.149)
        var fold:=hill((f+.426-1.304*(arc-.23))*4.426)
        var muscle:=.164*ridge-.071*vein+.211*deep-.054*crease
        w+=long*side*(muscle+.179*sweep-.047*fold)
        h+=long*(.086*ridge*front+.167*sweep*back-.031*fold*back)
        var ham:=out+1.42*(arc-.309)
        var tendon:=hill((ham-.218)*4.47)
        var valley:=hill((ham+.104)*5.395)
        var outside:=hill((ham-.639)*5.631)
        var lateral:=hill((t-.324)*8.062)*back
        h+=lateral*(.149*tendon-.074*valley-.116*outside)
        c+=lateral*(.091*valley+.107*outside-.052*tendon)
        c+=long*side*(.088*vein+.077*fold-.043*ridge)
        var patella:=hill((t-.379-.012*out)*25.04)
        var crest:=hill((f-.241)*3.91)
        var tuck:=hill((t-.381-.036*f)*21.7)
        var head:=hill((t-.419+.009*f)*26.4)
        w+=tip*(.197*crest*side+.074)
        h+=front*(.156*patella-.037*head-.033*tip)
        h+=back*(.183*space*tuck-.061*(1.-space)*tip+.036*tip)
        c+=front*.077*head+.051*tuck*back
    if t>.231:
        # The two heads of the gastrocnemius flank the hollow behind
        # the knee. Their intervening cleft opens onto the heel cord.
        var calf:=hill((t-.456+.011*f)*14.48)
        var ridge:=hill((f-.316+.96*(t-.396))*4.268)
        var cleft:=hill((f+.117+.938*(t-.396))*6.77)
        var bulge:=hill((f+.463+.916*(t-.441))*4.62)
        var shaft:=hill((t-.515)*9.99)
        var cord:=hill((f+.794-.341*(t-.491))*6.327)
        var gutter:=hill((f+.557-.465*(t-.477))*7.263)
        var taper:=hill((t-.571)*18.2)
        var groove:=hill(out*8.57)
        var flexor:=hill((absf(out)-.206)*8.67)
        var ankle:=hill((t-.63-.019*f)*21.11)
        var heel:=hill((t-.656+.018*out)*18.77)
        var cut:=hill((t-.696-.011*f)*27.11)
        var low:=hill((t-.75)*15.6)
        w+=.172*calf-.107*taper
        w+=side*shaft*(.151*ridge-.086*cleft+.127*bulge+.177*cord-.14*gutter)
        w+=heel*side*(.173*bulge+.103*ridge-.068*cleft)+.064*heel
        w-=.06*cut+.063*low
        h+=.163*back*calf+.061*calf-.096*taper
        h+=back*(.263*ankle-.05*cut+.071*shaft*flexor-.036*shaft*groove)
        h-=.047*low+.059*front*ankle
        c+=shaft*(.091*side*cleft+.086*gutter-.037*bulge+.089*back*groove)
        c+=heel*(.036*side*cleft-.051*back)+.067*cut
    var strength:=line.x*smoothstep(.088,.172,t)*(1.-smoothstep(.667,.882,t))
    strength*=lerpf(1.,space,smoothstep(.259,.457,t))
    strength*=1.-smoothstep(.019,.617,-out)*(1.-smoothstep(.211,.337,t))
    strength*=lerpf(.369+.631*space,1.,smoothstep(.174,.292,t))
    return old.lerp(Vector3(w,h,c),strength)

# A bird or running biped carries the belly of the gastrocnemius high,
# ending well above an exposed heel. Determine how much room each shaft
# has for its own landmarks. A deeply folded knee can carry a long, lean
# tarsus even when it has no room for the usual soft folds of the thigh.
static func extension(l:Dictionary,biped:bool,plumed:bool,spring:bool)->Vector2:
    if l.off or l.hand or not l.rear:return Vector2.ZERO
    var bird:bool=l.sole=="bird" or plumed
    var long:bool=l.sole=="spring" or spring
    var weight:=1. if bird else .587 if biped else .498 if long else .0
    if weight==.0:return Vector2.ZERO
    var girth:float=.221*l.thickness
    var reach:float=l.foot.distance_to(l.heel)
    var space:float=l.hip.y-l.foot.y
    var shaft:=smoothstep(1.157,2.459,reach/girth)
    var height:=smoothstep(2.18,4.58,space/girth)
    var hollow:=smoothstep(1.392,2.738,minf(l.upper,l.lower)/girth)
    var span:=smoothstep(.48,.812,(l.hip.y-l.heel.y)/maxf(.04,space))
    # On a strongly tucked or splayed limb the horizontal profile
    # already occupies most of the fold. Preserve room for the inner
    # flexors when the lower joint rolls through its full gait.
    var upper:float=(l.hip.y-l.knee.y)/l.upper
    var lower:float=(l.knee.y-l.heel.y)/l.lower
    var ankle:float=(l.heel.y-l.foot.y)/reach
    var support:=weight*height*shaft
    support*=smoothstep(.299,.671,ankle)*smoothstep(.471,1.221,reach*ankle/girth)
    support*=smoothstep(.089,.243,lower)*smoothstep(.155,.516,upper)
    # A reversed knee or widely splayed shin has a different tendon
    # path. The ridge above the patella would cross the hollow instead.
    var flare:float=absf(l.knee.x-l.heel.x)/l.lower
    var forward:float=(l.heel.z-l.knee.z)/l.lower
    support*=1.-smoothstep(.436,.691,flare)
    support*=1.-smoothstep(-.019,.396,forward)
    support*=1.-smoothstep(3.858,6.85,reach/girth)
    support*=smoothstep(.96,1.493,l.upper*upper/girth)
    return Vector2(support*hollow*(.762+.238*span),support)

# Tendons sweep across the shank, diverge at the knee, then converge
# onto either side of the elevated calcaneus. The narrow extensor ridge
# above the toes carries the distal scutes when the leg is featherless.
static func hindleg(t:float,out:float,f:float,rail:Vector2)->Vector3:
    var side:=absf(out)
    var fore:=maxf(.0,f)
    var aft:=maxf(.0,-f)
    var wide:=maxf(.0,out)
    var a:=.0
    var b:=.0
    var c:=.0
    if t>.087 and t<.583:
        var haunch:=hill((t-.229)*12.81)
        var vastus:=f+.067-3.116*(t-.243)
        var quad:=hill((vastus-.16)*3.51)
        var groove:=hill((vastus+.258)*6.82)
        var ham:=hill((vastus+.616)*4.54)
        var oblique:=hill((t-.266+.043*f)*14.52)*wide
        a+=haunch*(.137+.121*wide*quad)+oblique*(.137*ham-.126*groove)
        b+=haunch*(.109*fore+.144*aft)
        c+=oblique*(.127*groove-.067*ham)
        var cap:=hill((t-.376+.012*out)*18.47)
        var under:=hill((t-.412+.018*f)*32.68)
        var knob:=hill((f-.304)*3.7)
        var inset:=hill((f+.092)*7.6)
        var ridge:=hill((f-.737)*6.34)
        a+=cap*(.144*knob-.096*inset+.049)-.067*under
        b+=cap*(.219*fore-.097*aft)-.109*under*fore
        c+=.137*under*fore+cap*side*(.111*inset+.063*ridge-.089*knob)
        var calf:=hill((t-.463)*14.93)
        var line:=f+.193-.994*(t-.443)
        var cord:=hill((line-.461)*5.04)
        var cleft:=hill((line-.122)*6.49)
        a+=calf*(.124+.106*cord*side-.094*cleft)
        b+=calf*(.124*aft+.056*fore)
        c+=calf*side*(.104*cleft-.075*cord)
        a*=rail.x
        b*=rail.x
        c*=rail.x
    if t>.409:
        var ankle:=hill((t-.641+.012*out)*26.78)
        var recur:=hill((t-.627-.012*f)*21.41)
        var curl:=hill((t-.647-.023*f)*34.63)
        var shoulder:=hill((f+.32)*4.12)
        var cleft:=hill((f+.029)*8.56)
        var pivot:=hill((f-.256)*5.1)
        var shank:=hill((t-.549)*13.64)
        var shin:=hill((t-.77)*11.22)
        var stretch:=hill((t-.783-.013*out)*19.42)
        var arch:=hill((t-.856-.011*f)*29.88)
        var rail_x:=f+.446-.167*out+.716*(t-.612)
        var edge:=hill((rail_x+.197)*7.22)
        var channel:=hill((rail_x-.074)*7.1)
        var tendon:=hill((absf(out)-.267)*8.76)
        var middle:=hill(out*10.48)
        var lateral:=(.113*edge-.106*channel)*side
        var x:=.116*ankle+side*ankle*(.167*shoulder-.092*cleft+.141*pivot)
        var y:=.397*recur*aft-.136*curl*fore
        var z:=.127*cleft*ankle+.116*curl*fore-.079*shoulder*ankle
        x+=lateral*(1.216*shank+shin)-.127*shank-.471*shin-.048*stretch+.026*arch
        y+=(.111*tendon-.069*middle)*(shank*aft+shin*fore)
        y-=.186*shank+.433*shin+.038*stretch-.044*arch*fore
        z+=.143*channel*side*(shank+shin)+.103*middle*shin*fore
        var cut:=hill((t-.698-.009*f)*39.78)
        x-=.122*cut
        y-=.181*cut*aft
        z+=.071*cut
        var extensor:=(.049*tendon-.038*middle)*fore
        y+=extensor*shin
        z+=.131*channel*side*shin+.127*middle*shin*fore
        var end:=(1.-smoothstep(.853,.931,t))*rail.y
        a+=x*end
        b+=y*end
        c+=z*end
    return Vector3(a,b,c)

# The space between consecutive joints limits how much muscle can
# occupy the inside of a flexing limb. Attenuate it for sharply folded
# elbows, short legs, splayed sockets and strongly tucked hocks.
static func span_for(l:Dictionary)->Vector2:
    var upper:Vector3=l.knee-l.hip
    var lower:Vector3=l.heel-l.knee
    var shin:Vector3=l.foot-l.heel
    var radius:float=(.221 if l.rear else .184)*l.thickness
    var folded:=maxf(upper.angle_to(lower),lower.angle_to(shin))
    var reach:=minf(float(l.upper),float(l.lower))
    var compressed:=maxf(radius/maxf(.01,reach),.727*radius/maxf(.01,shin.length()))
    var open:=smoothstep(.321,.832,-upper.y/maxf(.01,l.upper))
    var free:=1.-smoothstep(1.282,1.812,folded)
    var room:=1.-smoothstep(.514,.762,compressed)
    var tissue:float=.266 if l.hand or l.sole=="grip" else 1.
    var fold:=smoothstep(1.683,2.048,upper.angle_to(lower))
    return Vector2(tissue*open*free*room,fold)

# The sections above follow the long axis of the limb. Cross that field
# with the opposing groups that determine the silhouette. The descending
# line of the radius runs anterior to the elbow, while the caudal heel
# cord changes direction at the calcaneus. Use the same field on every
# level and on a picker sample, so a fitted piece moves with the skin.
static func relief(t:float,out:float,f:float,rear:bool)->Vector3:
    var side:=maxf(.0,out)
    var fore:=maxf(.0,f)
    var aft:=maxf(.0,-f)
    var inside:=maxf(.0,-out)
    var q:=.0
    var p:=.0
    var c:=.0
    if t<.556:
        var belly:=hill((t-.235)*9.819)
        var caudal:=hill((t-.242)*11.327)
        var blade:=hill((t-.164+.023*f)*17.417)
        var origin:=hill((t-.199+.034*f)*27.823)
        var upper:=hill((t-.242)*12.322)
        var angle:=f+(.263-2.103*(t-.207) if rear else -.282+2.237*(t-.223))
        var start:=hill((angle+.131)*3.812)
        var line:=hill((angle-.201)*7.416)
        var wide:=hill((angle-.551)*3.216)
        var oblique:=t-.291+.029*out-(.037 if rear else -.033)*f
        var shear:=hill(oblique*36.6)
        var roll:=hill((oblique+.037)*28.516)
        var lobe:=side*(.094*start+.082*wide-.086*line)*upper
        # Iliac shelf and the deltopectoral ridge. A shorter roll of
        # hide gives way to the exposed band of the long head below.
        q+=side*(.081*blade-.031*origin)+lobe+.063*belly
        p+=(.116*aft+.049*fore)*caudal if rear else (.091*fore+.143*aft)*caudal
        p+=.041*belly+.062*blade-.026*origin
        q+=side*(.029*roll-.037*shear)
        c+=.114*line*upper*side+.062*origin+.106*shear*side
        if rear:
            var ham:=hill((f+.742-.152*out+.713*(t-.317))*5.223)
            var notch:=hill((f+.594+.793*(t-.251))*9.372)
            var end:=hill((t-.297)*15.3)
            q+=side*(.116*ham-.092*notch)*end
            p+=aft*(.085*ham-.056*notch)*end
            c+=.109*notch*end*side
        # The leading end of the patella and the point of the elbow
        # are on opposite faces. The inside of each bend is inset.
        var leading:=fore if rear else aft
        var trailing:=aft if rear else fore
        var lead:=f if rear else -f
        var cap:=hill((t-(.365 if rear else .376)-.013*out)*21.33)
        var point:=hill((t-(.348 if rear else .381)-.015*lead)*26.13)
        var hollow:=hill((t-.413+.047*lead)*23.68)
        var seam:=hill((t-.394-.019*lead)*38.9)
        var lateral:=hill((lead-.311)*4.072)
        var rim:=hill((lead-.749)*5.71)
        var popliteal:=hill((t-.351+.019*out)*17.86)
        var bursa:=hill((t-.426)*20.61)
        q+=(.047+.16*side*lateral-.073*side*rim)*cap
        q-=.037*seam+.052*popliteal*trailing+.031*inside*cap
        p+=leading*((.139 if rear else .204)*point-.062*hollow)
        p-=trailing*.086*popliteal
        c+=.063*seam+.061*leading*hollow+.117*popliteal*trailing+.067*cap*side*rim
        c-=.054*cap*leading+.046*side*lateral*cap
        # The deep flexor fills the recess beneath the olecranon.
        q+=.057*bursa
        p+=.073*bursa*trailing
    if t>.289:
        var front:=f if rear else -f
        var bulge:=hill((t-(.471 if rear else .473))*13.51)
        var origin:=hill((t-.446-.018*front)*14.721)
        var slender:=hill((t-.561-.018*front)*15.824)
        var radius:=hill((t-.514)*9.028)
        var cord:=f-.482+.956*(t-.468)+.066*out
        var gutter:=hill((cord+.174)*8.651)
        var bone:=hill((cord-.116)*5.477)
        var braid:=hill((cord+.482)*4.622)
        var edge:=hill((f+.489-.615*(t-.45))*7.646)
        q+=.041*bulge-.108*slender
        p+=.069*origin-.108*slender+.029*fore*bulge
        q+=side*radius*(.12*bone+.069*braid-.093*gutter-.066*edge)
        p+=radius*(.069*bone-.036*gutter+.064*edge)
        c+=side*radius*(.094*gutter+.066*edge-.034*bone)
        # Tuber calcanei projects behind the heel. On the foreleg the
        # flatter carpal block is carried in front of the cannon bone.
        var leading:=aft if rear else fore
        var trailing:=fore if rear else aft
        var hinge:=hill((t-(.635 if rear else .659)-.011*out)*20.26)
        var knob:=hill((t-(.616 if rear else .68)-.019*front)*23.49)
        var saddle:=hill((t-.698+.043*front)*27.39)
        var socket:=hill((t-.664-.033*front)*28.4)
        var joint:=hill((front+.291)*4.906)
        var low:=hill((front-.276)*5.813)
        var cut:=hill((front+.012)*8.653)
        var shin:=hill((t-.739-.015*front)*15.61)
        q+=hinge*(.026+.124*side*joint+.054*side*low-.051*cut)
        q+=.024*socket-.061*shin-.029*saddle
        p+=hinge*.025+knob*(.153 if rear else .087)*leading
        p-=.071*shin+.047*saddle*leading+.057*trailing*socket
        c+=.069*cut*hinge*side+.068*socket*trailing+.056*saddle
        c-=.039*knob*leading+.042*joint*hinge
        var tendon:=hill((f+.791-.077*out-.916*(t-.601))*6.11)
        var dip:=hill((f+.48-.893*(t-.641))*8.532)
        var stretch:=hill((t-.651)*5.683)
        var mallet:=hill((t-.794+.012*f)*19.912)
        var bridge:=hill((t-.852)*21.417)
        q+=stretch*side*(.101*tendon-.064*dip)
        q+=.061*(.381+side)*bridge-.028*mallet
        p+=stretch*aft*(.044*tendon-.063*dip)
        p+=.064*bridge*fore-.033*mallet
        c+=stretch*side*.076*dip+.037*mallet-.03*bridge
    # The pleating follows the direction in which the hide bunches.
    # Keep it off the taut strip over the knee and the long heel cord.
    if t>.194 and t<.889:
        var flex:=(-f if rear else f)
        var fan:=hill((t-.343-.046*flex)*13.76)*(.326+.674*maxf(.0,flex))
        var bunch:=hill((t-.65+.036*flex)*16.41)*(.371+.629*maxf(.0,-flex))
        var foot:=hill((t-.789-.036*out)*17.281)
        var station:=t+.017*out-.013*f*f+.021*flex
        var roll:=cos(121.13*station+1.87*f+.389*sin(24.117*t))
        var line:=fan+.831*bunch+.689*foot
        var skin:=.031*roll*line
        q+=skin
        p+=skin*.876
        c+=.042*line*(.126-roll)
    return Vector3(q,p,c)


# The orbital hollow travels with the eye spacing and level. The masseter,
# zygomatic arch and nasal bridge are lifted from the same skull surface.
static func skull(t:float,s:float,c:float,eye:float,height:float,span:float,
        radius:float,brow:float,organ:bool)->Vector4:
    var side:=absf(s)
    var frontal:=hill((t-.393)*7.46)
    var muzzle:=hill((t-.627)*6.51)
    var occiput:=hill((t-.228)*9.73)
    var pu:=(t-eye)/span
    var pv:=(c-height)/radius
    var orbit:=hill((pu+.092*pv)*1.071)*hill((pv+.127*pu)*1.277)
    if brow<.001:orbit=.0
    var crest:=pv-1.017+.247*pu+.211*pu*pu
    var shelf:=hill(crest*1.73)*hill((pu+.197)*.632)
    var inset:=hill((crest-.478)*3.313)*hill(pu*.723)
    var hood:=hill((crest+.359)*4.019)*hill(pu*.829)
    var canal:=c+.112+.397*(t-.391)+.719*(t-.385)*(t-.385)
    var cheek:=hill((t-.299)*6.197)*hill((c+.323)*2.526)
    var malar:=hill(canal*7.284)*hill((t-.322)*5.841)
    var tendon:=hill((canal+.174)*13.74)*hill((t-.319)*8.93)
    var fold:=hill((canal-.153)*14.62)*hill((t-.33)*6.01)
    var rear:=hill((t-.152+.055*c)*19.29)*hill((c+.149)*1.78)
    var frown:=c-.663-.929*(t-.457)
    var fossa:=hill((t-.519+.029*c)*11.31)*hill((c-.197)*2.136)
    var jaw:=maxf(.0,-c)*hill((t-.429)*5.69)
    # Broad masseter laid behind a narrower arch. The inferior margin
    # turns into the mandibular angle and cups the root of the lip.
    var jowl:=hill((t-.326-.109*c)*8.472)*hill((c+.538)*3.043)
    var notch:=hill((t-.441-.049*c)*11.862)*hill((c+.529)*3.624)
    var close:=hill((t-.449+.037*c)*8.156)*hill((c+.148)*2.62)
    var shift:=.054*cheek+.097*malar-.036*tendon-.051*fold
    shift+=.047*jowl-.101*notch-.069*close
    shift+=.076*rear+.039*hill((t-.214-.024*c)*31.77)*occiput
    shift-=.116*fossa+.098*orbit
    shift+=brow*(.116*shelf-.059*hood-.047*inset)
    shift+=.024*occiput*hill((c-.519)*4.712)
    shift+=.051*hill(frown*7.373)*frontal
    shift+=.018*occiput*cos(123.397*t+3.134*c)*hill((c+.42)*2.091)
    var upper:=maxf(.0,c)
    var front:=.087*muzzle*hill((c+.325)*2.43)
    var wrinkle:=.033*hill((t-.707-.117*c)*25.1)*hill((c-.11)*2.361)
    var pad:=.105*muzzle*hill((c+.317)*2.217)-.043*hill((t-.598-.037*c)*33.24)*muzzle
    var width:=shift+(.16 if organ else .721)*(front+pad-wrinkle)
    var keels:=.018*hill((side-.196+.072*sin(t*7.84))*13.4)-.008*hill(side*16.5)
    keels+=.008*hill((side-.446)*12.)-.005*hill((side-.538)*21.)
    var peak:=.019*brow*shelf+.009*malar-.004*fold
    var lift:=peak+upper*(keels*(frontal+.747*muzzle)+.013*occiput)
    lift+=.007*frontal*upper*cos(t*89.52+3.6*side)
    lift+=jaw*(-.011-.005*cos(17.56*s+1.611*t))
    lift+=.013*notch-.019*jowl+.006*close
    var dim:=.826*orbit+.214*tendon+.204*fold+.091*hood+.161*fossa+.164*close
    var pale:=.442*shelf*brow+.097*malar+.116*rear+.107*pad
    var nape:=smoothstep(.088,.183,t)
    return Vector4(1.+width*nape,lift*nape,dim*nape,pale*nape)
