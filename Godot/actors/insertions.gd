extends RefCounted
# Soft tissue over the root of a horn, ear or chewing blade.
# Work on the final deformed rest mesh. The Blender carriers keep their
# original vertices, triangles and skin weights for child attachments.
# Principal loft intervals and angular divisions in the Blender sources.
# Caps and branching tines are outside these ranges.
const SHAFT=[Vector2i(96,32),Vector2i(39,16),Vector2i(19,8)]
const RAILS={
    "strider":SHAFT,
    "pincer":SHAFT,
    "horns":[Vector2i(66,23),Vector2i(25,12),Vector2i(14,8)],
    "ram":[Vector2i(94,22),Vector2i(41,12),Vector2i(23,7)],
    "branch":[Vector2i(51,17),Vector2i(22,10),Vector2i(11,6)],
    "earfin":[Vector2i(36,34),Vector2i(18,18),Vector2i(9,10)],
    "blade":[Vector2i(46,23),Vector2i(19,13),Vector2i(11,7)]
}
var s
var cols:int
var head_row:int
var end:int
var v:PackedVector3Array
var n:PackedVector3Array
var c:PackedColorArray

func _init(sculpt):
    s=sculpt
    cols=s.ring_size
    end=s.ring_config.size()-1
    head_row=s.head_row

func read_skin():
    if not v.is_empty():return
    v=s.verts.slice(0,s.body_end)
    n=s.normals.slice(0,s.body_end)
    c=s.colors.slice(0,s.body_end)

# Find the closest point in the continuous tail-to-skull skin chart.
# A two-variable correction follows the actual sculpted surface, including
# narrow cheek furrows, broad brow ridges and user relief strokes.
func project(p:Vector3,seed:Vector2)->Array:
    var row:=seed.x
    var col:=seed.y
    for j in 5:
        col=fposmod(col,cols)
        row=clampf(row,.0,end-.001)
        var a:=int(row)*cols+int(col)
        var b:=int(row)*cols+(int(col)+1)%cols
        var y:=row-floorf(row)
        var x:=col-floorf(col)
        var q:=v[a].lerp(v[a+cols],y)
        var radial:=v[b].lerp(v[b+cols],y)-q
        var d:=p-q-radial*x
        var axial:=(v[a+cols]-v[a]).lerp(v[b+cols]-v[b],x)
        var u:=axial.length_squared()
        var w:=radial.length_squared()
        var f:=axial.dot(radial)
        var den:=maxf(1.e-13,u*w-f*f)
        var shift:=Vector2(w*axial.dot(d)-f*radial.dot(d),u*radial.dot(d)-f*axial.dot(d))/den
        if j==4 or shift.length_squared()<.009:
            var axis:=n[a].lerp(n[a+cols],y).lerp(n[b].lerp(n[b+cols],y),x).normalized()
            if axis==Vector3.ZERO:axis=n[a]
            var tint:=c[a].lerp(c[a+cols],y).lerp(c[b].lerp(c[b+cols],y),x)
            var station:=lerpf(s.ring_config[int(row)][0],s.ring_config[int(row)+1][0],y)
            var phi:=TAU*col/cols
            return [d.dot(axis),axis,tint,Vector3(station,sin(phi),cos(phi)),Vector2(row,col)]
        var limit:=.097*cols
        row+=clampf(shift.x,-limit,limit)
        col+=clampf(shift.y,-limit,limit)
    return []

func seed_at(zone:String,u:float,angle:float)->Vector2:
    var row:float=s.first_row+s.body_sections*u
    if zone=="head":row=lerpf(head_row,end,u)
    elif zone=="neck":row=lerpf(s.first_row+s.body_sections,head_row,u)
    elif zone=="tail":row=s.first_row*(1.-.931*(1.-u))
    return Vector2(row,cols*angle/TAU)

