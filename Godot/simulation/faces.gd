extends RefCounted
# A feeding organ is a heritable trait. These profiles and breathing
# structures can be combined freely with any mouth and any eye arrangement.
const FORMS={
    "sleek":["Stalker",1.,1.,1.,1.,0.,.0],
    "dinosaur":["Saurian",1.21,1.13,1.04,1.074,.023,.118],
    "hound":["Coursing",1.163,.824,1.,1.048,.0,-.039],
    "feline":["Prowler",.504,1.199,1.142,1.092,.031,-.048],
    "adze":["Raptor",.663,.88,1.131,.973,.069,-.118],
    "hornbill":["Hornbill",1.249,.81,1.196,.949,.09,.081],
    "flat":["Lowland",.741,1.56,.674,1.098,-.061,-.011],
    "shield":["Crusher",.762,1.392,1.17,1.191,.1,.078],
    "insect":["Chitin",.576,.934,1.139,.962,.143,-.041],
    "lance":["Wader",1.468,.723,.711,.86,.03,-.074],
    "drake":["Drake",.933,1.27,1.201,.985,.134,.074],
    "shelf":["Grazer",1.12,1.152,1.145,.911,.052,-.113]
}
const NOSTRILS={
    "valve":"Valve","nares":"Slits","ridge":"Ridge","pad":"Pad","snub":"Snub","pit":"Pits",
    "leaf":"Leaves","tubes":"Tubes","high":"High nares","none":"Smooth"
}
const VISION={"paired":"Pair","four":"Four","six":"Six","cyclops":"Central","blind":"None"}
# Tooth size drives exposed enamel or the keratin margin on toothless
# species. Each stays a single inherited measurement when swapping jaws.
const DENTAL_LABELS={
    "croc":"Tooth size","sip":"Tusk length","tusks":"Tusk length",
    "borer":"Barb length","shears":"Fang length","raker":"Comb length",
    "sieve":"Bill flare","nut":"Hook length","beak":"Hook length","pick":"Bill tip"
}
static func dental_label(g:Dictionary)->String:
    if g.get("ridgeBill",false) and g.form.mouth=="nut":return "Tooth size"
    return DENTAL_LABELS.get(g.form.mouth,"Tooth size")

const DIETS={
    "shears":["Split mandibles",16,1,{"power":4,"guard":4},"Sideways blades. Every third bite cuts deep."],
    "sieve":["Filter bill",12,1,{"life":8,"voice":1},"Feed as you swim. Restores nutrition in water."],
    "sip":["Coiling trunk",17,1,{"life":9},"Scent fruit and reach food 1.8 m farther away."],
    "pick":["Lance bill",19,2,{"agility":1,"power":2},"Strike from an extra 0.65 m away."],
    "borer":["Ring maw",23,2,{"power":5},"Feeds on marrow. Eating meat fully restores stamina."],
    "croc":["Trap jaws",28,3,{"power":7,"life":5},"Interlocking teeth. Bite faster in water."],
    "nut":["Crushing beak",20,2,{"guard":8},"Break fossil husks for 5 more DNA."],
    "raker":["Gill rakes",22,3,{"voice":2,"life":10},"Barbels sense vibrations. Call to animals 3 m farther away."]
}
const MATCHES={
    "puffle":["feline","snub","snout","paired",-.01,.136],
    "mippit":["adze","high","nut","paired",.038,-.047],
    "brist":["shield","leaf","tusks","paired",.027,.021],
    "nautil":["flat","valve","sieve","paired",.095,.086],
    "glint":["lance","tubes","pick","paired",.022,.087],
    "pipkin":["insect","pit","borer","four",.069,-.099],
    "vesper":["insect","none","shears","six",.024,-.038],
    "cinder":["dinosaur","nares","croc","paired",.031,.016],
    "grazer":["shelf","ridge","sip","paired",.037,.07],
    "zephyr":["hornbill","high","beak","paired",.024,-.084],
    "warden":["drake","valve","tusks","four",.007,.078],
    "solstice":["drake","leaf","fangs","four",.058,.073],
    "sentinel":["shelf","high","sip","paired",.02,.076],
    "leviathan":["flat","tubes","raker","four",.121,.034],
    "drifter":["feline","pit","fangs","paired",.016,-.057],
    "redwind":["adze","nares","beak","paired",.011,.124]
}
const CONTROLS={
    "dome":["Cranial height",.596,1.651,1.],
    "nasalArc":["Bridge arch",-.127,.212,.0],
    "profile":["Snout slope",-.321,.338,.0],
    "organScale":["Nose size",.456,1.941,1.],
    "reachHead":["Head reach",-.365,.793,.0],
    "liftHead":["Head lift",-.587,.813,.0],
    "browSpace":["Eye height",-.093,.138,.0],
    "eyeCant":["Eye angle",-.741,.741,.0],
    "lipSize":["Mouth width",.537,1.731,1.],
    "mouthDepth":["Mouth length",.537,1.721,1.],
    "jawOpen":["Gape",.312,1.541,1.],
    "fangLength":["Tooth size",.42,1.78,1.],
    "ceres":["Bill height",.554,1.718,1.],
    "dewlap":["Throat fold",.0,1.,.157],
    "airSac":["Vocal sac",.0,1.,.231],
    "gularColor":["Throat color",.0,1.,.084],
    "nostrilFlare":["Nostril flare",.0,1.,.683]
}

