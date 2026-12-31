extends RefCounted

# Each species pays once for a part type. Paired placements, extra copies and
# subsequent generations all use the same purchase. Only one bonus per type.
const CATEGORIES=["All","Sense","Jaws","Limbs","Armor","Display"]
const Joints=preload("res://simulation/appendages.gd")
const Faces=preload("res://simulation/faces.gd")
const STANDARD={
    "strider":["Walker leg","Limbs",14,3,{"agility":1},"Plant another foot anywhere. Extra legs reduce sprint fatigue by 25%."],
    "pincer":["Grasping arm","Limbs",12,2,{"power":3},"An articulated arm and hooked digits. Reach 0.35 m farther with Bite."],
    "maw":["Rending jaws","Jaws",13,3,{"power":4},"A second mouth opens when you call or bite. Feed on meat for 3 extra DNA."],
    "eyes":["Eye","Sense",4,1,{"voice":1},"Watch a second direction. Sense reaches 7 m farther."],
    "earfin":["Lynx ear","Sense",5,1,{"voice":1},"Hear calls 27% farther away and pick them up faster while prowling."],
    "horns":["Horn","Armor",6,1,{"power":2},"A hard, forward point for close combat."],
    "fang":["Saber","Jaws",9,2,{"power":3},"A deep-rooted canine edged with enamel."],
    "membrane":["Glider","Limbs",18,3,{"agility":1},"Hold Jump on the way down to spread this membrane and slow your fall."],
    "ram":["Ram curl","Armor",10,2,{"guard":6},"A heavy curled horn that protects the skull or shoulders."],
    "branch":["Branch antler","Display",8,1,{"voice":1},"A forked antler for territorial displays."],
    "lure":["Angler lure","Sense",8,2,{"life":5},"Spot fossils, guide shoals and draw jewel moths at night."],
    "talon":["Talon","Limbs",6,2,{"power":2},"A hooked claw for grasping prey."],
    "armor":["Armor","Armor",9,3,{"guard":6},"Thick overlapping scutes disperse the force of a bite."],
    "spikes":["Spines","Armor",7,2,{"guard":3,"power":1},"A serrated defense against hunters."],
    "gills":["Gill folds","Sense",7,2,{"life":6},"Swim 18% faster on the surface and hold your breath 29 seconds longer."],
    "proboscis":["Proboscis","Jaws",9,2,{"life":7},"Extract 9 extra food from fruit and berries."],
    "barbs":["Hook spines","Armor",8,2,{"power":2,"guard":2},"Keratin hooks deter attackers."],
    "web":["Web foot","Limbs",8,1,{"life":3},"Broad webbed toes increase swimming speed by 28%."],
    "beaklet":["Shear beak","Jaws",11,2,{"power":2,"life":4},"Crack seed pods. Sunfruit gives 1 extra DNA."],
    "bladder":["Venom sac","Jaws",16,3,{"power":2},"Your bite poisons prey for two seconds."],
    "stalk":["Stalk eye","Sense",10,3,{"voice":1},"Survey the grass. Sense recovers 20% faster."],
    "scales":["Scale fan","Armor",5,1,{"guard":3},"Rows of small, flexible scales."],
    "plates":["Scutes","Armor",6,2,{"guard":4},"Broad plates of hardened skin."],
    "fins":["Barbs","Armor",5,1,{"power":1,"guard":1},"A row of flared defensive barbs."],
    "tendril":["Tendril","Sense",8,2,{"voice":1},"Taste the air. Extend your voice by 0.5 m."],
    "feelers":["Antenna","Sense",4,1,{"voice":1},"Detect the vibration of other calls."],
    "flippers":["Flipper","Limbs",7,2,{"life":4},"Paddle 14% faster in water."],
    "sails":["Sail","Display",6,2,{"life":5},"A long, vascular fin for regulating heat."],
    "feather":["Flight feather","Display",4,1,{"voice":1},"Barbed vanes shimmer in a courtship display."],
    "plumes":["Plumes","Display",5,2,{"voice":1},"Vivid plumes draw the attention of a potential ally."],
    "bristles":["Bristles","Display",3,1,{},"Dense guard hairs, swept back from the hide."],
    "tufts":["Tuft","Display",0,1,{},"Soft tufts for the cheeks, tail or ear tips."],
    "flowers":["Rosette","Display",0,1,{},"A fleshy frill of petals."],
    "gems":["Crystals","Display",5,2,{"guard":2},"Clusters of hard mineral deposits."]
}
const BASE=["tufts","flowers"]
const LIVE=["strider","pincer","maw","beaklet","membrane","tendril","proboscis","stalk","eyes","earfin"]
static var OPTIONS:Dictionary=STANDARD.duplicate()
const MOVING_LIMBS=["strider","pincer"]
const LEG_NAMES=["Left hind","Right hind","Left fore","Right fore","Left middle","Right middle"]
const STANDARD_ZONES={"body":"Trunk","head":"Head","neck":"Neck","tail":"Tail"}
const TYPE_KEY="part_"
const PAW="foot"
const LEG="leg"
const STARTER_DNA=30

