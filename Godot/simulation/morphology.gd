extends RefCounted
# Shared art direction for the body builder. These are ordinary measurements
# on the same editable spine, face and joint tracks as a saved animal.
const Design=preload("res://simulation/designs.gd")
const STONE=[
    ["#615344","#856f51","#895748"],["#43372e","#a89773","#865b3d"],
    ["#594737","#94856d","#343235"],["#463831","#918171","#825134"],
    ["#706754","#b8a27c","#473c34"],["#3e4743","#8f8463","#916841"],
    ["#615341","#9d8768","#40423c"],["#67453b","#987957","#382f2c"]
]
# Pigment, cranial tissue, coat, gait and joint proportions are set together.
# Companion species retain recognisable characteristics within each family.
const GROUPS={
    "puffle":["#544537","#876243","#c3996b","#6c4b33",.782,.963,"spring",.934],
    "mippit":["#715346","#bda984","#a16a3d","#9c5829",.708,.765,"pace",.88],
    "brist":["#52493d","#958465","#3d3633","#ae7146",.688,1.14,"lumber",.93],
    "nautil":["#3a5452","#aba78c","#76543f","#674633",.706,.914,"wade",.93],
    "glint":["#595c52","#b9ac86","#7f5c3c","#937a49",.681,.959,"wade",.859],
    "pipkin":["#423431","#876243","#c3996b","#a45e28",.695,1.475,"spring",.941],
    "vesper":["#333334","#80604c","#5a463b","#994824",.701,1.23,"slink",.914],
    "cinder":["#673f2d","#a97e5a","#362d2a","#c57822",.69,.865,"adapt",.96],
    "grazer":["#76614a","#b9a386","#413c32","#694933",.651,1.183,"pace",.856],
    "zephyr":["#545957","#b5aaa0","#75452f","#a36b33",.773,1.35,"adapt",.8],
    "warden":["#4b3630","#84694a","#7a4e34","#cc9247",.742,1.216,"lumber",.973],
    "solstice":["#374645","#8e8465","#ac7238","#bc8a56",.708,.815,"pace",.925],
    "drifter":["#423f40","#8d7460","#693f31","#b99a48",.675,1.362,"slink",.928],
    "sentinel":["#515040","#948367","#764d33","#885634",.632,1.41,"lumber",.924],
    "leviathan":["#394748","#95896e","#647069","#ae8f57",.692,.86,"wade",.955],
    "redwind":["#793f29","#b89568","#393934","#c78037",.69,.83,"adapt",.971],
}
const COUSINS={
    "littoral":["#354947","#948664","#637274"],
    "dust":["#514037","#a38b6b","#80533f"],
    "piper":["#3c4549","#b3a590","#ab6a3b"],
    "bur":["#554f41","#957557","#654031"],
    "flint":["#7d563b","#b99e76","#453532"],
    "veil":["#42383e","#856959","#a0654e"],
    "horn":["#593d31","#927351","#a16b36"],
    "jet":["#37464d","#b8aa8e","#716550"]
}
static func native(book:Dictionary):
    var g=book.base
    g.form.merge({"length":1.18,"bulk":1.203,"height":1.321,"head":1.024,"tailSize":1.216,
        "crown":"frills","back":"smooth","motif":"plain"},true)
    g.merge({"cranium":"adze","posture":"brute","coatType":"hide","neck":1.077,"eyes":.627,"skullWidth":1.002,"earType":"none",
        "shoulder":1.126,"haunch":1.157,"limb":1.173,"forearm":1.121,"thigh":1.103,"pawSize":1.014,"legAngle":1.184,
        "crownSize":1.079,"gait":"lumber","tailArc":-.433,"tailCurl":-.281,"fanSize":.0,"quills":.739,"maneDensity":.94,"backSize":1.03,
        "iris":"#785435","profile":-.014,"browSpace":.022,"hock":1.194,"clawSize":.918,
        "nose":"nares","whiskers":.094,"brow":1.137,"throat":1.279,"frontLength":1.147,"backLength":1.038,"stance":1.144,
        "lipSize":.958,"jaw":1.149,"tailBase":1.037,"tailSway":.894},true)
    Wild.style(g,STONE[0])
    g.markings={"bib":.582}
    g.joints=Design.Parts.Joints.clean([{"reach":-.182,"bend":.048,"rootSpan":1.109,"base":.173,"heelSpan":.083,"turn":.219,"paw":1.062,"sole":"rake","digits":3,"tendon":1.24,"jointScale":1.085,"bow":.096,"ankle":.036},
        {"reach":.104,"bend":.061,"base":.106,"turn":.141,"paw":1.113,"sole":"paw","digits":3,"tendon":1.271,"jointScale":1.103,"bow":.029,"ankle":.014,"muscle":1.053}])
    preload("res://actors/larynx.gd").native(g,"stalker")
    model_relief(g,"stalker")
    book.base=Design.clean(g)
    book.base.foundation="stalker"
    book.plans[0].model=book.base.duplicate(true)
    book.plans[0].name="Ash stalker"
    book.plans[0].description="High shoulders   ·   Overlapping scutes"
    for i in range(1,4):
        var other=book.plans[i].model
        Wild.style(other,STONE[[0,4,1,7][i]])
        other.eyes=clampf(other.eyes*.779,.646,.803)
        other.iris="#885637"
        other.furLength=1.263
        other.haunch=1.12
        other.thigh=1.143
        other.whiskers=.196
        other.crownSize=.793
        if i==1:
            other.limb=1.034
            other.pawSize=1.092
            other.hock=1.2
            other.forearm=1.14
            other.neck=1.261
            other.tailBase=1.117
            other.form.motif="saddle"
            other.nose="nares"
            other.tailArc=-.387
        elif i==2:
            other.form.motif="plain"
            other.quills=.93
        else:
            other.form.motif="rosettes"
            other.patternScale=.882
            other.nose="pit"
            other.pupil="round"
        var tag=["stalker","runner","brute","raptor"][i]
        Design.Markings.native(other,tag)
        preload("res://actors/larynx.gd").native(other,tag)
        book.plans[i].model=Design.clean(other)
    book.naturalPalettes=STONE.duplicate(true)+book.naturalPalettes.slice(1)
    for id in book.bestiary:
        var entry=book.bestiary[id]
        entry.look=species(id,entry.look)

