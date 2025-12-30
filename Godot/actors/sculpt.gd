extends RefCounted
const Insertions=preload("res://actors/insertions.gd")
const Muzzle=preload("res://actors/muzzle.gd")
const Eye=preload("res://actors/placed_eye.gd")
const Fit=preload("res://actors/fitted_limb.gd")
const Parts=preload("res://simulation/parts.gd")
const Grafts=preload("res://simulation/grafts.gd")
const Design=preload("res://simulation/designs.gd")
const WaterOrgan=preload("res://actors/water_organs.gd")
const Armament=preload("res://actors/armament.gd")
const Sensilla=preload("res://actors/sensilla.gd")
const Carapace=preload("res://actors/carapace.gd")
const Vibrissae=preload("res://actors/vibrissae.gd")
const Orbit=preload("res://actors/orbit.gd")
const Groom=preload("res://actors/groom.gd")
const Myology=preload("res://actors/myology.gd")
const FEEDING=["sip","croc","beak","nut","pick","sieve","borer","shears","raker"]
const Physique=preload("res://actors/physique.gd")
const INK=Vector3(.084,.078,.113)
const BONE=Vector3(.89,.779,.594)
const HIGH=0
const MED=1
const LOW=2
const RIGHT=Vector3.RIGHT
const UP=Vector3.UP
const FRONT=Vector3.BACK
var r:Physique
var g:Dictionary
var f:Dictionary
var lod:int
var coat:Vector3
var belly:Vector3
var accent:Vector3
var dark:Vector3
var iris:Vector3
var rng=RandomNumberGenerator.new()
var verts=PackedVector3Array()
var normals=PackedVector3Array()
var colors=PackedColorArray()
var rest=PackedFloat32Array()
var atlas=PackedFloat32Array()
var indices=PackedInt32Array()
var bones=PackedInt32Array()
var weights=PackedFloat32Array()
var marks:Array=[]
var surfaces:Array=[]
var organs={}
var anchor_source
var fitted_sources={}
var fitting_only=false
var fur_end:int
var fur_uv=PackedVector2Array()
var body_end:int
var blades:=PackedInt32Array()
var mandibles:=Vector2i.ZERO
var first_row:int
var head_row:int
var ring_size:int
var body_sections:int
var ring_config:Array=[]
var shoulder_depth:=PackedFloat32Array()

func run(model:Dictionary,level:int=0,fitting:bool=false,arrays_only:bool=false,held_count:int=1)->Dictionary:
    g=model
    f=g.form
    lod=level
    r=Physique.new(model)
    rng.seed=580117
    coat=Wild.color3(f.coat)
    belly=Wild.color3(f.belly)
    accent=Wild.color3(f.accent)
    iris=Wild.color3(g.iris)
    dark=coat.lerp(INK,.566)
    if not fitting:
        trunk()
        body_end=verts.size()
        surfaces.append({"part":0,"begin":0,"end":body_end,"first":0,"triangles":indices.size()})
        for i in r.legs.size():leg(i)
        if g.coatType=="fur":Groom.new(self).grow()
        if g.coatType=="plumage" and g.quills>.048 and g.maneDensity>.034:
            preload("res://actors/pennons.gd").new(self).grow()
        head()
        dorsal()
        if g.get("bracers",false) and f.back=="plates":Armament.new(self).grow()
        tail_tip()
    fitting_only=fitting
    for i in g.decorations.size():
        decoration(i,fitting and i<g.decorations.size()-held_count)
    if not fitting and (mandibles.y>0 or not marks.is_empty()):Insertions.new(self).dress()
    if not shoulder_depth.is_empty():Physique.Fascia.feather(self)
    var a=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=verts
    if not fur_uv.is_empty():
        fur_uv.resize(verts.size())
        a[Mesh.ARRAY_TEX_UV]=fur_uv
    a[Mesh.ARRAY_NORMAL]=normals
    a[Mesh.ARRAY_COLOR]=colors
    a[Mesh.ARRAY_BONES]=bones
    a[Mesh.ARRAY_WEIGHTS]=weights
    a[Mesh.ARRAY_INDEX]=indices
    a[Mesh.ARRAY_CUSTOM0]=rest
    a[Mesh.ARRAY_CUSTOM1]=atlas
    var info={"rig":r,"arrays":a,"handles":marks,"surfaces":surfaces,
        "verts":verts.size(),"polys":indices.size()/3,"lod":lod}
    if lod==HIGH:
        info.data={"verts":verts,"normals":normals,"indices":indices,"atlas":atlas,"rest":rest,"bones":bones,"weights":weights}
    return info if arrays_only else assemble(info)

# The workshop publishes vertex buffers on the main thread. The field may
# also assemble a unique, unshared ArrayMesh before returning from its job.
# A job hands back packed vertex arrays, sockets and an immutable rest rig.
static func assemble(info:Dictionary)->Dictionary:
    var mesh=ArrayMesh.new()
    # Mark the geometry before any live paint or slider edits can touch
    # its recipe. Only matching high detail meshes can leave the editor.
    if info.lod==HIGH:mesh.set_meta("blueprint",Wild.recipe_key(info.rig.g))
    if info.rig.g.form.back=="wings":
        mesh.set_meta("wing_surface",Wild.Wings.Patagium.ORGAN if info.rig.patagia else Wild.Wings.ORGAN)
    var fmt=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,info.arrays,[],{},fmt)
    info.erase("arrays")
    info.mesh=mesh
    return info

func put(p:Vector3,n:Vector3,c:Vector3,bind:Vector3,layer:float=0.0,u:float=0.0,sn:float=0.0,cn:float=1.0,shine:float=0.0)->void:
    verts.append(p)
    normals.append(n)
    colors.append(Color(c.x,c.y,c.z,1))
    rest.append(p.x);rest.append(p.y);rest.append(p.z);rest.append(layer)
    atlas.append(u);atlas.append(sn);atlas.append(cn);atlas.append(shine)
    bones.append(int(bind.x));bones.append(int(bind.y));bones.append(0);bones.append(0)
    weights.append(1-bind.z);weights.append(bind.z);weights.append(0);weights.append(0)

func row_indices(base:int,n:int,rows:int,flip=false)->void:
    for j in rows-1:
        var begin=base+n*j
        for i in n:
            var a=begin+i
            var b=begin+(i+1)%n
            if not flip:
                indices.append(a);indices.append(b);indices.append(a+n)
                indices.append(a+n);indices.append(b);indices.append(b+n)
            else:
                indices.append(a);indices.append(a+n);indices.append(b)
                indices.append(b);indices.append(a+n);indices.append(b+n)

func row_normals(base:int,n:int,rows:int,reverse=false,bevel=false)->void:
    var sign_factor=-1.0 if reverse else 1.0
    for j in rows:
        var begin=base+n*j
        var prev=begin-n if j else begin
        var next=begin+n if j+1<rows else begin
        for i in n:
            if bevel:
                # At the narrow return of an overlapping horn plate, the
                # wall and face have very different tessellation lengths.
                # Bisect both angles so the long chord across the face
                # never dominates the normal on the shorter rolled lip.
                var p:Vector3=verts[begin+i]
                var along:Vector3=(verts[next+i]-p).normalized()+(p-verts[prev+i]).normalized()
                var left:Vector3=p-verts[begin+(i+n-1)%n]
                var right:Vector3=verts[begin+(i+1)%n]-p
                var edge_a:Vector3=along.cross(left).normalized()
                var edge_b:Vector3=along.cross(right).normalized()
                normals[begin+i]=(edge_a+edge_b).normalized()*sign_factor
            else:
                var along=verts[next+i]-verts[prev+i]
                var across=verts[begin+(i+1)%n]-verts[begin+(i+n-1)%n]
                normals[begin+i]=along.cross(across).normalized()*sign_factor

func skin_tint(t:float,cn:float,facial:Vector4)->Vector3:
    var ink=coat.lerp(dark,.149*cn+.094)
    ink=ink.lerp(belly,Wild.smooth(-.18,-.73,cn)*.92)
    ink=ink.lerp(dark,.967*facial.z)
    var canthus=exp(-((t-.34+.022*cn)*(t-.34+.022*cn)*187+(cn-.166)*(cn-.166)*12))
    var malar=exp(-((t-.467+cn*.19)*(t-.467+cn*.19)*418+(cn+.038)*(cn+.038)*8))
    if g.vision!="blind":ink=ink.lerp(INK,(.553*canthus+.516*malar)*(.37 if g.vision=="cyclops" else 1.))
    ink=ink.lerp(belly,.234*facial.w)
    if f.mouth=="beak" and t>.568:ink=accent.lerp(BONE,.24-.31*cn)
    elif t>.731:ink=ink.lerp(dark,smoothstep(.731,.89,t)*.72)
    return ink

func ring(center:Vector3,radii:Vector2,layer:String,t:float,bind:Vector3,u:float,pitch=0.0,orientation=Basis.IDENTITY):
    var move=orientation if layer=="tail" else Basis(Vector3.RIGHT,-pitch)
    var station:float=(t-.088)/.912 if layer=="head" else 1.-t/.931 if layer=="tail" else t
    var rib=exp(-(t-.583)*(t-.583)*44)
    var shoulder=exp(-(t-.807)*(t-.807)*55)
    var pelvis=exp(-(t-.187)*(t-.187)*62)
    for i in ring_size:
        var angle=TAU*i/ring_size
        var sn=sin(angle)
        var cn=cos(angle)
        var x=sn*radii.x
        var y=cn*radii.y
        var ink=coat.lerp(dark,.149*cn+.094)
        if layer=="body":
            bind=r.torso_binding(t,sn,cn)
            var muscle=Myology.barrel(t,sn,cn)
            x*=muscle.x
            y=y*muscle.y+muscle.z
            ink=ink.lerp(dark,.392*clampf((cn-.13)*1.2,0,1))
            ink=ink.lerp(belly,.956*Wild.smooth(-.291,-.711,cn+.042*sin(18*t)))
            # Paint settles in the flank hollow, tanned muscle catches
            # the light. Keep the transition soft across the body chart.
            var shelter=.047*sin(t*41.+cn*3.4)*rib*absf(sn)-.132*(shoulder+pelvis)*absf(sn)
            ink*=clampf(1.+shelter+.372*(muscle.x-1.),.714,1.143)
        elif layer=="neck":
            var flesh=Myology.neck(t,sn,cn,r.colossus,r.throat_relief)
            x*=flesh.x
            y*=flesh.y
            var sac=r.hyoid.planar(t,sn,cn)
            x+=sac.x
            y+=sac.y
            bind=r.hyoid.binding(t,cn)
            var bridge=smoothstep(.0,.832,t)
            ink=ink.lerp(dark,.382*clampf((cn-.13)*1.2,0,1)*(1.-bridge))
            ink*=clampf(1.-.06*sin(PI*t)+.843*(flesh.x-1.),.811,1.142)
            ink=ink.lerp(belly,Wild.smooth(lerpf(-.291,-.18,bridge),lerpf(-.711,-.73,bridge),cn)*(.956-.036*bridge))
            ink=r.hyoid.color(ink,sac.z,accent,belly)
        elif layer=="head":
            var facial=r.facial_planes(t,sn,cn)
            var shape:=r.cranial_skin(t,sn,cn,Vector4(.0,.0,radii.x,radii.y),facial)
            x=shape.x
            y=shape.y
            bind=r.jaw_binding(t,cn)
            ink=skin_tint(t,cn,facial)
        else:
            var chord=r.caudal.cross_section(t,sn,cn)
            x*=chord.x
            y=y*chord.y+chord.z
            var rump=ink.lerp(dark,.392*clampf((cn-.13)*1.2,0,1))
            rump=rump.lerp(belly,.956*Wild.smooth(-.291,-.711,cn))
            rump*=1.-.0127*absf(sn)
            ink*=clampf(.967+.816*(chord.x-1.),.801,1.091)
            ink=ink.lerp(belly,Wild.smooth(-.294,-.719,cn)*Wild.smooth(1,.12,t))
            ink=ink.lerp(dark,.187+.257*t)
            if t>.73:ink=ink.lerp(accent,smoothstep(.74,.96,t)*.548)
            elif t<.182:ink=rump.lerp(ink,smoothstep(.0,.182,t))
            if r.caudal.kind=="rudder" and t>.224:
                var main:=.5+.5*cos(TAU*r.caudal.ray(t,cn))
                var pennant:float=smoothstep(.239,.544,t)*(1.-smoothstep(.947,1.,t))
                var field:float=smoothstep(.203,.566,absf(cn))
                var rim:float=smoothstep(.892,.994,absf(cn))
                var ray:float=main*main
                var edge:float=absf(cn)-.278
                var line:=Myology.hill((edge+.067)*14.21)
                var through:=Myology.hill((edge-.047)*17.62)
                var vane:=coat.lerp(belly,.374).lerp(accent,.289)
                var shaft:=ink.lerp(vane,.459*field+.148*line)
                shaft*=.992+.187*line-.27*through+field*(.334*ray-.137)+.17*rim
                ink=ink.lerp(shaft,pennant)
        var scale=1+.016*sin(57.31*x+center.y*15.669)*sin(41.65*y+31.17*center.z)
        var point=r.skin_sample(layer,station,sn,cn,center,move*Vector3(x,y,0))
        put(point,UP,ink*scale,bind,1,u,sn,cn)
    ring_config.append([u,bind,layer,t])

