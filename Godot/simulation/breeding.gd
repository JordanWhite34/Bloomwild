extends RefCounted
# A bias changes related dimensions as a group. No hidden anatomy:
# everything written here is an ordinary editable workshop control.
const Markings=preload("res://simulation/markings.gd")
const Spine=preload("res://simulation/spine.gd")
const Joints=preload("res://simulation/appendages.gd")
const Faces=preload("res://simulation/faces.gd")
const FACES=["cranium","earType","vision","pupil","nose"]
const FEATURES=preload("res://simulation/integument.gd").FACE+["eyes","gaze","jaw","snout","skullWidth","muzzleWidth","brow","cheek","ear","earTilt","whiskers","throat","head","reachHead","liftHead"]
const TAIL=["tailSize","tailCurl","tailBase","tailSway","tailArc","tipTurn","caudalWidth","caudalDepth","fanSize"]
# Build, reach, head, forequarter, hips, tail and neck covary.
const TYPES=[
    ["Ridgeline",.82,-.49,.37,.91,.19,.26,-.21,"lumber"],
    ["Longstride",-.68,.99,-.49,-.29,.85,.66,.19,"spring"],
    ["Riverbed",-.17,-.76,-.19,-.12,.23,1.15,.21,"slink"],
    ["Forester",.21,.22,-.21,-.19,.13,-.12,1.13,"pace"],
    ["Cragjaw",.52,-.13,.79,.66,.43,-.22,-.29,"adapt"],
    ["Reedbank",-.4,.68,-.42,.06,.14,-.77,.69,"wade"]]
const COATS=["#685443","#bda77c","#483b32"]
const TRAIT_GAITS=["adapt","spring","lumber","slink","pace","wade"]

static func shape(g:Dictionary,type:int,strength:float,rng:RandomNumberGenerator):
    var t=TYPES[type]
    var bulk:float=(t[1]+rng.randf_range(-.16,.16))*strength
    var reach:float=(t[2]+rng.randf_range(-.22,.22))*strength
    var head:float=(t[3]+rng.randf_range(-.16,.16))*strength
    var chest:float=(t[4]+rng.randf_range(-.13,.13))*strength
    var hips:float=(t[5]+rng.randf_range(-.15,.15))*strength
    var tail:float=(t[6]+rng.randf_range(-.14,.14))*strength
    var neck:float=(t[7]+rng.randf_range(-.13,.13))*strength
    var base=g.form
    base.bulk*=1.+bulk*.155
    base.length*=1.+tail*.092+neck*.047-chest*.057
    base.height*=1.+reach*.214
    base.head*=1.+head*.127
    base.tailSize*=1.+tail*.236
    g.neck*=1.+neck*.247
    g.throat*=1.+.081*neck+.083*head
    g.jaw*=1.+.121*head
    g.brow*=1.+.09*head
    g.skullWidth*=1.+.086*head
    g.muzzleWidth*=1.+.09*head-.042*neck
    g.ear*=1.-.138*bulk
    g.shoulder*=1.+chest*.149
    g.haunch*=1.+hips*.129
    g.mass*=1.+bulk*.087
    g.limb*=1.+.064*bulk+.026*reach
    g.tailBase*=1.+.12*tail+.035*bulk
    g.tailArc-=.161*tail
    g.stance*=1.+bulk*.088
    g.thigh*=1.+.087*hips+.041*bulk
    g.forearm*=1.+.102*chest+.056*bulk
    g.frontLength*=1.+.037*reach+.055*chest
    g.backLength*=1.+.053*reach+.043*hips
    g.hock*=1.+.077*reach+.042*hips
    g.pawSize*=1.+.113*bulk+.043*reach
    g.clawSize*=1.+.057*chest
    g.quills*=1.+.093*bulk
    g.crownSize*=1.+.119*head
    # Alter the wither, flank and croup in normalised space, irrespective
    # of how many ribs the author inserted.
    for r in g.spine:
        var fore=exp(-pow((r.station-.798)*5.13,2.))
        var hind=exp(-pow((r.station-.16)*5.24,2.))
        r.lift+=.129*fore*chest+.119*hind*hips+.133*neck*r.station*r.station-.052*reach
        r.width*=1.+.055*fore*chest+.055*hind*hips+.067*bulk
        r.ribHeight*=1.+.072*fore*chest+.059*hind*hips+.051*bulk
    for j in g.joints.size():
        var p=g.joints[j]
        var effort=hips if j==0 else chest if j==1 else bulk
        p.muscle*=1.+effort*.099
        p.tendon*=1.+effort*.081+.069*bulk
        p.jointScale*=1.+effort*.061+.033*bulk
        p.bend+=(.049*reach+.036*effort)*(1. if j==0 else -.62)
        p.heel-=(.048*reach+.021*effort)*(1. if j==0 else -.64)
        p.reach+=(.064*reach+.031*effort)*(-1. if j==0 else 1.)
        p.base+=.038*bulk
        p.paw*=1.+.042*bulk+.051*effort
    if strength>.76 and not (g.posture=="raptor" or g.joints[0].mode=="off"):g.gait=t[8]
    # Compensate for a large cranium, thick skin or a long neck. Keep
    # custom extremes available when sculpting by hand.
    var load=clampf(.51*base.bulk+.18*g.mass+.16*base.head+.15*base.height,.68,1.4)
    g.limb=maxf(g.limb,.789*load)
    g.thigh=maxf(g.thigh,.83*load)
    g.forearm=maxf(g.forearm,.79*load)
    g.throat=maxf(g.throat,.472*base.head+.258*g.neck)
    g.pawSize=maxf(g.pawSize,.786*load)
    g.eyes=minf(g.eyes,.841)
    g.tailBase=maxf(g.tailBase,.597*base.tailSize)
    g.joints=Joints.clean(g.joints)
    g.spine=Spine.clean(g.spine)
    for key in Wild.book.limits:
        var bounds=Wild.book.limits[key]
        var field=g.form if g.form.has(key) else g
        field[key]=clampf(float(field[key]),bounds[1],bounds[2])

