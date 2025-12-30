extends RefCounted

# All inputs are unitless and evaluated on the unposed skin. Angles and
# longitudinal stations follow the atlas so the field, a moving preview
# and a portable mesh share the same design, whatever its proportions.
const LIMITS={
    "sheen":["Iridescence",.0,1.,.0,"Let scales, feathers and fine hairs shift color with the angle of the light."],
    "glow":["Coldlight",.0,1.,.0,"Set the glow of the spots at night. The studio shows their full brightness."],
    "ink":["Pigment",.0,1.34,1.,"Fade the main pattern, its shadow and the small spots together."],
    "width":["Spread",.31,1.71,1.,"Widen each mark without changing the space between its repeats."],
    "edge":["Breakup",.0,1.,.32,"Fray the borders and break solid color into uneven islands."],
    "offset":["Offset",-.5,.5,.0,"Move the pattern through the hide. Eye and foot markings stay in place."],
    "flecks":["Speckling",.0,1.6,1.,"Pale irregular flecks over the main pattern."],
    "mask":["Eye stripe",-1.,1.,.0,"Drag left for a dark mask or right for a pale eye stripe."],
    "bib":["Throat",-1.,1.,.0,"A throat patch that follows the jaw, windpipe and brisket."],
    "legs":["Stockings",-1.,1.,.0,"Mark all the lower legs, including fitted limbs."],
    "tail":["Tail tip",-1.,1.,.0,"Color the last part of the tail, following its bend."]
}
const PROFILES={
    "Natural":{},
    "Lynx":{"ink":.92,"width":.92,"edge":.51,"offset":-.11,"flecks":.46,"mask":-.84,"bib":.7,"legs":-.74,"tail":-.91},
    "Harrier":{"ink":.73,"width":.77,"edge":.66,"offset":.14,"flecks":.71,"mask":.87,"bib":.96,"legs":-.54,"tail":.77},
    "Fallow":{"ink":.68,"width":1.16,"edge":.36,"offset":-.29,"flecks":1.54,"mask":.43,"bib":.63,"legs":.8,"tail":.86},
    "Badger":{"ink":1.23,"width":1.4,"edge":.12,"offset":.2,"flecks":.1,"mask":-.98,"bib":-.61,"legs":-.98,"tail":.6},
    "Moor":{"ink":.81,"width":1.24,"edge":.94,"offset":-.42,"flecks":1.39,"mask":-.45,"bib":.31,"legs":-.36,"tail":-.61}
}