static func species(id:String,data:Dictionary)->Dictionary:
    var g=Design.clean(data)
    if not id in GROUPS:return g
    var row=GROUPS[id]
    Wild.style(g,row.slice(0,3))
    g.iris=row[3]
    g.eyes=row[4]
    g.furLength=row[5]
    g.gait=row[6]
    g.form.head*=row[7]
    g.whiskers=.729 if id in ["puffle","drifter"] else .099
    g.brow=maxf(.88,g.brow*1.083)
    g.throat=maxf(.833,g.throat*1.07)
    g.thigh=maxf(.886,g.thigh*1.081)
    g.haunch=maxf(.854,g.haunch*1.068)
    g.forearm*=1.053
    g.frontLength*=1.04
    g.crownSize*=.857
    g.ear*=.791
    g.form.tailSize=clampf(g.form.tailSize*1.062,.84,1.55)
    g.tailArc=lerpf(g.tailArc,-.412,.38)
    g.tailSway=.897
    g.tailBase=1.054
    g.patternScale*=1.146
    g.foundation=id
    for d in g.decorations:
        d.size*=.756
        if d.tone=="accent" and d.type!="eyes":d.tone="coat"
    match id:
        "brist","warden":
            g.form.motif="plain"
            g.backSize=1.117
            g.shoulder=1.26
            g.quills=1.08
            g.form.height=maxf(.961,g.form.height)
            g.maneDensity=1.213
            g.thigh=1.21
            g.legAngle=1.221
            g.throat=1.181
            g.neck=1.14
            g.whiskers=.0
            g.tailArc=-.41
            g.tailCurl=-.129
            g.fanSize=.62
            g.nose="nares"
            g.pupil="horizontal" if id=="brist" else "slit"
            g.snout=.96
        "grazer","sentinel":
            g.form.motif="saddle"
            g.form.length=1.368
            g.joints[0].sole="hoof"
            g.joints[1].sole="hoof"
            g.joints[0].digits=2
            g.joints[1].digits=2
            g.neck=1.334 if id=="grazer" else 1.661
            g.throat=1.137
            g.forearm=1.154
            g.limb=1.11 if id=="grazer" else 1.217
            g.hock=1.217
            g.form.height=1.532
            g.form.tailSize=1.429
            g.tailBase=1.291
            g.joints[0].tendon=1.239
            g.joints[1].tendon=1.296
            g.joints[0].lift=.061
            g.joints[1].lift=.072
            g.joints[1].jointScale=1.196
            g.joints[0].bend=-.09
            g.shoulder=1.231
            g.tailArc=-.547
            g.tailCurl=-.107
            g.fanSize=.131 if id=="grazer" else .622
            g.pupil="horizontal"
            g.brow=1.133
            g.crownSize=.904
        "puffle":
            # Tensile upper lip and a shallow nasal ridge for grazing.
            g.cranium="shelf"
            g.nose="ridge"
            g.snout=.771
            g.nasalArc=.088
            g.lipSize=.901
            g.skullWidth=.921
            g.muzzleWidth=.813
            g.earTilt=-.272
            g.earType="swept"
            g.ear=1.147
            g.pupil="horizontal"
            g.fanSize=.525
            g.thigh=1.248
            g.furLength=.84
            g.maneDensity=.884
            g.form.motif="saddle"
            g.quills=.71
        "pipkin":
            g.joints[0].sole="rake"
            g.joints[1].sole="grip"
            g.fanSize=.437
            g.maneDensity=1.01
            g.furLength=.91
            g.form.motif="saddle"
            g.quills=.71
        "vesper","drifter","cinder":
            g.form.motif="rosettes" if id=="drifter" else "bands" if id=="cinder" else "saddle"
            g.pupil="slit"
            g.fanSize=.591
            g.skullWidth*=1.071
            g.form.height*=1.064
        "mippit","zephyr","redwind":
            g.joints[0].sole="bird"
            g.joints[0].digits=3 if id=="mippit" else 4
            g.pupil="round"
            g.backSize*=.89
            g.fanSize=.829
            g.form.length*=1.112
        "glint","nautil","leviathan":
            if id=="glint":
                g.limb=.934
                g.forearm=1.063
                g.pawSize=1.091
                g.hock=1.142
                g.form.height=1.411
                g.neck=1.396
                g.throat=1.123
                g.form.bulk=.958
            g.tailBase=1.181
            g.form.motif="marble" if id!="glint" else "freckles"
            g.muzzleWidth*=1.054
            g.form.height*=1.084
            g.fanSize=.718
            g.pupil="slit"
        "solstice":
            g.backSize=1.217
            g.eyes=.68
            g.maneDensity=1.127
    Design.Markings.native(g,id)
    preload("res://actors/larynx.gd").native(g,id)
    model_relief(g,id)
    return Design.clean(g)