func trunk():
    ring_size=[72,30,14][lod]
    body_sections=[82,36,17][lod]
    var t_count:int=[64,24,12][lod]
    var profile=r.caudal
    if profile.stub:t_count=[13,9,6][lod]
    for j in range(t_count,0,-1):
        var t=float(j)/t_count
        ring(profile.point(t),profile.radii(t),"tail",t,r.binding("tail",1-t/.931),.299*(1-t),.0,profile.axes(t))
    first_row=ring_config.size()
    for i in body_sections+1:
        var u=float(i)/body_sections
        var s=r.section(u)
        ring(Vector3(0,s.y,s.z),Vector2(s.x,s.w),"body",u,r.binding("body",u),.299+.406*u)
    var neck_rings:int=[38,17,8][lod]
    for j in range(1,neck_rings+1):
        var t=float(j)/neck_rings
        var h=r.throat_section(t)
        var bind=r.binding("neck",t)
        ring(Vector3(0,h.y,h.z),Vector2(h.x,h.w),"neck",t,bind,.705+.09*t,-r.throat_pitch(t))
    head_row=ring_config.size()-1
    var head_rings:int=[68,28,13][lod]
    for j in range(1,head_rings+1):
        var t=float(j)/head_rings
        var u=.088+.912*t
        var h=r.skull(u)
        ring(r.head+Vector3(0,h.y,h.x),Vector2(h.z,h.w),"head",u,Vector3(1,1,0),.795+.205*t)
    row_indices(0,ring_size,ring_config.size())
    row_normals(0,ring_size,ring_config.size())
    shoulder_depth.resize((body_sections+1)*ring_size)
    shoulder_depth.fill(1.)
    # Close the distal ring, which can be seen on a brush, a turned
    # whip or a broad rudder with the detachable fan removed.
    var tip=profile.point(1.)
    var end=-profile.axes(1.).z
    var middle=verts.size()
    var dye=colors[0]
    put(tip+end*.003,end,Vector3(dye.r,dye.g,dye.b),r.binding("tail",1.-1./.931),1.,.0,.0,1.)
    for j in ring_size:
        indices.append((j+1)%ring_size)
        indices.append(j)
        indices.append(middle)

# Sockets are mirrored, including the muscle and tendon parameters.
# The second leg reuses only the unpainted radial relief of the first.
# The sculpt field, pose, weights, radii and pigments stay independent.
var leg_relief=PackedVector3Array()
var relief_leg:=-1

func leg(i:int):
    var l:Dictionary=r.legs[i]
    if l.off:return
    var rear:bool=l.rear
    var foot:Vector3=l.foot
    var girth=(.221 if rear else .184)*l.thickness
    var range_of_motion:=Myology.span_for(l)
    var bare:bool=r.exposed(l)
    var keratin:=belly.lerp(accent,.484).lerp(coat,.198)
    var rows=r.leg_rings[i].duplicate()
    var splayed:bool=absf(l.knee.x-l.hip.x)>l.upper*.72
    if lod==HIGH:
        var fine=[]
        for j in rows.size()-1:
            fine.append(rows[j])
            for k in [1./3.,2./3.]:fine.append(r.limb_band(i,j,k))
        fine.append(rows.back())
        rows=fine
    elif lod==MED:
        # Avoid a collapsed triangle on the inside of a folded elbow.
        # Keep a guide at the gluteal crest or on a splayed upper arm.
        if l.hand:rows.remove_at(7)
        if splayed:rows.insert(5,r.limb_band(i,4,.419))
        if l.rear and absf(l.heel.z-l.knee.z)>l.lower*.91:
            rows.insert(11,r.limb_band(i,10,.433))
        if l.rear:rows.insert(1,r.limb_band(i,0,.689))
    var n:int=[36,16,10][lod]
    # A low, splayed arm places the widest folds beside the principal
    # axes. Stagger the coarse facets so they straddle the folds, keeping
    # both sides mirrored about the same anatomical bearing.
    var offset:=.0
    if lod!=HIGH and splayed:
        offset=.292*l.side
        n=14
    if lod==LOW:
        # Angular reach and a folded shin require different guide rings.
        # Both sets sample the same editable rest curve as the close mesh.
        var acute:bool=l.rear and l.lower>.43 and absf(l.heel.z-l.knee.z)>.38
        for j in [18,16,10,7,5,2]:
            if splayed and j in [2,5]:continue
            if acute and j in [5,7]:continue
            rows.remove_at(j)
        if splayed:rows.insert(5,r.limb_band(i,4,.419))
        elif acute:n=9
    var begin=verts.size()
    var tri0=indices.size()
    var bind:Vector3
    var paired:=i%2==0 and n%2==0
    var mirrored:bool=not paired and relief_leg==i-1 and leg_relief.size()==rows.size()*n
    var origin:=0
    if paired:
        leg_relief.resize(rows.size()*n)
        relief_leg=i
    # Paint follows the anatomical joint parameter. The fine coat follows
    # arc length down the shaft, independent of ring spacing near a bend.
    var along=.0
    var previous=rows[0]
    for row in rows:
        var dr=(row[1]-previous[1]).length()*girth*.657
        along+=sqrt(previous[0].distance_squared_to(row[0])+dr*dr)
        previous=row
        var hue:float=row[4]
        var section=r.limb_section(i,hue)
        bind=row[2]
        bind.z=row[3]
        var top=Wild.smooth(.492,.174,hue)
        var taper=.866*smoothstep(.354,.83,hue)+.215*(1-hue)
        var above_heel=smoothstep(.53,.61,hue)*Wild.smooth(.737,.61,hue)
        var ankle:=range_of_motion.x*Myology.hill((hue-.638)*16.)
        var hock:=Myology.hill((hue-.637)*26.71)
        var scute:=smoothstep(.461,.743,hue) if bare else .0
        for j in n:
            var a=TAU*(j+offset)/n
            var sn=sin(a)
            var c=cos(a)
            var shape:Vector3
            if mirrored:shape=leg_relief[origin+j]
            else:
                shape=Myology.limb(hue,l.side*c,sn,rear,range_of_motion,l.rail,l.fan)
                if paired:leg_relief[origin+(n+n/2-j)%n]=shape
            var tint=coat.lerp(belly,.137*(1-l.side*c)).lerp(dark,taper)
            var landmark:float=.31*(shape.x-1.)+.123*(shape.y-1.)
            var exposed:=ankle*maxf(.0,l.side*c)
            var tint_value:float=1.-.046*above_heel+.036*top-shape.z+landmark+.038*exposed
            if bare:
                # A short cuff of contour feathers thins above the shank.
                # Bleached ridges fade into the toe bed at the last joint.
                var ivory:float=.567+.098*sn+.083*absf(c)+.051*hock
                tint=tint.lerp(keratin*ivory,scute*(.806+.143*hock))
                tint_value+=scute*(.117*maxf(.0,sn)+.061*hock)
                tint_value*=1.-.226*smoothstep(.789,.904,hue)
            tint*=clampf(tint_value,.613,1.249)
            var p=r.limb_skin(i,row,section,-l.side*sn,l.side*c,shape)
            put(p,UP,tint,bind,2.0+i,hue,-l.side*sn,l.side*c,.01+.02*along)
        origin+=n
    if not paired:
        leg_relief.clear()
        relief_leg=-1
    # Downward oriented ring, X by Z, viewed from above.
    row_indices(begin,n,rows.size(),true)
    row_normals(begin,n,rows.size(),true)
    if lod==HIGH:
        # Radius and ulna stay distinct across the shaft. A broader
        # tangent along the limb softens the shading at flexion creases.
        var near=normals.slice(begin,begin+n*rows.size())
        for k in range(2,rows.size()-2):
            var t:float=rows[k][4]
            var soft=.226+.184*Myology.hill((t-.363)*10.)+.211*Myology.hill((t-.645)*11.)
            for h in n:
                var at=k*n+h
                var span=near[at-n]+near[at+n]+.389*(near[at-2*n]+near[at+2*n])
                var norm:Vector3=near[at]
                if norm.dot(span)>.001:normals[begin+at]=norm.lerp(span.normalized(),soft).normalized()
    Physique.Fascia.junction(self,l,begin,n,int(rows.size()*.441))
    if lod!=HIGH:angular_normals(begin,n,rows.size())
    surfaces.append({"part":i+1,"columns":n,"begin":begin,"end":verts.size(),"first":tri0,"triangles":indices.size()-tri0})
    if lod!=LOW:carpus(r.paw_transform(i),l,bare,verts.size()-n*(13 if lod==HIGH else 5),true)
    pads_for(i)

