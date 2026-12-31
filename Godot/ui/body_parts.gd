extends RefCounted
# The body an animal is born with, offered in the shop beside the parts you
# add. Dropping a mouth on the face swaps the mouth. Eyes, ears, noses, crests,
# backs, feet and tails work the same way, and all but the mouth come off.
const Kit=preload("res://ui/kit.gd")
const Tile=preload("res://ui/component_tile.gd")
const Store=preload("res://simulation/parts.gd")
const PAD=24
# name, icon, shop category, size control, controls shown when selected
const ORGANS={
    "mouth":["Mouth","jaws","Jaws","muzzleWidth",["snout","muzzleWidth","jaw","mouthDepth","lipSize","jawOpen","fangLength"]],
    "eyes":["Eyes","eye","Sense","eyes",["eyes","gaze","browSpace","eyeCant"]],
    "ears":["Ears","sense","Sense","ear",["ear","earTilt"]],
    "nose":["Nose","wind","Sense","nostrilFlare",["nostrilFlare"]],
    "crown":["Crest","crown","Display","crownSize",["crownSize"]],
    "back":["Back","spinal","Armor","backSize",["backSize"]],
    "feet":["Feet","paw","Limbs","pawSize",["pawSize","toeSpread","clawSize"]],
    "tail":["Tail","tail","Display","tailSize",["tailSize","tailBase","tailArc","tailCurl"]],
    "tip":["Tail tip","leaf","Armor","fanSize",["fanSize"]]
}
const SLOT={"mouth":"mouth","crown":"crown","back":"back","feet":"feet","tip":"tail"}
const FIELD={"eyes":"vision","ears":"earType","nose":"nose","tail":"caudal"}
const EMPTY={"eyes":"blind","ears":"none","nose":"none","tail":"none","crown":"bare","back":"smooth"}
const FRESH={"eyes":"paired","ears":"point","nose":"pad","tail":"taper","crown":"frills","back":"plates"}
const EARS={"point":"Pointed ears","round":"Round ears","swept":"Swept ears","none":"No ears"}
const EYES={"paired":"Two eyes","four":"Four eyes","six":"Six eyes","cyclops":"Single eye","blind":"No eyes"}
# Added parts that take the place of an inherited one when put on the head.
const STANDINS={"eyes":"eyes","stalk":"eyes","earfin":"ears"}
const SURFACES={"organ":"mouth","jaw":"mouth","teeth":"mouth","tusks":"mouth","lips":"mouth","oral":"mouth","ears":"ears","crown":"crown",
    "nose":"nose","nosebridge":"nose","brows":"eyes","tailtip":"tip","pads":"feet","digits":"feet","dorsal":"back","wings":"back","nape":"back","tailshield":"back"}

static func options(id:String)->Array:
    if id in SLOT:
        var list=Wild.book.partNames[SLOT[id]].duplicate()
        return list
    match id:
        "eyes":return EYES.keys()
        "ears":return EARS.keys()
        "nose":return Wild.Faces.NOSTRILS.keys()
        "tail":return preload("res://simulation/caudal.gd").TYPES.keys()
        "sole":return Store.Joints.SOLES.keys().slice(1)
    return []

static func current(g:Dictionary,id:String)->String:
    return g.form[SLOT[id]] if id in SLOT else g[FIELD[id]]

static func present(g:Dictionary,id:String)->bool:
    if id=="tip":return g.caudal!="none"
    return current(g,id)!=EMPTY.get(id,"")

static func title(id:String,value:String)->String:
    if id in SLOT:return Wild.book.parts[value].title
    match id:
        "eyes":return EYES[value]
        "ears":return EARS[value]
        "nose":return "No nose" if value=="none" else Wild.Faces.NOSTRILS[value]+" nose"
        "tail":return "No tail" if value=="none" else preload("res://simulation/caudal.gd").TYPES[value]+" tail"
    return Store.Joints.SOLES[value]+" foot" if value!="hoof" else "Hoof"

static func plate(id:String,value:String)->Texture2D:
    if id in SLOT:return Wild.plate("part-"+value)
    if id=="nose":return Wild.plate("nose-"+value)
    if id=="sole":return Wild.plate("foot-"+value)
    return null

static func info(id:String,value:String)->Dictionary:
    if id in SLOT:return Wild.book.parts[value]
    return {"title":title(id,value),"price":0,"level":1,"mods":{},"info":"A free change of shape."}

# Which inherited organ sits under the pointer.
static func locate(area:Dictionary)->String:
    if not area:return ""
    var zone=area.get("zone","")
    if zone=="eyes":return "eyes"
    var surface=area.get("fitting","")
    if surface in SURFACES:return SURFACES[surface]
    if zone.begins_with("foot") or zone.begins_with("leg"):return "feet"
    if zone=="tail":return "tip" if area.get("u",1.)<.12 else "tail"
    if zone=="head" and area.get("u",0.)>.54:return "mouth"
    return ""