static func cousin(id:String,g:Dictionary):
    if not id in COUSINS:return
    Wild.style(g,COUSINS[id])
    Design.Markings.native(g,id)
    preload("res://actors/larynx.gd").native(g,id)
    g.iris="#a86736" if id not in ["littoral","veil"] else "#829582"
    g.eyes=clampf(g.eyes*.786,.643,.807)
    g.ear*=.812
    g.thigh*=1.036
    g.brow*=1.057
    g.shoulder*=1.043
    g.tailSway=.893
    if g.coatType=="fur":g.furLength=1.177
    if id=="flint":g.maneDensity=1.321
    if id=="piper":
        Design.Markings.store(g,{"ink":.927,"width":.97,"edge":.771,"offset":-.066,"flecks":.687,
            "mask":-.666,"bib":.724,"legs":.132,"tail":-.427})
        g.jaw=.876
        g.limb=.939
        g.form.height=1.434
        g.form.bulk=.896
        g.form.length=.967
        g.throat=.972
        g.neck=1.518
        g.hock=1.247
        g.liftHead=.233
        g.reachHead=-.189
        g.tailArc=-.156
        g.tailBase=1.093
        g.shoulder=1.044
        g.haunch=1.263
        g.patternScale=.903
    if id in ["flint","jet","veil"]:g.limb=maxf(g.limb,.979)
    if id=="horn":g.limb=1.083
    if id=="flint":
        g.nose="pit"
        g.snout=1.059
        g.profile=.024
        g.earTilt=-.256
        g.cheek=1.156
        g.eyes=.752
        g.neck=1.027
        g.throat=1.115
        g.furLength=1.081
        g.maneDensity=1.076
        g.pawSize=1.13
        g.joints[0].tendon=1.133
        g.joints[1].tendon=1.119
        g.tailBase=1.037