func muzzle(first:int,count:int):
    # The premaxilla's upper surface used to keep a single bright pigment
    # right through the dark socket of the eye. Follow the infraorbital
    # markings and tangent beyond the join, fading into the cutting edge.
    var head:Vector3=s.r.head
    var scale:float=s.r.size
    for k in range(first,first+count):
        var q:=4*k
        if s.rest[q+3]!=1. or s.atlas[q+3]!=0.:continue
        var top:bool=s.bones[q]==1
        var p:Vector3=s.verts[k]
        var local:Vector3=(p-head-s.r.mouth_shift)/scale
        if local.z<.02:continue
        var phi:=atan2(local.x,local.y+.009)
        var surface:=project(p,seed_at("head",.347,phi))
        var tip:=smoothstep(.48,.72,absf(local.z))
        var amount:float=(1.-smoothstep(.009,.079,absf(surface[0])/scale))*(1.-tip)
        amount*=1.-smoothstep(.465,.587,(surface[4].x-head_row)/(end-head_row))
        if amount<.001:continue
        var axis:Vector3=surface[1]
        var normal:Vector3=s.normals[k]
        var fit:=smoothstep(.118,.817,normal.dot(axis))
        var blend:float=amount*fit*(.958 if top else .483)
        var uv:Vector3=surface[3]
        var chart:=Vector2(s.atlas[q+1],s.atlas[q+2]).lerp(Vector2(uv.y,uv.z),blend).normalized()
        s.atlas[q]=lerpf(s.atlas[q],uv.x,blend)
        s.atlas[q+1]=chart.x
        s.atlas[q+2]=chart.y
        s.normals[k]=normal.lerp(axis,blend).normalized()
        s.colors[k]=s.colors[k].lerp(surface[2],amount*(.974 if top else .677))


