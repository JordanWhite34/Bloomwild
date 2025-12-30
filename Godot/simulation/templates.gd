extends RefCounted
# Original starting forms and lineages observed while travelling.
# The rig can be borrowed independently of purchasable traits.
const Design=preload("res://simulation/designs.gd")
const Stock=preload("res://simulation/stock.gd")
const Store=Design.Parts
const Spine=Design.Spine
const FORMS={
    "littoral":["Tide viper","Limbless   ·   Rudder"],
    "dust":["Loam digger","Low stance   ·   Tailless"],
    "piper":["Lake piper","Biped   ·   Wading gait"],
    "bur":["Briarback","Broad shoulders   ·   Curl"],
    "flint":["Flint runner","Long stride   ·   Brush"],
    "veil":["Veil stalker","Four eyes   ·   Grasping arms"],
    "horn":["Reef mantis","Six legs   ·   Raised tail"],
    "jet":["Cloud fisher","Gliding wings   ·   Whip"]
}
const SIGNATURES=["stalker","runner","brute","raptor"]

static func sculpt(id:String)->Dictionary:
    if id in Wild.book.bestiary or id==Stock.Epic.ID:
        var specimen=Design.clean(Stock.entry(id).look)
        specimen.foundation=id
        return specimen
    if id in SIGNATURES:return Design.clean(Wild.book.plans[SIGNATURES.find(id)].model)
    if not id in FORMS and id!="deepbell":return {}
    var g=Wild.book.base.duplicate(true)
    g.erase("relief")
    var shape=[]
    var slots={}
    var color=[]
    var joints=[]
    var additions=[]
    match id:
        "deepbell":
            slots={"length":1.529,"height":.641,"bulk":1.164,"head":1.146,"motif":"marble","tailSize":1.277,"mouth":"sieve","crown":"bare"}
            g.merge({"neck":.638,"cranium":"flat","coatType":"slick","earType":"none","vision":"paired","nose":"valve","tailArc":.137,
                "tailBase":1.486,"fanSize":.017,"tailCurl":-.062,"tailSway":1.365,"haunch":.734,"caudal":"rudder","quills":.0,"jaw":1.181,
                "snout":.901,"gait":"slink","profile":.214,"nasalArc":.095,"iris":"#e0a753","browSpace":.077,"muzzleWidth":1.429,
                "eyes":.681,"mouthDepth":1.125,"throat":1.461,"patternScale":.727,"mass":1.113,"shoulder":1.183,"whiskers":.0},true)
            color=["#293943","#d2c5a6","#8a7762"]
            shape=[[.137,.908,.791],[.028,1.152,.903],[.019,1.236,1.062],[.02,1.192,1.134],[.025,1.129,1.19],[.056,1.046,1.119],[.113,1.061,.881]]
            joints=[{"mode":"off"},{"mode":"off"},{"mode":"off"}]
            additions=[["flippers","body",.652,1.852,1.563,-.363],["flippers","body",.197,1.712,.926,-.475],
                ["gills","neck",.425,1.611,1.24,-.359],["sails","body",.286,.0,1.37,-.296],
                ["lure","head",.371,.823,.578,-.531],["sails","tail",.259,.0,.691,-.472]]
        "littoral":
            slots={"length":1.421,"height":.722,"bulk":.826,"head":.974,"motif":"marble","tailSize":1.143,"crown":"bare"}
            g.merge({"neck":.687,"cranium":"flat","coatType":"slick","earType":"none","vision":"four","nose":"valve","tailArc":-.187,
                "tailBase":1.386,"fanSize":.0,"tailCurl":.251,"tailSway":1.32,"haunch":.76,"caudal":"rudder","quills":.0,"jaw":1.173,"snout":.974,
                "gait":"slink","profile":.136,"nasalArc":.062,"iris":"#aee3de","browSpace":.068,"muzzleWidth":1.221},true)
            color=["#1a5958","#d5bf8b","#419ba5"]
            shape=[[.016,1.26,.971],[0,1.149,.79],[-.034,.999,.734],[-.051,.968,.764],[-.041,.927,.796],[.03,.871,.884],[.216,.866,.979]]
            joints=[{"mode":"off"},{"mode":"off"},{"mode":"off"}]
        "dust":
            slots={"length":.854,"height":.649,"head":1.174,"bulk":1.192,"motif":"saddle","crown":"bare"}
            g.merge({"posture":"brute","cranium":"shield","earType":"round","ear":.672,"nose":"leaf","coatType":"fur","gait":"lumber",
                "caudal":"none","furLength":.773,"whiskers":.921,"neck":.64,"quills":.05,"haunch":1.199,"mass":1.048,"iris":"#d89442",
                "limb":1.169,"pawSize":1.126,"eyes":.766,"clawSize":1.27},true)
            color=["#553426","#d3b589","#a76035"]
            joints=[{"bend":.23,"bow":.11,"reach":-.128,"mount":-.041},{"bend":-.163,"reach":.209,"paw":1.073,"turn":-.208}]
            shape=[[.006,1.247,1.075],[.106,1.12,1.041],[.149,.977,1.072],[.051,1.097,1.06],[-.091,.901,.807]]
        "piper":
            slots={"length":.867,"height":1.535,"head":.763,"bulk":.699,"motif":"blaze","mouth":"beak","tailSize":.771,"crown":"bare"}
            g.merge({"posture":"raptor","cranium":"hornbill","nose":"high","earType":"none","neck":1.672,"throat":.696,"gait":"wade","coatType":"plumage",
                "limb":.707,"quills":.567,"tailCurl":.011,"snout":1.071,"mouthDepth":1.246,"pawSize":1.112,"legAngle":1.3,
                "browSpace":.002,"profile":-.089,"pupil":"round","iris":"#d55716","fanSize":1.102,"whiskers":0.},true)
            color=["#264455","#e7dec2","#cc762a"]
            shape=[[.082,.981,.864],[.017,1.181,1.121],[-.052,1.031,1.141],[.014,.809,.899],[.377,.653,.632]]
            joints=[{"mount":.038,"paw":1.142,"base":.055,"bend":.233,"heel":-.138,"ankle":.087,
                "muscle":1.144,"tendon":1.038,"jointScale":.989,"sole":"bird","digits":3,"nails":"short","bow":.042,"reach":-.181,"heelSpan":-.067},{"mode":"off"}]
        "bur":
            slots={"length":.925,"height":.927,"bulk":1.234,"head":1.137,"crown":"bare","motif":"rosettes","tailSize":.803}
            g.merge({"posture":"brute","neck":.819,"cranium":"drake","nose":"ridge","mouthDepth":.846,"earType":"swept","ear":1.164,
                "quills":1.478,"maneDensity":1.32,"backSize":1.121,"caudal":"curl","tailCurl":.367,"tailBase":1.322,"gait":"lumber","limb":1.245,
                "tailArc":.021,"iris":"#ed7c1b","fanSize":.246,"coatType":"scales","browSpace":.017,"snout":.783,"cheek":1.191},true)
            color=["#3b3b35","#b69762","#b7512a"]
            joints=[{"seat":.072,"heel":-.12,"base":.103},{"muscle":1.108,"paw":1.13,"rootSpan":1.13,"reach":.141}]
            shape=[[-.12,1.06,.871],[-.041,1.111,1.01],[.096,1.051,1.133],[.241,1.128,1.21],[.113,1.017,.969]]
        "flint":
            slots={"length":1.064,"height":1.197,"bulk":.85,"head":.971,"motif":"freckles","tailSize":.843,"crown":"bare"}
            g.merge({"posture":"runner","cranium":"feline","nose":"snub","earType":"point","ear":1.297,"earTilt":-.121,"gait":"spring",
                "caudal":"brush","tailCurl":.124,"tailBase":.812,"quills":.102,"furLength":.937,"iris":"#765135","fanSize":.0,
                "coatType":"fur","whiskers":1.021,"limb":.859,"haunch":1.206,"browSpace":.011,"eyes":1.096,"pupil":"round"},true)
            color=["#965628","#e7d5af","#35251d"]
            joints=[{"bow":.013,"bend":.333,"heel":-.15,"ankle":.156,"muscle":1.166,"reach":.122},{"seat":-.121,"muscle":.793,"paw":.882,"mount":.044}]
        "veil":
            slots={"length":1.23,"height":.946,"bulk":.834,"head":.923,"crown":"bare","motif":"marble","tailSize":1.109,"mouth":"shears"}
            g.merge({"posture":"raptor","cranium":"insect","earType":"none","nose":"none","vision":"four","coatType":"hide","gait":"slink",
                "neck":1.172,"caudal":"whip","tailCurl":.773,"tailArc":-.177,"fanSize":.0,"quills":.463,"limb":.932,"browSpace":.11,"eyeCant":.261,"iris":"#a1ebe4"},true)
            color=["#48304e","#be9696","#cb6848"]
            joints=[{"mount":.079,"reach":.102,"bow":.21,"heel":-.147,"paw":1.102},{"mode":"hand","bend":-.287,"reach":.116,"bow":.257,"base":.299,"paw":1.241}]
            additions=[["feelers","head",.196,.364,.637,-.079],["tendril","neck",.72,2.031,.443,.747]]
        "horn":
            slots={"length":1.157,"height":.667,"bulk":.786,"head":.917,"crown":"bare","motif":"saddle","tailSize":.993,"feet":"six","mouth":"shears","tail":"sting"}
            g.merge({"cranium":"insect","nose":"none","earType":"none","vision":"six","coatType":"scales","gait":"slink","caudal":"curl","neck":.665,
                "limb":.711,"tailCurl":.648,"fanSize":.891,"tailBase":.844,"quills":.132,"jaw":1.118,"mouthDepth":1.134,"pawSize":.686,"iris":"#e3cb87","pupil":"horizontal"},true)
            color=["#772b18","#ae7652","#bc7636"]
            joints=[{"lift":.21,"bend":-.371,"bow":.71,"heelSpan":.242,"base":.49,"reach":-.422},{"lift":.16,"bend":.397,"bow":.65,"base":.413,"reach":.405},{"lift":.203,"heelSpan":.176,"bow":.833,"base":.559}]
            additions=[["armor","body",.39,.631,.714,-.32],["barbs","body",.717,1.261,.689,-.32],["feelers","head",.24,.872,.74,.32]]
        "jet":
            slots={"length":1.105,"height":1.246,"bulk":.796,"head":.852,"motif":"bands","crown":"bare","mouth":"pick","feet":"webbed","back":"wings","tail":"plume"}
            g.merge({"posture":"raptor","cranium":"lance","nose":"tubes","earType":"none","neck":1.223,"throat":.773,"snout":.987,"gait":"wade",
                "coatType":"plumage","caudal":"whip","tailCurl":-.14,"tailSway":.664,"limb":.85,"quills":.524,"iris":"#f8c03c","pupil":"round"},true)
            color=["#25515f","#e5d5af","#547e97"]
            joints=[{"bow":.121,"ankle":.119,"paw":1.145,"mount":.062},{"mode":"off"}]
            additions=[["plumes","head",.121,.614,.791,-.622]]
    g.foundation=id
    g.form.merge(slots,true)
    Wild.style(g,color)
    preload("res://simulation/morphology.gd").cousin(id,g)
    Design.Integument.recover(g,{})
    g.joints=Store.Joints.clean(joints)
    if not shape.is_empty():
        g.spine=[]
        for i in shape.size():
            g.spine.append(Spine.make(i/float(shape.size()-1),Vector3(shape[i][0],shape[i][1],shape[i][2])))
    for a in additions:
        var part=Design.ornament(a[0],true,g.decorations.size())
        part.merge({"zone":a[1],"u":a[2],"angle":a[3],"size":a[4],"tilt":a[5]},true)
        if id=="deepbell":
            if a[0]=="flippers":
                part.merge({"width":1.312,"stretch":1.273,"phase":1.897 if a[2]<.3 else .0,"tone":"coat","twist":-.911,"bend":1.247},true)
            elif a[0]=="sails":part.merge({"mirrored":false,"width":1.438,"tone":"coat","stretch":.931},true)
            elif a[0]=="lure":part.merge({"tint":"#f8b971","stretch":1.17},true)
        g.decorations.append(part)
    return Design.clean(g)

