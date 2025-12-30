extends RefCounted
# Type, broad relative and slight relative. A stable draw lets a player
# change their prevalence without reshuffling animals across saves.
const SHARES=[.485,.258,.257]
const NAMES=["Founder","Broad","Light"]
const Design=preload("res://simulation/designs.gd")
const Breeding=preload("res://simulation/breeding.gd")

static func sample(seed_value:float)->float:
    return fposmod(seed_value*291.48643+.27356,1.)

static func distribution(data:Dictionary)->Array:
    return data.get("mix",SHARES)

static func choose(data:Dictionary,factor:float)->int:
    var weights=distribution(data)
    return 0 if factor<weights[0] else 1 if factor<weights[0]+weights[1] else 2

static func member(base:Dictionary,data:Dictionary,form:int)->Dictionary:
    if not form:return base
    var tag=str(form)
    if data.has(tag):return data[tag]
    return Breeding.relative(base,form)

static func prevalence(data:Dictionary,samples:Array)->Array:
    var counts=[0,0,0]
    for factor in samples:
        counts[choose(data,factor)]+=1
    return counts

# The field guide depicts the living population. In a tie use the
# founder, then the broad relative. Empty territories use the intended mix.
static func representative(data:Dictionary,samples:Array)->int:
    var counts:=prevalence(data,samples) if samples else distribution(data)
    return counts.find(counts.max())

static func set_share(data:Dictionary,form:int,part:float):
    var weights=distribution(data).duplicate()
    var a=(form+1)%3
    var b=(form+2)%3
    # Keep the ratio of the other two groups, including when one is absent.
    var den=weights[a]+weights[b]
    var carry=.5 if den<.00001 else clampf(weights[a]/den,0.,1.)
    weights[form]=clampf(part,0.,1.)
    weights[a]=(1.-weights[form])*carry
    weights[b]=(1.-weights[form])*(1.-carry)
    data.mix=weights

static func clean(id:String,data)->Dictionary:
    var valid={}
    if not data is Dictionary:return valid
    for tag in ["1","2"]:
        var source=data.get(tag)
        if not source is Dictionary or not source.get("form") is Dictionary:continue
        var g=Design.clean(source)
        if not g:continue
        g.foundation=id
        valid[tag]=g
    var mix=data.get("mix")
    if mix is Array and mix.size()==3:
        var sum=.0
        for value in mix:
            if not (value is int or value is float) or not is_finite(float(value)) or value<0 or value>1.00001:return valid
            sum+=value
        if sum>.00001:
            var fixed=[]
            var same=true
            for i in 3:
                fixed.append(float(mix[i])/sum)
                if not is_equal_approx(fixed[i],SHARES[i]):same=false
            if not same:valid.mix=fixed
    return valid

