extends RefCounted
const Joints=preload("res://simulation/appendages.gd")
const Shape=preload("res://simulation/part_shape.gd")

# Each site is stored in the space of its carrier mesh, bearing the
# carrier's local bone indices. The mesh can be mirrored, scaled or rebuilt
# at another LOD without changing that point. Only ancestors may be used.
static func triplet(v:Vector3)->Array:
    return [v.x,v.y,v.z]

static func vec(a:Array)->Vector3:
    return Vector3(a[0],a[1],a[2])

const SOCKETS={"organ":"Mouth","jaw":"Lower jaw","teeth":"Tooth","tusks":"Tusk","nose":"Nose",
    "nosebridge":"Bridge","lips":"Lip","cheeks":"Cheek","ears":"Ear","brows":"Brow","crown":"Crest",
    "dorsal":"Back plate","tailshield":"Tail scale","tailtip":"Tail tip","wings":"Wing","pads":"Pad","digits":"Claw","nape":"Mane"}
const PAIRS={4:5,5:4,26:27,27:26,38:39,39:38,40:41,41:40}
static func clean(site,child:int)->Dictionary:
    if not site is Dictionary:return {}
    if site.get("surface") in SOCKETS:
        var keys=site.get("ids")
        var factors=site.get("mix")
        var code=site.get("key")
        if not keys is Array or keys.size()!=3 or not factors is Array or factors.size()!=3:return {}
        if not code is String or code.length()>80:return {}
        var sum=.0
        for i in 3:
            var k=keys[i]
            var w=factors[i]
            if not (k is float or k is int) or not is_finite(k) or k<0 or k>200000 or k!=floor(k):return {}
            if not (w is float or w is int) or not is_finite(w) or w<-.01 or w>1.01:return {}
            sum+=w
        if absf(sum-1.)>.001:return {}
        return {"parent":-1,"surface":site.surface,"key":code,"mix":factors.duplicate(),"ids":keys.duplicate(),
            "flip":site.get("flip") is bool and site.flip}
    if child<=0:return {}
    var n=site.get("parent")
    if not (n is float or n is int) or not is_finite(n) or n<0 or n>=child or n!=floor(n):return {}
    var result={"parent":int(n),"flip":site.get("flip") is bool and site.flip}
    for field in ["at","normal","axis","weights"]:
        var v=site.get(field)
        if not v is Array or v.size()!=3:return {}
        for value in v:
            if not (value is float or value is int) or not is_finite(value) or absf(value)>9:return {}
        result[field]=v.duplicate()
    var normal=vec(result.normal)
    var axis=vec(result.axis)
    if minf(normal.length(),axis.length())<.71 or normal.cross(axis).length()<.6:return {}
    var on_web=site.get("guide") is Dictionary and site.guide.get("key")==Wild.Wings.Patagium.ORGAN
    if vec(result.at).length()>(5.21 if on_web else 3.831):return {}
    var guide=site.get("guide")
    if guide is Dictionary:
        var detail=guide.get("key")
        if detail in Shape.SPANS or detail in [Wild.Wings.Patagium.ORGAN,"appendant_strider","appendant_pincer"]:
            # Reuse the bounded three-index validation for skin contacts.
            var input={"surface":"organ","key":detail,"ids":guide.get("ids"),"mix":guide.get("mix")}
            var data=clean(input,0)
            if data:
                result.guide={"key":detail,"ids":data.ids,"mix":data.mix}
                if detail in Shape.REGALIA and guide.get("regalia") is bool and guide.regalia:
                    result.guide.regalia=true
    var contact=site.get("contact")
    if contact is Dictionary and contact.get("surface") in ["pads","digits"]:
        var safe=clean(contact,0)
        var prefix="sole_" if contact.surface=="pads" else "ungual_"
        if safe and safe.key.begins_with(prefix) and Joints.known_foot(safe.key):
            result.contact={"surface":safe.surface,"key":safe.key,"ids":safe.ids,"mix":safe.mix}
    return result

# A part and all its descendants move together. Neither is a legal
# mount while dragging, even when a ray hits them before reaching the skin.
static func subtree(decor:Array,root:int)->Dictionary:
    var branch={}
    if root<0 or root>=decor.size():return branch
    branch[root]=true
    for i in range(root+1,decor.size()):
        var parent=decor[i].get("site",{}).get("parent",-1)
        if branch.has(parent):branch[i]=true
    return branch

