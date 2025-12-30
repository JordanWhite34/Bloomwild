extends RefCounted
# Keep studio plates and motion exports on the same organism.
const Origin=preload("res://simulation/founders.gd")

static func shoal()->Dictionary:
    var diver=Origin.design("stalker")
    for key in ["gills","flippers","lure","web","sails"]:
        var organ=Origin.Design.ornament(key,key!="lure",diver.decorations.size())
        if key=="sails":Origin.Design.Shape.preset(organ,"Sweep")
        diver.decorations.append(organ)
    return Origin.Design.clean(diver)

static func plain()->Dictionary:
    var m=Origin.design("stalker")
    m.decorations=[]
    return m

const Bench=preload("res://simulation/atelier.gd")
const Plan=preload("res://simulation/part_row.gd")
const MeshBuilder=preload("res://actors/sculpt.gd")
const ANCHOR={"zone":"neck","u":.349,"angle":-.437,"size":1.04,"tilt":-.438,"width":.84,"tone":"accent","endFore":-.41}
const ROW={"count":11.,"size":.34,"length":.24,"lean":-23.,"sweep":8.}

static func mantle()->Dictionary:
    var w=Bench.new({"name":"Veyr","model":plain(),"dna":30,"owned":Wild.book.defaultParts},4)
    w.add("horns",true,ANCHOR.duplicate(true))
    var row=Plan.new()
    if not row.setup(w.draft,w.picked):return {}
    row.surfaces(MeshBuilder.new().run(w.draft,0,false,true))
    row.preset("Spine")
    for k in ROW:row.set_parameter(k,ROW[k])
    if not row.keep(w):return {}
    return Origin.Design.clean(w.draft)

