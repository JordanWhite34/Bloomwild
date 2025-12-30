extends "res://tests/flexion.gd"
# Deliberately overbuilt, undersized and mixed joints. Use the same
# finite, static and deformed skin bounds as the usual walking forms.
# --qa stress one-side hind checks the original 96 rear-leg cases.
# --qa stress checks all ground-bearing limbs at three resolutions.
# Add alternate for twice as many poses with the same total allowance.
const Origin=preload("res://simulation/founders.gd")
const Joint=preload("res://simulation/appendages.gd")
const Stock=preload("res://simulation/stock.gd")

func check_leg(a,builder,label:String,limb:int):
    if a.r.legs[limb].hand or ("hind" in args and limb>=2):return
    super.check_leg(a,builder,label,limb)

func _ready():
    var variants={}
    if "roster" in args:
        var stock=Stock.new()
        for id in Origin.KIN:variants[id]=Origin.design(id)
        for id in Wild.book.bestiary:
            for k in (3 if "family" in args else 1):variants[id+str(k)]=stock.member(id,k)
        variants.epic=Colossus.genome()
        for id in Origin.Plans.FORMS:
            if not id in variants:variants[id]=Origin.Plans.sculpt(id)
    var stress:bool="stress" in args or not "roster" in args
    if stress:
        var plans=["piper","redwind","reed","jet","zephyr","mippit","stalker","flint","sable","veil","cinder","kite"]
        var rng=RandomNumberGenerator.new()
        rng.seed=828707
        for i in 96:
            var id=plans[i%plans.size()]
            var g=Origin.Plans.sculpt(id)
            var alt=floori(i/12.)
            for j in g.joints:
                if alt in [0,1,2,4,6]:j.sole="bird"
                j.digits=2+rng.randi_range(0,2)
                for k in Joint.RANGES:
                    var range_j=Joint.RANGES[k]
                    j[k]=range_j[1] if alt==0 else range_j[2] if alt==1 else range_j[1+rng.randi_range(0,1)] if alt==2 else rng.randf_range(range_j[1],range_j[2])
            if alt in [0,2,6,7]:g.coatType="plumage"
            for k in ["frontLength","backLength","stance","legAngle","hock","pawSize","toeSpread","limb"]:
                g[k]*=rng.randf_range(.53,1.66)
            variants[id+"-"+str(i)]=Design.clean(g)
    for id in variants:
        if "only" in args and not id in args:continue
        var g=variants[id]
        for level in 3:inspect(g,id,level)
    if not "only" in args and stress:
        verify(exercised>=288 and tested>=5400000,"min/max leg coverage")
    finish()