# A common tangent bridges shaft and metacarpal without welding their
# islands. Sample both pieces in the same ankle space. Doing this even on
# isolated palms keeps the workshop and offscreen graft frames identical.
func carpus(t:Transform3D,l:Dictionary,bare:bool,first:int,shaft:bool=false,raw:=PackedVector3Array()):
    var hand:bool=l.hand
    var bird:bool=l.sole=="bird"
    var hoof:bool=l.sole=="hoof"
    var width:=.09 if hand else .096 if bird else .117 if hoof else .146 if r.colossus else .121
    var depth:=.079 if hand else .105 if bird else .127 if hoof else .157 if r.colossus else .141
    var inv:=t.affine_inverse()
    var basis:=inv.basis.transposed()
    var shade:=dark.lerp(coat,.194)
    if bare:shade=belly.lerp(accent,.484).lerp(coat,.198)*.569
    var dye:=Color(shade.x,shade.y,shade.z)
    var limit:=.671 if shaft else .889
    if lod!=HIGH:limit*=.538
    var local:=not raw.is_empty()
    var heel:=.197 if bird else .038
    var cut:=.09 if hand else .276 if r.colossus else .215
    for j in range(first,verts.size()):
        var p:Vector3=raw[j-first] if local else inv*verts[j]
        if p.z>cut:continue
        # Raking scutes and the web between spread toes keep their
        # own contours even when the wrist sits far forward.
        if not shaft and (rest[4*j+3]<.0 or atlas[4*j+3]>.089):continue
        var band:float
        var u:float
        var v:float
        var axis:Vector3
        if hand:
            # In an opposed hand the two tendons extend along +Z.
            if p.z<-.153:continue
            band=smoothstep(-.153,-.091,p.z)*(1.-smoothstep(.017,.09,p.z))
            u=(p.x-.121*p.z)/width
            v=(p.y-.111)/depth
            axis=Vector3(u,v,.119*u-.118)
        else:
            if p.y<.033 or p.y>.353:continue
            u=(p.x+heel*(p.y-.104))/width
            v=(p.z+.009+.157*(p.y-.104))/depth
        var radius:=u*u+v*v
        if radius>2.671 or radius<.127:continue
        if not hand:
            band=smoothstep(.033,.089,p.y)*(1.-smoothstep(.237,.353,p.y))
            # Rise over the front of the hock. The flatter rear face
            # follows the Achilles as it enters the heel cushion.
            var slope:=.216+.167*v+.639*smoothstep(.029,.181,p.z)
            slope+=.162*(1.-smoothstep(.131,.294,p.y))
            if hoof:
                # Around a split hoof the tangent meets the coronet,
                # never the inward-facing walls below the hairline.
                slope+=.338
                band*=smoothstep(.096,.181,p.y)
            axis=Vector3(u,slope,v)
        band*=smoothstep(.127,.486,radius)*(1.-smoothstep(1.391,2.671,radius))
        var target:=(basis*axis).normalized()
        var normal:Vector3=normals[j]
        var grade:=normal.dot(target)
        # A sharply folded or rolled wrist should keep its original
        # undersurface. Only the aligned skin is continuous here.
        var cover:=band*limit*smoothstep(.091,.494,grade)
        if cover>.001:normals[j]=normal.lerp(target,cover).normalized()
        colors[j]=colors[j].lerp(dye,.817*band)

# Small faces on the concave side of a joint should contribute equally
# to its normal. Area weighting can point the crease across the surface.
func angular_normals(begin:int,n:int,total:int):
    for j in range(1,total-1):
        var k:=begin+j*n
        for h in n:
            var at:=k+h
            var over:=k+(h+1)%n
            var prev:=k+(h+n-1)%n
            var p:Vector3=verts[at]
            var right:Vector3=verts[over]-p
            var left:Vector3=p-verts[prev]
            var down:Vector3=verts[at+n]-p
            var up:Vector3=p-verts[at-n]
            var a:=right.cross(down).normalized()
            var b:=left.cross(up).normalized()
            var c:=right.cross(up).normalized()
            var d:=left.cross(down).normalized()
            var patch:=(a+b+c+d).normalized()
            var count:=minf(normals[at].dot(a),normals[at].dot(b))
            if patch.length_squared()>.6:
                normals[at]=normals[at].lerp(patch,.729*(1.-smoothstep(.047,.711,count))).normalized()

func knuckle(at:Vector3,basis:Basis)->Transform3D:
    return Transform3D(basis,at-basis*at)

func grasp(amount:float)->Array:
    var base=knuckle(Fit.FINGER_BASE,Basis(RIGHT,.561*amount))
    var middle=base*knuckle(Fit.FINGER_MIDDLE,Basis(RIGHT,.791*amount))
    var ends=middle*knuckle(Vector3(0,.064,.331),Basis(RIGHT,.461*amount))
    var thumb=knuckle(Fit.THUMB_BASE,Basis(UP,-.51*amount)*Basis(Vector3(.69,0,-.72).normalized(),.662*amount))
    var tip=thumb*knuckle(Vector3(.23,.064,.119),Basis(UP,-.42*amount)*Basis(RIGHT,.494*amount))
    return [Transform3D.IDENTITY,base,middle,ends,thumb,tip]

func pads_for(i:int):
    var l=r.legs[i]
    if l.off:return
    var kind=l.sole+str(l.digits)
    var t=r.paw_transform(i)
    var attr={"bone":18+i,"native":"pads","leg":i,"foot":l}
    if l.has("fingers"):
        attr.grasp=grasp(.247+l.joints.get("curl",.0))
        attr.fingers=l.fingers
    part("sole_"+kind,t,attr)
    if l.nails=="bare" and l.sole!="hoof":return
    attr.talon=true
    attr.native="digits"
    part("ungual_"+kind,t,attr)

