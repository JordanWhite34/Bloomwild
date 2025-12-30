extends RefCounted
# Each entry is an ordinary builder record. No meshes or snapshots of the herd
# are embedded here. The regional branches replay the source edits verbatim.
const Plans=preload("res://simulation/templates.gd")
const Regional=preload("res://simulation/frontier.gd")
const Design=Plans.Design
const Cross=Regional.Inherit

static func note(label:String,tip:String,icon:String,g:Dictionary,source="",regions={}) ->Dictionary:
    return {"name":label,"tip":tip,"icon":icon,"model":g.duplicate(true),"source":source,"regions":regions.duplicate()}

static func region_label(zones:Dictionary)->String:
    var list=PackedStringArray()
    for key in zones:list.append(Cross.REGIONS[key][0]+"  "+str(roundi(100.*zones[key]))+"%")
    return "     ·     ".join(list)

static func step_title(region:String)->String:
    const bodies={"frame":"Build","limbs":"Gait","head":"Skull","skin":"Hide","back":"Back","eyes":"Eyes","feet":"Paws","tail":"Tail","crown":"Crown","mouth":"Mouth","senses":"Senses","coat":"Colors"}
    return bodies.get(region,Cross.REGIONS[region][0])

static func transfers(id:String,known:Array)->Array:
    var p=Regional.PROFILES[id]
    var g=Regional.source(p.stock)
    g.decorations=[]
    # An unrecorded donor may contribute regions, but its unmodified
    # design becomes available only after it has been seen in the field.
    var steps=[]
    if p.stock in known or p.stock in Plans.profiles():
        steps.append(note(Plans.name_of(p.stock),"The original body before any of the regional adaptations.","bone",g,p.stock))
    for cross in p.inherit:
        var label=Plans.name_of(cross[0]) if cross[0] in known or cross[0] in Plans.profiles() else "Island relative"
        var names=PackedStringArray()
        for zone in cross[1]:
            names.append(step_title(zone))
        g=Cross.weave(g,Regional.source(cross[0]),cross[1])
        var group=cross[1].keys()[0]
        steps.append(note(" + ".join(names),"From "+label+"    ·    "+region_label(cross[1]),Cross.REGIONS[group][1],g,cross[0],cross[1]))
    var native=Regional.adapt(id)
    var bare=native.duplicate(true)
    bare.decorations=[]
    bare.marks=[]
    steps.append(note("Proportions & coat","Fit the limb joints, refine the skull and body, then match the pigment to the habitat.","palette",bare))
    if native.decorations or native.marks:
        steps.append(note(p.name,"Finish with "+accents(native)+".","paw",native))
    else:steps[-1].name=p.name
    return steps

static func accents(g:Dictionary)->String:
    var kinds=PackedStringArray()
    for d in g.decorations:
        var label=str(Wild.book.ornamentNames.get(d.type,d.type)).to_lower()
        if label not in kinds:kinds.append(label)
    if kinds.size()>3:
        var others=kinds.size()-3
        kinds=kinds.slice(0,3)
        kinds.append(str(others)+" more")
    if g.marks:kinds.append("painted markings")
    if g.get("relief"):kinds.append("sculpted skin")
    if not kinds:return "a clean hide"
    if kinds.size()==1:return kinds[0]
    return ", ".join(kinds.slice(0,kinds.size()-1))+" and "+kinds[-1]

