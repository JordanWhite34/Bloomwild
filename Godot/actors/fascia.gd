extends RefCounted
# The shoulder blade and gluteals move beneath the hide. Each pair shares a
# neutral envelope, but skin on each side follows its own upper limb.
var first:int
var seat:float
var rear:bool
var stock:float
var thickness:float
var high:float
var depth:float
var bulk:float
var reach:float
var level:float
var lean:float
var turn:float
var strength:float
var fall:float

func _init(i:int,l:Dictionary,body:Vector4,half:float,colossus:bool):
    first=i
    rear=l.rear
    seat=l.u
    thickness=(.221 if rear else .184)*l.thickness
    stock=maxf(.023,body.x)
    high=maxf(.041,body.w)
    level=clampf((l.hip.y-body.y)/high,-.47,.55)
    depth=clampf(thickness*(1.46 if rear else 1.27),.123,.472)
    reach=depth/(2.*half)
    bulk=clampf((absf(l.hip.x)+thickness*1.17)/stock,.783,1.677)
    lean=clampf((l.knee.z-l.hip.z)/depth,-1.18,1.18)
    fall=l.fan.x*(.386+.614*l.fan.y)
    turn=.146 if rear else .119
    strength=.817 if colossus else .861 if l.hand else 1.

# Envelope coordinates. The upper arm lies in front of the shoulder
# blade. The upper quadriceps lies ahead of the tip of the ilium.
func across(u:float,h:float)->float:
    return (u-seat)/reach+turn+.311*h+(minf(.0,h)*.651)*lean

func traction(u:float,c:float)->float:
    var h:=c-level
    var side:=smoothstep(-.96,-.58,c)*(1.-smoothstep(.016,.677,c))
    var arc:=across(u,h)
    return side*(1.-smoothstep(.276,1.739,absf(arc)))*strength

# A single continuous surface runs the full length of the back. Raise
# the hide on that surface, just above and between the moving muscles.
# Taper to zero on the spine, the belly and at the neck and tail rings.
func relief(u:float,c:float)->float:
    var h:=c-level
    var arc:=across(u,h)
    if absf(arc)>2.321:return .0
    var side:float=smoothstep(-.918,-.391,c)*(1.-smoothstep(.481,.913,c))
    var full:=smoothstep(.749,1.455,bulk)
    var peak:=.055+.143*full
    var height:float=.154 if rear else .138
    var shoulder:=exp(-.691*arc*arc-1.433*(h-height)*(h-height))
    # A lengthwise ridge continues the iliac crest or scapular spine,
    # circumscribed by a softer band of latissimus on the rib cage.
    var spine:=arc+(.18-.642*h if rear else -.312+.369*h)
    var muscle:=exp(-4.13*(h-.226)*(h-.226))
    var ridge:=.033*exp(-6.52*spine*spine)
    var line:=spine+(-.646 if rear else .467)
    ridge-=.019*exp(-14.03*line*line)
    var inside:=arc+(-.889 if rear else 1.098)
    ridge+=.041*exp(-5.4*inside*inside)
    # The upper border of the muscle is a roll of skin over the bone.
    # The visible crease is shorter and shallower towards the belly.
    var hook:=h-.247+.219*spine*spine-.211*spine
    var broad:=exp(-.416*arc*arc)
    ridge+=.036*exp(-27.43*hook*hook)*broad
    ridge-=.019*exp(-51.17*(hook-.163)*(hook-.163))*broad
    var surface:=peak*shoulder+ridge*muscle
    if fall>.001:
        # Flatten the shelf over the outer hip. The gluteal muscles
        # sweep from the sacrum up to the wing of the ilium.
        var crest:=arc-.671*h+.131
        var caudal:=exp(-1.463*crest*crest-3.276*(h-.216)*(h-.216))
        var flank:=exp(-.714*arc*arc-1.723*h*h)
        var base:=exp(-1.037*arc*arc-5.71*(h+.091)*(h+.091))
        var fill:=exp(-3.103*(arc+.627)*(arc+.627)-2.468*(h-.04)*(h-.04))
        var mass:=.277*peak*flank+.029*caudal+.023*base+.165*fill
        surface=lerpf(surface,mass,fall)
    return side*strength*surface*(1.-smoothstep(1.809,2.321,absf(arc)))