func part(key:String,t:Transform3D,opts:Dictionary={},pig:Vector3=Vector3(-1,-1,-1)):
    var light=lod!=HIGH and not opts.get("full",false)
    var mesh:Dictionary=Wild.mesh_data("fauna",key+("_light" if lod==LOW and light else "_game" if light else ""))
    if mesh.is_empty():return
    var from=verts.size()
    var index_from=indices.size()
    var v:PackedVector3Array=mesh.xyz
    var norms:PackedVector3Array=mesh.norm
    var fixed:PackedVector3Array=mesh.fixed
    var dyes:PackedVector3Array=mesh.pigment
    var js:PackedVector4Array=mesh.joints
    var idx:PackedInt32Array=mesh.indices
    var ink=pig if pig.x>=0 else accent
    var flip=t.basis.determinant()<0
    var normal_basis=t.basis.inverse().transposed()
    var bone:int=opts.get("bone",-1)
    var bind:Vector3=opts.get("binding",Vector3(bone,bone,0))
    var use_binding=bind.x>=0
    var face=opts.get("face","")
    var talon:bool=opts.get("talon",false)
    var foot=opts.get("foot")
    var hooked=talon and foot.nails=="hook"
    var match_ankle:bool=foot!=null and not talon and not opts.has("ankle") and r.exposed(foot)
    var claw_bed:=belly.lerp(accent,.484).lerp(coat,.198)
    var reach:float=foot.nail_size if talon else 1.
    var grip=opts.get("grasp")
    var first_ray:int=foot.shoe.first if foot and foot.has("shoe") else -1
    var per_nail:int=int(v.size()/foot.digits) if talon else 1
    var finger:int=opts.get("fingers",bone+1)
    var rig_index=int(opts.get("start",-1))
    var chain:Fit=opts.get("chain")
    var curve=opts.get("curve")
    var paddle:WaterOrgan=opts.get("paddle")
    var sub_layer=-1 if face=="nose" else -2 if face in ["lips","brows","jaw"] else -3 if face=="socket" else -4 if face=="lids" else -5 if face in ["ears","crown","nape"] else 0
    var walking_leg=key=="appendant_strider" or key=="appendant_pincer"
    var joint_limit=5 if chain and chain.chela else 3
    var extra_mouth=opts.get("extra_mouth",false)
    if face in ["teeth","tusks","organ"] or extra_mouth:sub_layer=-7.
    if face=="oral":sub_layer=-2.
    if talon:sub_layer=-7.
    var feeding=key.begins_with("feeding_")
    if face=="organ" and key in ["feeding_shears","feeding_raker"]:
        mandibles=Vector2i(from,from+v.size())
    var forged=key.begins_with("ridgeback_")
    var scute=key in ["ridgeback_visor","ridgeback_bill","ridgeback_jaw"]
    # A hooked claw bends its tip through an oblique cross section.
    # Refit its lighting after extension or compression of the horn.
    var shaped:=false
    var bevel:=.0
    var compressed:=.0
    var polish:=.0
    var arch:=.0
    var raise_tip:=.0
    if talon:
        raise_tip=.035*maxf(0.,1.-reach)
        # A vestigial hook should never arch farther than its own length.
        if hooked:arch=smoothstep(.0,.496,reach)
        compressed=1. if hooked or r.colossus else 1.-smoothstep(.496,.747,reach)
        shaped=compressed>.0 and foot.sole!="hoof"
        bevel=.441*smoothstep(.064,.171,reach)
        if not hooked and not r.colossus:bevel*=1.-smoothstep(.496,.579,reach)
        if r.colossus and not foot.hand:
            polish=.029*minf(1.,reach*1.286)*smoothstep(.081,.39,reach)
    if forged:sub_layer=-2. if key=="ridgeback_oral" else -7.
    var monocular=r.vision=="cyclops" and face in ["irises","pupil","socket","lids"]
    var auxiliary=int(opts.get("aux",-1))
    var off_skull=face in ["ears","crown","nape"]
    var regalia=key.begins_with("regalia_")
    var fin_slot:int=opts.get("fin",-1)
    if regalia:
        sub_layer=-7. if key in ["regalia_crest_horn","regalia_crest_antlers","regalia_crest_cap",
            "regalia_horns","regalia_branch","regalia_spikes","regalia_ram","regalia_bristles",
            "regalia_gems","regalia_beaklet"] else -5.
        if key in ["regalia_maw","regalia_tendril","regalia_proboscis","regalia_bladder","regalia_gills"]:
            sub_layer=-2.
    var ears=face=="ears"
    var eyes=face in ["irises","pupil","socket","lids"]
    var stretched=face in ["jaw","teeth","lips","tusks","beak","organ","oral"]
    var side=0
    var amount=.0
    var mat=Basis.IDENTITY
    var scale=Vector3.ONE
    var local_origin=Vector3.ZERO
    var shift=Vector3.ZERO
    var eye:Dictionary
    var earspan=g.earTilt
    var relief:=Vector3.ZERO
    var count=Fit.shaft_count(js) if chain and chain.foot else v.size()
    for j in count:
        var x=v[j]
        var n=norms[j]
        var info=js[j]
        var d=dyes[j]
        var c=fixed[j]+coat*d.x+belly*d.y+ink*d.z
        if feeding and info.w>=1. and info.w<2.:
            # One independent axis per tooth follows the authored caps.
            # Keep socket and root fixed, including on accessory mouths.
            var root_cap=roundi((info.w-1.)*32768.)
            var root_point:Vector3=v[root_cap]
            var axis:Vector3=v[root_cap+1]-root_point
            var ratio=clampf((x-root_point).dot(axis)/maxf(.00000001,axis.length_squared()),.0,1.)
            var exposed=clampf((ratio-.119)/.881,0.,1.)
            var advance=exposed*exposed*(1.75-.75*exposed)
            var gain=.713 if key in ["feeding_shears","feeding_raker","feeding_borer"] else 1.
            var factor:float=g.fangLength-1.
            if key=="feeding_croc":
                # Each upper canine passes outside its opposite lip as on
                # a living crocodilian. The lower canine seats in the notch.
                # Drive lateral clearance along the exposed enamel only.
                var outside=signf(root_point.x)
                var height=absf(axis.y)
                var jaw_low=int(info.x)==3
                var notch=1.-smoothstep(.032,.079,absf(root_point.z-.424))
                var flange=.011+.047*smoothstep(.052,.162,height*(1.+factor))
                if jaw_low:
                    flange*=lerpf(-.918,.812,notch)
                elif root_point.z<.341:
                    flange*=-.818
                x.x+=outside*flange*advance
                gain=.682
                shaped=true
            x+=axis*(gain*factor*advance)
            if not shaped and not is_equal_approx(g.fangLength,1.):shaped=true
            info.w=.122
        elif key=="feeding_pick" and int(info.x)==45:
            # The tongue ends behind the lower plate at every bill size.
            var draw=smoothstep(.116,1.258,x.z)
            x.z+=(.289*(g.fangLength-1.)-.047)*draw
            if draw>.0:shaped=true
        elif feeding and info.w>=4. and info.w<1024. and not is_equal_approx(g.fangLength,1.):
            # On birds the same slider reshapes the distal keratin plate.
            # Cover the lower rail too where upper and lower tips align.
            var distal=smoothstep(.561,.999,(floorf(info.w)-4.)*.001)
            var margin=distal*(g.fangLength-1.)
            if key=="feeding_sieve":x.x*=1.+.581*margin
            elif key=="feeding_pick":x.z+=.314*margin
            elif int(info.x)==1:
                var tip=smoothstep(.89,.982,(floorf(info.w)-4.)*.001)
                x.z+=.029*margin*tip
                x.y-=.118*margin*tip*smoothstep(-.061,-.178,x.y)
            shaped=true
        if forged:
            if key=="ridgeback_dentition" and info.w>1.:
                # Roots, gum, outer lip and commissure remain planted.
                x.y+=(info.w-2.)*clampf(g.fangLength-1.,-.58,.78)
                info.w=.154
            x=r.visor_point(x)
            if scute and not shaped and x.distance_squared_to(v[j])>.000004:shaped=true
            if r.contours:
                relief=r.mouth_shift
                if key=="ridgeback_visor":
                    var side_offset=r.organ_shift("socket",signf(x.x) if absf(x.x)>.00001 else 1.)
                    relief=relief.lerp(side_offset,.726*smoothstep(.19,.397,absf(x.x)))
        if face=="nose":
            if g.nose=="nares" and f.mouth in ["shears","raker"]:shaped=true
            x=Muzzle.naris(r,x,info.w)
            x=Muzzle.chamber(r,x)
            if r.contours:
                relief=r.organ_shift("nose",signf(x.x) if absf(x.x)>.00001 else 1.)
            n/=r.nasal_fit.basis.get_scale()
            n.z/=r.rostral*g.mouthDepth
            n.y/=g.ceres
            n.x/=r.face_width(v[j].z)*g.lipSize
        elif face!="":
            var sign_x=1 if x.x>0 else -1
            if side!=sign_x:
                side=sign_x
                if r.contours and not eyes:
                    relief=r.organ_shift(face,side)
                if eyes:
                    var socket_id=0 if monocular else int(side>0)+2*(auxiliary+1)
                    eye=r.orbits[socket_id]
                    var placement:Transform3D=eye.at
                    # The opposite half of a central eye has no triangles.
                    mat=placement.basis
                    shift=placement.origin
                elif ears:
                    local_origin=Vector3(.226*side,.16,-.166)
                    scale=Vector3(1.,g.ear,g.ear)*g.crownSize
                    mat=Basis(RIGHT,earspan)
                elif face=="crown":
                    local_origin=Vector3(.176*side,.149,-.084)
                    if f.crown=="cap" or f.crown=="horn":local_origin=Vector3(0,.132,.016)
                    scale=Vector3.ONE*g.crownSize
                elif face=="nape":
                    local_origin=Vector3(0,.181,-.118)
                    scale=Vector3(.821+.179*g.maneDensity,g.quills,g.quills)
                    if g.coatType=="fur":scale*=Vector3(.87,.562,.927)
                    elif g.coatType=="plumage":
                        var exposure=smoothstep(.074,.521,g.quills)
                        shift.y=exposure*(.054+.044*clampf(g.furLength,.284,1.59))
                        mat=Basis(Vector3.RIGHT,.289*exposure)
                        scale.y*=1.107
            x=local_origin+mat*((x-local_origin)*scale)+shift
            var sx=r.face_width(x.z)
            n=mat*(n/scale)
            if stretched:
                var z=x.z
                if face=="lips":x=Muzzle.labium(x,n,info)
                elif face=="jaw":x=Muzzle.ramus(x,info.w)
                elif face=="oral" and info.w>.208:
                    x.x*=.837+.163*smoothstep(.341,.446,z)
                    x.y-=.015*smoothstep(-.147,-.078,x.y)
                var organ=face=="organ"
                var mandibular=face=="jaw" or face=="tusks" or int(info.x) in [3,45]
                if info.w< -1.9 and (face=="jaw" or organ):
                    # The return of the commissure spans the two half-
                    # jaws. Fit its lips independently at each end.
                    var soft=r.snout_point(x,organ,false)
                    var hard=r.snout_point(x,organ,true)
                    x=soft.lerp(hard,info.z)
                else:
                    if face=="teeth":
                        var root_y=-.195 if mandibular else -.158
                        x.y=root_y+(x.y-root_y)*g.fangLength
                    elif face=="tusks":x.y=-.2+(x.y+.2)*g.fangLength
                    x=r.snout_point(x,organ,mandibular)
                    if organ and f.mouth in ["beak","nut","sieve","pick"] and mandibular:
                        # Bring the opposing cutting edges nearly together
                        # at rest, avoiding an open seam into the palate.
                        var lip=smoothstep(.177,.445,z)
                        lip*=1.-smoothstep(.676,.844,z)
                        x.y+=lip*(.028 if f.mouth in ["beak","nut"] else .016)
                var affine=smoothstep(.16,.441,z)
                n.z/=r.rostral*g.mouthDepth
                n.y/=g.jaw if mandibular else lerpf(1.,g.ceres,affine)
                n.x/=sx*lerpf(1.,g.lipSize,affine)
            elif off_skull:
                x.x*=sx
                n.x/=sx
                x.y+=(.116 if face=="ears" else .25)*(r.cranial-1.)
        elif foot:
            var thumb=info.y<.0
            if thumb:info.y=-1.-info.y
            if not talon:
                bind=Vector3(opts.ankle if opts.has("ankle") else 32+opts.leg,bone,info.z)
                if match_ankle:
                    # The skin below the exposed tarsus blends into the
                    # matching metatarsal pad, never recoloring the claws.
                    var pad:float=smoothstep(.032,.111,x.y)*(1.-smoothstep(.083,.163,x.z))
                    var digit:float=smoothstep(.023,.096,x.y)
                    var upper:Vector3=claw_bed*(.553+.079*n.z+.054*absf(n.x))
                    c=c.lerp(upper,.622*pad+.212*digit)
                else:c=c.lerp(dark,(1.-info.z)*1.31)
            elif foot.sole!="hoof":
                # Each nail extends along its own phalanx, including
                # rear halluces. The root stays in the bed at all sizes.
                var path=Vector3(info.x,0.,info.z)
                var span=path.length()
                var axis=path/span
                var q=info.y
                # Bevel the terminal face perpendicular to the turn of
                # the claw. Its central cap remains the support point.
                if shaped and q>.999:
                    var tip:Vector3=v[(int(j/per_nail)+1)*per_nail-1]
                    x+=axis*((x.y-tip.y)*bevel)
                var crest:float=sin(PI*q)*arch if hooked else .0
                if r.colossus and not foot.hand:
                    # Blunt giant claws wear against river stones. Raise
                    # the return instead of flattening it into the floor.
                    var wear=1.-smoothstep(.446,.889,q)
                    x.z-=(q+.207*crest)*polish
                    x.y-=.008085*q+.0037*sin(q*PI)
                    if x.y<.0056:x.y=.0056*.0056/(.0112-x.y)
                    c=c.lerp(dark,.251+.192*wear)
                x+=path*(q*(reach-1.)+.207*reach*crest)
                x.y+=raise_tip*q+span*.353*crest
                # Non-linear hooks receive a geometric normal below.
                if not hooked and not r.colossus and reach!=1.:
                    var axial=n.dot(axis)
                    n+=axis*((axial-n.y*raise_tip/span)/reach-axial)
            if first_ray>=0:
                if talon:
                    var joint:=first_ray+2*int(j/per_nail)+1
                    bind=Vector3(joint,joint,.0)
                elif info.x<-.5 and foot.sole=="bird":
                    if info.z>=1.:
                        bind=foot.shoe.skin(int(-1.-info.x),x,bone)
                elif info.x<-.5:
                    var joint:=first_ray+2*int(-1.-info.x)
                    var drive=smoothstep(.062,.17,x.z)
                    if drive<1.:bind=Vector3(bone,joint,drive)
                    else:bind=Vector3(joint,joint+1,smoothstep(.189,.265,x.z))
            if grip:
                # Blend between rigid phalanges. The opposed thumb closes
                # across the palm. Every nail follows its terminal joint.
                var u=x.z
                # Project the opposed thumb onto its oblique ray. Both
                # folds use that one measure, so that an inner knuckle
                # cannot jump between hinges as the palm closes.
                if thumb:u+=.397*(x.x-.23)
                var closing=smoothstep(-.094,.057,u) if thumb else smoothstep(.077,.197,u)
                if not thumb and (u>.2 or talon):
                    bind=Vector3(finger,finger+2,1. if talon else smoothstep(.202,.296,u))
                elif closing>0. or talon:
                    bind=Vector3(bone,finger+int(thumb),1. if talon else closing)
                var a=0
                var b=1
                var blend=closing
                if thumb:
                    b=4
                    if u>.057:
                        a=4
                        b=5
                        blend=smoothstep(.057,.188,u)
                elif u>.292:
                    a=2
                    b=3
                    blend=smoothstep(.296,.362,u)
                elif u>.197:
                    a=1
                    b=2
                    blend=smoothstep(.198,.292,u)
                x=(grip[a]*x).lerp(grip[b]*x,blend)
                n=(grip[a].basis*n).lerp(grip[b].basis*n,blend)
        if fin_slot>=0:
            # Split the fan across both wing bones, leaving the leading
            # edge on the shoulder and letting the trailing fold flex.
            var reach_out=smoothstep(.079,.917,-x.z+.074*x.x)
            bind=Vector3(26+fin_slot,38+fin_slot,reach_out)
        elif extra_mouth:
            var a=int(info.x)
            var b=int(info.y)
            a=a-38 if a>=40 else int(a==3)
            b=b-38 if b>=40 else int(b==3)
            bind=Vector3(rig_index+a,rig_index+b,clampf(info.z,0,1))
        elif paddle:
            bind=paddle.weights(x,paddle.index)
        elif rig_index>=0:
            bind=Vector3(rig_index+clampi(roundi(info.x),0,joint_limit),rig_index+clampi(roundi(info.y),0,joint_limit),clampf(info.z,0,1))
        elif not use_binding:
            bind=Vector3(roundf(info.x),roundf(info.y),clampf(info.z,0,1))
        if curve:
            var mapped=curve.map(x)
            x=mapped.origin
            n=mapped.basis.inverse().transposed()*n
        var p=t*x+relief
        if chain:
            var a=int(bind.x)-rig_index
            var b=int(bind.y)-rig_index
            # Reshape the neutral loft using the same weights as the
            # animated bones. The joint rings blend across both segments.
            p=(chain.maps[a]*x).lerp(chain.maps[b]*x,bind.z)
            n=(chain.normals[a]*n).lerp(chain.normals[b]*n,bind.z)
        if eyes and face=="socket" and not r.visor:
            var local:Vector3=eye.axis.transposed()*(p-eye.center)/eye.radius
            local*=Vector3(.733,.659,.681)
            local.z-=.022
            p=eye.center+eye.axis*local*eye.radius
        if eyes and face!="socket":
            var joint=eye.bone
            var local:Vector3=eye.axis.transposed()*(p-eye.center)/eye.radius
            if face=="lids":
                var lid_y=local.y-.161*local.x
                var mix=(1.-smoothstep(.069,.153,absf(local.x)))*smoothstep(.002,.056,local.z)
                bind=Vector3(1,joint+(2 if lid_y>.0 else 3),mix)
            else:
                # Give both moving layers one optical dome. The eye atlas
                # stores iris coordinates and a label. Keep the old spokes
                # and catchlights indexed for grafts, hidden in the shader.
                var pupil=face=="pupil"
                var omit=info.w<.0 if pupil else info.w<.1
                var label=5. if omit else 3. if pupil else 2. if info.w>.36 else 4.
                bind=Vector3(joint,joint+1,0. if omit else 1.) if pupil else Vector3(joint,joint,0.)
                if pupil and not omit and g.pupil=="slit":
                    # A lenticular pupil contracts toward both poles.
                    # The existing dilation bone retains the focal center.
                    var shaft:float=(local.y-.002)/.059
                    var focus:float=.02*eye.side
                    local.x=(local.x+focus)*(1.017-.432*shaft*shaft)-focus
                    p=eye.center+eye.axis*local*eye.radius
                var iris_x=(local.x+.015*eye.side)/.082
                var iris_y=local.y/.076
                local.z=sqrt(maxf(.00034,.0131-local.x*local.x-local.y*local.y))
                put(p,(eye.axis*local).normalized(),c,bind,-8.,iris_x,iris_y,label,info.w)
                continue
        if walking_leg:
            # Ordered islands share a binding channel with a packed
            # longitudinal station and an angular position. Distance runs
            # down the fitted bones even on nonuniformly stretched limbs.
            var axis=n.normalized()
            var station=floorf(absf(info.w))
            var phi=(absf(info.w)-station)*TAU/.911
            var u=clampf(.001*(station-2.),.0,1.)
            if info.w>1.5:
                var layer_id=10. if chain.handedness<0. else 9.
                var sn=sin(phi)*chain.handedness
                var cn=cos(phi)
                var reach_m=clampf(chain.shaft_arc(u),.0,11.94)
                var taper=.866*smoothstep(.354,.83,u)+.215*(1.-u)
                var warm=coat.lerp(belly,.137*(1.-cn)).lerp(dark,taper)
                c=c.lerp(warm,.884-.286*smoothstep(.212,.755,u))
                put(p,axis,c,bind,layer_id,maxf(.001,u),sn,cn,.01+.02*reach_m)
            elif info.w< -1.5:
                put(p,axis,c,bind,-7.,u,sin(phi),4.,.139)
            else:
                var local=x-Fit.REST[3]
                var reach_local=local.y if chain.hand else local.z
                put(p,axis,c,bind,8.,reach_local,local.x,.113-local.y,info.w)
            continue
        var layer=sub_layer
        if info.w< -1.9 and (feeding or face=="jaw"):
            var station=floorf(-info.w)
            var along=clampf((station-2.)*.001,.0,1.)
            var polar=clampf((-info.w-station)/.91,.0,1.)
            var turn=smoothstep(.618,.931,along)
            var cheek_u=clampf(.278+.712*v[j].z,.117,.541)
            var u=.795+.205*(cheek_u-.088)/.912
            var phi=atan2(v[j].x,v[j].y+.029+.117*maxf(.0,v[j].z-.16))
            var fold=smoothstep(.143,.439,polar)*(1.-smoothstep(.597,.841,polar))
            var shade=coat.lerp(belly,.587*smoothstep(.157,.371,-v[j].y))
            c=c.lerp(shade,.663*(1.-turn))
            c*=.843+.148*polar-.108*fold*turn
            var axis=(normal_basis*n).normalized()
            if extra_mouth:put(p,axis,c,bind,-2.,.0,.0,1.,.067)
            else:
                # Follow the overlying masseter at the cheek and the
                # lower ramus at the insertion. A fibre crease interrupts
                # the margin at the rear of the mouth as the jaw closes.
                var sn=sin(phi)
                var cn=cos(phi)
                var crest=Vector3(sn,cn,.161+.36*turn).normalized()
                var front=smoothstep(.641,.914,along)
                var root=1.-smoothstep(.448,.861,polar)
                var inset=.663*root+.196*(1.-front)
                if axis.dot(crest)>-.16:axis=axis.lerp(crest,inset).normalized()
                # Continue throat markings beyond the overlying cheek.
                var malar=skin_tint(cheek_u,cn,Vector4(1.,.0,.097,.072))
                var mix=(1.-.684*front)*(.784+.141*root)
                c=c.lerp(malar,mix)
                put(p,axis,c,bind,1.,u,sn,cn,.024)
            continue
        if feeding and info.w>=2047.9:
            if face=="organ" and (j==0 or js[j-1].w<2047.9):blades.append(from+j)
            # The opposing ramus follows a curved midline, including the
            # recurved tip. Its biting edge is always the inward face.
            var k=floorf(info.w)
            var u=clampf((k-2048.)*.001,.0,1.)
            var theta=(info.w-k)*TAU/.91
            var inner=sin(theta)
            var edge=1.-smoothstep(-.992,-.749,inner)
            var cuticle=smoothstep(.136,.369,u)
            if face=="organ":
                var root:=1.-smoothstep(.172,.377,u)
                c=c.lerp(coat.lerp(dark,.493),.867*root)
                c*=1.-.214*root
            else:c=c.lerp(coat,.468*(1.-cuticle))
            var tip=smoothstep(.691,.921,u)
            c*=.926+.127*cuticle-.204*tip
            c=c.lerp(BONE,.181*edge*cuticle)
            put(p,(normal_basis*n).normalized(),c,bind,-7.,u,inner,4.,4.+.25*cos(theta))
            continue
        if feeding and info.w>3.99:
            var station=floorf(info.w)
            var t_edge=clampf((station-4.)*.001,.0,1.)
            var arc=(info.w-station)*TAU/.91
            var span=sin(arc)
            var vertical=cos(arc)
            var seat=1.-smoothstep(.203,.429,v[j].z+.013*span)
            var blend=coat.lerp(belly,.583*smoothstep(.197,.354,-v[j].y))
            c=c.lerp(blend,.834*seat)
            # Preserve a smooth top-to-bottom chart over the bill.
            # Claws share the channel but use ordinary specular values.
            var upper=not int(info.x) in [3,45]
            var stripe:float=t_edge+.061*span*span+.037*vertical
            var tip:float=smoothstep(.713,.992,stripe)
            var mineral:=.081*cos(stripe*39.64+2.3*vertical)+.036*cos(stripe*71.3-2.782*vertical)
            var edge=1.-smoothstep(-.862,-.727,vertical if upper else -vertical)
            var bed:float=smoothstep(.309,.427,stripe)*(1.-smoothstep(.476,.643,stripe))
            var gold:Vector3=BONE*.51+accent*.49
            c=c.lerp(gold,.221*bed+.117*edge)
            c=c.lerp(dark,.721*tip)
            c*=1.+mineral*.7-.097*edge
            var deck:float=(2. if upper else 3.)+.25*vertical
            put(p,(normal_basis*n).normalized(),c,bind,-7.,t_edge,span,4.,deck)
            continue
        if feeding and info.w<.038:
            var phi=atan2(v[j].x,v[j].y+.129)
            if extra_mouth:put(p,(normal_basis*n).normalized(),c,bind,-2.,0.,0.,1.,info.w)
            else:
                var u=.795+.205*clampf((v[j].z+.259)*.88,.0,.956)
                put(p,(normal_basis*n).normalized(),c,bind,1.,u,sin(phi),cos(phi))
            continue
        if feeding and info.w<.097:layer=-2.
        if face=="lips" and info.w>=.11:
            Muzzle.labial_color(self,p,(normal_basis*n).normalized(),bind,c,v[j],norms[j],info)
            continue
        if face in ["lips","jaw"] and info.w<.11:
            var upper=face=="lips"
            var root=1.-smoothstep(.129,.416,v[j].z)
            if upper:
                var seat=(.241+.794*root)*(.157+.829*smoothstep(-.143,-.038,v[j].y))
                p.x-=x.x*.518*seat*r.size
                p.y-=maxf(.0,v[j].y+.117)*seat*.47*r.size
                c=c.lerp(coat,.849*root+.346*(1.-root))
            else:
                var throat=coat.lerp(belly,smoothstep(.16,.337,-v[j].y)*.787)
                c=c.lerp(throat,.761*root)*(.941-.148*smoothstep(.371,.571,v[j].z))
            if g.coatType=="fur":c=c.lerp(coat,.437 if upper else .159)
            var phi=atan2(x.x,x.y+.061)
            var u=.795+.205*clampf((v[j].z+.259)*.93,.03,.954)
            put(p,(normal_basis*n).normalized(),c,bind,1.,u,sin(phi),cos(phi))
            continue
        if face=="nose":
            Muzzle.olfactory_color(self,p,(normal_basis*n).normalized(),bind,c,x,v[j],info.w)
            continue
        if face in ["tusks","teeth"] or ((face=="organ" or extra_mouth) and info.w>.079 and c.x>.631):
            var tint=clampf(.52+.491*sin(8.413*v[j].y+7.811*v[j].z+2.231*absf(v[j].x)),0.,1.)
            c=c.lerp(dark,.083+.237*tint)
            c*=.811+.216*(1.-tint)
        if foot:
            var local:Vector3=(normal_basis*n).normalized()
            if talon:
                # Signed breadth and distal phase follow each claw's own
                # orientation, including halluces and opposing thumbs.
                var a:=Vector2(info.z,-info.x).normalized()
                var breadth:=Vector2(n.x,n.z).dot(a)
                if foot.sole=="hoof":breadth=n.x
                var t_edge:float=info.y if foot.sole!="hoof" else 1.-smoothstep(.01,.164,x.y)
                put(p,local,c,bind,-7.,t_edge,breadth,4.,info.w)
            elif info.w>.069 and info.w<.081 and foot.sole=="rake":
                # Coarse overlapping lamellae on the flexing knuckles.
                put(p,local,c,bind,-7.,.159+.788*info.y,(info.w-.075)*188.,3.,.045)
            elif info.w<.089:
                if info.w<.019:c=c.lerp(coat,.228)
                put(p,local,c,bind,8.,x.z,x.x,x.y,info.w)
            else:put(p,local,c,bind,layer,.0,.0,1.,info.w)
            continue
        if regalia and info.w>.99:
            # The neutral mesh carries the growth coordinates of membranes,
            # claws, scutes and feathers in its spare binding channels.
            if info.w>10.:
                put(p,(normal_basis*n).normalized(),c,bind,-6.,info.z,info.w-11.,-1.,.067)
            elif info.w>6.5:
                put(p,(normal_basis*n).normalized(),c,bind,-7.,info.z,info.w-8.,4.,.083)
            elif info.w>3.5:
                var breadth=info.w-5.
                var patina=.851+.121*minf(1.,info.z*2.)
                put(p,(normal_basis*n).normalized(),c*patina,bind,-7.,.214+.774*info.z,breadth*.743,3.,.067)
            else:
                put(p,(normal_basis*n).normalized(),c,bind,-6.,info.z,info.w-2.,1.537+maxf(.0,v[j].y),.043)
            continue
        if scute:
            c=c.lerp(dark,.267+.154*cos(21.*x.x+9.183*x.z+.517*x.y))
            var path=smoothstep(-.116,.893,x.z) if key!="ridgeback_visor" else smoothstep(-.427,.638,-x.z)
            put(p,(normal_basis*n).normalized(),c,bind,layer,.179+.814*path,x.x*1.437,3.,info.w)
        else:put(p,(n if chain else normal_basis*n).normalized(),c,bind,layer,0.,0.,1.,info.w)
    if lod!=LOW:
        if foot and not talon:carpus(t,foot,match_ankle,from,false,v)
        elif walking_leg and chain:
            if chain.foot:
                carpus(chain.palm,chain.foot,false,from+int(count*.739),true)
            else:
                # The automatic chela and fixed three-toed strider share
                # a Y-down shaft. The chela hinges farther along +Y.
                var foot_start:=Fit.shaft_count(js)
                var frame:=Basis(RIGHT,FRONT,UP) if chain.hand else Basis.from_scale(Vector3(1,-1,1))
                var palm:=chain.maps[3]*Transform3D(frame,Fit.REST[3]-frame.y*.111)
                carpus(palm,{"hand":chain.hand,"sole":"paw"},false,from+int(foot_start*.739))
    if monocular:
        for j in range(0,idx.size(),3):
            if v[idx[j]].x<0:continue
            indices.append(from+idx[j]);indices.append(from+idx[j+1]);indices.append(from+idx[j+2])
    elif count!=v.size():
        # Both digit groups are disconnected from the loft in Blender.
        for j in range(0,idx.size(),3):
            if idx[j]>=count:continue
            indices.append(from+idx[j])
            indices.append(from+idx[j+(2 if flip else 1)])
            indices.append(from+idx[j+(1 if flip else 2)])
    elif flip:
        for j in range(0,idx.size(),3):
            indices.append(from+idx[j]);indices.append(from+idx[j+2]);indices.append(from+idx[j+1])
    else:
        for j in idx:indices.append(from+j)
    # A tight user bend can curve a whole plate across a single coarse
    # face. Fit its lighting to the finished cage. Keep the untouched
    # Blender normals for neutral pieces, including all native armor.
    var bent_plate=curve and key in ["regalia_armor","regalia_barbs","regalia_plates","regalia_scales"]
    if shaped and talon:
        # Keep the refitted normals through the whole compressing
        # bevel, fading them back into the authored surface so the
        # nail catches light continuously when its size changes.
        var authored:PackedVector3Array
        if compressed<1.:authored=normals.slice(from)
        plate_normals(from,index_from)
        if lod!=HIGH or reach<.629:
            bevel_horn(index_from,1. if lod!=HIGH else 1.-smoothstep(.56,.629,reach))
        if compressed<1.:
            for k in authored.size():
                normals[from+k]=authored[k].lerp(normals[from+k],compressed).normalized()
    elif shaped or (scute and r.contours) or bent_plate:plate_normals(from,index_from)
    var name=opts.get("native",face)
    if lod==HIGH and name in Grafts.SOCKETS:
        register_organ(name,key,from,index_from,opts.get("leg",-1))