# Each rail follows the outer wall of the rescaled Blender part. Search
# independently at each azimuth, so an inclined horn has a deeper
# insertion on its leading edge. End the tissue UNDER the exposed wall.
func socket(kind:String,first:int,seed:Vector2):
    var blade:=kind=="blade"
    var ear:=kind=="earfin"
    var limb:=kind in ["strider","pincer"]
    var grid:Vector2i=RAILS[kind][s.lod]
    var step:=grid.y
    if first<0 or first+(grid.x+1)*step>s.verts.size():return
    if not limb:read_skin()
    var rail:=.163 if limb else .338 if blade else .246 if ear else .127
    var radius_pack:=first+roundi(grid.x*rail)*step
    var center:=Vector3.ZERO
    for j in step:center+=s.verts[radius_pack+j]
    center/=step
    var width:=.0
    for j in step:width+=center.distance_to(s.verts[radius_pack+j])
    width/=step
    if width<.012:return
    if limb or ear:
        if limb:
            if (seed.x>=s.first_row and seed.x<=s.first_row+s.body_sections) and s.lod<2:
                var girth:=clampf(width*1.173,.117,.349)
                s.Physique.Fascia.junction(s,{"thickness":girth/.184,"rear":false},first,step,roundi(.291*grid.x))
        else:auricle(first,seed,grid,width)
        return
    var upper:=roundi(grid.x*(.477 if blade else .267))
    var lower:=roundi(grid.x*(.142 if blade else .039))
    var heights:=PackedFloat32Array()
    var depth:=width*(.782 if blade else .431)
    var reach:=.0
    for j in step:
        var begin:=first+j
        var lo:=lower
        var hi:=upper
        while hi-lo>1:
            var mid:=(lo+hi)>>1
            if project(s.verts[begin+mid*step],seed)[0]<depth:lo=mid
            else:hi=mid
        var a:float=project(s.verts[begin+lo*step],seed)[0]
        var b:float=project(s.verts[begin+hi*step],seed)[0]
        var t:=clampf((depth-a)/maxf(width*.024,b-a),.0,1.)
        heights.append(lo+t)
        reach+=lerpf(a,b,t)
    if reach<-.072*width*step or reach>width*step:return
    var samples:=[]
    var mean:=Vector3.ZERO
    for j in step:
        # Smooth the edge in the material's own coordinates. Flutes in
        # the horn should not saw teeth into the skin over its root.
        var h:=.389*heights[j]+.237*(heights[(step+j-1)%step]+heights[(j+1)%step])
        h+=.0685*(heights[(step+j-2)%step]+heights[(j+2)%step])
        var k:=first+step*int(h)+j
        var f:=h-floorf(h)
        var p:Vector3=s.verts[k].lerp(s.verts[k+step],f)
        var axis:Vector3=s.normals[k].lerp(s.normals[k+step],f).normalized()
        var w:=lerpf(s.weights[4*k+1],s.weights[4*(k+step)+1],f)
        var joint:=Vector3(s.bones[4*k],s.bones[4*k+1],w)
        samples.append([p,axis,joint,s.colors[k].lerp(s.colors[k+step],f)])
        mean+=p
    mean/=step
    # Grow the cuff from the actual shaft into the underlying skin.
    # The extra rings never enter the serialized carrier, so its
    # keyed triangles stay put.
    var growth:=Vector3.ZERO
    if not blade:
        for i in step:growth+=s.verts[first+step*upper+i]-s.verts[first+i]
        growth=growth.normalized()
    var columns:=[]
    for j in step:
        var a=samples[j]
        var tip:Vector3=a[0]
        var radial:Vector3=(tip-mean).normalized()
        var d:=project(tip,seed)
        var flank:Vector3=d[1]
        var axis:Vector3=a[1]
        if not blade:
            # At the tip of a narrow muzzle a broad root can span both
            # sides of the skull. Retain the shaft's angular order there.
            var flare:=radial.slide(growth)
            if flare.length_squared()>.01:radial=flare.normalized()
            flank=flank.lerp(growth,.647).normalized()
        var rim:=radial.slide(flank)
        if rim.length_squared()<.062:rim=axis.slide(flank)
        rim=rim.normalized()
        var skirt:=tip+rim*width*(.549 if blade else .313)
        var bed:=project(skirt,d[4])
        var normal:Vector3=bed[1]
        var foot:Vector3=skirt-normal*(bed[0]+width*(.091 if blade else .077))
        var lip:=tip-radial*width*.061
        var positions:Array
        if blade:
            if foot.distance_to(tip)>width*1.778:return
            var heel:=foot+normal*width*.209-rim*width*.189
            var ridge:=tip+rim.lerp(radial,.27)*width*.168-flank*width*.154
            var line:=tip+rim.lerp(radial,.586)*width*.053-flank*width*.063
            var shoulder:=heel.lerp(ridge,.479)+flank*width*.037
            positions=[foot,heel,shoulder,ridge,line,lip]
        else:
            # Draw the foot toward the skin chart on the downhill
            # side of a steep brow, preserving order round the shaft.
            var down:=normal.lerp(growth,.408 if s.lod<2 else .678).normalized()
            var toe:=tip+radial*width*.287
            var depth_in:=clampf(((toe-foot).dot(normal)+width*.047)/maxf(.47,down.dot(normal)),width*.327,width*1.351)
            var inset:=down*depth_in
            normal=normal.lerp(growth,.183).normalized()
            positions=[toe-inset,
                tip+radial*width*.218-inset*.733,
                tip+radial*width*.162-inset*.427,
                tip+radial*width*.108-inset*.227,
                tip+radial*width*.045-inset*.094,lip]
        var chart:Vector3=bed[3]
        var base:Color=bed[2]
        if blade:base=base.lerp(Color(s.dark.x,s.dark.y,s.dark.z),.236)
        columns.append([positions,chart,base,normal,d[3]])
    # Fair the silhouette. The underlying skin can turn sharply
    # between two nearby anchor points on a cusp or cheek.
    for j in 6:
        var smooth:=PackedVector3Array()
        var w:=.857 if j<=1 else .653 if j<=3 else .324
        if s.lod>0:w*=.538 if s.lod==1 else .261
        for i in step:
            var p:Vector3=columns[i][0][j]
            var left:Vector3=columns[(step+i-1)%step][0][j]
            var right:Vector3=columns[(i+1)%step][0][j]
            smooth.append(p.lerp(.5*(left+right),w*.647))
        for i in step:
            columns[i][0][j]=smooth[i]
    var start:int=s.verts.size()
    var flip:=.0
    var rows:=6
    for j in rows:
        var fade:float=[.0,.0,.17,.51,.91,1.][j]
        var dark:float=[1.,1.,.981,1.021,.701,.634][j]
        for i in step:
            var q=columns[i]
            var sample=samples[i]
            # Continue the wrap from the surrounding coat without
            # stretching a single pigment sample all the way up a fold.
            var uv:Vector3=q[1].lerp(q[4],j*.187)
            var polar:=Vector2(uv.y,uv.z).normalized()
            var tint:Color=q[2].lerp(sample[3],fade*.676)
            var bone:Vector3=sample[2]
            if blade:bone.z*=[.0,.325,.641,.856,.958,1.][j]
            var p:Vector3=q[0][j]
            s.put(p,Vector3.UP,Vector3(tint.r,tint.g,tint.b)*dark,bone,1.,uv.x,polar.x,polar.y)
            if j==0:
                var tangent:Vector3=columns[(i+1)%step][0][0]-p
                var along:Vector3=q[0][2]-p
                flip+=along.cross(tangent).dot(q[3])
    var face_start:int=s.indices.size()
    s.row_indices(start,step,rows,flip<.0)
    s.row_normals(start,step,rows,flip<.0)
    for j in rows:
        for i in step:
            var k:=start+step*j+i
            var ref:Vector3=columns[i][3]
            var axis:Vector3=s.normals[k]
            if j>=2:ref=ref.lerp(samples[i][1],minf(1.,(j-1)*.34)).normalized()
            if axis.dot(ref)<.0:ref=axis
            var norm:=axis.lerp(ref,[1.,.872,.546,.488,.448,.613][j]).normalized()
            s.normals[k]=norm if norm.is_normalized() else samples[i][1]

    # Extreme edits can fold a horn back across its own root. Keep the
    # authored graft intact if it leaves no room for a continuous lip.
    for i in range(face_start,s.indices.size(),3):
        var a:int=s.indices[i]
        var b:int=s.indices[i+1]
        var k:int=s.indices[i+2]
        var face:Vector3=(s.verts[k]-s.verts[a]).cross(s.verts[b]-s.verts[a])
        if face.dot(s.normals[a]+s.normals[b]+s.normals[k])>.0:continue
        s.indices.resize(face_start)
        s.verts.resize(start)
        s.normals.resize(start)
        s.colors.resize(start)
        s.atlas.resize(start*4)
        s.rest.resize(start*4)
        s.bones.resize(start*4)
        s.weights.resize(start*4)
        return

