extends RefCounted
# Keys follow anatomical position even as the number of legs changes. A
# walker's mirrored joints share measurements, never screen coordinates.
const GAITS={"adapt":"Natural","slink":"Prowl","pace":"Amble","spring":"Bound","wade":"Wade","lumber":"Trudge"}
const BANDS=["Hind","Fore","Middle"]
# Shape is a drawing choice for this limb pair. The equipped feet slot
# still determines DNA, movement bonuses and the number of limbs.
const SOLES={"auto":"Auto","paw":"Paw","rake":"Rake","spring":"Spring","web":"Web","hoof":"Hoof","bird":"Bird","grip":"Grip","gecko":"Gecko"}
const DIGITS={"paw":[3,4,5],"rake":[3,4,5],"spring":[2,3,4],"web":[3,4,5],"hoof":[1,2,3],"bird":[2,3,4],"grip":[3,4,5],"gecko":[3,4,5]}
const NATURAL={"paw":4,"rake":3,"spring":3,"web":3,"hoof":2,"bird":4,"grip":4,"gecko":5}
const NAILS={"natural":"Natural","short":"Short","hook":"Hooked","bare":"Bare"}
const ARTICULATIONS=["Socket","Knee","Hock","Foot"]
const ARM_JOINTS=["Socket","Elbow","Wrist","Hand"]
const KEYS=[
    ["mount","seat","rootSpan","muscle"],
    ["bend","lift","bow","jointScale"],
    ["heel","ankle","heelSpan","tendon"],
    ["reach","palm","base","paw","turn"]
]
const RANGES={
    "mount":["Along spine",-.642,.642],
    "seat":["Socket height",-.37,.37],
    "rootSpan":["Socket width",.391,1.241],
    "muscle":["Muscle",.51,1.716],
    "lift":["Joint height",-.238,.217],
    "bend":["Joint bend",-.47,.534],
    "bow":["Joint width",-.186,.859],
    "jointScale":["Knee size",.536,1.847],
    "ankle":["Hock height",-.193,.191],
    "heel":["Hock bend",-.339,.416],
    "heelSpan":["Hock width",-.267,.662],
    "tendon":["Calf size",.494,1.737],
    "reach":["Foot reach",-.531,.618],
    "palm":["Arm length",-.246,.294],
    "base":["Foot width",-.211,.823],
    "paw":["Paw size",.443,1.724],
    "curl":["Finger curl",-.234,1.089],
    "turn":["Foot angle",-.704,.831]
}
const DEFAULT={"mode":"auto","sole":"auto","digits":0,"nails":"natural","curl":.0,
    "mount":.0,"seat":.0,"rootSpan":1.,"muscle":1.,
    "lift":.0,"bend":.0,"bow":.0,"jointScale":1.,
    "ankle":.0,"heel":.0,"heelSpan":.0,"tendon":1.,
    "reach":.0,"palm":.0,"base":.0,"paw":1.,"turn":.0}
const NAMES={"auto":"Default","walk":"Legs","hand":"Arms","off":"None"}

static func clean(input)->Array:
    var result=[]
    for i in 3:
        var item=DEFAULT.duplicate()
        if input is Array and input.size()>i and input[i] is Dictionary:
            var source=input[i]
            if source.get("mode") in NAMES:item.mode=source.mode
            if source.get("sole") in SOLES:item.sole=source.sole
            if source.get("nails") in NAILS:item.nails=source.nails
            var count=source.get("digits")
            if (count is float or count is int) and is_finite(count) and count>=1 and count<=5 and count==floor(count):
                if item.sole=="auto" or int(count) in DIGITS[item.sole]:item.digits=int(count)
            for k in RANGES:
                var val=source.get(k)
                if (val is float or val is int) and is_finite(val):
                    item[k]=clampf(val,RANGES[k][1],RANGES[k][2])
        result.append(item)
    return result

# Fitted limbs use the same measurements as inherited ones. Their
# attachment already describes the socket and its mirror, so those
# fields and the pair mode do not belong in the saved part.
const FIT_KEYS=["bend","lift","bow","jointScale","heel","ankle","heelSpan","tendon",
    "reach","palm","base","paw","turn","curl","sole","digits","nails"]

static func fitted(source=null)->Dictionary:
    var data=clean([source])[0] if source is Dictionary else DEFAULT
    var result={}
    for key in FIT_KEYS:result[key]=data[key]
    if result.sole=="auto":result.digits=0
    return result

static func index(k:int,six:bool)->int:
    return (3-k) if six and k>0 else k

static func limb(g:Dictionary,pair:int)->Dictionary:
    if not g.has("joints"):return DEFAULT
    return g.joints[index(pair,g.form.feet=="six")]

static func kind(g:Dictionary,pair:int)->String:
    var source=limb(g,pair)
    if source.mode!="auto":return source.mode
    return "hand" if g.posture=="raptor" and index(pair,g.form.feet=="six")==1 else "walk"

static func sole(g:Dictionary,pair:int)->String:
    var shape=limb(g,pair).get("sole","auto")
    if shape in DIGITS:return shape
    if kind(g,pair)=="hand":return "grip"
    match g.form.feet:
        "webbed":return "web"
        "claws":return "rake"
        "springs":return "spring"
    return "bird" if g.posture=="raptor" else "paw"

static func toes(g:Dictionary,pair:int)->int:
    var shape=sole(g,pair)
    var count=limb(g,pair).get("digits",0)
    return count if count in DIGITS[shape] else NATURAL[shape]

static func known_foot(key:String)->bool:
    for old in ["paws","claws","springs","webbed"]:
        if key=="paw_"+old or key=="claw_"+old:return true
    for shape in DIGITS:
        for count in DIGITS[shape]:
            var suffix=shape+str(count)
            if key=="sole_"+suffix or key=="ungual_"+suffix:return true
    return false

static func groupless(g:Dictionary)->bool:
    for pair in (3 if g.form.feet=="six" else 2):
        if kind(g,pair)=="walk":return false
    for d in g.decorations:
        if d.type=="strider" and d.get("plant",true):return false
    return true

static func socket(g:Dictionary,pair:int)->float:
    var biped=g.posture=="raptor"
    var pairs=3 if g.form.feet=="six" else 2
    return (.571 if biped else .514)+(float(pair)/(pairs-1)-.5)*(.412 if biped else .538)*g.stance

static func repair(g:Dictionary):
    for d in g.decorations:
        if not d.zone.begins_with("leg") and not d.zone.begins_with("foot"):continue
        var id=int(d.zone[-1])
        var pair=id>>1
        if pair>=2 and g.form.feet!="six":pair=1
        if kind(g,pair)=="off":
            if d.get("site",{}).get("surface") in ["pads","digits"]:d.erase("site")
            d.zone="body"
            d.u=clampf(socket(g,pair)+limb(g,pair).mount,.03,.97)
            d.angle=(1 if id%2 else -1)*1.76