# Compute angle-weighted normals after nonlinear fitting of the bill,
# lower jaw, cheek armor or a hand-shaped plate.
func plate_normals(base:int,index_from:int):
    var sums:=PackedVector3Array()
    sums.resize(verts.size()-base)
    for i in range(index_from,indices.size(),3):
        var a:int=indices[i]
        var b:int=indices[i+1]
        var c:int=indices[i+2]
        var ab:Vector3=verts[b]-verts[a]
        var ac:Vector3=verts[c]-verts[a]
        var n:=ac.cross(ab).normalized()
        var left:=ab.angle_to(ac)
        var right:=(-ab).angle_to(ac-ab)
        sums[a-base]+=n*left
        sums[b-base]+=n*right
        sums[c-base]+=n*(PI-left-right)
    for i in sums.size():
        if sums[i].length_squared()>.0000001:normals[i+base]=sums[i].normalized()

# Just four sides describe the distant claw. At strong compression the
# long edge opposite the bevel can bias all three smooth normals across
# a short face. Split its correction over the adjoining corners, weighted
# by their contribution. Neither the anchor nor its triangle is moved.
func bevel_horn(index_from:int,amount:float):
    for i in range(index_from,indices.size(),3):
        var a:int=indices[i]
        var b:int=indices[i+1]
        var c:int=indices[i+2]
        var n:=(verts[c]-verts[a]).cross(verts[b]-verts[a]).normalized()
        var dot:=n.dot(normals[a]+normals[b]+normals[c])
        if dot>.334:continue
        var aa:=maxf(.0,.666-n.dot(normals[a]))
        var bb:=maxf(.0,.666-n.dot(normals[b]))
        var cc:=maxf(.0,.666-n.dot(normals[c]))
        var scale:=amount*(.334-dot)/maxf(.0001,aa+bb+cc)
        normals[a]=(normals[a]+n*(aa*scale)).normalized()
        normals[b]=(normals[b]+n*(bb*scale)).normalized()
        normals[c]=(normals[c]+n*(cc*scale)).normalized()