# Files and rigs store parents before children. When an earlier piece
# moves onto a newer one, keep both groups in their original internal
# order and remap the references. Also return the old-to-new index table
# for the frozen picking surface used throughout this drag.
static func place_last(decor:Array,branch:Dictionary)->Dictionary:
    var remap={}
    var ordered=[]
    for pass_ in [false,true]:
        for i in decor.size():
            if branch.has(i)!=pass_:continue
            remap[i]=ordered.size()
            ordered.append(decor[i])
    for i in ordered.size():
        var item=ordered[i]
        var site=item.get("site",{})
        if site.get("parent",-1)>=0:
            item.site=site.duplicate(true)
            item.site.parent=remap[site.parent]
        decor[i]=item
    return remap

static func remove(decor:Array,id:int):
    if id<0 or id>=decor.size():return
    var removed=decor[id]
    for item in decor:
        var site=item.get("site",{})
        if not site:continue
        if site.parent==id:
            item.zone=removed.zone
            item.u=removed.u
            item.angle=removed.angle
            item.site=removed.get("site",{}).duplicate(true)
        elif site.parent>id:site.parent-=1
    decor.remove_at(id)

static func mirror(at:Dictionary):
    if at.get("site"):
        at.site.flip=not at.site.flip

static func label(site:Dictionary,g:Dictionary)->String:
    if not site:return ""
    if site.has("surface"):return SOCKETS[site.surface]
    if site.parent>=g.decorations.size():return ""
    var kind=g.decorations[site.parent].type
    return str(site.parent+1)+"  "+Wild.book.ornamentNames.get(kind,"Part")

static func name(item:Dictionary,g:Dictionary,choices:Dictionary)->String:
    return label(item.site,g) if item.get("site") else choices.get(item.zone,"Trunk")

static func local_binding(bones:Dictionary,start:int)->Vector3:
    if start<0:return Vector3.ZERO
    var keys=bones.keys()
    keys.sort_custom(func(a,b):return bones[a]>bones[b])
    var first=keys[0]
    var second=keys[1] if keys.size()>1 else keys[0]
    var blend=.0 if first==second else bones[second]/maxf(.0001,bones[first]+bones[second])
    var weights=Vector3(first-start,second-start,blend)
    weights.x=clampf(weights.x,.0,7.)
    weights.y=clampf(weights.y,.0,7.)
    return weights

static func hit(carrier:Dictionary,handle:Dictionary,tri:int,data:Dictionary,w:Vector3,item:Dictionary)->Dictionary:
    var sample=Vector3.ZERO
    var normal=Vector3.ZERO
    var bones={}
    var idx:PackedInt32Array=data.indices
    for i in 3:
        var id=idx[tri+i]
        sample+=data.verts[id]*w[i]
        normal+=data.normals[id]*w[i]
        for j in 2:
            var offset=4*id+j
            var bone=data.bones[offset]
            bones[bone]=bones.get(bone,.0)+data.weights[offset]*w[i]
    var weights=local_binding(bones,carrier.start)
    var t:Transform3D=carrier.transform
    var site={"parent":handle.index,"flip":handle.flip,"weights":triplet(weights)}
    if carrier.has("chain"):
        var chain=carrier.chain
        var section=chain.section
        if section and tri>=section.first:
            var nail=section.nail_index>=0 and tri>=section.nail_index
            var start=section.nail_base if nail else section.base
            var name=("ungual_" if nail else "sole_")+chain.foot.sole+str(chain.foot.digits)
            site.contact={"surface":"digits" if nail else "pads","key":name,"mix":triplet(w),
                "ids":[idx[tri]-start,idx[tri+1]-start,idx[tri+2]-start]}
            t=chain.palm
        else:
            t=chain.frame(weights)
            if chain.first_vertex>=0:
                var ids=[]
                for i in 3:ids.append(idx[tri+i]-chain.first_vertex)
                site.guide={"key":chain.mesh_key,"ids":ids,"mix":triplet(w)}
    if carrier.has("patagium"):
        var ids=[]
        for i in 3:ids.append(idx[tri+i]-carrier.first)
        site.guide={"key":Wild.Wings.Patagium.ORGAN,"ids":ids,"mix":triplet(w)}
    if carrier.has("shape"):
        var raw=Wild.mesh_data("fauna",Shape.shell_key(carrier.kind))
        var keys=[]
        sample=Vector3.ZERO
        normal=Vector3.ZERO
        for i in 3:
            var index=idx[tri+i]-carrier.first
            keys.append(index)
            sample+=w[i]*raw.xyz[index]
            normal+=w[i]*raw.norm[index]
        site.guide={"key":carrier.kind,"ids":keys,"mix":triplet(w)}
        if carrier.kind in Shape.REGALIA:site.guide.regalia=true
        sample=t*sample
        normal=t.basis.inverse().transposed()*normal
    if carrier.has("eye"):t=carrier.eye.frame(weights)
    if normal.length_squared()<.01:normal=t.basis.y
    normal=(t.basis.transposed()*normal).normalized()
    var axis=Vector3.UP if absf(normal.y)<.9 else Vector3.BACK
    site.at=triplet(t.affine_inverse()*sample)
    site.normal=triplet(normal)
    site.axis=triplet(axis.slide(normal).normalized())
    return {"zone":item.zone,"u":item.u,"angle":item.angle,"site":site}

