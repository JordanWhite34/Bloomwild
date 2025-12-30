extends RefCounted

# Local coordinates of the highest point and two editable stations of each
# sculpt. The offsets follow the neutral Blender model, including structures
# that grow sideways. Y is the growth direction in the part's own frame.
const SPANS={
    "armor":[.256,0.,-.044,0.,-.086],"barbs":[.53,0.,-.03,0.,-.278],
    "bladder":[.403,.003,.006,.033,-.036],"branch":[1.321,.21,-.078,.251,-.235],
    "bristles":[.514,-.007,-.145,-.056,-.364],"earfin":[.669,.13,-.005,.179,-.138],
    "fang":[.482,.019,.021,.05,-.067],"feather":[.679,.007,-.114,.011,-.259],
    "feelers":[.679,.001,-.114,0.,.069],"fins":[.565,0.,-.204,0.,.029],
    "flippers":[.894,.003,-.179,0.,-.286],"flowers":[.209,0.,0.,0.,0.],
    "gems":[.49,.059,0.,.067,0.],"gills":[.192,0.,-.035,0.,-.037],
    "horns":[.763,0.,-.149,0.,-.206],"lure":[.683,.335,-.14,.418,.13],
    "plates":[.151,0.,-.012,0.,-.025],"plumes":[.849,.043,-.214,0.,-.374],
    "proboscis":[.924,0.,.203,.001,.167],"ram":[.851,.243,-.332,.327,-.305],
    "sails":[.568,0.,.037,0.,-.198],"scales":[.317,.013,-.101,.023,-.121],
    "spikes":[.474,-.015,-.244,-.039,-.199],"talon":[.371,0.,.08,0.,.266],
    "tendril":[.864,.099,-.116,.037,-.473],"tufts":[.333,.005,.002,-.002,-.009],
    "web":[.527,0.,.034,0.,.023]
}
const REGALIA=["horns","ram","branch","spikes","tufts","bristles","feather","plumes","feelers","flowers","earfin",
    "armor","plates","scales","barbs","gems","fang","talon","gills","fins","sails","flippers","web",
    "bladder","tendril","proboscis","lure"]
const LIMITS={
    "curveSide":["Middle side",-.79,.79,.0],"curveFore":["Middle bend",-.79,.79,.0],
    "endSide":["Tip side",-1.4,1.4,.0],"endFore":["Tip bend",-1.4,1.4,.0],
    "barrel":["Middle girth",.39,1.88,1.],"flare":["Tip girth",.18,2.14,1.],
    "coil":["Spiral",-2.28,2.28,.0],"hinge":["Middle height",.245,.755,.5]
}
const PRESETS={
    "Sweep":{"curveFore":-.119,"endFore":-.811,"barrel":.95,"flare":.482,"coil":.063},
    "Fork":{"curveFore":-.248,"curveSide":.311,"endSide":.478,"endFore":.241,"barrel":1.134,"flare":.777,"coil":-.573},
    "Sickle":{"curveSide":.024,"curveFore":.331,"endSide":.088,"endFore":.012,"barrel":.681,"flare":.369,"coil":.272},
    "Fan":{"curveSide":.17,"curveFore":-.193,"endSide":.23,"endFore":-.309,"barrel":1.382,"flare":1.781,"coil":-.241}
}

static func shell_key(kind:String)->String:
    if kind in ["strider","pincer"]:return "appendant_"+kind
    return ("regalia_" if kind in REGALIA or kind in ["maw","beaklet"] else "detail_")+kind

static func changed(item:Dictionary)->bool:
    for key in LIMITS:
        if absf(item.get(key,LIMITS[key][3])-LIMITS[key][3])>.00001:return true
    return false

static func preset(item:Dictionary,key:String):
    var values=PRESETS.get(key,{})
    for field in LIMITS:item[field]=values.get(field,LIMITS[field][3])

var height:float
var middle:Vector3
var tip:Vector3
var pull:Vector3
var peak:Vector3
var waist:float
var flare:float
var coil:float
var hinge:float
var active:bool

func _init(item:Dictionary):
    var row=SPANS[item.type]
    height=row[0]
    middle=Vector3(row[1],height*.5,row[2])
    tip=Vector3(row[3],height,row[4])
    active=changed(item)
    pull=Vector3(item.get("curveSide",.0),0.,item.get("curveFore",.0))*height
    peak=Vector3(item.get("endSide",.0),0.,item.get("endFore",.0))*height
    waist=log(item.get("barrel",1.))
    flare=log(item.get("flare",1.))
    coil=item.get("coil",.0)
    hinge=item.get("hinge",.5)-.5

# A stack of positively scaled transverse sections. Their positions interpolate
# both handle sites and the joint at the root stays fixed. The derivative is
# continuous at the middle and the joint, even when the two bends oppose.
# Return the image of p and the three columns of its Jacobian as a transform.
func map(p:Vector3)->Transform3D:
    if p.y<=.0 or not active:return Transform3D(Basis.IDENTITY,p)
    var y=p.y/height
    var before=y<=.5
    var u=2.*y if before else 2.*(y-.5)
    var q=clampf(u,0.,1.)
    var a=smoothstep(.0,1.,q)
    var da=12.*q*(1.-q)/height
    if not before:a=1.-a;da=-da
    var b=.5*u*u*(u-1.) if before else q*(.5+q*(2.-1.5*q))
    var db=u*(3.*u-2.)/height if before else (1.+8.*q-9.*q*q)/height
    var r=smoothstep(.0,1.,y)
    var dr=6.*y*(1.-y)/height if y<=1. else .0
    var base=middle*a+tip*b
    var tangent=middle*da+tip*db
    var axis=base+pull*a+peak*b
    var bend=tangent+pull*da+peak*db
    var radial=exp(waist*a+flare*minf(b,1.))
    var slope=waist*da+flare*(db if y<1. else .0)
    var rot=coil*r
    var c=cos(rot)*radial
    var s=sin(rot)*radial
    var x=Vector3(c,0.,-s)
    var z=Vector3(s,0.,c)
    var offset=(p.x-base.x)*x+(p.z-base.z)*z
    var dy=bend-tangent.x*x-tangent.z*z+slope*offset+coil*dr*Vector3(offset.z,0.,-offset.x)
    var delta=16.*hinge*y*(1.-y) if y<1. else .0
    dy.y=1.+delta*2.*(1.-2.*y)
    axis.y=p.y+delta*y*(1.-y)*height
    return Transform3D(Basis(x,dy,z),axis+offset)

func station(j:int)->Vector3:
    if j==0:return Vector3.ZERO
    return middle+pull+Vector3.UP*height*hinge if j==1 else tip+peak

func surface(p:Vector3,n:Vector3)->Vector3:
    return (map(p).basis.inverse().transposed()*n).normalized()

# A child placed on a coarse, flat vane follows its original triangle rather
# than an idealized smooth curve which could put it above the actual surface.
func triangle(guide:Dictionary)->Array:
    var data=Wild.mesh_data("fauna",shell_key(guide.key) if guide.get("regalia",false) else "detail_"+guide.key)
    var position=Vector3.ZERO
    var normal=Vector3.ZERO
    for i in 3:
        var id=int(guide.ids[i])
        if id>=data.count or id<0:return []
        var at=map(data.xyz[id])
        var n=at.basis.inverse().transposed()*data.norm[id]
        position+=at.origin*float(guide.mix[i])
        normal+=n.normalized()*float(guide.mix[i])
    if normal.length_squared()<.00001:return []
    return [position,normal.normalized()]