func auricle(first:int,seed:Vector2,grid:Vector2i,radius:float):
    # Keep the cartilage and leading folds intact. The inner ear is
    # warm and translucent while the pinna departs through the pelt.
    var rows:=roundi(grid.x*.431)
    for j in rows:
        var h:=float(j)/grid.x
        for i in grid.y:
            var k:=first+j*grid.y+i
            var p:Vector3=s.verts[k]
            var sample:=project(p,seed)
            var amount:float=1.-smoothstep(.046,1.417,absf(sample[0])/radius)
            if amount<.01:continue
            var n0:Vector3=s.normals[k]
            var n1:Vector3=sample[1]
            var weight:=amount*(1.-smoothstep(.266,.431,h))
            var blend:=weight*smoothstep(-.639,.244,n0.dot(n1))
            s.normals[k]=n0.lerp(n1,blend*.814).normalized()
            s.colors[k]=s.colors[k].lerp(sample[2],weight*.939)
    # Continue the root colour over the two slips of cartilage.
    var begin:=first+grid.y*(grid.x+1)+2
    var count:int=[106,42,22][s.lod]
    var ribs:=2 if s.lod<2 else 1
    if begin+count*ribs>s.verts.size():return
    for rib in ribs:
        for j in int(count*.544):
            var k:=begin+rib*count+j
            var floor:=project(s.verts[k],seed)
            var fade:float=1.-smoothstep(.183,.61,float(j)/count)
            s.colors[k]=s.colors[k].lerp(floor[2],fade*.907)
            var axis:Vector3=s.normals[k]
            var mix:=fade*smoothstep(-.62,.276,axis.dot(floor[1]))
            s.normals[k]=axis.lerp(floor[1],.716*mix).normalized()

func dress():
    if s.mandibles.y>0:
        read_skin()
        muzzle(s.mandibles.x,s.mandibles.y-s.mandibles.x)
        for first in s.blades:
            var side:=signf(s.verts[first].x)
            socket("blade",first,seed_at("head",.34,1.873*side))
    for handle in s.marks:
        var part:Dictionary=s.g.decorations[handle.index]
        if handle.end<=handle.begin or part.type not in RAILS or part.get("site"):continue
        if part.zone not in ["head","neck","body","tail"]:continue
        var seat:Dictionary=s.r.carriers[handle.index][int(handle.flip)]
        if not seat.has("chain") and not seat.has("first"):continue
        var seed:=seed_at(part.zone,part.u,-part.angle if handle.flip else part.angle)
        var first:int=seat.chain.first_vertex if seat.has("chain") else seat.first
        socket(part.type,first,seed)
