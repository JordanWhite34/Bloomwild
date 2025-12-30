extends RefCounted

# The same proportions, strides, pupils and joints as the field rig.
# Frames are sampled at 24fps in the native right-handed Y-up system.
const Beast=preload("res://actors/beast.gd")
const Capture=preload("res://actors/animation_data.gd")
const FRAMES=97
const FPS=24.
var table:Dictionary={}
var order:Array=[]
var keys={}
var keys_inv={}
var native=[]
var parents=[]
var isolated:Dictionary={}
var counter:Dictionary={}
var traces:Array=[]
var helpers={}
var times=PackedFloat32Array()
var peak=.0
var peaks={}

func row(index:int,p:int,head:Vector3,tail:Vector3,free=false,tag:String=""):
    var axis=Basis.IDENTITY
    var length=head.distance_to(tail)
    if free and length>.00001:
        # Local Y is the direction of longitudinal stretch. Decomposing a
        # world-space stretch along a diagonal would lose the shear terms.
        axis=Basis(Quaternion(Vector3.UP,(tail-head).normalized()))
    table[index]={"parent":p,"frame":Transform3D(axis,head),"span":length,"label":tag if tag else Wild.BONE_NAMES[index],"free":free}

static func point(v:Array)->Vector3:
    return Vector3(v[0],v[1],v[2])

func build(r):
    row(0,-1,r.core,r.core+Vector3(.0,.0,.48))
    row(29,0,Vector3(.0,r.core.y,-.46*r.half),r.tail[0])
    row(30,0,Vector3(.0,r.core.y,.43*r.half),r.neck)
    row(31,30,r.neck,r.head)
    row(1,31,r.head,r.head+Vector3.BACK*.44)
    row(2,1,r.eyes,r.eyes+Vector3.UP*.14)
    row(3,1,r.jaw,r.jaw+Vector3.BACK*.46)
    for i in 2:
        var sign_x=-1 if i==0 else 1
        row(4+i,1,r.ears[i],r.ears[i]+Vector3(.19*sign_x,.213,-.17))
        row(26+i,30,r.wings[i],r.wings[i]+Vector3(.612*sign_x,.31,-.02))
        row(38+i,26+i,r.wings[i]+Vector3(.612*sign_x,.31,-.02),r.wings[i]+Vector3(1.212*sign_x,.23,-.12))
        row(40+i,1,r.rostral_bones[i],r.rostral_bones[i]+Vector3(.2*sign_x,-.03,.22))
    for j in 3:
        var pt=r.rostral_bones[2+j]
        row(42+j,1 if j==0 else 41+j,pt,r.rostral_bones[3+j] if j<2 else pt+Vector3(.0,-.16,.13))
    row(45,3,r.rostral_bones[5],r.rostral_bones[5]+Vector3(.0,-.03,.165))
    for eye in r.orbits:
        var n=eye.bone
        row(n,1,eye.center,eye.pupil)
        row(n+1,n,eye.pupil,eye.pupil+eye.axis.z*.037)
        var orbit:Basis=eye.axis
        if orbit.determinant()<0.:orbit.x=-orbit.x
        table[n+1].frame.basis=orbit
        for k in 2:
            var lid=eye.center+eye.axis.y*(.038 if not k else -.038)
            row(n+2+k,1,lid,lid+eye.axis.z*.044)
    row(24,29 if r.creeping else 0,r.tail[0],r.tail[1])
    row(25,24,r.tail[1],r.tail[2])
    row(28,25,r.tail[2],r.tail[3])
    for i in r.legs.size():
        var l=r.legs[i]
        if l.off:continue
        var fk=l.hand
        var par=29 if l.rear else 30
        row(6+i,par if fk else 0,l.hip,l.knee,not fk)
        row(12+i,6+i,l.knee,l.heel,not fk)
        row(32+i,12+i,l.heel,l.foot,not fk)
        row(18+i,32+i,l.foot,l.foot+Vector3(.0,-.062,.19))
    var fitted={}
    for item in r.living:
        if item.has("chain") and item.part.type=="strider" and item.part.get("plant",true):
            for j in 3:fitted[item.index+j]=true
    for v in Capture.new().skeleton(r).joints:
        var k=int(v[0])
        var free=fitted.has(k)
        var origin=point(v[2])
        var p=int(v[4])
        row(k,0 if free and not fitted.has(p) else p,origin,point(v[3]),free,str(v[1]))
    # A fitted iris is a rotating, flattened ellipsoid. Its local
    # matrices, along with weighted sockets that straddle several
    # moving bones, need a second rotation to preserve their shear.
    for item in r.living:
        if item.has("eye"):
            for k in range(item.index+1,item.index+5):helpers[k]=true
        if item.binding.z>.00001 and not fitted.has(item.index):helpers[item.index]=true
    for k in table:
        if k>=Wild.BONE_NAMES.size() and table[k].parent>=0 and k not in fitted and not (table[k].label.begins_with("Toe") or table[k].label.begins_with("Claw")):helpers[k]=true
        if k in [26,27,38,39,40,41,42,43,44,45]:helpers[k]=true
    # Only independently solved paws and legs ignore parental scale.
    # Each stretch gets a reciprocal node shared by its immediate children.
    for k in table:
        if table[k].free or (table[k].parent>=0 and table[table[k].parent].free):
            isolated[k]=true
    var pending=table.keys()
    while pending:
        var before=pending.size()
        for n in pending.duplicate():
            var x=table[n]
            if x.parent<0 or x.parent in keys:
                var parent=keys.get(x.parent,-1)
                if n in isolated and x.parent>=0:
                    if x.parent not in counter:
                        counter[x.parent]=slot(-1,parent,Transform3D.IDENTITY,"Preserve length • "+table[x.parent].label,x.parent)
                    parent=counter[x.parent]
                if n in helpers:
                    parent=slot(-2,parent,x.frame,x.label+" • axis")
                    traces[parent].split=n
                var index=slot(n,parent,x.frame,x.label)
                keys[n]=index
                keys_inv[index]=n
                pending.erase(n)
        if before==pending.size():return false
    return true