static func frame(sockets:Array,item:Dictionary,j:int,sculpt=null)->Array:
    var site:Dictionary=item.site
    var other=bool(j)!=site.flip
    var mirrored=sockets.size()==2
    var carrier=sockets[1 if other and mirrored else 0]
    var t:Transform3D=carrier.transform
    var local=vec(site.at)
    var normal=vec(site.normal)
    var axis=vec(site.axis)
    var weights=vec(site.weights)
    # Legacy membranes had a single rigid bone and a shorter span.
    if carrier.get("web",false) and site.get("guide",{}).get("key")==Wild.Wings.Patagium.ORGAN:
        local.y=clampf(local.y,.0,2.394)
        local.z=clampf(local.z,-1.473,.121)
        weights=Wild.Wings.web_bind(local,0)
    elif carrier.get("web",false) and weights.x==weights.y:
        local.y*=1.395
        local.z*=1.104
        weights=Wild.Wings.web_bind(local,0)
    if not mirrored and bool(j):
        local.x*=-1.
        normal.x*=-1.
        axis.x*=-1.
    # Sites from old lineages predate the moving web. Reconstruct their
    # local skin blend from the same neutral vertex coordinate.
    if carrier.has("paddle") and weights==Vector3.ZERO:
        weights=carrier.paddle.weights(local,0)
    var anchor=[]
    if sculpt and carrier.has("patagium") and site.get("guide",{}).get("key")==Wild.Wings.Patagium.ORGAN:
        anchor=carrier.patagium.contact(sculpt,site.guide)
    if carrier.has("chain"):
        var chain=carrier.chain
        var cap=site.has("contact")
        t=chain.palm if cap else chain.frame(weights)
        var exact=mirrored or not bool(j)
        var guide=site.get("guide",{})
        if not cap and exact and guide.get("key")==chain.mesh_key:
            anchor=chain.contact(guide)
        # Old hands used only joint 3. Re-seat their contacts on the
        # opposed fingers, or on a replacement foot, at the same point.
        var tip=weights.x>=3 and (weights.y>=3 or weights.z<.001)
        if not anchor and sculpt and (cap or tip and (chain.foot or not guide)):
            anchor=sculpt.fitted_mount(chain,site,t*local,exact)
    if carrier.has("shape") and carrier.shape.active:
        var mapped=carrier.shape.map(local)
        var contact=[]
        if site.get("guide",{}).get("key")==carrier.kind and (mirrored or not bool(j)):
            contact=carrier.shape.triangle(site.guide)
        local=contact[0] if contact else mapped.origin
        normal=contact[1] if contact else mapped.basis.inverse().transposed()*normal
        axis=mapped.basis*axis
    if carrier.has("eye"):
        if sculpt and weights==Vector3.ZERO:anchor=carrier.eye.legacy(sculpt,local)
        else:t=carrier.eye.frame(weights)
    var at=t*local
    var y=(t.basis.inverse().transposed()*normal).normalized()
    if anchor:
        at=anchor[0]
        y=anchor[1].normalized()
        weights=anchor[2]
    var z=(t.basis*axis).slide(y).normalized()
    if z.length_squared()<.001:z=(Vector3.UP if absf(y.y)<.93 else Vector3.BACK).slide(y).normalized()
    var x=y.cross(z).normalized()
    var orient=Basis(x,y,z)
    var sign_v=1 if j==0 else -1
    var rot=Basis.from_euler(Vector3(item.tilt,item.twist*sign_v,item.roll*sign_v))
    var bind:Vector3=carrier.binding
    if carrier.start>=0:
        bind=Vector3(carrier.start+clampi(roundi(weights.x),0,carrier.count-1),
            carrier.start+clampi(roundi(weights.y),0,carrier.count-1),clampf(weights.z,0,1))
    return [Transform3D(orient*rot,at),bind]

