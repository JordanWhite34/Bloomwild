extends RefCounted
# Ornamentation is independent of the mechanical back and crown slots.
# A free scute pattern never grants armor, speed or another paid trait.
# The settings work on the current animal, its relatives and old saves.
const SCALES={"bare":"Bare","shingle":"Scutes","mantle":"Mantle","plumes":"Plumes"}
const CROWNS={"feelers":"Feelers","fans":"Frills"}
const CONTROLS={
    "scuteBreadth":["Plate width",.711,1.259,1.],
    "scuteLength":["Overlap",.769,1.196,1.],
    "scuteDepth":["Keel height",.441,1.769,1.],
    "scuteTurn":["Flare",-.306,.357,.0],
    "scuteEdge":["Worn edge",.0,1.,.681],
    "sensorSpread":["Feelers apart",.356,1.866,1.],
    "sensorLength":["Stalk length",.611,1.667,1.],
    "sensorCurl":["Tip curve",-.94,1.14,.0],
    "sensorFan":["Brush length",.061,1.643,1.],
    "sensorGirth":["Stalk width",.556,1.583,1.]}
const BACK=["scuteBreadth","scuteLength","scuteDepth","scuteTurn","scuteEdge"]
const FACE=["sensorSpread","sensorLength","sensorCurl","sensorFan","sensorGirth"]

static func register(book):
    for key in CONTROLS:book.limits[key]=CONTROLS[key].slice(0,3)
    for g in [book.base]+book.plans.map(func(q):return q.model)+book.bestiary.values().map(func(q):return q.look):
        for key in CONTROLS:g[key]=CONTROLS[key][3]

static func surface(g:Dictionary)->String:
    if g.coatType=="hide" and g.form.crown=="frills":return "mantle"
    if g.coatType in ["hide","scales"]:return "shingle"
    if g.coatType=="fur":return "bare"
    return "plumes"

static func recover(g:Dictionary,value:Dictionary):
    var mode=value.get("dorsum")
    var crown=value.get("sensors")
    g.dorsum=mode if mode is String and mode in SCALES else surface(g)
    g.sensors=crown if crown is String and crown in CROWNS else ("feelers" if g.coatType in ["hide","scales"] else "fans")

static func available(g:Dictionary)->bool:
    if g.form.back=="plates":return true
    return g.form.back=="smooth" and g.get("dorsum",surface(g)) in ["shingle","mantle"] and g.quills>.048 and g.maneDensity>.034