# Body plans open up with the journey. Simple organs first, then armor and
# weapons, and the great display and hunting traits last. A part a lineage
# already owns stays its own.
const COST=[1.,1.4,1.8,2.3,2.8]
const GROWTH={"cap":2,"fangs":2,"horn":3,"club":3,"springs":3,"plume":2,"petals":3,"fins":3,"plates":4,
    "antlers":4,"six":4,"sting":4,"tusks":5,"wings":4}

# Animals you befriend or bring down teach you the parts they wear. A part
# you have learned costs half as much DNA.
static func lessons(p:Dictionary)->Array:
    var out=[]
    for kind in p.friendships+p.rivals:
        for id in worn_by(kind):
            if id not in out:out.append(id)
    return out

# Read the species as it hatched, not a version redesigned in the builder.
static func worn_by(kind:String)->Array:
    if not Wild.book.bestiary.has(kind):return []
    return loadout(Wild.book.bestiary[kind].look,Wild.book.slots).filter(func(id):return Wild.book.parts.has(id) and int(Wild.book.parts[id].price)>0)

static func price(id:String,taught:Array)->int:
    var full=int(Wild.book.parts[id].price)
    return ceili(full*.5) if id in taught else full

static func shop_name(kind:String)->String:
    return kind if kind in Faces.DIETS else TYPE_KEY+kind

static func register(b:Dictionary):
    b.partNames.crown.append("bare")
    b.parts["bare"]={"title":"Smooth crown","slot":"crown","price":0,"level":1,"mods":{},"info":"No inherited crest. Build your own from horns, fins and feathers."}
    b.defaultParts.append("bare")
    for k in GROWTH:b.parts[k].level=GROWTH[k]
    for k in Faces.DIETS:
        var d=Faces.DIETS[k]
        OPTIONS[k]=[d[0],"Jaws",d[1],d[2],d[3],d[4]]
        if not k in b.features:b.features.append(k)
        b.ornamentNames[k]=d[0]
    for k in STANDARD:
        var a=STANDARD[k]
        b.parts[shop_name(k)]={"title":a[0],"slot":"part","price":a[2],"level":a[3],"mods":a[4],"info":a[5]}
        if not k in b.features:b.features.append(k)
        b.ornamentNames[k]=a[0]
    for k in BASE:b.defaultParts.append(shop_name(k))
    # Later parts are worth saving for. OPTIONS feeds the builder's tiles.
    for id in b.parts:
        var part=b.parts[id]
        part.price=roundi(part.price*COST[int(part.level)-1])
        var kind=id.trim_prefix(TYPE_KEY)
        if OPTIONS.has(kind) and shop_name(kind)==id:
            var row=OPTIONS[kind].duplicate()
            row[2]=part.price
            OPTIONS[kind]=row

static func types(g:Dictionary)->Array:
    var list=[]
    for part in g.decorations:
        if not part.type in list:list.append(part.type)
    return list

static func loadout(g:Dictionary,slots:Array)->Array:
    var result=[]
    for key in slots:result.append(g.form[key])
    for kind in types(g):
        if OPTIONS.has(kind) and not shop_name(kind) in result:result.append(shop_name(kind))
    return result

static func anatomy_zones(g:Dictionary)->Dictionary:
    var choices=STANDARD_ZONES.duplicate()
    var six=g.form.feet=="six"
    for i in (6 if six else 4):
        var mode=Joints.kind(g,i>>1)
        if mode=="off":continue
        var side="L" if i%2==0 else "R"
        var rear=i<2
        var fore=not rear and (not six or i>=4)
        var prefix="Hind" if rear else "Fore" if fore else "Middle"
        choices["leg"+str(i)]=prefix+" "+side
        choices["foot"+str(i)]=(prefix+" hand " if mode=="hand" else prefix+" paw ")+side
    return choices

static func paired_zone(zone:String,other:bool)->String:
    if not other:return zone
    if zone.begins_with("leg"):return "leg"+str(int(zone[-1])^1)
    if zone.begins_with("foot"):return "foot"+str(int(zone[-1])^1)
    return zone

static func limbs(g:Dictionary)->int:
    var count=0
    for part in g.decorations:
        if part.type in LIVE:count+=1
    return count

static func sockets(count:int)->PackedStringArray:
    var out=PackedStringArray()
    for i in count*2:
        for k in ["Root","Knee","Ankle","Digit"]:
            out.append("Attachment "+str(i)+" "+k)
    return out