# Start the upper leg inside the rib cage, including when a narrow or
# elevated socket sits high on the editable spine. Leave enough vertical
# travel for the triceps and thigh to extend without crushing a ring.
static func anchor(rows:Array,limb:Dictionary,sec:Vector4,entry:Vector4):
    var hip:Vector3=limb.hip
    var width:=clampf(absf(hip.x)/maxf(sec.x*.825,.04),.227,1.)
    var lift:float=rows[0][0].y-hip.y
    var real:=clampf((entry.y+.743*entry.w-hip.y)/maxf(.053,lift),.189,.892)
    var trace:=clampf((hip.y-entry.y)/maxf(.011,entry.w),-.31,.57)
    var pad:=clampf(.974-.155*maxf(.0,trace),.83,1.)
    var rear:bool=limb.rear
    var hook:=minf(.084,minf(limb.h*.18,maxf(.02,(sec.z-entry.z)*.967)))
    rows[0][0]=Vector3(hip.x*.291*pad,hip.y+lift*real,hip.z-hook)
    rows[1][0]=Vector3(hip.x*.574*pad,hip.y+lift*real*.768,hip.z-hook*1.094)
    rows[2][0]=Vector3(hip.x*.834,hip.y+lift*real*.484,hip.z-hook*.719)
    rows[3][0].z=hip.z-hook*.265
    rows[1][1]*=Vector2(.966,.821)
    rows[2][1]*=Vector2(1.043,.926)
    rows[3][1]*=Vector2(1.-.044*width,.991 if rear else 1.017)


# Find the closest point on the raised flank. Start with the projected
# ellipse, then correct the bearing using a local tangent. Both normals
# and pigments approach a shared value at the muscle boundary.
static func junction(s,l:Dictionary,begin:int,n:int,length:int):
    if s.ring_size<3:return
    var contacts:Dictionary={}
    var cols:int=s.ring_size
    var steps:int=s.body_sections
    var rig=s.r
    var half:float=rig.half
    var scale:=clampf((.221 if l.rear else .184)*l.thickness,.104,.376)
    var sweep:=scale*1.053
    for i in range(begin,begin+length*n):
        var p:Vector3=s.verts[i]
        var u:=.5+p.z/(2.*half)
        if u<.0 or u>=1.:continue
        var ring:Vector4=rig.section(u)
        var x:=p.x/ring.x
        var y:=(p.y-ring.y)/ring.w
        var extent:=x*x+y*y
        if extent<.18 or extent>4.282:continue
        var bearing:=fposmod(atan2(x,y)/TAU,1.)*cols
        var fraction:=u*steps
        var row:=(int(fraction)+int(s.first_row))*cols
        var v:=fraction-floorf(fraction)
        var id:=0
        var next:=0
        var t:=.0
        var bed:=Vector3.ZERO
        for k in 2:
            var j:=int(bearing)
            id=row+(j%cols)
            next=row+(j+1)%cols
            t=bearing-j
            var a:Vector3=s.verts[id].lerp(s.verts[id+cols],v)
            var b:Vector3=s.verts[next].lerp(s.verts[next+cols],v)
            bed=a.lerp(b,t)
            if k==0:
                var tangent:=b-a
                var correction:=(p-bed).dot(tangent)/maxf(.000001,tangent.length_squared())
                bearing=fposmod(bearing+clampf(correction,-cols*.047,cols*.047),float(cols))
        var d:=p.distance_to(bed)
        if d>=sweep:continue
        mark(s,p,id,next)
        var weight:=(1.-smoothstep(.073*sweep,sweep,d))
        var fore:Vector3=s.normals[id].lerp(s.normals[id+cols],v)
        var aft:Vector3=s.normals[next].lerp(s.normals[next+cols],v)
        var norm:=fore.lerp(aft,t).normalized()
        var own:Vector3=s.normals[i]
        var dot:=norm.dot(own)
        var join:=weight*smoothstep(-.753,.091,dot)
        # A distant, strongly splayed joint may be represented by just
        # two rows. Limit its normal blend as the angle opens.
        var follow:=smoothstep(10.,28.,float(n))
        var fade:=join*(.493+.053*follow+(.17+.037*follow)*smoothstep(.021,.747,dot))
        if l.rear:
            var back:float=s.atlas[4*i+1]*l.side
            fade*=1.-(.559-.09*follow)*smoothstep(.117,.943,back)
            var mask:float=l.fan.x*l.fan.y*follow*(1.-smoothstep(.14,.294,s.atlas[4*i]))
            fade=lerpf(fade,.684*join,mask)
        s.normals[i]=own.lerp(norm,fade).normalized()
        var col0:Color=s.colors[id].lerp(s.colors[id+cols],v)
        var col1:Color=s.colors[next].lerp(s.colors[next+cols],v)
        var source:Color=s.colors[i]
        var dye:=source.lerp(col0.lerp(col1,t),.899*weight)
        dye.a=smoothstep(.291*sweep,sweep,d)
        s.colors[i]=dye
        if join<.051:continue
        for j in [id,next,id+cols,next+cols]:
            var key:int=j
            var cover:float=1.-smoothstep(.031,sweep,p.distance_to(s.verts[key]))
            if cover<.057:continue
            var node:Vector4=contacts.get(key,Vector4.ZERO)
            var pull:=cover*join
            contacts[key]=node+Vector4(own.x,own.y,own.z,1.)*pull
    for id in contacts:
        var info:Vector4=contacts[id]
        var norm:=Vector3(info.x,info.y,info.z).normalized()
        var origin:Vector3=s.normals[id]
        var dot:=norm.dot(origin)
        var blend:=.379-.094*smoothstep(.045,.774,dot)
        var amount:=blend*smoothstep(-.581,.0,dot)*smoothstep(.0,1.197,info.w)
        s.normals[id]=origin.lerp(norm,amount).normalized()