static func shape_only(id:String,existing:Dictionary,source:Dictionary={})->Dictionary:
    var donor=source if source else sculpt(id)
    if donor.is_empty():return {}
    # Preserve hand-placed parts, paint, colours and purchased anatomy.
    # Fit only the bones, proportions and posture of the source animal.
    var keep=existing.duplicate(true)
    for k in donor:
        if k not in ["markings","iris","coatType","dorsum","sensors","form","marks","relief","decorations","patternScale","furLength"]:
            keep[k]=donor[k]
    for k in ["height","bulk","head","length","tailSize"]:keep.form[k]=donor.form[k]
    if keep.caudal=="none" and keep.form.tail!="leaf":keep.caudal="taper"
    Store.Joints.repair(keep)
    return Design.clean(keep)

static func cost(model:Dictionary,w)->Array:
    var price=0
    var level=0
    var needed=[]
    for key in Store.loadout(model,Wild.book.slots):
        if key in w.owned:continue
        var spec=Wild.book.parts[key]
        price+=int(spec.price)
        level=maxi(level,int(spec.level))
        needed.append(key)
    return [price,level,needed]

static func plate(id:String)->String:
    if id in SIGNATURES:return "plan"+str(SIGNATURES.find(id))
    return ("type-" if id in FORMS else "fauna-")+id

static func profiles()->Array:
    return SIGNATURES.duplicate()+FORMS.keys()

static func name_of(id:String)->String:
    if id=="deepbell":return "Deepbell"
    if id in SIGNATURES:return Wild.book.plans[SIGNATURES.find(id)].name
    if id in FORMS:return FORMS[id][0]
    return Stock.entry(id).name

static func caption(id:String)->String:
    if id=="deepbell":return "Open sea   ·   Filter feeder"
    if id in SIGNATURES:return Wild.book.plans[SIGNATURES.find(id)].description
    if id in FORMS:return FORMS[id][1]
    return Wild.book.regions[Stock.entry(id).habitat].name