static func register(book):
    for k in DIETS:
        var a=DIETS[k]
        book.parts[k]={"title":a[0],"slot":"mouth","price":a[1],"level":a[2],"mods":a[3],"info":a[4]}
        book.partNames.mouth.append(k)
    book.noses=NOSTRILS.keys()
    for k in CONTROLS:book.limits[k]=CONTROLS[k].slice(0,3)
    for m in [book.base]+book.plans.map(func(q):return q.model)+book.bestiary.values().map(func(q):return q.look):
        m.gait="adapt"
        m.cranium="sleek"
        m.vision="paired"
        for k in CONTROLS:m[k]=CONTROLS[k][3]
    var i=0
    for plan in book.plans:
        var g=plan.model
        g.cranium=["dinosaur","lance","shield","adze"][i]
        g.nose=["pit","tubes","snub","high"][i]
        i+=1
    for m in [book.base,book.plans[0].model]:
        m.cranium="dinosaur"
        m.snout=.919
        m.nose="pit"
        m.earType="swept"
        m.ear=.799
        m.form.head=1.086
        m.muzzleWidth=.889
        m.quills=1.09
        m.nasalArc=.034
        m.profile=-.086
        m.browSpace=.048
        m.eyeCant=.139
        m.whiskers=.0
        m.eyes=.949
        m.dome=1.119
    for id in MATCHES:
        var shape=MATCHES[id]
        var g=book.bestiary[id].look
        g.cranium=shape[0]
        g.nose=shape[1]
        g.form.mouth=shape[2]
        g.vision=shape[3]
        g.browSpace=shape[4]
        g.profile=shape[5]
        if id=="sentinel":
            g.mouthDepth=1.421
            g.dome=1.254
            g.earType="round"
            g.ear=1.384
        if id=="leviathan":
            g.mouthDepth=1.172
            g.earType="none"
            g.snout=.652
            g.lipSize=1.114
            g.whiskers=0.
            g.muzzleWidth=1.039
        if id in ["vesper","pipkin"]:
            g.earType="none"
            g.eyes=.778
            g.decorations=g.decorations.filter(func(p):return p.type!="eyes")
        if id=="pipkin":
            g.crownSize=.692
            g.browSpace=-.018
            g.eyes=.891
            g.mouthDepth=.94
            g.lipSize=.81
        if id=="puffle":
            g.snout=.694
            g.profile=-.046
        if id=="brist":
            g.form.head=1.016
            g.muzzleWidth=1.223
        if id=="redwind":
            g.profile=-.048
            g.nose="high"
            g.mouthDepth=1.32
            g.ceres=1.16
        if id=="glint":
            g.snout=.829
            g.mouthDepth=.924
        if id=="nautil":g.muzzleWidth=1.038
        if id=="cinder":
            g.snout=1.
            g.form.head=1.096
        if id=="warden":
            g.fangLength=1.174
            g.snout=1.019
        if id=="zephyr":g.ceres=1.285
        if id=="grazer":
            g.nose="high"
            g.mouthDepth=.872
            g.earType="round"
        if id=="drifter":
            g.eyes=.878
            g.snout=1.03
            g.fangLength=1.596
            g.decorations=g.decorations.filter(func(p):return p.type!="fang")
            g.ear=1.193
        if id not in ["puffle","drifter"]:g.whiskers=0.
        if id in ["nautil","glint","leviathan","mippit","cinder","vesper","zephyr"]:g.earType="none"
        stance(g,id)
    book.structuralGroups.Head=["head","reachHead","liftHead","skullWidth","dome","snout","muzzleWidth","nasalArc","profile","jaw","cheek","brow"]
    book.structuralGroups.Face=["eyes","gaze","browSpace","eyeCant","ear","earTilt","organScale","whiskers"]
    book.structuralGroups.Crest.push_front("crownSize")
    book.structuralGroups.Jaws=["lipSize","mouthDepth","jaw","jawOpen","fangLength","ceres"]
    book.structuralGroups.Head.erase("jaw")
    book.blueprints=["Frame","Spine","Limbs","Paws","Tail","Head","Face","Jaws","Crest"]


