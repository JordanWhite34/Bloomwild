extends "res://tests/surface_lab.gd"
# Audit generated bodies in their true player meshes, with the intended
# proportions and silhouette, after sanitising like an imported design.
const Breed=preload("res://simulation/breeding.gd")
const SAMPLES=[
    ["stalker","grazer",3],["stalker","piper",1],["stalker","littoral",2],
    ["piper","stalker",0],["piper","drifter",4],["veil","stalker",5],
    ["veil","littoral",1],["littoral","dust",2],["littoral","stalker",4],
    ["littoral","glint",1],["dust","cinder",5],["dust","mippit",1],
    ["flint","horn",4],["flint","glint",1],["brist","leviathan",2],
    ["grazer","warden",0],["leviathan","veil",1],["redwind","sentinel",4],
    ["solstice","drifter",2],["pipkin","vesper",4],["warden","littoral",5],
    ["vesper","zephyr",3],["zephyr","drifter",4],["drifter","stalker",0],
    ["cinder","solstice",3],["glint","stalker",0],["stalker","ridgeback",4],
    ["drifter","piper",3],["ridgeback","veil",5],["nautil","sentinel",0],
    ["puffle","grazer",4],["mippit","brist",3],["sentinel","jet",4],
    ["jet","drifter",2],["horn","grazer",5],["veil","littoral",2]]
var total=0
var errors=0
var batch=0
func get_draft(key:String)->Dictionary:
    if key in Plans.KIN:return Plans.design(key)
    if key=="ridgeback":return Colossus.genome()
    return Frames.sculpt(key)

func mark(ok,label:String):
    total+=1
    if not ok:
        errors+=1
        print("FAIL ",label)

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var visual=DisplayServer.get_name()!="headless"
    var concise=not "audit" in args
    if visual:prepare()
    stamp=Time.get_ticks_msec()
    for n in SAMPLES.size():
        var s=SAMPLES[n]
        var id="%02d"%n
        if not "every" in args and visual and not id in args:continue
        var parent=get_draft(s[0])
        var donor=get_draft(s[1])
        var stages=[s[2]] if concise else [0,1,2,3,4,5]
        for slot in stages:
            var raw=Breed.combine(parent,donor,slot,7927872+n,.852)
            var creature=Design.clean(raw)
            var label=id+" "+s[0]+"/"+s[1]+" "+str(slot)
            mark(not creature.is_empty() and creature==Design.clean(creature),label+" valid")
            mark(creature.decorations==parent.decorations,label+" fittings")
            mark(creature.form.back==parent.form.back and creature.form.feet==parent.form.feet and creature.form.mouth==parent.form.mouth,label+" organs")
            var rig=preload("res://actors/physique.gd").new(creature)
            mark(rig.core.is_finite() and rig.head.is_finite(),label+" spine")
            var leg_ok=true
            for leg in rig.legs:
                if not leg.hip.is_finite():leg_ok=false
            mark(leg_ok,label+" limbs")
            if not visual:continue
            var model=times(creature,id)
            print(id," ",s[0],"+",s[1]," ",slot," ",creature.cranium," ",creature.form.mouth," ",creature.form.crown," ",creature.coatType," ",creature.dorsum)
            await shoot(id,model,"three",[-1.149,.145,.998],2.146)
            if "face" in args:await shoot(id,model,"head",[-.86,.123,.61],2.146)
    print("Crosses ",total," checks, ",errors," failures")
    get_tree().quit(0 if errors==0 else 1)