func register_organ(name:String,key:String,from:int,index_from:int,leg_id:int):
    if index_from==indices.size():return
    var record={"surface":name,"key":key,"base":from,"count":verts.size()-from,"leg":leg_id}
    organs[name+(str(leg_id) if leg_id>=0 else "")]=record
    if not fitting_only:surfaces.append({"first":index_from,"triangles":indices.size()-index_from,"part":7+leg_id if leg_id>=0 else 13,"organ":record})

# The palatoglossal folds form a dark recess behind the tongue. Its roof
# follows the upper arcade and the lower margin disappears into the floor
# of the moving jaw. Keep it out of the graft charts and user paint.
func fauces():
    var base:=verts.size()
    var n:int=[23,13,7][lod]
    var rows:int=[13,8,5][lod]
    var origin:Vector3=r.head+r.mouth_shift
    for j in n:
        var x:=2.*j/(n-1)-1.
        var width:=absf(x)
        var shelf:=.316+.031*width*width
        var at:=Vector3(x*.179,-.119,shelf)
        var top:=r.snout_point(at)
        at.y=-.217
        var floor:=r.snout_point(at,false,true)
        # Keep a fixed breadth and a monotone vertical span even with
        # opposing edits to the profile, muzzle, lip size and mandible.
        var drop:=maxf(.042,top.y-floor.y)
        var arch:=width-.524
        var ridge:=Myology.hill(arch*7.418)
        var lip:=Myology.hill((arch-.228)*10.518)
        var fold:=.113*ridge+.044*lip
        for i in rows:
            var t:=float(i)/(rows-1)
            var weight:=smoothstep(.056,.944,t)
            var bind:=Vector3(1.,3.,weight)
            var fossa:=sin(PI*t)
            var here:=top-Vector3(.0,drop*t,drop*fossa*(.118-.417*fold))
            var line:=.079*fossa*sin(23.11*t+3.473*x)
            var shade:=clampf(.733+.162*width+.416*(1.-fossa)+line+fold,.57,1.29)
            var ink:=Vector3(.316,.168,.172)*shade
            put(origin+here*r.size,Vector3.BACK,ink,bind,-2.,t,x,-2.,.039)
    Muzzle.normals(self,base,n,rows)
    for j in n-1:
        for h in rows-1:
            var a:=base+j*rows+h
            indices.append(a)
            indices.append(a+rows)
            indices.append(a+1)
            indices.append(a+1)
            indices.append(a+rows)
            indices.append(a+rows+1)

func head():
    var trans=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r.size),r.head)
    var high_detail=lod!=LOW
    var things=[]
    if r.visor:
        for key in ["bill","jaw","oral","dentition","visor"]:
            var graft={"native":"organ"} if key=="bill" else {"native":"jaw"} if key=="jaw" else {}
            part("ridgeback_"+key,trans,graft)
    else:things.append("cheeks")
    if g.earType!="none":things.append("ears")
    var eye_parts=["socket","irises","pupil"]
    if g.vision!="blind":
        things.append_array(eye_parts)
    if r.visor:
        if g.vision!="blind":things.append("lids")
    elif r.custom_jaw:things.append("organ")
    else:things.append_array(["jaw","lips","oral"])
    var rigid=g.coatType in ["hide","scales"]
    var sensory=f.crown=="frills" and g.get("sensors","feelers" if rigid else "fans")=="feelers"
    if not sensory and f.crown not in ["ears","bare"]:things.append("crown")
    if not rigid and g.quills>.054:things.append("nape")
    if f.mouth=="tusks":things.append("tusks")
    if g.nose!="none":things.append("nose")
    if not r.custom_jaw and f.mouth!="beak":
        if high_detail or f.mouth=="fangs":things.append("teeth")
        if high_detail:things.append("nosebridge")
    
    var names={"organ":("feeding_" if f.mouth in FEEDING else "rostrum_")+f.mouth,"pupil":"pupil_"+g.pupil,"nose":"nose_"+g.nose,"teeth":"teeth_fangs" if f.mouth=="fangs" else "teeth_snout",
        "ears":"ears_"+("tall_" if f.crown=="ears" else "short_")+g.earType,"crown":"crest_"+f.crown}
    for name in things:
        var opts={"face":name}
        var ink=iris if name=="irises" or name=="pupil" else accent
        if name=="tusks":opts.bone=3
        if name=="nape" and g.maneDensity<.03:continue
        var key=names.get(name,name)
        if name in ["nosebridge","cheeks"]:
            Muzzle.drape(self,name)
            continue
        if name=="nose":key="airways_"+key
        if name in ["jaw","lips","oral","teeth","tusks"]:key="visage_"+key
        if name in ["ears","crown","nape"]:key="regalia_"+key
        part(key,trans,opts,ink)
        if name in eye_parts and g.vision in ["four","six"]:
            for j in (2 if g.vision=="six" else 1):
                opts.aux=j
                part(names.get(name,name),trans,opts,ink)


    if not r.custom_jaw and not r.visor:fauces()
    if sensory or (rigid and not r.visor):Sensilla.new(self).sprout(sensory,rigid and g.quills>.054 and g.maneDensity>=.03)
    if r.visor:
        if not fitting_only:
            for eye in r.orbits:eyelids(eye)
    elif r.orbits:Orbit.new(self).build()
    if g.whiskers>.038 and high_detail and not fitting_only:Vibrissae.new(self).grow()

func eyelids(eye:Dictionary):
    # A thin curved fold meets its partner across the wet cornea.
    # Corners remain anchored when the moving margin closes.
    var steps=[24,12,6][lod]
    var bands=[11,5,2][lod]
    var axis:Basis=eye.axis
    var pigment=coat.lerp(dark,.41)
    for j in 2:
        var up=1. if j==0 else -1.
        for v in bands+1:
            var t=float(v)/bands
            for i in steps+1:
                var u=2.*i/steps-1.
                var q=pow(maxf(.0,1.-u*u),.69)
                var x=.119*u*(1.+.187*t)
                var inner=u*eye.side
                var crease=exp(-pow((t-.524-.073*inner)*11.331,2.))
                var lash=exp(-pow((t-.172)*12.85,2.))
                var cap=.074 if j==0 else .068
                var y0=(.061 if j==0 else -.053)*q
                var y=y0+up*cap*q*t+.127*x+.002*inner*q
                var z=.012+.048*q+(.009+.009*sin(PI*t)-.081*t*t)*q
                z+=q*(.008*lash-.006*crease+.002*sin(13.467*u+18.381*t))
                var at=eye.center+axis*Vector3(x,y,z)*eye.radius
                var normal=(axis*Vector3(1.74*u,up*(.283+t*.847+.284*crease),1.)).normalized()
                var pigment_edge=pigment.lerp(belly,.287*lash+.081*t)
                var ink=pigment_edge.lerp(INK,.737*(1.-smoothstep(.0,.29,t))+.438*crease)
                var amount=q*(1.-smoothstep(.0,.762,t))
                put(at,normal,ink,Vector3(1.,eye.bone+2+j,amount),-4.,0.,0.,1.,.17*(1.-t))
                if i>0 and v>0:
                    var b=verts.size()-1
                    var a=b-steps-1
                    if j==0:indices.append_array(PackedInt32Array([a-1,b-1,b,a-1,b,a]))
                    else:indices.append_array(PackedInt32Array([a-1,b,b-1,a-1,a,b]))

