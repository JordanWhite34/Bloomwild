extends RefCounted
# A borrowing operation produces an entirely ordinary, editable design.
# Every preview is computed from the two originals. Dragging the slider
# back and forth never accumulates rounding, extra parts or extra costs.
const Design=preload("res://simulation/designs.gd")
const Joints=Design.Parts.Joints
const Spine=Design.Spine
const Scales=Design.Integument
const Relief=preload("res://simulation/sculpt_field.gd")
const REGIONS={
    "frame":["Spine & ribs","bone","Spine joints, build, neck, shoulders and hips"],
    "head":["Skull","bone","Skull, brow and muzzle proportions"],
    "senses":["Eyes & ears","eye","Eye arrangement, iris, ears, whiskers and nostrils"],
    "mouth":["Jaws","bite","Mouth, gape, teeth and feeding organ"],
    "crown":["Crown","feather","Head ornament, feelers and frills"],
    "back":["Back","shield","Armor, wings, spines, membranes and mantle"],
    "limbs":["Limbs & gait","paw","Posture, limb pairs, reach and joint angles"],
    "feet":["Paws","claw","Foot type, digits, claws and pads"],
    "tail":["Tail","wind","Tail shape, length, curl and tip"],
    "skin":["Skin & fur","leaf","Surface, hair length and density"],
    "coat":["Colors & pattern","paint","Natural pigment, pattern spacing and intensity"],
    "extras":["Fitted parts","adaptation","Add the source animal’s fitted parts with their attachments"]
}
const FIELDS={
    "frame":["length","bulk","mass","neck","throat","shoulder","haunch"],
    "head":["head","skullWidth","snout","muzzleWidth","brow","cheek","dome","nasalArc","profile","reachHead","liftHead"],
    "senses":["eyes","gaze","ear","earTilt","whiskers","browSpace","eyeCant","organScale","nostrilFlare"],
    "mouth":["jaw","lipSize","mouthDepth","jawOpen","fangLength","ceres","dewlap","airSac","gularColor"],
    "crown":["crownSize"]+Scales.FACE,
    "back":["backSize","quills"]+Scales.BACK,
    "limbs":["height","frontLength","backLength","limb","forearm","thigh","stance","hock","legAngle"],
    "feet":["pawSize","toeSpread","clawSize"],
    "tail":["tailSize","tailBase","tailCurl","tailSway","fanSize","tailArc","tipTurn","caudalWidth","caudalDepth"],
    "skin":["furLength","maneDensity"],
    "coat":["patternScale"],"extras":[]
}
const KEYS={
    "head":["cranium"],"senses":["earType","vision","nose","pupil"],
    "crown":["sensors"],"back":["dorsum","wingProfile","wingTips","flightSurface"],
    "limbs":["gait","posture"],"tail":["caudal"],"skin":["coatType"]
}
const FLAGS={"mouth":"ridgeBill","back":"bracers","limbs":"colossus"}
const SLOTS={"mouth":"mouth","crown":"crown","back":"back","feet":"feet","tail":"tail"}
const TOE=["paw","curl","turn","digits","sole","nails"]

static func shade(a:String,b:String,t:float)->String:
    if t>=1.:return b
    if t<=0. or a==b:return a
    return "#"+Color(a).srgb_to_linear().lerp(Color(b).srgb_to_linear(),t).linear_to_srgb().to_html(false)

static func select_legs(g:Dictionary,was_six:bool):
    if was_six==(g.form.feet=="six"):return
    Relief.fit_legs(g,was_six)
    if was_six:g.erase("colossus")
    for d in g.decorations:adjust_zone(d,was_six)
    for m in g.marks:
        var i=int(m.surface)-1
        if i>=2:m.surface=(3 if was_six else 5)+i%2
    Joints.repair(g)

static func adjust_zone(d:Dictionary,was_six:bool):
    if d.zone.begins_with("leg") or d.zone.begins_with("foot"):
        var id=int(d.zone[-1])
        if id>=2:d.zone=d.zone.left(-1)+str((2 if was_six else 4)+id%2)

static func share(zones:Dictionary,key:String,amount:float)->float:
    if not zones.has(key):return 0.
    var value=zones[key]
    return amount*clampf(float(value),.0,1.) if value is float or value is int else amount

