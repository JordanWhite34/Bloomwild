extends RefCounted
# The anatomy home is a directory. Only the chosen area shows its full editor.
const K=preload("res://ui/kit.gd")
const PAD=24
const ICONS={"Frame":"animal","Spine":"spinal","Limbs":"bone","Paws":"paw","Tail":"tail",
    "Crest":"feather","Head":"rabbit","Face":"eye","Jaws":"jaws"}
const NAMES={"Frame":"Build","Spine":"Spine","Limbs":"Limbs","Paws":"Feet & hands","Tail":"Tail",
    "Crest":"Back & crest","Head":"Skull","Face":"Face","Jaws":"Jaws"}
const HELP={"Frame":"Body proportions and stance","Spine":"Curve the backbone and move the hips",
    "Limbs":"Add, remove and shape arms and legs","Paws":"Fingers, toes, pads and claws",
    "Tail":"Tail shape and movement","Crest":"Plates, quills, wings and scales",
    "Head":"Choose a skull and adjust its proportions","Face":"Eyes, ears and nose",
    "Jaws":"Mouth, teeth, throat and voice"}
const RANGES=[["Frame","Spine","Crest"],["Head","Face","Jaws"],["Limbs","Paws","Tail"]]
const LANDMARKS={"organ":"Jaws","jaw":"Jaws","teeth":"Jaws","tusks":"Jaws","nose":"Face",
    "nosebridge":"Face","lips":"Jaws","cheeks":"Head","ears":"Face","brows":"Face","crown":"Crest",
    "dorsal":"Crest","tailshield":"Tail","tailtip":"Tail","wings":"Crest","pads":"Paws","digits":"Paws","nape":"Crest"}

static func region(at:Dictionary)->String:
    var area=at.get("zone","")
    if area.begins_with("leg"):return "Limbs"
    if area.begins_with("foot"):return "Paws"
    var fit=at.get("fitting","")
    if fit and fit in LANDMARKS:return LANDMARKS[fit]
    match area:
        "tail":return "Tail"
        "body":return "Spine" if absf(at.get("angle",0.))<.451 else "Frame"
        "neck":return "Head"
        "head":return "Jaws" if at.get("u",0.)>.54 else "Head"
        _:return ""

static func label(e,key:String)->String:
    if key=="Crest" and e.w.draft.form.back=="wings":return "Wings"
    return NAMES.get(key,key)

static func card(e,id:String,title:String,sub:String,image:Texture2D,action="right"):
    var width=e.form_width
    var h=80.
    var pill=e.btn(e.body,id,"",PAD,e.position_y,width,h,"tile")
    K.image(pill,image,5,6,111,h-12)
    K.text(pill,title,125,12,width-158,29,17,K.LIGHT,K.BOLD)
    K.text(pill,sub,125,42,width-158,24,14,K.MUTED,K.FONT)
    K.icon(pill,action,width-29,31,18,K.MUTED)
    e.position_y+=h+10.

static func overview(e):
    var plan=e.lineups
    var frame=e.w.draft.get("foundation",e.w.draft.posture)
    if not frame in plan.Templates.profiles() and not frame in Wild.book.bestiary and not plan.custom(frame) and frame!=e.Stock.Epic.ID:
        frame=e.w.draft.posture
    var texture=plan.stock.plate(frame) if plan.custom(frame) else Wild.plate(plan.Templates.plate(frame))
    var width=e.form_width
    var right=PAD+width
    var compact=e.bar.size.y<664
    var cell=(width-10.)*.5
    e.heading("Body plan")
    e.btn(e.body,"borrow","Inherit",right-111,e.position_y-41,111,32,"quiet","dna",false,15,K.BOLD,"Borrow regions of another animal   ·   I")
    var n=plan.discovered.size()
    var hint="Browse all plans" if n==0 else "Browse plans   ·   %d found"%n
    card(e,"browse_forms",plan.title_for(frame),hint,texture)
    e.position_y+=5.
    var height=47 if compact else 52
    e.btn(e.body,"group:Reshape","Reshape",PAD,e.position_y,cell,height,"plain","hand",false,16,K.BOLD,"Drag to shape the animal   ·   R")
    e.btn(e.body,"group:Sculpt","Sculpt skin",PAD+cell+10.,e.position_y,cell,height,"plain","paint",false,16,K.BOLD,"Raise, carve or smooth the skin   ·   S")
    e.position_y+=height+(18. if compact else 25.)
    e.heading("Anatomy")
    var col=(width+8.)/3.
    var rh=73. if compact else 82.
    for row in RANGES:
        for j in row.size():
            var id=row[j]
            var x=PAD+col*j
            var tile=e.btn(e.body,"group:"+id,"",x,e.position_y,col-8.,rh-8.,"tile","",false,15,K.BOLD,HELP[id])
            K.icon(tile,ICONS[id],(col-8.-24.)*.5,11.,24.,K.GOLD)
            var title=label(e,id)
            var font=15 if K.BOLD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=col-16. else 14
            K.text(tile,title,1,rh-37.,col-10.,23.,font,K.IVORY,K.BOLD,1)
        e.position_y+=rh
    e.position_y+=7 if compact else 14
    e.btn(e.body,"locomotion","Locomotion",PAD,e.position_y,cell,43.,"plain","paw",false,15,K.BOLD,"Walking, running and balance   ·   L")
    e.btn(e.body,"calls","Voice",PAD+cell+10.,e.position_y,cell,43.,"plain","voice",false,15,K.BOLD,"Shape the sound of your call   ·   Y")
    e.position_y+=55.
    if e.wild_kind!="ridgeback" and ("ridgeback" in plan.discovered or e.w.draft.get("colossus")):
        e.btn(e.body,"group:Frame","Ridgeback traits",PAD,e.position_y,width,41.,"quiet","crown")
        e.position_y+=52.

static func tools(e):
    var section=e.group
    var w=e.form_width
    var rhs=PAD+w
    var visible=e.handles
    var y=e.position_y
    e.btn(e.body,"group:Overview","Anatomy",PAD,y,125,40,"plain","left",false,15,K.BOLD,"All body regions")
    e.btn(e.body,"handles","Handles",rhs-124,y,124,40,"quiet","eye" if visible else "hidden",visible,14)
    e.position_y+=53.
    # Keep adjacent regions one click away.
    var row=RANGES[0]
    for entries in RANGES:
        if section in entries:row=entries
    var names={}
    for id in row:names[id]=label(e,id)
    e.choices("group",row,section,names,3,38)
    e.position_y+=7