func blade(t:Transform3D,k:float,w:float,bind:Vector3):
    var base:=verts.size()
    var large:=w>.068
    var n:int=([14,9,5] if large else [7,5,4])[lod]
    var rows:int=([22,10,6] if large else [9,6,5])[lod]
    var hue:=rng.randf_range(.936,1.089)
    var seed:=hue*311.764
    var main:=coat.lerp(accent,.643).lerp(belly,.119)*hue
    var mottle:=dark.lerp(coat,.439)
    var mid:=main.lerp(belly,.227)
    var sheen:=mid.lerp(accent,.714).lerp(belly,.32)
    for j in rows:
        var u:=float(j)/(rows-1)
        var flare:=.266+.854*smoothstep(-.13,.361,u)
        var delta:=.044*sin(6.146*u+seed)
        var width:=flare*pow(maxf(.0007,1.-pow(u,2.831)),.67)*w
        var station:=u*1.117-.117
        var rake:=-.521*u*u*u+.114*sin(4.378*u)
        var center:=Vector3(w*(u*(.124+.071*cos(seed))+delta),k*station,k*rake)
        var tuft:=mottle.lerp(main,smoothstep(.094,.598,u)).lerp(sheen,.64*smoothstep(.74,.991,u))
        var plane:=Vector3(.0,1.571*u*u-.471*cos(4.378*u),1.114).normalized()
        for i in n:
            var a:=TAU*i/n
            var sn:=-sin(a)
            var cn:=cos(a)
            var notch:=pow(maxf(.0,sin(37.11*u+2.216*sn+seed)),5.)
            var across:=sn*width*(1.-.161*sn*sn*notch)
            var barbs:=.114*cos(53.834*u+2.61*sn+seed)
            var shaft:=.147*exp(-55.*sn*sn)
            var fold:=width*(.146*sn*sn+.021*sn+.087*cn+shaft*cn)
            var x:=center+Vector3.RIGHT*across+plane*fold
            x+=Vector3(.0,plane.z,-plane.y)*absf(across)*.711
            var tint:=tuft*(.971+barbs+.093*cn+.619*shaft)
            put(t*x,t.basis*plane,tint,bind,-6.,u,sn,1.719+k,.039)
    row_indices(base,n,rows)
    row_normals(base,n,rows)

func dorsal():
    if preload("res://simulation/integument.gd").available(g):
        Carapace.new(self).grow()
    elif (f.back=="smooth" and g.dorsum=="plumes") or f.back=="fins" or f.back=="petals":
        var count=roundi([68,28,10][lod]*g.maneDensity)
        if g.quills>.048 and (g.coatType!="fur" or f.back=="smooth"):
            for i in count:
                var u=rng.randf_range(.056,.963)
                var a=rng.randf_range(-.174,.174)
                var t=r.mount("body",u,a,rng.randf_range(-.21,.21),rng.randf_range(-.93,-.511))
                var size=rng.randf_range(.126,.334)*g.quills*(.49+.81*u)*g.backSize
                blade(t,size,.038,r.binding("body",u))
    if f.back=="wings":
        var first=verts.size()
        var start=indices.size()
        var kind=Wild.Wings.ORGAN
        if r.patagia:
            kind=Wild.Wings.Patagium.ORGAN
            for wing in r.patagia:wing.draw(self,accent)
        else:Wild.Wings.new(g).feathers(self)
        if lod==HIGH:register_organ("wings",kind,first,start,-1)
    elif f.back=="fins":
        var begin=verts.size()
        var index_from=indices.size()
        for j in 2:
            var axes=Basis.IDENTITY if j else Basis.FLIP_X
            var place=Transform3D(axes.scaled(Vector3.ONE*g.backSize),r.wings[j])
            part("regalia_wing_fins",place,{"fin":j})
        if lod==HIGH:register_organ("wings","regalia_wing_fins",begin,index_from,-1)
    elif f.back=="petals":
        # Preserve this order for reflected grafts. An asymmetric brush
        # stroke on the opposite flank can raise or bury one of the roots.
        var begin=verts.size()
        var index_from=indices.size()
        for s in [-1,1]:
            for j in 9:
                var u=.113+.096*j
                var bind=r.binding("body",u)
                var stagger=.055*cos(6.973*j+.218*s)+.017*sin(1.39*j+.387*s)
                var a=s*(.347+stagger)
                var t=r.mount("body",u,a,(.079+stagger)*s,-.737-.127*cos(2.81*j))
                var gain=(.583+.471*u+.191*sin(PI*u)+stagger)*g.backSize
                var scale=Vector3(.836*s,1.,.8)*gain
                var pigment=accent.lerp(belly,.117+.118*sin(3.193*j+.117*s))
                part("regalia_dorsal_petals",t.scaled_local(scale),{"binding":bind},pigment)
        if lod==HIGH:register_organ("dorsal","regalia_dorsal_petals",begin,index_from,-1)

func tail_tip():
    if r.caudal.stub:return
    var v=sqrt(f.tailSize)*g.fanSize
    if v>.02:part("regalia_tail_"+f.tail,Transform3D(r.caudal.tip_frame().scaled(Vector3.ONE*v),r.tail[3]),{"bone":28,"native":"tailtip"})

func rig_only(model:Dictionary,level:int)->Physique:
    g=model
    f=model.form
    r=Physique.new(model)
    lod=level
    fitting_only=true
    for i in g.decorations.size():
        decoration(i,true)
    return r

func native_source():
    if lod==HIGH and not fitting_only:return self
    if anchor_source==null:
        # LOD and shop previews have different vertex layouts. Recreate just
        # the inherited carriers in their highest resolution once per rig.
        var temp=get_script().new()
        temp.g=g
        temp.coat=Wild.color3(f.coat)
        temp.belly=Wild.color3(f.belly)
        temp.accent=Wild.color3(f.accent)
        temp.dark=temp.coat.lerp(INK,.566)
        temp.f=f
        temp.r=r
        temp.fitting_only=true
        temp.lod=HIGH
        temp.rng.seed=580117
        var made_feet=false
        var made_head=false
        for item in g.decorations:
            if not item.get("site",{}).has("surface"):continue
            match item.site.surface:
                "pads","digits":
                    if not made_feet:
                        for leg_id in r.legs.size():temp.pads_for(leg_id)
                        made_feet=true
                "wings":
                    if not temp.organs.has("wings"):temp.dorsal()
                "dorsal","tailshield":
                    if not temp.organs.has("dorsal"):temp.dorsal()
                "tailtip":
                    if not temp.organs.has("tailtip"):temp.tail_tip()
                _:
                    if not made_head:
                        temp.head()
                        made_head=true
        anchor_source=temp
    return anchor_source

# Native mounts use triangle IDs, which belong to one particular mesh.
# If a saved paw, digit count or nail bed changed, map the stored point
# onto the replacement. Keep the original IDs so undo restores the exact
# site. Old designs with the original three-toed feet follow this path.
func foot_mount(item:Dictionary,j:int)->Dictionary:
    if not item.zone.begins_with("foot"):return item
    var leg=int(item.zone[-1])^j
    if leg>=r.legs.size() or r.legs[leg].off:return item
    var site:Dictionary=item.site
    var section=organs.get(site.surface+str(leg),organs.get("pads"+str(leg)))
    if not section or section.key==site.key:return item
    if not Parts.Joints.known_foot(site.key):return item
    var old=Wild.mesh_data("fauna",site.key)
    if old.is_empty():return item
    var local=Vector3.ZERO
    for k in 3:
        var index=int(site.ids[k])
        if index<0 or index>=old.count:return item
        local+=old.xyz[index]*site.mix[k]
    if site.key.begins_with("claw_"):local.z=.234+(local.z-.234)*g.clawSize
    var p=r.paw_transform(leg)*local
    var best=INF
    var nearest=0
    for i in section.count:
        var d=p.distance_squared_to(verts[section.base+i])
        if d<best:
            best=d
            nearest=i
    var mapped=item.duplicate()
    mapped.site={"surface":section.surface,"key":section.key,"ids":[nearest,nearest,nearest],
        "mix":[1.,0.,0.],"flip":false,"parent":-1}
    return mapped

# Resolve older saves authored on the previous brow, nose or jaw. Only
# this short-lived placement is remapped. Undo, symmetry and ancestry still
# see the original site stored on the player's decoration.
func facial_mount(item:Dictionary)->Dictionary:
    var site:Dictionary=item.site
    var surface:String=site.surface
    if surface not in ["brows","jaw","teeth","tusks","lips","nose","nosebridge","cheeks","organ","crown","nape","ears"]:return item
    var section=organs.get(surface)
    var old_key:String=site.key
    # An inherited jaw mount survives enabling and disabling the visor.
    # Preserve the saved triangle so undo and the atelier remain exact.
    var to_ridge:bool=r.visor and old_key in ["feeding_nut","rostrum_nut"] and surface=="organ"
    var to_nut:bool=not r.visor and f.mouth=="nut" and old_key in ["ridgeback_bill","ridgeback_jaw"] and surface in ["organ","jaw"]
    if to_nut:section=organs.get("organ")
    if not section or section.key==site.key:return item
    if to_ridge or to_nut:pass
    elif surface=="organ":
        if f.mouth not in FEEDING or old_key!="rostrum_"+f.mouth or section.key!="feeding_"+f.mouth:return item
    elif surface in ["crown","nape","ears"]:
        if section.key!="regalia_"+old_key:return item
    elif surface in ["cheeks","nosebridge","nose"]:
        var legacy="nose_"+g.nose if surface=="nose" else surface
        if old_key!=legacy and not (g.nose=="nares" and old_key=="visage_nose_nares" and surface=="nose"):return item
        if section.key!="airways_"+legacy:return item
    elif old_key=="brows":
        if section.key!="orbit_ridge":return item
    elif old_key not in ["jaw","lips","teeth_fangs","teeth_snout","tusks"] or section.key!="visage_"+old_key:
        return item
    var old=Wild.mesh_data("fauna",old_key)
    if old.is_empty():return item
    var x:=Vector3.ZERO
    var target_bone=1
    var dominant=-1.
    for k in 3:
        var index=int(site.ids[k])
        if index<0 or index>=old.count:return item
        x+=old.xyz[index]*site.mix[k]
        if site.mix[k]>dominant:
            dominant=site.mix[k]
            target_bone=int(old.joints[index].x)
    if to_ridge and target_bone in [3,45]:section=organs.get("jaw",section)
    if to_nut:x=r.visor_point(x)
    elif surface=="cheeks":
        x.x*=r.face_width(x.z)*(.767-.234*smoothstep(.117,.267,absf(x.z-.083)))
        x.y+=.057*(r.cranial-1.)
    elif surface=="nosebridge":
        x.y*=1.+.851*(r.cranial-1.)*(1.-smoothstep(.083,.321,x.z))
        x.y-=.031+.067*smoothstep(.17,.386,x.z)
        x.x*=.792
        x=r.snout_point(x)
    elif surface=="brows":
        x.x*=r.face_width(x.z)
        x.y+=r.eye_line-.066
        x.z+=.175*(1.-g.gaze)
    elif surface in ["crown","nape","ears"]:
        var side:=signf(x.x)
        var pivot:=Vector3(.176*side,.149,-.084) if f.crown!="horn" else Vector3(0,.132,.016)
        if surface=="ears":
            pivot=Vector3(.226*side,.16,-.166)
            x=pivot+Basis(RIGHT,g.earTilt)*((x-pivot)*Vector3(1.,g.ear,g.ear)*g.crownSize)
        elif surface=="nape":
            pivot=Vector3(0,.181,-.118)
            var shape=Vector3(.821+.179*g.maneDensity,g.quills,g.quills)
            if g.coatType=="fur":shape*=Vector3(.87,.562,.927)
            x=pivot+(x-pivot)*shape
        else:x=pivot+(x-pivot)*g.crownSize
        x.x*=r.face_width(x.z)
        x.y+=(.116 if surface=="ears" else .25)*(r.cranial-1.)
    else:
        if surface=="nose":x=Muzzle.chamber(r,x)
        elif surface=="teeth":x.y=-.158+(x.y+.158)*g.fangLength
        elif surface=="tusks":x.y=-.2+(x.y+.2)*g.fangLength
        if surface!="nose":x=r.snout_point(x,surface=="organ",surface in ["jaw","tusks"] or target_bone in [3,45])
    var p:Vector3=r.head+r.size*x
    if r.contours:p+=r.organ_shift(surface,1. if x.x>=.0 else -1.)
    var best:=INF
    var nearest:=0
    for i in section.count:
        var id:int=section.base+i
        if to_nut and target_bone in [1,3] and target_bone!=bones[4*id]:continue
        var d=p.distance_squared_to(verts[id])
        if target_bone!=bones[4*id]:d+=.019
        if d<best:
            best=d
            nearest=i
    var mapped=item.duplicate()
    mapped.site={"surface":section.surface,"key":section.key,"ids":[nearest,nearest,nearest],
            "mix":[1.,0.,0.],"flip":site.flip,"parent":-1}
    return mapped

