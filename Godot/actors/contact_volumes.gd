extends RefCounted

# Small inscribed volumes follow the same model-space transforms as the
# skin. They cover cavities in indirect light that disappear when the
# enclosing geometry slips off screen, e.g. a leg in front of the chest.
const Frame=preload("res://actors/physique.gd")
const CAPACITY=18
var origin:=PackedVector3Array()
var anchor:=PackedVector3Array()
var radii:=PackedFloat32Array()
var placed:=PackedVector4Array()

func add(p:Vector3,b:Vector3,radius:float):
    origin.append(p)
    anchor.append(b)
    radii.append(radius)

func fit(r:Frame):
    placed.resize(CAPACITY)
    for u in [.229,.731]:
        var section:=r.section(u)
        add(Vector3(.0,section.y,section.z),r.binding("body",u),.965*minf(section.x,section.w))
    var collar:=r.throat_section(.523)
    add(Vector3(.0,collar.y,collar.z),r.binding("neck",.523),.956*minf(collar.x,collar.w))
    var vault:=r.skull(.389)
    add(r.head+Vector3(.0,vault.y,vault.x),Vector3(1.,1.,.0),.955*minf(vault.z,vault.w))
    var snout:=Vector3(.0,-.079,.467)
    var chin:=Vector3(.0,-.241,.454)
    if r.visor:
        snout=r.visor_point(Vector3(.0,.023,.513))
        chin=r.visor_point(Vector3(.0,-.255,.551))
    else:
        snout=r.snout_point(snout,r.custom_jaw)
        chin=r.snout_point(chin,r.custom_jaw,true)
    add(r.head+r.mouth_shift+snout*r.size,Vector3(1.,1.,.0),.177*r.size*sqrt(r.g.lipSize))
    add(r.head+r.mouth_shift+chin*r.size,Vector3(3.,3.,.0),.156*r.size*sqrt(r.g.jaw))
    for i in r.legs.size():
        var leg:=r.legs[i]
        if leg.off:continue
        var hip:Vector3=leg.hip
        var radius:float=(.221 if leg.rear else .184)*leg.thickness
        add(hip.lerp(leg.knee,.509),Vector3(6+i,6+i,0),radius*.937)
    if r.form.crown=="frills" and r.g.get("sensors","fans")=="feelers":
        for side in [-1.,1.]:
            var p:=r.point_on("head",.126,.57*side)
            var scale:=r.size*pow(r.g.crownSize,.861)
            add(p+Vector3(.021*side,.049,-.026)*scale,Vector3(1.,1.,.0),.082*scale)
    if r.g.earType!="none":
        for j in 2:
            add(r.ears[j]+Vector3(.0,.066,-.019)*r.size,Vector3(4+j,4+j,.0),.119*r.size*r.g.crownSize)
    # Limit the vertex cost on heavily ornamented bodies. Reserve a pair
    # together, starting at the most recently fitted part. Carrier transforms
    # include the user's actual offset, axis, side and nonuniform scale.
    for i in range(r.carriers.size()-1,-1,-1):
        var pair:Array=r.carriers[i]
        if radii.size()+pair.size()>CAPACITY:continue
        var radius:=.114
        match r.g.decorations[i].type:
            "strider","maw","armor","plates","pincer","beaklet":radius=.18
            "eyes","ram","branch","horns","gills","scales":radius=.148
            "feather","lure","talon","stalk","fang","feelers":radius=.064
        for holder in pair:
            var t:Transform3D=holder.transform
            var extent:=radius*sqrt(t.basis.x.length()*t.basis.z.length())
            var height:=minf(extent,radius*t.basis.y.length())
            add(t.origin+t.basis.y.normalized()*(height*.53),holder.binding,extent)

func upload(material:ShaderMaterial,pose:Array[Transform3D]):
    for i in radii.size():
        var b:=anchor[i]
        var p:=pose[int(b.x)]*origin[i]
        if b.z>.00001:p=p.lerp(pose[int(b.y)]*origin[i],b.z)
        placed[i]=Vector4(p.x,p.y,p.z,radii[i])
    material.set_shader_parameter("occluder",placed)