# Every change below is one step for undo.
static func swap(e,id:String,value:String,pair:int=-1):
    var w=e.w
    w.start()
    if id=="sole":
        for i in w.pair_count:
            if pair>=0 and i!=pair:continue
            var limb=w.draft.joints[Store.Joints.index(i,w.pair_count>2)]
            if limb.mode=="off" and pair<0:continue
            limb.sole=value
            limb.digits=0
    elif id in SLOT:
        # New feet should be visible even after shaping the old ones. This
        # comes first because equip closes the undo step.
        if id=="feet":
            for limb in w.draft.joints:
                limb.sole="auto"
                limb.digits=0
        w.equip(SLOT[id],value)
    elif id=="tail":w.tail_profile(value)
    else:w.draft[FIELD[id]]=value
    w.commit()

static func remove(e,id:String):
    if id=="feet":e.w.limb_mode("off")
    elif id in EMPTY:swap(e,id,EMPTY[id])

static func restore(e,id:String):
    if id=="feet":e.w.limb_mode("auto")
    elif id in FRESH:swap(e,id,FRESH[id])

static func can_remove(id:String)->bool:
    return id in EMPTY or id=="feet"

# A fitted eye or ear replaces the inherited pair the first time.
static func makes_way(e,kind:String,at:Dictionary)->String:
    if not e.swap_parts or not kind in STANDINS:return ""
    if at and at.get("zone","")!="head":return ""
    var id=STANDINS[kind]
    return id if present(e.w.draft,id) else ""

static func groups(category:String)->Array:
    var out=[]
    for id in ORGANS:
        if category=="All" or ORGANS[id][2]==category:out.append(id)
        if id=="feet" and category in ["All","Limbs"]:out.append("sole")
    return out

static func fitted(e,id:String,value:String)->bool:
    if id=="sole":return Store.Joints.sole(e.w.draft,e.w.pair)==value
    return current(e.w.draft,id)==value

static func tiles(e,ids:Array):
    var w=e.w
    var cw=floor((e.form_width+7.)/3.)
    var h=107.
    for id in ids:
        e.heading("Foot shape" if id=="sole" else ORGANS[id][0],"Free" if not id in SLOT else "Swap")
        var list=options(id)
        for i in list.size():
            var value=list[i]
            var part=info(id,value)
            var owned=not id in SLOT or value in w.owned
            var locked=not owned and int(part.level)>w.rank
            var chosen=fitted(e,id,value)
            var tile=Tile.new()
            tile.component=id+":"+value
            tile.organ=true
            var picture=plate(id,value)
            tile.set_meta("tex",picture)
            tile.tooltip_text=part.title+"\n"+part.info+"\nClick to swap, or drag onto the animal."
            tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
            tile.grabbed.connect(e.grab_tile)
            tile.pressed.connect(tile.equip.bind(e))
            Kit.tag(tile,"organ:"+id+":"+value)
            Kit.themed(tile,"tile",chosen)
            e.body.add_child(tile)
            Kit.rect(tile,PAD+(i%3)*cw,e.position_y+floor(i/3.)*(h+7),cw-7,h)
            if picture:Kit.image(tile,picture,5,5,cw-17,h-54,Color("ffffffac") if locked else Color.WHITE)
            else:sketch(tile,id,value,Rect2(5,5,cw-17,h-54))
            Kit.text(tile,part.title,0,h-50,cw-7,23,13 if part.title.length()<13 else 12,Kit.GOLD if chosen else Kit.LIGHT,Kit.BOLD,1)
            var text="Fitted" if chosen else "Owned" if owned and id in SLOT else "Free" if owned else "Lv. %d"%int(part.level) if locked else str(e.w.cost_of(value))
            var tint=Kit.GOLD if chosen else Kit.GREEN if owned else Kit.MUTED if locked else Kit.GOLD
            Kit.text(tile,text,0,h-27,cw-7,22,12,tint,Kit.BOLD,1)
            if locked:Kit.icon(tile,"lock",cw-30,6,15,Kit.MUTED)
            elif value in e.w.taught and not owned:Kit.icon(tile,"paw",cw-30,6,15,Kit.GREEN)
        e.position_y+=ceil(list.size()/3.)*(h+7)+12