# A tail fan or paired fin from an older save has a different vertex
# layout. Resolve its old local point once in the high detail carrier.
func display_mount(item:Dictionary)->Dictionary:
    var site:Dictionary=item.site
    var section=organs.get(site.surface)
    if not section or section.key==site.key:return item
    var tip:bool=site.surface=="tailtip"
    if tip:
        if site.key!="tail_"+f.tail:return item
    elif site.surface!="wings" or site.key!="wing_fins":return item
    if section.key!="regalia_"+site.key:return item
    var old=Wild.mesh_data("fauna",site.key)
    if old.is_empty():return item
    var x:=Vector3.ZERO
    var wing:=0
    for k in 3:
        var id=int(site.ids[k])
        if id<0 or id>=old.count:return item
        x+=site.mix[k]*old.xyz[id]
        if not tip:wing=clampi(roundi(old.joints[id].x)-26,0,1)
    var center:Vector3=r.tail[3] if tip else r.wings[wing]
    if tip:
        # The new fan follows the terminal vertebra even on a taper.
        x=r.caudal.tip_frame()*x*sqrt(f.tailSize)*g.fanSize
    else:x*=g.backSize
    var aim:=center+x
    var best:=INF
    var nearest:=0
    var size:int=section.count if tip else section.count>>1
    for i in range(size*wing,size*(1+wing)):
        var d=aim.distance_squared_to(verts[section.base+i])
        if d<best:
            best=d
            nearest=i
    var mapped=item.duplicate()
    mapped.site={"surface":section.surface,"key":section.key,"ids":[nearest,nearest,nearest],
        "mix":[1.,0.,0.],"flip":site.flip,"parent":-1}
    return mapped

func decoration(i:int,skeleton_only:bool=false):
    var item:Dictionary=g.decorations[i]
    var ink=Wild.color3(Design.part_color(g,item))
    var j=0
    for t:Transform3D in r.mounts[i]:
        var start=indices.size()
        var bind=r.anchors[i][j]
        var site=item.get("site",{})
        var graft=[]
        # Surface ripples at the two shoulders must not aim a long pair
        # of membranes at different angles. Mirror the actual arm socket.
        if item.type=="membrane" and j and item.zone=="body" and not site:
            var mirror=Basis.FLIP_X
            var first:Transform3D=r.mounts[i][0]
            t=Transform3D(mirror*first.basis*mirror,mirror*first.origin)
            r.mounts[i][j]=t
        if site and site.has("surface"):
            var source=native_source()
            var mount=item
            if site.surface in ["pads","digits"]:mount=source.foot_mount(item,j)
            elif site.surface in ["wings","tailtip"]:mount=source.display_mount(item)
            else:mount=source.facial_mount(item)
            graft=Grafts.native_frame(source,mount,j)
        elif site and site.parent>=0 and site.parent<i and not r.carriers[site.parent].is_empty():
            graft=Grafts.frame(r.carriers[site.parent],item,j,self)
        if graft:
            t=graft[0]
            bind=graft[1]
            r.mounts[i][j]=t
            r.anchors[i][j]=bind
        var flip=-1 if item.get("flip",false) else 1
        var scale=Vector3(flip if j==0 else -flip,1,1)*item.size
        scale.z*=float(item.get("depth",1.))
        scale.x*=float(item.get("width",1.0))
        scale.y*=float(item.get("stretch",1.0))
        var offset=t.basis.y*float(item.get("offset",0))
        t.origin+=offset
        var attr={"binding":bind}
        var first_bone=-1
        var bone_count=0
        var limb=item.type in Parts.MOVING_LIMBS
        var extra_mouth=item.type in Wild.Faces.DIETS
        var ocular=item.type in Design.EYE_PARTS
        var fluid=item.type in WaterOrgan.NAMES
        if fluid or item.type in Parts.LIVE or extra_mouth:
            var side=-1 if t.origin.x<0 else 1
            if limb and item.mirrored and absf(t.origin.x)<.00001:side=1 if j==0 else -1
            if item.type=="strider" and item.get("plant",true):
                var y=Vector3(side*(item.get("splay",.146)+.39*item.get("roll",.0)),-1,sin(item.tilt)*.81).normalized()
                var x=y.cross(Vector3.BACK).normalized()
                t.basis=Basis(x,y,x.cross(y).normalized())*Basis(Vector3.UP,item.twist*(1 if j==0 else -1))
                scale.x=absf(scale.x)*flip*(-side)
                scale.y=maxf(.153,(t.origin.y-.009)/(1.229*maxf(.01,-y.y)))*sqrt(item.get("stretch",1.))
            var first=Wild.BONE_NAMES.size()+r.joint_count
            first_bone=first
            bone_count=8 if extra_mouth else 4 if limb else 2 if item.type in ["maw","beaklet","membrane"] else 1
            if Wild.Wings.Patagium.equipped(item):bone_count=Wild.Wings.Patagium.JOINTS
            if fluid:bone_count=3
            if ocular:bone_count=Eye.count(item.type)
            r.joint_count+=maxi(2,bone_count)
            var basis=t.scaled_local(scale)
            var bend=item.get("bend",1.)
            var motion={"index":first,"binding":bind,"base":t,"part":item,"side":side,"ordinal":j,"size":scale}
            if ocular:
                r.placed_eyes=true
                motion.eye=Eye.new(basis,first,item,g.pupil,j)
                attr.eye=motion.eye
            elif Wild.Wings.Patagium.equipped(item):
                motion.patagium=Wild.Wings.Patagium.new(basis,first,item)
                attr.patagium=motion.patagium
            elif extra_mouth:
                attr["start"]=first
                attr["extra_mouth"]=true
                var align=Basis(RIGHT,-PI*.5)
                motion.mount=basis*Transform3D(align,Vector3(0,-.154,-.023))
            elif limb:
                attr["start"]=first
                var chain=Fit.new(basis.scaled_local(Vector3(1.,1.,bend)),motion,g)
                if chain.grasping:
                    bone_count+=3
                    r.joint_count+=3
                elif chain.chela:
                    bone_count+=2
                    r.joint_count+=2
                motion.chain=chain
                attr.chain=chain
                motion.knee=chain.points[1]
                motion.heel=chain.points[2]
                motion.toe=chain.points[3]
            elif item.type in ["maw","beaklet"]:attr["start"]=first
            else:attr["binding"]=Vector3(first,first,.0)
            r.living.append(motion)
        var carrier=r.living.back().mount if extra_mouth else t.scaled_local(scale)
        if limb:carrier=attr.chain.source
        r.carriers[i].append({"transform":carrier,"binding":bind,"start":first_bone,"count":bone_count})
        if item.type in Design.Shape.SPANS:
            var shape=Design.Shape.new(item)
            var mount=r.carriers[i].back()
            mount.shape=shape
            mount.kind=item.type
            mount.first=verts.size()
            if shape.active:attr.curve=shape
            if fluid:
                var paddle=WaterOrgan.new(r.living.back(),shape)
                attr.paddle=paddle
                mount.paddle=paddle
                r.living.back().paddle=paddle
        if ocular:r.carriers[i].back().eye=attr.eye
        if limb:
            attr.chain.first_vertex=verts.size()
            r.carriers[i].back().chain=attr.chain
        if attr.has("patagium"):
            r.carriers[i].back().patagium=attr.patagium
            r.carriers[i].back().first=verts.size()
        elif item.type=="membrane":r.carriers[i].back().web=true
        if skeleton_only:j+=1;continue
        if ocular:
            attr.eye.draw(self,ink)
        elif extra_mouth:
            part(("feeding_" if item.type in FEEDING else "rostrum_")+item.type,r.living.back().mount,attr,ink)
        elif attr.has("patagium"):attr.patagium.draw(self,ink)
        elif item.type=="membrane":
            Wild.Wings.web(self,carrier,first_bone,ink)
        else:
            part(Design.Shape.shell_key(item.type),t.scaled_local(scale),attr,ink)
            if limb and attr.chain.foot:attr.chain.section=fitted_pad(attr.chain,ink)
        marks.append({"index":i,"flip":bool(j),"begin":start,"end":indices.size(),"base":t.origin,"bind":bind})
        j+=1


func fitted_pad(chain:Fit,ink:Vector3)->Dictionary:
    var foot=chain.foot
    var kind=foot.sole+str(foot.digits)
    var attr={"bone":chain.root+3,"ankle":chain.root+2,"foot":foot}
    if chain.grasping:attr.grasp=grasp(.247+foot.joints.curl)
    var section={"first":indices.size(),"base":verts.size(),"nail_index":-1,"nail_base":-1}
    part("sole_"+kind,chain.palm,attr,ink)
    if foot.nails!="bare" or foot.sole=="hoof":
        section.nail_index=indices.size()
        section.nail_base=verts.size()
        attr.talon=true
        part("ungual_"+kind,chain.palm,attr,ink)
    section.end=verts.size()
    return section

# A fitted pad has its own triangle numbering. Resolve the high-detail
# sample once per build, including curled fingers and hooked nails. If
# the shape changes, use the nearest surface until the old shape returns.
func fitted_mount(chain:Fit,site:Dictionary,aim:Vector3,exact:bool)->Array:
    var foot=chain.foot
    if not foot:
        var key=Design.Shape.shell_key("pincer" if chain.hand else "strider")
        var mesh=Wild.mesh_data("fauna",key)
        var t=chain.maps[3]
        var best=INF
        var nearest=0
        for k in range(Fit.shaft_count(mesh.joints),mesh.count):
            var d=aim.distance_squared_to(t*mesh.xyz[k])
            if d<best:
                nearest=k
                best=d
        var hinge=mesh.joints[nearest]
        return [t*mesh.xyz[nearest],chain.normals[3]*mesh.norm[nearest],Vector3(hinge.x,hinge.y,hinge.z)]
    var source=self
    var section=chain.section
    if lod!=HIGH or fitting_only:
        if not fitted_sources.has(chain.root):
            var temp=get_script().new()
            temp.g=g
            temp.r=r
            temp.lod=HIGH
            var record=temp.fitted_pad(chain,Vector3.ZERO)
            fitted_sources[chain.root]=[temp,record]
        source=fitted_sources[chain.root][0]
        section=fitted_sources[chain.root][1]
    var sample=site.get("contact",{})
    var has_nails=section.nail_base>=0
    var nail=sample.get("surface")=="digits" and has_nails
    var start=section.nail_base if nail else section.base
    var stop=section.nail_base if not nail and has_nails else section.end
    var name=("ungual_" if nail else "sole_")+foot.sole+str(foot.digits)
    if exact and sample.get("key")==name:
        var point=Vector3.ZERO
        var normal=Vector3.ZERO
        var bones={}
        for j in 3:
            var id=int(sample.ids[j])+start
            if id<start or id>=stop:
                normal=Vector3.ZERO
                break
            point+=source.verts[id]*sample.mix[j]
            normal+=source.normals[id]*sample.mix[j]
            for k in 2:
                var vertex=id*4+k
                var bone=source.bones[vertex]
                bones[bone]=bones.get(bone,.0)+source.weights[vertex]*sample.mix[j]
        if normal.length_squared()>.001:
            return [point,normal,Grafts.local_binding(bones,chain.root)]
    var nearest=start
    var best=INF
    for k in range(start,stop):
        var d=aim.distance_squared_to(source.verts[k])
        if d<best:
            best=d
            nearest=k
    var k=nearest*4
    var bind=Vector3(source.bones[k]-chain.root,source.bones[k+1]-chain.root,source.weights[k+1])
    return [source.verts[nearest],source.normals[nearest],bind]