# Alpha carries the complement of the shared skin fraction. Zero is a
# joint, one preserves the original grain on the rest of the animal.
static func mark(s,p:Vector3,a:int,b:int):
    var n:int=s.ring_size
    var start:int=n*s.first_row
    for id in [a,b,a+n,b+n]:
        var key:int=id-start
        var dist:float=p.distance_to(s.verts[id])
        if dist<s.shoulder_depth[key]:s.shoulder_depth[key]=dist

# The flank can be coarser than an arm. Extend distances on the surface
# itself, in metres, so the feather stays smooth between contact samples.
static func feather(s):
    var n:int=s.ring_size
    var start:int=n*s.first_row
    var span:int=s.shoulder_depth.size()
    var feather_width:float=clampf(.216*s.f.bulk,.139,.31)
    var d:PackedFloat32Array=s.shoulder_depth
    var vertices:PackedVector3Array=s.verts
    for step:int in [1,-1]:
        for j in range(0 if step>0 else span-1,span if step>0 else -1,step):
            var old:float=d[j]
            if old>feather_width:continue
            var prev:int=j+step
            var next:int=j+step*n
            if prev>=0 and prev<span and int(prev/n)==int(j/n):
                d[prev]=minf(d[prev],old+vertices[prev+start].distance_to(vertices[j+start]))
            if next>=0 and next<span:
                d[next]=minf(d[next],old+vertices[next+start].distance_to(vertices[j+start]))
    # Round off the support sampled from the lower-density shaft.
    # Keep real contacts opaque to the shared grain during a stride.
    for j in span:
        if d[j]>=feather_width*1.31:continue
        var soft:=.0
        if j>=n and j+n<span:
            var head:int=(j/n)*n
            var left:int=head+(j+n-1)%n
            var right:int=head+(j+1)%n
            soft=.25*(d[left]+d[right]+d[j-n]+d[j+n])
        else:soft=d[j]
        var average:=lerpf(d[j],soft,.756)
        var dye:Color=s.colors[start+j]
        dye.a=smoothstep(.347*feather_width,feather_width,minf(d[j],average))
        s.colors[start+j]=dye
    # A socket can be pulled to either end of the barrel. Continue
    # the feather onto the first caudal or cervical rings at those ends.
    var count:int=s.ring_config.size()
    for step:int in [1,-1]:
        var edge:int=s.first_row+(s.body_sections if step>0 else 0)
        for col in n:
            var index:int=edge*n+col
            var a:float=s.colors[index].a
            if a>.995:continue
            var meters:=.0
            for row in range(edge+step,count if step>0 else -1,step):
                var next:int=row*n+col
                meters+=vertices[index].distance_to(vertices[next])
                if meters>=feather_width:break
                index=next
                var dye:Color=s.colors[index]
                dye.a=lerpf(a,1.,smoothstep(.0,feather_width,meters))
                s.colors[index]=dye
    s.shoulder_depth=PackedFloat32Array()