# Eyes, ears and tails have no plates. Draw what will change.
static func sketch(tile:Control,id:String,value:String,at:Rect2):
    var c=Control.new()
    c.mouse_filter=Control.MOUSE_FILTER_IGNORE
    tile.add_child(c)
    Kit.rect(c,at.position.x,at.position.y,at.size.x,at.size.y)
    c.draw.connect(func():
        var mid=c.size*.5
        var ink=Kit.LIGHT
        if id=="eyes":
            var spots={"paired":[[-15,0,9]],"four":[[-14,5,8],[-24,-9,5]],"six":[[-13,6,8],[-24,-5,5],[-13,-13,4]],"cyclops":[],"blind":[]}[value]
            var all=[]
            for p in spots:all.append_array([Vector3(p[0],p[1],p[2]),Vector3(-p[0],p[1],p[2])])
            if value=="cyclops":all.append(Vector3(0,0,13))
            for p in all:
                c.draw_circle(mid+Vector2(p.x,p.y),p.z,ink,true,-1,true)
                c.draw_circle(mid+Vector2(p.x,p.y),p.z*.45,Kit.INK,true,-1,true)
            if value=="blind":
                for x in [-15,15]:c.draw_line(mid+Vector2(x-8,0),mid+Vector2(x+8,0),Kit.MUTED,2.4,true)
        elif id=="ears":
            c.draw_arc(mid+Vector2(0,20),17.,PI,TAU,24,Kit.MUTED,2.,true)
            for k in [-1.,1.]:
                var root=mid+Vector2(k*13.,8.)
                if value=="point":c.draw_colored_polygon(PackedVector2Array([root+Vector2(-6,2),root+Vector2(k*5,-26),root+Vector2(6,2)]),ink)
                elif value=="round":c.draw_circle(root+Vector2(k*3,-9),10.,ink,true,-1,true)
                elif value=="swept":c.draw_colored_polygon(PackedVector2Array([root+Vector2(0,-6),root+Vector2(k*24,-13),root+Vector2(0,5)]),ink)
        elif id=="tail":
            var line=PackedVector2Array()
            for i in 21:
                var q=i/20.
                var y=8.-(26.*q*q if value!="curl" else 26.*sin(q*2.7))
                line.append(mid+Vector2(-28.+q*(56. if value!="curl" else 42.*sin(q*2.1)),y))
            if value=="none":c.draw_circle(mid+Vector2(-20,8),11.,Kit.MUTED,true,-1,true)
            else:
                for i in 20:c.draw_line(line[i],line[i+1],ink,lerpf(11.,2.,i/19.) if value!="whip" else lerpf(6.,1.4,i/19.),true)
                if value in ["brush","rudder"]:c.draw_circle(line[17],8. if value=="brush" else 10.,ink,true,-1,true)
    )

static func panel(e):
    var w=e.w
    var id:String=e.organ
    var row=ORGANS[id]
    var here=present(w.draft,id)
    if id=="feet":
        var names={}
        for i in w.pair_count:names[str(i)]=Store.Joints.BANDS[Store.Joints.index(i,w.pair_count>2)]
        e.choices("organ_pair",names.keys(),str(w.pair),names,w.pair_count,34)
        here=w.joint_set.mode!="off"
        e.choices("organ_mode",["walk","hand","off"],"off" if not here else Store.Joints.kind(w.draft,w.pair),{"walk":"Legs","hand":"Arms","off":"None"},3,34)
    var width=floor((e.form_width-7.)*.5)
    if can_remove(id):
        e.btn(e.body,"organ_remove" if here else "organ_restore","Remove" if here else "Put back",PAD,e.position_y,width,36,"plain","delete" if here else "plus",false,14)
        e.btn(e.body,"organ_detail","Fine shaping",PAD+width+7,e.position_y,width,36,"plain","bone",false,14)
    else:e.btn(e.body,"organ_detail","Fine shaping",PAD,e.position_y,e.form_width,36,"plain","bone",false,14)
    e.position_y+=50
    if here:
        e.heading("Size and position")
        for k in row[4]:e.range_row(k)
        e.position_y+=8
    tiles(e,["feet","sole"] if id=="feet" else [id])

# One row per inherited organ, above the parts you have added.
static func listing(e):
    var w=e.w
    e.heading("Body")
    for id in ORGANS:
        if id=="tip" and w.draft.caudal=="none":continue
        var here=present(w.draft,id)
        var name=ORGANS[id][0]
        var row=e.btn(e.body,"organ_pick:"+id,"",PAD,e.position_y,e.form_width,48,"tile","",id==e.organ)
        Kit.icon(row,ORGANS[id][1],14,13,21,Kit.GOLD if here else Kit.MUTED)
        Kit.text(row,name,48,0,110,48,15,Kit.LIGHT,Kit.BOLD)
        Kit.text(row,title(id,current(w.draft,id)) if here else "None",150,0,e.form_width-212,48,14,Kit.MUTED,Kit.FONT,2)
        if id!="mouth" and id!="feet" and id!="tip":
            e.btn(row,("organ_off:" if here else "organ_on:")+id,"",e.form_width-48,4,40,40,"quiet","delete" if here else "plus",false,15,Kit.FONT,"Remove" if here else "Put back")
        e.position_y+=55
    e.position_y+=6
    e.heading("Added parts")
