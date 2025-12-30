extends Node
# Run with --headless res://tests/facial_integrity.tscn -- --qa
# Rebuild each editable head independently. This exercises the same
# native surfaces used for fittings at lower levels of detail.
const Sculpt=preload("res://actors/sculpt.gd")
const Origin=preload("res://simulation/founders.gd")
const Epic=preload("res://actors/colossus.gd")
const MIXED={
    "central eye":{"cranium":"flat","vision":"cyclops","nose":"valve","pupil":"horizontal"},
    "six eyes":{"cranium":"dinosaur","vision":"six","nose":"pit","brow":1.47,"pupil":"round"},
    "raker":{"cranium":"drake","vision":"four","nose":"tubes","pupil":"horizontal","mouth":"raker"},
    "long face":{"cranium":"hound","nose":"pad","pupil":"round","eyes":1.17,"coatType":"fur"},
    "blind":{"cranium":"insect","vision":"blind","nose":"none","mouth":"borer"},
    "tusks":{"cranium":"lance","nose":"leaf","mouth":"tusks","gaze":1.271,"eyes":1.184},
    "fangs":{"cranium":"sleek","nose":"snub","mouth":"fangs","eyes":1.43},
    "small eye":{"cranium":"shield","nose":"ridge","mouth":"pick","eyes":.41},
    "short snout":{"cranium":"flat","nose":"nares","mouth":"snout","mouthDepth":.642,"lipSize":1.38}
}
var failures=0
var checks=0
var forms=0
var surfaces=0
var total=0

func check(ok:bool,msg:String):
    checks+=1
    if ok:return
    failures+=1
    if failures<9:push_error(msg)

func inspect(g:Dictionary,label:String,level:int):
    var s=Sculpt.new()
    s.g=g
    s.r=Sculpt.Physique.new(g)
    s.f=g.form
    s.lod=level
    s.coat=Wild.color3(g.form.coat)
    s.belly=Wild.color3(g.form.belly)
    s.accent=Wild.color3(g.form.accent)
    s.iris=Wild.color3(g.iris)
    s.dark=s.coat.lerp(Sculpt.INK,.566)
    s.head()
    var limit=Wild.BONE_NAMES.size()+s.r.joint_count
    var count=s.verts.size()
    var invalid=0
    var spots=0
    var edges=0
    var eyelid=0
    var light=0
    var lips=0
    for j in count:
        var q=j*4
        var p=s.verts[j]
        var n=s.normals[j]
        if not p.is_finite() or not n.is_normalized():invalid+=1
        if absf(s.weights[q]+s.weights[q+1]-1.)>.000001:invalid+=1
        if s.bones[q]<0 or s.bones[q+1]<0 or s.bones[q]>=limit or s.bones[q+1]>=limit:invalid+=1
        if s.weights[q]<.0 or s.weights[q+1]<.0:invalid+=1
        for k in 4:
            if not is_finite(s.atlas[q+k]) or not is_finite(s.rest[q+k]):invalid+=1
        if s.rest[q+3]==-4.:eyelid+=1
        if s.rest[q+3]==-8. and s.atlas[q+2]==3.:light+=1
        if s.rest[q+3]==-1.:spots+=1
        if s.rest[q+3]==1. and s.atlas[q+3]>.077 and s.atlas[q+3]<.257:lips+=1
    for j in s.indices:
        if j<0 or j>=count:edges+=1
    var text=label+" L"+str(level)+" "
    check(invalid==0,text+"invalid vertices "+str(invalid))
    check(edges==0,text+"out of range")
    check(s.indices.size()%3==0,text+"incomplete triangles")
    check((light>0)==(g.vision!="blind"),text+"pupil lens")
    check((eyelid>0)==(g.vision!="blind"),text+"lid margins")
    check((spots>0)==(g.nose!="none"),text+"nose")
    if not s.r.custom_jaw and not s.r.visor:check(lips>0,text+"lips")
    if level==0:
        for key in s.organs:
            var organ=s.organs[key]
            if key=="brows":
                check(organ.count==2*27*19,text+"native brow anchors")
            elif key in ["nose","lips","jaw","cheeks","nosebridge"]:
                var original=Wild.mesh_data("fauna",organ.key)
                check(original.count==organ.count,text+"native "+key+" anchor count")
            surfaces+=1
    total+=count
    forms+=1

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var designs={}
    for key in Origin.KIN:designs[key]=Origin.design(key)
    for key in Wild.book.bestiary:designs[key]=Wild.book.bestiary[key].look
    designs["colossus"]=Epic.genome()
    for key in MIXED:
        var g=Origin.design("stalker")
        for trait_key in MIXED[key]:
            if trait_key=="mouth":g.form.mouth=MIXED[key].mouth
            else:g[trait_key]=MIXED[key][trait_key]
        designs["custom "+key]=Origin.Design.clean(g)
    for key in designs:
        for level in 3:inspect(designs[key],key,level)
    print("Facial integrity ",forms," meshes, ",surfaces," surfaces, ",total," vertices, ",checks," checks, ",failures," failures.")
    get_tree().quit(int(failures>0))