# Small differences between species are part of the named blueprint.
# The coat can still be transferred, adjusted, or removed in one action.
const NATIVE={
    "runner":{"mask":.56,"bib":.37,"legs":-.59,"tail":.34,"width":.95,"edge":.24},
    "brute":{"mask":-.28,"bib":-.29,"legs":-.37},
    "raptor":{"ink":.98,"edge":.56,"offset":.12,"mask":-.48,"tail":-.66},
    "flint":{"mask":-.32,"bib":.56,"legs":-.71,"tail":-.56,"ink":.93,"width":1.05,"edge":.32},
    "littoral":{"ink":.83,"width":.89,"edge":.57,"mask":-.51,"bib":.23,"offset":.17,"tail":.52,"flecks":1.21},
    "dust":{"ink":.79,"mask":.38,"legs":-.62,"bib":-.28,"offset":-.25,"flecks":.59},
    "bur":{"ink":.82,"width":.82,"edge":.38,"offset":-.14,"mask":-.49,"legs":.36,"tail":.28},
    "veil":{"ink":1.08,"width":.76,"edge":.75,"offset":.263,"mask":-.82,"bib":.48,"tail":-.31},
    "horn":{"ink":.82,"width":1.22,"edge":.39,"mask":.78,"bib":-.43,"legs":-.82,"tail":.53},
    "jet":{"ink":.91,"width":.72,"edge":.58,"offset":.18,"mask":-.74,"bib":.76,"legs":-.28,"tail":.88},
    "puffle":{"mask":-.27,"bib":.231,"legs":-.493,"tail":.29},
    "mippit":{"ink":.87,"edge":.28,"width":.825,"mask":.49,"bib":.623,"legs":.59,"tail":-.44},
    "brist":{"ink":.74,"edge":.47,"width":1.08,"mask":-.3,"legs":-.41,"tail":-.6},
    "nautil":{"ink":.74,"width":.74,"edge":.44,"mask":.52,"bib":.363,"tail":.59,"flecks":1.27},
    "glint":{"ink":.92,"edge":.62,"offset":-.217,"mask":-.624,"bib":.793,"legs":.31,"tail":.43},
    "pipkin":{"ink":.89,"width":1.081,"mask":.51,"bib":.37,"legs":-.61,"tail":.95,"offset":-.127},
    "vesper":{"ink":.82,"width":.738,"edge":.49,"mask":-.73,"bib":.375,"legs":-.57,"tail":-.51},
    "cinder":{"ink":1.095,"width":.83,"edge":.469,"offset":.061,"mask":.54,"bib":.64,"legs":-.72,"tail":-.66},
    "grazer":{"ink":.83,"width":.874,"edge":.09,"mask":.66,"bib":.59,"legs":-.59,"tail":.79},
    "zephyr":{"ink":.754,"width":.776,"edge":.71,"offset":-.055,"mask":-.64,"bib":.71,"tail":-.67},
    "warden":{"ink":.93,"width":1.12,"edge":.326,"mask":-.37,"bib":.47,"legs":-.51,"tail":.6,"offset":.031},
    "solstice":{"ink":.849,"width":1.027,"edge":.719,"mask":.76,"bib":-.47,"legs":-.44,"tail":.38},
    "drifter":{"ink":.78,"width":.961,"edge":.378,"offset":-.16,"mask":-.67,"bib":.41,"legs":-.49,"tail":-.826},
    "sentinel":{"ink":.92,"edge":.447,"mask":-.72,"bib":.48,"legs":.75,"tail":-.377},
    "leviathan":{"ink":.73,"width":1.107,"edge":.673,"offset":.348,"mask":-.58,"bib":.44,"tail":.57},
    "redwind":{"ink":1.02,"width":.914,"edge":.532,"mask":-.643,"bib":.716,"legs":-.45,"tail":-.83},
    "tallow":{"ink":.91,"width":1.015,"edge":.267,"mask":-.46,"bib":.234,"legs":-.54,"tail":-.56},
    "reed":{"ink":.824,"width":1.161,"edge":.613,"offset":-.137,"mask":-.837,"bib":.814,"legs":.19,"tail":.623},
    "skerry":{"ink":.894,"width":.792,"edge":.433,"offset":-.046,"mask":.66,"bib":-.519,"tail":.77},
    "scoria":{"ink":.89,"width":.815,"edge":.476,"offset":.365,"mask":-.48,"bib":-.419,"legs":.31,"tail":.34},
    "kite":{"ink":1.131,"width":1.02,"edge":.274,"offset":-.233,"mask":.712,"bib":.75,"legs":-.77,"tail":.872},
    "tor":{"ink":.75,"width":1.126,"edge":.201,"mask":.594,"bib":-.526,"legs":-.761,"tail":.57},
    "sable":{"ink":.953,"width":.69,"edge":.401,"mask":-.74,"bib":.35,"legs":-.37,"tail":.63},
    "cairn":{"ink":.867,"width":1.14,"edge":.68,"offset":.239,"mask":-.361,"bib":.411,"legs":-.439,"tail":-.31}
}

static func native(g:Dictionary,id:String):
    if id in NATIVE:store(g,NATIVE[id])

static func clean(raw)->Dictionary:
    var row={}
    if raw is Dictionary:
        for k in LIMITS:
            var v=raw.get(k)
            if not (v is int or v is float) or not is_finite(v):continue
            var bounds=LIMITS[k]
            var f=clampf(v,bounds[1],bounds[2])
            if absf(f-bounds[3])>.00001:row[k]=f
    return row

static func store(g:Dictionary,raw):
    var v=clean(raw)
    if v:g.markings=v
    else:g.erase("markings")

static func inherit(g:Dictionary,donor:Dictionary,mix:float):
    if not g.has("markings") and not donor.has("markings"):return
    var local=g.get("markings",{})
    var foreign=donor.get("markings",{})
    if mix>=1.:store(g,foreign);return
    if mix<=.0:return
    var blend={}
    for k in LIMITS:
        blend[k]=lerpf(local.get(k,LIMITS[k][3]),foreign.get(k,LIMITS[k][3]),mix)
    store(g,blend)

static func named(g:Dictionary)->String:
    var v=g.get("markings",{})
    for k in PROFILES:
        if v==PROFILES[k]:return k
    return ""

static func pattern(g:Dictionary)->Vector4:
    var v=g.get("markings",{})
    return Vector4(v.get("ink",1.),v.get("width",1.),v.get("edge",.32),v.get("offset",.0))

static func regions(g:Dictionary)->Vector4:
    var v=g.get("markings",{})
    return Vector4(v.get("mask",.0),v.get("bib",.0),v.get("legs",.0),v.get("tail",.0))

static func flecks(g:Dictionary)->float:
    return g.get("markings",{}).get("flecks",1.)

