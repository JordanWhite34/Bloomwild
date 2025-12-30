extends RefCounted
# Folds on the cheek and bridge are fitted to the live skull. In the
# Blender sheets the first two binding channels are station and angle,
# the third is the proportion of the lower jaw's motion. Sculpting the
# mesh in Blender changes the offset from that neutral skin.
const DETAIL={"cheeks":[[48,30],[22,15],[11,8]],"nosebridge":[[53,34],[23,17],[9,9]]}
const SEATS={
    "croc":Vector3(.792,.167,.808),"sip":Vector3(.873,.256,.258),
    "beak":Vector3(.944,.222,.315),"nut":Vector3(.941,.246,.319),
    "sieve":Vector3(.884,.141,.378),"pick":Vector3(.778,.19,.343),
    "borer":Vector3(.913,.151,.281),"shears":Vector3(.868,.157,.232),
    "raker":Vector3(.83,.163,.232)}
const BASES={
    "valve":Vector3(.174,.027,.476),"high":Vector3(.112,.166,.31),
    "snub":Vector3(.0,-.033,.684),"leaf":Vector3(.123,.059,.567),
    "pad":Vector3(.0,-.033,.684),"ridge":Vector3(.0,.009,.539),
    "pit":Vector3(.151,.02,.586),"tubes":Vector3(.141,.027,.565),
    "nares":Vector3(.145,.023,.569)}

static func seat(g:Dictionary,visor:bool)->Transform3D:
    # The crown and the flared margin of a breathing organ retain their
    # proportions as the root is seated on a bill, rostrum or short snout.
    var guide:Vector3=BASES.get(g.nose,Vector3.ZERO)
    var mouth:String=g.form.mouth
    var place:=guide
    var span:=Vector3.ONE
    if mouth in SEATS:
        var m:Vector3=SEATS[mouth]
        if visor:m=Vector3(1.033,.255,.413)
        var f:=.82 if g.nose in ["pad","snub","ridge"] else 1.
        place.z=m.z
        place.y=m.y
        if g.nose in ["pad","snub"]:place.y-=.029
        if g.nose=="ridge":place.y-=.021
        if g.nose=="high":place.y-=.016
        place.x=guide.x*m.x*f
        span=Vector3(m.x*f,f,.791)
        if g.nose=="nares" and mouth in ["shears","raker"]:
            place=Vector3(.123,.083,.352)
            span=Vector3(.901,.857,.637)
    var amount:float=g.organScale
    if g.nose in ["tubes","snub","leaf","high"] and mouth in SEATS:
        amount*=.858
    if g.nose=="high" and mouth not in SEATS:
        place.y-=.029
        amount*=.924
    # Grow outwards from the supporting pad. Continuous pads remain whole
    # along the sagittal plane at all sizes.
    span*=amount
    if g.nose in ["ridge","pad","snub"]:span.x*=pow(amount,-.329)
    return Transform3D(Basis.IDENTITY.scaled(span),place-guide*span)

static func chamber(rig,point:Vector3)->Vector3:
    var x:Vector3=rig.nasal_fit.origin
    x.x*=signf(point.x)
    x+=rig.nasal_fit.basis*point
    if rig.visor:return rig.visor_point(x)
    if rig.g.nose=="nares" and rig.form.mouth in ["shears","raker"]:
        # The upper plate narrows to a point beneath the paired slits.
        # Roll their anterior edges back into the tip of the plate.
        var t:=x.z-.352
        x.z-=.024*smoothstep(.032,.106,t)
        var taper:=1.-smoothstep(.018,.136,t)
        x.x*=1.-1.69*t-.032*smoothstep(.021,.083,t)
        x.y=.071-t*(.48+1.191*t)+(x.y-.071)*(.174+.826*taper)-.013*smoothstep(.028,.074,t)
    return rig.snout_point(x,rig.custom_jaw)