# Custom proportions and locomotion. Order is hind, fore, then middle pair.
static func stance(g:Dictionary,id:String):
    var joints=[]
    match id:
        "puffle":
            g.gait="spring"
            g.haunch=1.239
            g.shoulder=.913
            g.form.tailSize=.444
            g.tailCurl=.305
            g.thigh=1.184
            joints=[{"bend":.272,"heel":-.201,"lift":-.082,"ankle":.106,"muscle":1.129,"paw":1.239,"reach":.107},{"seat":-.184,"bend":.136,"reach":-.113,"muscle":.83,"paw":.83,"base":-.05}]
        "mippit":
            g.gait="wade"
            joints=[{"ankle":.067,"bend":-.17,"heel":-.067,"paw":.888,"turn":.19},{"palm":-.13,"rootSpan":.922,"bend":-.124,"heel":.116,"reach":-.249,"paw":.532,"bow":.152,"turn":-.416}]
        "brist":
            g.gait="lumber"
            joints=[{"rootSpan":1.14,"base":.123,"paw":1.221,"bend":-.096},{"rootSpan":1.177,"base":.08,"muscle":1.144,"seat":.127,"bow":.116,"heel":.107,"reach":-.05}]
        "nautil":
            g.gait="slink"
            g.form.height=.57
            g.stance=1.157
            joints=[{"lift":.147,"bow":.471,"heelSpan":.166,"turn":.625,"reach":-.321,"paw":1.24,"base":.178},{"bow":.398,"bend":-.081,"heelSpan":.101,"reach":.244,"base":.25,"turn":.521,"paw":1.326}]
        "glint":
            g.gait="wade"
            g.form.height=1.561
            g.form.length=1.038
            g.neck=1.594
            g.limb=.659
            g.shoulder=.922
            joints=[{"heel":-.142,"ankle":.179,"bend":.106,"tendon":.754,"reach":.088,"paw":1.306},{"heel":-.151,"ankle":.138,"bend":.262,"tendon":.769,"reach":-.022,"paw":1.284}]
        "pipkin":
            g.gait="spring"
            g.haunch=1.097
            joints=[{"base":.179,"bow":.265,"reach":-.222,"ankle":.118},{"reach":.031,"lift":.089,"bend":.07,"turn":-.096,"bow":.161}]
        "vesper":
            g.gait="slink"
            g.form.height=.743
            g.mass=1.123
            g.limb=.893
            g.form.feet="six"
            g.haunch=1.26
            g.shoulder=.928
            g.form.tailSize=.789
            g.pawSize=.716
            joints=[{"bow":.77,"lift":.21,"bend":-.415,"heelSpan":.242,"ankle":.078,"base":.395,"reach":-.459},{"bow":.619,"lift":.168,"bend":.445,"heelSpan":.102,"base":.342,"reach":.381,"turn":-.227},{"bow":.846,"lift":.215,"heelSpan":.227,"base":.611,"reach":-.037}]
        "cinder":
            g.haunch=1.221
            g.neck=.971
            g.tailBase=1.186
            joints=[{"heel":-.139,"paw":1.123,"ankle":.063,"turn":.087},{"palm":-.111,"reach":-.201,"paw":.724,"turn":-.451,"bend":-.204,"heelSpan":.09,"bow":.118}]
        "grazer":
            g.gait="pace"
            joints=[{"lift":-.073,"ankle":.115,"paw":.918},{"bend":.165,"lift":-.081,"turn":.067,"heel":.143,"base":-.061,"paw":.836}]
        "zephyr":
            g.gait="wade"
            joints=[{"ankle":.126,"heel":-.122,"bend":.064,"paw":1.097},{"mode":"off"}]
        "warden":
            g.gait="lumber"
            joints=[{"base":.149,"lift":.061,"bend":.216,"ankle":.07,"bow":.186},{"base":.18,"bow":.24,"lift":.028,"reach":.203,"muscle":1.204,"paw":1.271}]
        "solstice":
            g.gait="pace"
            joints=[{"bow":.109,"bend":.331,"reach":-.041,"ankle":.121},{"muscle":1.281,"bow":.28,"lift":.097,"bend":-.325,"heel":-.314,"paw":1.437,"reach":.318},{"muscle":.806,"paw":.744,"base":.049}]
        "sentinel":
            g.gait="lumber"
            g.mass=1.115
            g.hock=.713
            g.limb=1.459
            joints=[{"base":.118,"bend":-.296,"heel":.151,"paw":1.238,"lift":-.106},{"bend":.093,"paw":1.346,"heel":.138,"base":.118,"turn":.086,"reach":.014}]
        "leviathan":
            g.gait="lumber"
            g.mass=1.204
            g.limb=1.024
            g.pawSize=1.103
            joints=[{"bow":.34,"bend":-.215,"reach":-.334,"base":.283,"turn":.426},{"bow":.497,"reach":.185,"base":.317,"turn":.527,"lift":.094},{"bow":.358,"base":.256,"turn":.386}]
        "drifter":
            g.gait="slink"
            g.form.feet="claws"
            g.haunch=1.187
            g.shoulder=1.147
            g.limb=1.028
            g.form.height=.941
            joints=[{"lift":-.12,"heel":-.131,"bend":.169,"turn":-.083,"paw":1.119},{"seat":.117,"bend":-.181,"lift":-.121,"reach":.118,"paw":1.108}]
        "redwind":
            joints=[{"turn":-.086,"paw":1.291,"ankle":.173,"heel":-.232,"bend":.083},{"palm":.216,"turn":-.281,"bow":.081,"reach":-.353,"bend":-.107,"heel":.114,"paw":1.321}]
    g.joints=preload("res://simulation/appendages.gd").clean(joints)