static func hues(g:Dictionary,target:Array,amount:float,warmth:float):
    for n in 3:
        var k=["coat","belly","accent"][n]
        var shade=Color(g.form[k]).srgb_to_linear().lerp(Color(target[n]).srgb_to_linear(),amount)
        shade*=Color(1.+warmth*1.21,1.+warmth*.514,1.-warmth*.324)
        g.form[k]="#"+shade.linear_to_srgb().to_html(false)

# A wild species always has a canonical adult. The other two cohorts are
# repeatable close relatives, authored through the same variation tools.
static func relative(parent:Dictionary,cohort:int)->Dictionary:
    if cohort==0:return parent
    var rng=RandomNumberGenerator.new()
    rng.seed=192533+cohort*13663+parent.get("foundation","stalker").hash()
    var g=parent.duplicate(true)
    var robust=cohort==1
    shape(g,0 if robust else 1,.754 if robust else .641,rng)
    # Keratin continues to grow through the mature animal's life. On a
    # lighter animal keep the brow narrow, the mane shorter and the display
    # structures less developed. Never add a part or move a painted mark.
    var variety=rng.randf_range(.87,1.14)
    var growth=(.219 if robust else -.277)*variety
    g.crownSize*=1.+growth
    g.backSize*=1.+growth*(.37 if g.form.back=="wings" else .73)
    g.maneDensity*=1.+growth*.814
    g.quills*=1.+growth*.608
    g.fanSize*=1.+growth*.653
    g.brow*=1.+growth*.351
    g.throat*=1.+growth*.435
    g.patternScale*=1.083 if robust else .817
    g.furLength*=1.14 if robust else .833
    hues(g,COATS,.047,.137 if robust else -.127)
    for key in ["coat","belly","accent"]:
        var shade=Color(g.form[key]).srgb_to_linear()
        var gain=.692 if robust else 1.209
        # Raise the value of the flanks on the lighter colour morph, not
        # the black point of dark markings or the opacity of painted ink.
        var pale=shade.lerp(Color(.46,.39,.31),.033 if not robust else 0.)
        g.form[key]="#"+Color(pale.r*gain,pale.g*gain,pale.b*gain).linear_to_srgb().to_html(false)
    for field in ["crownSize","backSize","maneDensity","quills","fanSize","brow","throat","furLength","patternScale"]:
        var b=Wild.book.limits[field]
        g[field]=clampf(g[field],b[1],b[2])
    return g

# Automatic blends need load-bearing ankles under heavy forequarters.
# Hand-sculpted anatomy and explicit inheritance still allow extremes.
static func support(g:Dictionary,keep_head:bool):
    var form=g.form
    var count=3 if form.feet=="six" else 2
    var grounded=0
    for j in count:
        if Joints.kind(g,j)=="walk":grounded+=1
    if not grounded:
        # A heavy crest on a creeping animal needs a thicker neck and
        # a single smooth dorsal line, not a row of hidden shoulder humps.
        var column=g.spine.duplicate(true)
        for k in range(1,g.spine.size()-1):
            var rib=g.spine[k]
            var a=column[k-1]
            var b=column[k+1]
            var t=(rib.station-a.station)/(b.station-a.station)
            rib.lift=lerpf(rib.lift,lerpf(a.lift,b.lift,t),.397)
            rib.ribHeight=lerpf(rib.ribHeight,lerpf(a.ribHeight,b.ribHeight,t),.292)
        g.spine=Spine.clean(g.spine)
    if not keep_head:
        var throat=.384*form.bulk+.321*form.head+.174*minf(g.skullWidth,1.33)
        g.throat=maxf(g.throat,minf(1.307,throat))
        g.neck=maxf(g.neck,.597+.412*maxf(.0,form.length-1.1))
    for i in count:
        if Joints.kind(g,i)!="walk":continue
        var limb=Joints.limb(g,i)
        var rear=i==0
        var load=.462*form.bulk+.197*g.mass+.163*form.length+.178*form.height
        load+=.072*maxf(.0,g.neck-.831)+.087*maxf(.0,form.head-.831)
        if grounded==1:load*=1.139
        if i==count-1 and g.form.back=="plates":load*=1.083
        if g.gait=="wade":load*=.847
        var girth=maxf(.144,g.limb*(g.thigh if rear else g.forearm)*sqrt(form.bulk))
        var foot=maxf(.38,g.pawSize)
        limb.muscle=maxf(limb.muscle,minf(1.386,load*(.912 if rear else .878)/girth))
        limb.tendon=maxf(limb.tendon,minf(1.268,.958*sqrt(load/foot)))
        limb.jointScale=maxf(limb.jointScale,minf(1.237,.868*load/girth))
        limb.paw=maxf(limb.paw,minf(1.25,.886*load/foot))
    g.joints=Joints.clean(g.joints)

