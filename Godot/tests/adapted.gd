extends "res://tests/surface_lab.gd"
const Coast=preload("res://simulation/frontier.gd")
const Frame=preload("res://actors/physique.gd")
const Kin=preload("res://simulation/lineage.gd")
var count=0
var failures=0

func verify(tag:String,valid:bool):
    count+=1
    if not valid:
        print("FAIL ",tag)
        failures+=1

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var visual=DisplayServer.get_name()!="headless"
    if visual:prepare()
    stamp=Time.get_ticks_msec()
    for id in Coast.PROFILES:
        if visual and not "every" in args and not id in args:continue
        var ref=Coast.PROFILES[id]
        var g=Coast.adapt(id)
        verify(id+" valid",g==Design.clean(g))
        verify(id+" same",g==Coast.adapt(id))
        verify(id+" body plan",not g.foundation.is_empty() and g.foundation==id)
        verify(id+" inherited",Coast.inherited(id)!=Coast.source(ref.stock))
        if id in Wild.book.bestiary:verify(id+" in book",g==Frames.sculpt(id))
        print(id," ",g.cranium," ",g.form.mouth," ",g.form.crown," ",g.coatType," ",g.dorsum," ",g.pupil," ",g.form.feet," ",g.form.back," ",g.gait," ",g.decorations.size()," additions")
        for part in g.decorations:
            verify(id+" handles",part.type in Wild.book.features and (part.type not in Design.Parts.OPTIONS or Design.Parts.shop_name(part.type) in Wild.book.parts))
        for form in 3:
            var rel=Kin.member(g,{},form)
            var anatomy=Frame.new(rel)
            var label=id+["","-broad","-light"][form]
            verify(label+" stable",rel==Design.clean(rel))
            verify(label+" genome",rel.form==Kin.member(g,{},form).form)
            verify(label+" finite",anatomy.core.is_finite() and anatomy.head.is_finite() and anatomy.length_factor>.05)
            for leg in anatomy.legs:
                verify(label+" limbs",leg.hip.is_finite())
            if not visual or (form!=0 and not "family" in args):continue
            var model=times(rel,label)
            await shoot(label,model,"three",[-1.161,.147,1.012],2.146)
            if "front" in args:await shoot(label,model,"front",[-.615,.073,1.057],2.146)
            if "face" in args:await shoot(label,model,"head",[-.788,.109,.617],2.146)
            if "back" in args:await shoot(label,model,"back",[-2.771,.274,.863],2.146)
    print("Regional species ",count," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