# These strokes are applied once, with the same brush as the studio.
# The resulting design can be smoothed, carved or cleared by the player.
# Each row records the anatomical segment, distance along it, angle,
# brush radius in metres and signed pressure. Paired strokes are automatic.
static func model_relief(g:Dictionary,id:String):
    var strokes=[]
    if id in ["stalker","brist","warden"]:
        strokes=[
            ["body",.211,1.075,.331,.321],["body",.325,1.272,.36,.256],
            ["body",.431,1.92,.265,-.258],["body",.604,2.096,.199,.209],
            ["body",.738,1.062,.381,.272],["body",.817,.955,.312,.376],
            ["body",.903,1.404,.342,.283],["neck",.176,1.303,.284,.216],
            ["neck",.54,2.52,.108,.37],["neck",.661,2.42,.091,-.256],
            ["head",.187,1.694,.134,.31],["head",.394,.641,.139,.373],
            ["head",.19,.581,.156,.278],["tail",.814,.181,.17,.345],
            ["leg0",.238,.47,.172,.441],["leg0",.298,1.421,.216,.41],
            ["leg0",.49,.841,.169,-.263],["leg0",.691,1.326,.11,.286],
            ["leg2",.302,1.497,.194,.388],["leg2",.449,1.364,.142,.192],
            ["leg2",.558,1.184,.142,-.284],["leg2",.614,1.345,.133,.379]]
    elif id in ["grazer","sentinel","mippit"]:
        strokes=[
            ["body",.116,.714,.209,.571],["body",.242,.996,.153,.383],
            ["body",.43,1.622,.219,-.423],["body",.617,2.513,.376,.283],
            ["body",.782,1.213,.249,.312],["neck",.291,.579,.227,.482],
            ["neck",.453,1.27,.19,-.268],["head",.279,2.06,.147,.456],
            ["leg0",.373,1.013,.159,.281],["leg2",.251,1.256,.218,.34]]
    elif id in ["cinder","drifter","puffle","pipkin"]:
        strokes=[
            ["body",.274,.419,.288,.438],["body",.479,1.996,.253,-.391],
            ["body",.671,1.611,.366,.327],["neck",.21,1.582,.162,.367],
            ["head",.289,1.961,.129,.333],["leg0",.237,1.45,.223,.414]]
    else:return
    var brush=preload("res://simulation/sculpt_field.gd").new()
    brush.load_model({})
    var r=preload("res://actors/physique.gd").new(g)
    for s in strokes:
        var n=brush.segment(s[0])
        var coord=Vector2(brush.longitude(s[0],s[1]),.5+s[2]/TAU)
        brush.mode="raise" if s[4]>0. else "carve"
        brush.radius=s[3]
        brush.strength=absf(s[4])
        brush.hardness=.212
        brush.dab(n,coord,brush.metric(r,n,coord))
    brush.save(g)