static func drape(s,part:String):
    var key:="airways_"+part
    var source:Dictionary=Wild.mesh_data("fauna",key+["","_game","_light"][s.lod])
    if source.is_empty():return
    var r=s.r
    var sheet=part=="cheeks"
    var begin:int=s.verts.size()
    var index_from:int=s.indices.size()
    var scale:float=r.size
    var width:float=.743 if s.g.coatType=="fur" else 1.
    var crest=s.g.cranium in ["shelf","shield","drake","dinosaur","adze"]
    var skull=r.SKULL
    var size:float=width*(1.12 if crest else .93)
    var slices:Array=DETAIL[part][s.lod]
    var points:PackedVector3Array=source.xyz
    var joints:PackedVector4Array=source.joints
    var pigment:PackedVector3Array=source.pigment
    var base:PackedVector3Array=source.fixed
    var indices:PackedInt32Array=source.indices
    for i in points.size():
        var at:=joints[i]
        var t:=clampf(at.x,.0,1.)
        var u:=(t-.088)/.912
        var sn:=sin(at.y)
        var cn:=cos(at.y)
        var a:=t*10.
        var j:=int(a)
        var b:Vector4=skull[j].cubic_interpolate(skull[mini(j+1,10)],skull[maxi(j-1,0)],skull[mini(j+2,10)],a-j)
        var offset:=points[i]-Vector3(sn*b.z,b.y+cn*b.w,b.x)
        var chin:float=at.z
        if sheet:
            var socket:float=(t-r.socket_u)/r.socket_width
            var h:float=(cn-r.socket_c)/r.socket_depth
            var over:float=exp(-1.018*socket*socket-1.047*h*h)
            if not r.hidden_eyes:
                offset-=Vector3(sn,cn,.0)*over*.034
            chin*=s.g.jaw*.173
            if r.custom_jaw:
                offset*=1.-.714*smoothstep(.363,.49,t)
                chin*=.481
        elif s.g.vision=="cyclops":
            offset.y-=.086*exp(-123.*(u-.376)*(u-.376)-7.*sn*sn)
        var station:Vector4=r.skull(t)
        var facial:Vector4=r.facial_planes(t,sn,cn)
        var axis:Vector3=r.head+Vector3(0.,station.y,station.x)
        var radial:Vector3=r.cranial_skin(t,sn,cn,station,facial)
        var p:Vector3=r.skin_sample("head",u,sn,cn,axis,radial)+offset*scale*size
        var dye:=pigment[i]
        var tint:Vector3=base[i]+dye.x*s.coat+dye.y*s.belly+dye.z*s.accent
        var boundary:float=clampf(.796+.23*cn,.21,1.)
        var skin:Vector3=s.skin_tint(t,cn,facial)
        tint=tint.lerp(skin,.712+boundary*.173)
        if sheet:
            var u0:=clampf((t-.117)/.429,.0,1.)
            var v0:=clampf((absf(at.y)-1.20)/1.5,.0,1.)
            var edge:=minf(minf(u0,1.-u0),minf(v0,1.-v0))
            chin=chin*smoothstep(.0,.21,edge)+r.jaw_binding(t,cn).z
            tint=tint.lerp(skin,.706*(1.-smoothstep(.0,.17,edge)))
        var bind:=Vector3(1.,3.,clampf(chin,.0,.431))
        s.put(p,Vector3(sn,cn,.0),tint,bind,1.,.795+.205*u,sn,cn)
    for j in indices:s.indices.append(begin+j)
    for half in 2 if sheet else 1:
        var start:int=begin+half*slices[0]*slices[1]
        normals(s,start,slices[0],slices[1])
    if s.lod==0:s.register_organ(part,key,begin,index_from,-1)

static func normals(s,start:int,rows:int,n:int):
    # Refit normals after the skull and brush have deformed this sheet.
    var verts:PackedVector3Array=s.verts
    for j in rows:
        var row:=start+n*j
        var after:=row+n if j<rows-1 else row
        var before:=row-n if j>0 else row
        for k in n:
            var axial:=verts[after+k]-verts[before+k]
            var hoop:=verts[row+mini(k+1,n-1)]-verts[row+maxi(0,k-1)]
            var normal:=axial.cross(hoop)
            if normal.length_squared()<.0000000000002:continue
            var ref:Vector3=s.normals[row+k]
            if normal.dot(ref)<.0:normal=-normal
            s.normals[row+k]=normal.normalized()