static func combine(parent:Dictionary,donor:Dictionary,type:int,token:int,weight:float=.56,keep_head=false,keep_skin=false)->Dictionary:
    var g=parent.duplicate(true)
    var rng=RandomNumberGenerator.new()
    rng.seed=token*31+type*9239
    var share=weight*rng.randf_range(.831,1.039)
    var cranium=share*[.32,.71,.93,.47,1.29,1.08][type]
    var pacing=share*[.851,1.29,.627,.824,.593,1.17][type]
    var length=share*[1.25,.63,1.31,1.058,.821,.934][type]
    var coat=share*[.419,1.184,.787,1.372,.978,.661][type]
    var take_face=cranium>.39 and not keep_head
    if take_face:
        for k in FACES:g[k]=donor[k]
        if not keep_skin:g.iris=donor.iris
    if not keep_skin:
        hues(g,[donor.form.coat,donor.form.belly,donor.form.accent],minf(coat,1.),rng.randf_range(-.136,.126))
        Markings.inherit(g,donor,minf(1.,coat))
        if coat>.402:g.form.motif=donor.form.motif
        if coat>.604:g.coatType=donor.coatType
    var spine=Spine.new(donor.spine)
    for rib in g.spine:
        var other=spine.at(rib.station)
        rib.lift=lerpf(rib.lift,other.x,share)
        rib.width=lerpf(rib.width,other.y,share)
        rib.ribHeight=lerpf(rib.ribHeight,other.z,share)
    for key in Wild.book.limits:
        if key in Wild.Wings.LIMITS:continue
        if keep_skin and key in ["patternScale","furLength"]:continue
        var proportion=share
        if key in FEATURES or key in Faces.CONTROLS:proportion=0. if keep_head else cranium
        elif key in TAIL:proportion=length
        var here=g.form if key in g.form else g
        var there=donor.form if key in g.form else donor
        here[key]=lerpf(here[key],there[key],minf(proportion,1.))
    for i in g.joints.size():
        var a=g.joints[i]
        var b=donor.joints[i]
        if a.mode=="off" or b.mode=="off":continue
        for k in Joints.RANGES:a[k]=lerpf(a[k],b[k],minf(pacing,1.))
    # A mobile part and all descendants stay on the same attachment.
    # Keep equipped organs, leg modes, layers of paint and their costs.
    var author_face={}
    if keep_head:
        for k in FEATURES+Faces.CONTROLS.keys():author_face[k]=parent.form[k] if k in parent.form else parent[k]
    shape(g,type,rng.randf_range(.78,1.113),rng)
    support(g,keep_head)
    for k in author_face:
        if k in g.form:g.form[k]=author_face[k]
        else:g[k]=author_face[k]
    return g

static func new_shape(m:Dictionary,token:int):
    var rng=RandomNumberGenerator.new()
    rng.seed=token
    var parent=Wild.book.plans[rng.randi_range(0,Wild.book.plans.size()-1)].model
    var donor=Wild.book.plans[rng.randi_range(0,Wild.book.plans.size()-1)].model
    var g=combine(parent,donor,rng.randi_range(0,TYPES.size()-1),token,rng.randf_range(.21,.68))
    for k in Wild.book.slots:g.form[k]=m.form[k]
    var paint=Wild.book.naturalPalettes[rng.randi_range(0,7)]
    hues(g,paint,rng.randf_range(.397,.851),rng.randf_range(-.092,.133))
    # A random body is a new sketch, but don't silently remove purchased
    # fittings or skin markings from the player's current design.
    g.decorations=m.decorations.duplicate(true)
    g.marks=m.marks.duplicate(true)
    if m.has("relief"):g.relief=m.relief.duplicate()
    else:g.erase("relief")
    if m.has("technique"):g.technique=m.technique
    if m.caudal=="none" and m.form.tail=="leaf":g.caudal="none"
    Joints.repair(g)
    m.clear()
    m.merge(g)