func slot(id:int,parent:int,basis:Transform3D,title:String,reciprocal:int=-1)->int:
    var index=traces.size()
    order.append(id)
    parents.append(parent)
    native.append(basis)
    traces.append({"name":title,"fix":reciprocal,"rotation":PackedFloat32Array(),"translation":PackedFloat32Array(),
        "scale":PackedFloat32Array(),"last":Quaternion.IDENTITY,"reference":Transform3D.IDENTITY})
    return index

func trace(model:Dictionary,detector:Callable=Callable(),swim=false)->bool:
    var r=model.rig
    if not build(r):return false
    var performer=Beast.new(false)
    performer.r=r
    performer.g=r.g
    performer.browser.fit(r)
    for j in r.joint_count:performer.pose.append(Transform3D.IDENTITY)
    for j in FRAMES:
        times.append(j/FPS)
        if swim:Capture.swim_pose(performer,j)
        else:Capture.gallery_pose(performer,j)
        if detector.is_valid():detector.call(j,performer.pose)
        var actual:Array[Transform3D]=[]
        for i in order.size():
            var id=order[i]
            var track=traces[i]
            var par=parents[i]
            var inherit=actual[par] if par>=0 else Transform3D.IDENTITY
            var matrix=Transform3D.IDENTITY
            var target=Transform3D.IDENTITY
            if id==-2:
                target=performer.pose[track.split]*native[i]
                matrix=inherit.affine_inverse()*target
                matrix.basis=split_left(matrix.basis)
            elif track.fix>=0:
                var gain=inherit.basis.get_scale().abs()
                matrix.basis=Basis.from_scale(Vector3.ONE/gain.max(Vector3.ONE*.00001))
            else:
                target=performer.pose[id]*native[i]
                matrix=inherit.affine_inverse()*target
            if j==0:
                var prev=par
                while prev>=0 and order[prev]==-1:prev=parents[prev]
                if track.fix<0:track.reference=(native[prev].affine_inverse() if prev>=0 else Transform3D.IDENTITY)*native[i]
            var sz=matrix.basis.get_scale().max(Vector3.ONE*.00001)
            var quat=matrix.basis.orthonormalized().get_rotation_quaternion().normalized()
            if track.last.dot(quat)<.0:quat=-quat
            if not quat.is_finite() or not sz.is_finite() or not matrix.origin.is_finite():
                performer.free()
                return false
            track.last=quat
            track.translation.append(matrix.origin.x)
            track.translation.append(matrix.origin.y)
            track.translation.append(matrix.origin.z)
            track.rotation.append(quat.x)
            track.rotation.append(quat.y)
            track.rotation.append(quat.z)
            track.rotation.append(quat.w)
            track.scale.append(sz.x)
            track.scale.append(sz.y)
            track.scale.append(sz.z)
            var rebuilt=inherit*Transform3D(Basis(quat).scaled_local(sz),matrix.origin)
            actual.append(rebuilt)
            if id>=0:
                # Measure the residual even on non-uniformly opening eyelids.
                for col in 3:
                    var err=(rebuilt.basis[col]-target.basis[col]).length()
                    if err>.0001:peaks[id]=maxf(peaks.get(id,0.),err)
                    peak=maxf(peak,err)
    performer.free()
    return true

# Left rotation and principal scale in A = U S V^T. No sorting of axes.
# Leaving a near-degenerate pair alone keeps the interpolation continuous
# between samples when a brow goes from still to moving.
static func split_left(a:Basis)->Basis:
    var metric=a.transposed()*a
    var dirs=Basis.IDENTITY
    for j in 5:
        var active=false
        for p in 3:
            var q=(p+1)%3
            var c=metric[q][p]
            if absf(c)<.000001:continue
            var diff=metric[q][q]-metric[p][p]
            var angle=.5*atan2(2.*c,diff)
            if angle>.78539816:angle-=PI*.5
            if angle<-.78539816:angle+=PI*.5
            var sn=sin(angle)
            var cs=cos(angle)
            var plane=Basis.IDENTITY
            var u=plane[p]
            var v=plane[q]
            plane[p]=u*cs-v*sn
            plane[q]=u*sn+v*cs
            metric=plane.transposed()*metric*plane
            dirs=dirs*plane
            active=true
        if not active:break
    return a*dirs