# Preserve the original vertices, bindings and native attachment slots.
# The wax coordinate separates the folded rim of a naris from its
# supporting cartilage. Work before the snout and bill deformations.
static func naris(r,p:Vector3,wax:float)->Vector3:
    if r.g.nose=="nares" and r.form.mouth in ["shears","raker"] and wax<=.027:
        p.y-=.019
        p.x*=.906
    if r.g.nose!="nares" or r.custom_jaw or r.visor:return p
    var strip:=smoothstep(.358,.507,p.z)*(1.-smoothstep(.617,.716,p.z))
    var origin:=signf(p.x)
    if wax>.029:
        # Pull the lower alar rim slightly forward and toward the cheek.
        # Its base dives beneath the host, leaving the nasal lumen open.
        var lip:=smoothstep(.046,.129,wax)
        var ridge:=.326+.674*lip
        var root:=smoothstep(.438,.523,p.z)*(1.-smoothstep(.599,.657,p.z))
        var alar:=smoothstep(.561,.643,p.z)
        var broad:=smoothstep(.463,.544,p.z)
        var offset:=p.x-origin*(.156+.091*(.558-p.z))
        var inlet:=smoothstep(.489,.553,p.z)*(1.-smoothstep(.591,.647,p.z))
        p.x+=origin*(.002+.006*root)*ridge-offset*.047
        p.y+=.0027*lip
        p.y-=.007*alar+.009*(1.-broad)
        p.z-=.011*alar*(1.-.674*lip)
        p.z+=.004*(1.-broad)
        # The upper hood originates under the bridge. Roll its caudal
        # edge underneath the exposed cuticle instead of leaving a point.
        var trailing:=smoothstep(.001,.052,p.y)*(1.-smoothstep(.503,.571,p.z))
        var lip_root:=(1.-smoothstep(.047,.123,wax))*trailing
        p.y-=.022*lip_root+.006*trailing
        p.x-=origin*.011*lip_root
        p.z-=.007*lip_root
        # Sink the intake on either end and keep the middle clear.
        p.x-=origin*.011*(1.-inlet)*(1.-.619*lip)
    else:
        # Bury the long cartilage on its return to the maxilla.
        var groove:=smoothstep(.104,.167,absf(p.x))
        var foot:=smoothstep(.44,.632,p.z)
        var nostril:=smoothstep(.442,.553,p.z)*(1.-smoothstep(.609,.684,p.z))
        p.x*=.895+.122*strip*groove+.039*nostril-.142*foot
        p.y-=.009+.014*foot+.013*(1.-nostril)
        p.z-=.017*foot
    return p

static func olfactory_color(s,p:Vector3,n:Vector3,bind:Vector3,c:Vector3,x:Vector3,rest:Vector3,wax:float):
    var phi:=atan2(x.x,x.y+.071)
    var u:=.795+.205*clampf((rest.z+.259)*.916,.0,.972)
    var sn:=sin(phi)
    var cn:=cos(phi)
    if wax<=.027:
        var tint:Vector3=s.coat.lerp(s.dark,.249+.337*smoothstep(.523,.722,rest.z))
        var rise:=smoothstep(.023,.163,absf(rest.x))
        var local:=clampf((rest.z-.303)*2.68,.0,1.)
        var root:=1.-sin(PI*local)
        var fade:=clampf(.321+.413*root+.114*rise,.0,.936)
        c=c.lerp(tint,fade)
        var radial:=Vector3(sn,cn+.237,.52+.62*root).normalized()
        var merge:=smoothstep(-.463,.371,n.dot(radial))
        n=n.lerp(radial,(.42+.391*root)*merge).normalized()
        s.put(p,n,c,bind,1.,u,sn,cn)
        return
    # Keep the bridge firmly seated. Follow cartilage above the lip,
    # reducing movement where the two halves of a pad meet.
    var motion:=smoothstep(.022,.142,wax)*smoothstep(.003,.054,absf(rest.x))
    bind=Vector3(1,71+int(rest.x>.0),motion)
    var center:=1.-smoothstep(.021,.129,absf(p.x-s.r.head.x))
    var light:=c.dot(Vector3(.266,.601,.133))
    var wet:=smoothstep(.046,.184,wax)
    var air:=smoothstep(.117,.186,wax)*(1.-smoothstep(.063,.135,light))
    var core:=1.-smoothstep(.067,.177,light)
    var dye:Vector3=s.coat.lerp(s.dark,.326+.373*wet)
    var fold:=smoothstep(.025,.061,wax)*(1.-smoothstep(.139,.181,wax))
    c=c.lerp(s.coat,.096*center)
    c=c.lerp(dye,.776*fold)
    c*=1.-.326*air
    if s.g.nose=="nares":
        var lift:=smoothstep(.111,.163,absf(rest.x))
        var normal:=Vector3(signf(rest.x)*lerpf(.52,.93,lift),.819,.821).normalized()
        var root:=(1.-smoothstep(.069,.166,wax))*smoothstep(-.391,.226,n.dot(normal))
        n=n.lerp(normal,.57*root).normalized()
        var warm:=Vector3(.294,.149,.112)
        var return_lip:=smoothstep(.061,.111,wax)*(1.-smoothstep(.139,.182,wax))
        c=c.lerp(s.coat,.377*root).lerp(warm,.212*return_lip)
        c*=1.026+.084*root
    s.put(p,n,c,bind,-1.,u,sn,cn,clampf(.016+.067*wet+.042*(1.-core),.028,.119))