static func transfer_joints(g:Dictionary,d:Dictionary,zones:Dictionary,amount:float):
    var leg=zones.has("limbs")
    var toes=zones.has("feet")
    if not leg and not toes:return
    # Joint records use hind, fore, middle order. Mesh surface numbers
    # follow the spine, so those are remapped only after the change.
    for j in 3:
        var a=g.joints[j]
        var b=d.joints[j]
        if leg:a.mode=b.mode
        if toes:
            a.digits=b.digits
            a.sole=b.sole
            a.nails=b.nails
        for key in Joints.RANGES:
            if (toes if key in TOE else leg):
                var t=share(zones,"feet" if key in TOE else "limbs",amount)
                a[key]=b[key] if t>=1. else lerpf(a[key],b[key],t)
    if leg and (d.form.feet=="six" or g.form.feet=="six"):g.form.feet=d.form.feet

static func bend(g:Dictionary,parent:Dictionary,donor:Dictionary,t:float):
    if t>=1.:
        g.spine=donor.spine.duplicate(true)
        return
    # Both curves are sampled in normalised spine distance. Intermediate
    # shapes get at least the resolution of the more detailed parent.
    var a=Spine.new(parent.spine)
    var b=Spine.new(donor.spine)
    var count=maxi(parent.spine.size(),donor.spine.size())
    var rows=[]
    for i in count:
        var unit=float(i)/(count-1)
        var u=parent.spine[i].station if count==parent.spine.size() else unit
        var v=donor.spine[i].station if count==donor.spine.size() else unit
        var x=lerpf(u,v,t)
        rows.append(Spine.make(x,a.at(x).lerp(b.at(x),t)))
    g.spine=rows

static func branches(other:Dictionary)->Array:
    var result=[]
    var parts=other.decorations
    for i in parts.size():
        if parts[i].get("site",{}).get("parent",-1)>=0:continue
        var branch=Design.Grafts.subtree(parts,i)
        result.append({"root":i,"items":branch,"type":parts[i].type,"count":branch.size()})
    return result

static func count_parts(d:Dictionary,roots:Array)->int:
    var count=0
    for group in branches(d):
        if roots.is_empty() or group.root in roots:count+=group.count
    return count

static func append_parts(g:Dictionary,d:Dictionary,roots:Array):
    var chosen={}
    for branch in branches(d):
        if roots.is_empty() or branch.root in roots:chosen.merge(branch.items)
    var indices={}
    for i in d.decorations.size():
        if not chosen.has(i):continue
        var part=d.decorations[i].duplicate(true)
        if (d.form.feet=="six")!=(g.form.feet=="six"):adjust_zone(part,d.form.feet=="six")
        var carrier=part.get("site",{}).get("parent",-1)
        if carrier>=0:part.site.parent=indices[carrier]
        indices[i]=g.decorations.size()
        g.decorations.append(part)

static func weave(parent:Dictionary,donor:Dictionary,zones:Dictionary,amount:float=1.,roots:Array=[])->Dictionary:
    var g=parent.duplicate(true)
    if not zones or not donor or amount<=0.:return g
    amount=minf(amount,1.)
    var was_six=parent.form.feet=="six"
    for zone in REGIONS:
        var t=share(zones,zone,amount)
        if t<=0.:continue
        var fields=FIELDS[zone]
        if zone=="back":fields=fields+Wild.Wings.LIMITS.keys()
        for field in fields:
            var dest=g.form if field in g.form else g
            var src=donor.form if field in donor.form else donor
            if field in src and field in dest:
                dest[field]=src[field] if t>=1. else lerpf(dest[field],src[field],t)
        for key in KEYS.get(zone,[]):g[key]=donor[key]
        if SLOTS.has(zone):
            var slot=SLOTS[zone]
            g.form[slot]=donor.form[slot]
        if FLAGS.has(zone):
            var flag=FLAGS[zone]
            if donor.get(flag,false):g[flag]=true
            else:g.erase(flag)
        match zone:
            "limbs":Design.Gait.inherit(g,donor,t)
            "mouth":Design.Calls.inherit(g,donor,t)
            "frame":bend(g,parent,donor,t)
            "coat":
                Design.Markings.inherit(g,donor,t)
                g.form.motif=donor.form.motif
                for key in ["coat","belly","accent"]:g.form[key]=shade(parent.form[key],donor.form[key],t)
            "senses":g.iris=shade(parent.iris,donor.iris,t)
    transfer_joints(g,donor,zones,amount)
    select_legs(g,was_six)
    if zones.has("extras"):
        if count_parts(donor,roots)+parent.decorations.size()>Design.MAX_DETAILS:return {}
        append_parts(g,donor,roots)
    Joints.repair(g)
    return Design.clean(g)