# A part on an inherited organ follows three vertices of its highest detail
# Blender mesh. This follows changes to the skull, bill length and paw size
# as well as motion of the articulated bones in play.
static func native_hit(section:Dictionary,leg:int,tri:int,data:Dictionary,w:Vector3,rig)->Dictionary:
    var ids=[]
    var p=Vector3.ZERO
    for k in 3:
        var index=data.indices[tri+k]
        ids.append(index-section.base)
        p+=w[k]*data.verts[index]
    var site={"parent":-1,"surface":section.surface,"key":section.key,"ids":ids,"mix":triplet(w),"flip":false}
    if leg>=0:
        var paw=rig.paw_transform(leg).affine_inverse()*p
        return {"zone":"foot"+str(leg),"angle":atan2(paw.x*(-1 if leg%2 else 1),paw.y-.121),
            "u":clampf((paw.z+.148)/.51,.001,.999),"site":site}
    if section.surface=="dorsal":
        var u=clampf(.5+.5*p.z/rig.half,.001,.999)
        var profile=rig.section(u)
        return {"zone":"body","angle":atan2(p.x/profile.x,(p.y-profile.y)/profile.w),"u":u,"site":site}
    if section.surface=="tailshield":
        var nearest=Vector3.ZERO
        var distance=INF
        var station=.0
        for i in 51:
            var u=float(i)/50.
            var origin=rig.caudal.point(u)
            var q=origin.distance_squared_to(p)
            if q>=distance:continue
            nearest=origin
            distance=q
            station=u
        var local=rig.caudal.axes(station).transposed()*(p-nearest)
        return {"zone":"tail","angle":atan2(local.x,local.y),"u":clampf(1.-station/.931,.001,.999),"site":site}
    if section.surface=="tailtip":
        var ray=rig.caudal.tip_frame().transposed()*(p-rig.tail[3])
        return {"zone":"tail","angle":atan2(ray.x,ray.y),"u":.013,"site":site}
    if section.surface=="wings":
        return {"zone":"body","angle":.727*signf(p.x),"u":.762,"site":site}
    return {"zone":"head","angle":atan2(p.x,p.y-rig.head.y),"u":clampf(.46+(p.z-rig.head.z)/rig.size,.014,.968),"site":site}

static func native_frame(sculpt,item:Dictionary,j:int)->Array:
    var site=item.site
    var key=site.surface
    var flip=bool(j)!=site.flip
    var leg=-1
    var r= sculpt.r
    if key in ["pads","digits"]:
        if not item.zone.begins_with("foot"):return []
        leg=int(item.zone[-1])^j
        if leg>=r.legs.size() or r.legs[leg].off:return []
        key+=str(leg)
        flip=false
    var section= sculpt.organs.get(key)
    if not section:return []
    if key=="wings" and section.key==Wild.Wings.ORGAN:
        if site.key=="wing_wings":site=Wild.Wings.new(r.g).old_site(sculpt,section,site)
        elif site.key==Wild.Wings.PREVIOUS:site=Wild.Wings.reindex(site,section)
    if not site or section.key!=site.key:return []
    if flip and section.key in [Wild.Wings.ORGAN,Wild.Wings.Patagium.ORGAN,"regalia_wing_fins","regalia_dorsal_petals"]:
        # Use the actual opposite shoulder and flank on asymmetric bodies.
        var width=section.count>>1
        var ids=[]
        for q in site.ids:
            var id=int(q)
            if id<0 or id>=section.count:return []
            ids.append(id+width if id<width else id-width)
        site=site.duplicate()
        site.ids=ids
        flip=false
    var p=Vector3.ZERO
    var n=Vector3.ZERO
    var weights={}
    for i in 3:
        var id=int(site.ids[i])
        if id<0 or id>=section.count:return []
        id+=section.base
        var amount=site.mix[i]
        p+=sculpt.verts[id]*amount
        n+=sculpt.normals[id]*amount
        for k in 2:
            var vertex=id*4+k
            var bone=sculpt.bones[vertex]
            if flip:bone=PAIRS.get(bone,bone)
            weights[bone]=weights.get(bone,.0)+sculpt.weights[vertex]*amount
    if n.length_squared()<.0001:return []
    if flip and key=="tailtip":
        # A whip, rudder or turned fan is seldom aligned with the body.
        var axis:Vector3=r.caudal.tip_frame().x
        p=r.tail[3]+(p-r.tail[3]).bounce(axis)
        n=n.bounce(axis)
    elif flip:
        p.x=-p.x
        n.x=-n.x
    var y=n.normalized()
    var z=(Vector3.BACK if absf(y.z)<.865 else Vector3.UP).slide(y).normalized()
    var x=y.cross(z).normalized()
    var mult=1 if j==0 else -1
    var t=Transform3D(Basis(x,y,z)*Basis.from_euler(Vector3(item.tilt,item.twist*mult,item.roll*mult)),p)
    var keys=weights.keys()
    keys.sort_custom(func(a,b):return weights[a]>weights[b])
    var a=keys[0]
    var b=keys[1] if keys.size()>1 else a
    return [t,Vector3(a,b,0. if a==b else clampf(weights[b]/maxf(.0001,weights[a]+weights[b]),0.,1.))]