# The outer lip thins into the mouth corner and the mandibular rim.
# Preserve the inner edge for occlusion while the mouth is open.
static func labium(p:Vector3,n:Vector3,info:Vector4)->Vector3:
    var root:=1.-smoothstep(.144,.341,p.z)
    if info.w<.11:
        p.x*=1.-.048*root
        p.y-=.004*root
        return p
    var lower:=int(info.x)==3
    var rim:=smoothstep(-.578,.667,n.y if lower else -n.y)
    var tip:=smoothstep(.592,.718,p.z)
    var arc:=sin(PI*clampf((p.z-.173)/.521,.0,1.))
    var pressure:=.124*root+.047*smoothstep(.087,.237,p.z)*(1.-rim)+.009*arc
    p.x*=1.-pressure
    p.z-=.012*tip*(1.-rim)
    p.y+=(.006 if lower else -.008)*(root+.483*smoothstep(.073,.142,p.z)*(1.-rim))
    return p

static func labial_color(s,p:Vector3,n:Vector3,bind:Vector3,c:Vector3,rest:Vector3,relief:Vector3,info:Vector4):
    var lower:=int(info.x)==3
    var tip:=smoothstep(.571,.704,rest.z)
    var root:=1.-smoothstep(.238,.461,rest.z)
    var face:=relief.y if lower else -relief.y
    var side:=smoothstep(-.628,.361,face)
    var rim:=smoothstep(-.123,.696,face)
    var phi:=atan2(rest.x,rest.y+.061)
    var sn:=sin(phi)
    var cn:=cos(phi)
    var skin:Vector3=s.coat.lerp(s.belly,.366 if lower else .047)
    var pigment:Vector3=skin.lerp(s.dark,.681+.287*rim)
    var amount:=clampf((.396+.582*side+.184*tip)*(1.-.913*root),.0,1.)
    var tone:=skin.lerp(pigment,amount).lerp(c,.184*amount)
    tone*=.947-.374*rim*(1.-.806*root)
    var medial:=Vector3(sn,.769*cn,.094+.831*tip).normalized()
    var merge:=smoothstep(-.343,.339,n.dot(medial))
    n=n.lerp(medial,(.236+.567*root)*merge*(1.-.461*rim)).normalized()
    var u:=.795+.205*clampf((rest.z+.259)*.93,.03,.954)
    var end:=smoothstep(.203,.419,rest.z)
    s.put(p,n,tone,bind,1.,u,sn,cn,.072*end+.121*amount*rim)

# The tooth-bearing rim continues under the mobile lip. The carrying
# sheet turns into the masseter between the upper and lower arcades.
static func ramus(p:Vector3,wax:float)->Vector3:
    if wax< -1.9:
        var row:=floorf(-wax)
        var along:=clampf((row-2.)*.001,.0,1.)
        var around:=clampf((-wax-row)/.91,.0,1.)
        var arch:=smoothstep(.482,.751,along)*(1.-smoothstep(.833,.962,along))
        var crown:=smoothstep(.041,.313,around)*(1.-smoothstep(.613,.889,around))
        var notch:=exp(-126.*(around-.456)*(around-.456))
        p.x*=1.+arch*(.026*crown-.049*notch)
        p.y+=.009*arch*(1.-smoothstep(.186,.42,around))
        return p
    var arch:=smoothstep(.109,.314,p.z)*(1.-smoothstep(.529,.642,p.z))
    var height:=smoothstep(-.291,-.204,p.y)
    var tip:=smoothstep(.527,.617,p.z)
    p.x*=1.+(.073*arch+.041*tip)*height
    p.y+=.006*arch*height
    return p