# For an animal with no recorded crosses, show how to build its layers.
# Shape and stance are retained throughout. A mouth must always be present.
static func layers(g:Dictionary)->Array:
    var skin=g.duplicate(true)
    skin.decorations=[]
    skin.marks=[]
    skin.erase("relief")
    var plain=skin.duplicate(true)
    plain.form.motif="plain"
    plain.form.coat="#70604e"
    plain.form.belly="#a18a6d"
    plain.form.accent="#5c4937"
    plain.erase("markings")
    plain.coatType="hide"
    plain.furLength=.18
    plain.maneDensity=.0
    plain.dorsum="bare"
    plain.quills=.0
    var trunk=plain.duplicate(true)
    trunk.form.crown="bare"
    trunk.form.back="smooth"
    trunk.form.tail="leaf"
    trunk.erase("bracers")
    if trunk.caudal!="none":trunk.caudal="taper"
    var raw=trunk.duplicate(true)
    var base=Regional.Founder.design("stalker")
    raw=Cross.weave(raw,base,{"head":1.,"mouth":1.,"senses":1.})
    raw.earType="none"
    raw.whiskers=.0
    var count=0
    for i in (3 if g.form.feet=="six" else 2):
        if Design.Parts.Joints.kind(g,i)!="off":count+=2
    var supports="A continuous belly carries the animal." if not count else "Fit %d limbs to the spine and check the gait."%count
    var result=[note("Spine & limbs",str(g.spine.size())+" vertebrae. "+supports,"bone",Design.clean(raw))]
    result.append(note("Head & senses","Shape the skull, place the eyes and fit the feeding anatomy.","eye",Design.clean(trunk)))
    var structure=Design.clean(plain)
    if result[-1].model!=structure:
        result.append(note("Crest, back & tail","Fit structures to the head, back and tail. Check how the animal balances when it turns.","feather",structure))
    result.append(note("Coat & pattern","Give the body its surface, natural pigment and pattern.","palette",Design.clean(skin)))
    if result[-1].model!=g:
        result.append(note("Finishing details","Finish with "+accents(g)+".","paw",g))
    return result

static func stages(id:String,current:Dictionary,known:Array)->Array:
    if id in Regional.PROFILES and id in known:
        var steps=transfers(id,known)
        if steps[-1].model!=current:
            steps.append(note("Current design","The selected animal includes changes made after the original species design.","pencil",current))
        return steps
    return layers(current)

static func revision(entry:Dictionary)->Dictionary:
    var i=entry.get("active",0)
    var record=entry.state
    var g=record.get("family",{}).get(str(i),{}) if i else record.model
    return g

static func revisions(w)->Array:
    var result=[]
    var states=w.prior.duplicate()
    states.append({"active":w.active,"state":w.state})
    for snapshot in states:
        if snapshot.get("active",0)!=w.active:continue
        var g=revision(snapshot)
        if not g or result and result[-1].model==g:continue
        if result:
            var key=changes(result[-1].model,g)
            result.append(note(key[0],key[1],key[2],g))
        else:result.append(note("First draft","The first version of this animal still in the builder's undo history.","bone",g))
    if result:result[-1].name="Current design" if result.size()==1 else result[-1].name
    return result

static func changes(a:Dictionary,b:Dictionary)->Array:
    var list=PackedStringArray()
    var icon=""
    for zone in Cross.REGIONS:
        var diff=false
        for key in Cross.FIELDS[zone]+Cross.KEYS.get(zone,[]):
            if a.get(key,a.form.get(key))!=b.get(key,b.form.get(key)):diff=true
        if zone in Cross.SLOTS and a.form[Cross.SLOTS[zone]]!=b.form[Cross.SLOTS[zone]]:diff=true
        if zone=="mouth" and a.get("call",{})!=b.get("call",{}):diff=true
        if zone=="frame" and a.spine!=b.spine:diff=true
        if zone=="limbs" and a.joints!=b.joints:diff=true
        if zone=="extras" and a.decorations!=b.decorations:diff=true
        if zone=="coat" and (a.form.motif!=b.form.motif or a.form.coat!=b.form.coat or a.form.belly!=b.form.belly or a.form.accent!=b.form.accent or a.marks!=b.marks or a.get("markings")!=b.get("markings")):diff=true
        if zone=="skin" and a.get("relief")!=b.get("relief"):diff=true
        if diff:
            list.append(Cross.REGIONS[zone][0])
            if not icon:icon=Cross.REGIONS[zone][1]
    if not list:return ["Anatomy","Fine adjustments","bone"]
    return [list[0]+("  +"+str(list.size()-1) if list.size()>1 else ""),"Changes to "+", ".join(list).to_lower()+".",icon]
