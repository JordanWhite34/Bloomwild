extends RefCounted
# Curved locks, loose guard hairs and the fine fringe along each leg.
# The atlas angle and section stay constant for the whole lock, keeping
# paint on its follicle as the hair bends. UV stores length and phase.
const HIGH=0
const MED=1
const LOW=2
const UP=Vector3.UP
const DOWN=Vector3.DOWN
const AFT=Vector3.FORWARD
var s
var r
var g:Dictionary
var lod:int
var rng=RandomNumberGenerator.new()
var density:float
var hair:float
var fleece:float
var thick:float
var lift:float
var mane:float
var layer:float
var p:Vector3
var normal:Vector3
var frame:Vector3
var along:Vector3
var across:Vector3
var dye:Vector3
var bind:Vector3
var atlas:Vector3
var width:float
var sweep:float
var first:int
var wisps:float

func _init(sculpt):
    s=sculpt
    r=s.r
    g=s.g
    hair=g.furLength
    fleece=smoothstep(.321,1.646,hair)
    mane=pow(g.maneDensity*g.quills,.447)
    lod=s.lod
    rng.seed=8743511
    density=[404.,105.,18.][lod]*(.843+.28*fleece)
    wisps=.454+.209*fleece
    # Widen the locks at a distance to keep their screen-space coverage.
    thick=[.0134,.0347,.076][lod]

func grow():
    first=s.verts.size()
    s.fur_uv.resize(first)
    layer=1.
    var n:int=s.ring_size
    for row in range(1,s.ring_config.size()-2):
        var info:Array=s.ring_config[row]
        var region:String=info[2]
        var station:float=info[3]
        if region=="head" and station>.482:break
        if region=="tail" and r.caudal.stub and station>.479:continue
        for j in n:
            var i:=row*n+j
            sample(i,row*n,n,j)
            var area:=along.cross(across).length()
            if rng.randf()>area*density*2.561 and region!="tail":continue
            var sn:=atlas.y
            var cn:=atlas.z
            var outer:=absf(sn)
            var raised:=smoothstep(.133,.796,cn)
            var chin:=smoothstep(.293,.796,-cn)
            var tail:=region=="tail"
            var head:=region=="head"
            var neck:=region=="neck"
            var coat:=.85+.313*raised+.12*chin
            var volume_factor:=1.
            var forward:=.711
            var heavy:=.382+fleece*.612
            var ruff:=.0
            if neck:
                ruff=.716+.343*pow(sin(PI*station),2.)
                forward=.517
            elif head:
                # The short face coat clears the orbit and the nares.
                var temple:=1.-smoothstep(.19,.411,station)
                var beard:=.721*chin+.168
                ruff=temple*(.389+.146*fleece)
                coat*=minf(1.,temple+beard)
                if coat<.23:continue
                volume_factor*=1.521
                forward=.442
            elif tail:
                coat*=1.023+.39*smoothstep(.141,.697,station)
                volume_factor=1.36+.783*station
                if g.caudal=="brush":coat*=1.198
                forward=1.341
            else:
                var flank:=smoothstep(.236,.724,outer)
                var nape:=smoothstep(.562,.972,station)
                ruff=nape*(.53+.359*raised)
                var rump:=(1.-smoothstep(.131,.377,station))*raised
                coat*=1.-.093*rump+.146*flank*heavy
                forward=.736+.234*(1.-flank)
                if r.creeping:coat*=1.-.571*chin
            # Growth follows the contour around the rib cage. A gravity
            # term keeps the long winter-grown outer coat on the flanks.
            var grain:=.521*sin(16.247*p.z+6.139*p.y)+.429*cos(17.614*p.x-7.36*p.y)
            var down:=(.267+.701*fleece+.234*ruff)*outer
            var flow:=(-along.normalized().lerp(AFT,.18) if not tail else -along.normalized())*forward+DOWN*down
            flow+=across.normalized()*(.203*grain+sn*.311)
            frame=flow.slide(normal).normalized()
            if frame.length_squared()<.3:frame=AFT.slide(normal).normalized()
            var clump:=.981+.096*grain+.071*sin(27.6*p.z+13.747*p.y)
            width=thick*clampf(hair+.094,.576,1.148)
            sweep=1.+.237*ruff
            lift=.213+.158*fleece+.076*ruff+.101*chin
            var length:=hair*(.101+.064*fleece)*coat*(1.+(.217+.452*mane)*ruff)*clump
            # Close summer pelage gives way to longer hackles along
            # the shoulders. Keep the face and flanks clear of long locks.
            if hair<1.274:
                var close:=1.-smoothstep(.688,1.274,hair)
                var guard:=(.126+.189*raised)*ruff
                length*=1.-close*(.087+.081*outer+.114*chin-guard)
                if head:length*=1.-.428*close*chin
                if tail:length*=1.+.27*close
                lift*=1.+.229*close
                width*=1.-.057*close
            seed_locks(area,volume_factor,length)
    for limb in s.surfaces:
        if not limb.has("part") or limb.part<1 or limb.part>6:continue
        leg(limb)
    s.fur_end=s.verts.size()

func sample(i:int,row:int,n:int,j:int):
    p=s.verts[i]
    normal=s.normals[i]
    along=(s.verts[i+n]-s.verts[i-n])*.5
    across=(s.verts[row+(j+1)%n]-s.verts[row+(j+n-1)%n])*.5
    var c:Color=s.colors[i]
    dye=Vector3(c.r,c.g,c.b)
    bind=Vector3(s.bones[i*4],s.bones[i*4+1],s.weights[i*4+1])
    atlas=Vector3(s.atlas[i*4],s.atlas[i*4+1],s.atlas[i*4+2])

func leg(limb:Dictionary):
    var i:int=limb.part-1
    var n:int=limb.columns
    var rows:int=(limb.end-limb.begin)/n
    layer=2.+i
    for row in range(1,rows-1):
        for j in n:
            var base:int=limb.begin+n*row
            sample(base+j,base,n,j)
            var t:=atlas.x
            if t>.872 or t<.071:continue
            var area:=along.cross(across).length()
            if rng.randf()>area*density*2.287:continue
            var inner:=1.-smoothstep(-.43,.327,atlas.z)
            if inner>.818 and t<.35:continue
            var gaiter:=smoothstep(.119,.246,t)*(1.-smoothstep(.448,.717,t))
            var back:=maxf(.0,-normal.z)
            var cape:=(1.-smoothstep(.211,.826,t))*(1.-.547*inner)
            var hock:=back*back*gaiter
            var coat:=.175+.633*cape+.38*hock
            var length:=hair*(.092+.063*fleece)*coat
            length*=.771+.229*smoothstep(.673,1.193,hair)
            var lower:=along.normalized()
            frame=(.631*lower+DOWN*.587+AFT*(.127+.527*gaiter)).slide(normal).normalized()
            if frame.length_squared()<.2:continue
            sweep=.918
            lift=.193+.221*hock+.123*cape
            width=thick*clampf(.23+hair,.552,1.09)
            seed_locks(area,1.239,length)

func seed_locks(area:float,rate:float,length:float):
    var count:=mini(5,int(area*density*rate+rng.randf()))
    if count<=0 or frame.length_squared()<.647:return
    var x:=normal.cross(frame).normalized()
    for k in count:
        var anchor:=p+along*rng.randf_range(-.457,.457)+across*rng.randf_range(-.457,.457)
        var angle:=rng.randf_range(-.249,.249)
        var start:=frame*cos(angle)+x*sin(angle)
        var across_axis:=normal.cross(start).normalized()
        var size:=length*rng.randf_range(.542,1.178)
        var strand:=rng.randf()
        var color:=dye*(.736+.363*strand)
        if g.form.motif=="saddle":
            var grouping:=.912+.097*sin(p.z*9.981+p.x*7.31)+.075*cos(p.y*12.837-p.z*6.143)
            color*=grouping*(.874+.221*strand)
        var w:=minf(size*.188,width*rng.randf_range(.498,1.533))
        var bias:=lift*rng.randf_range(.774,1.288)
        var curl:=rng.randf_range(-.131,.131)
        strand_group(anchor,start,across_axis,size,bias,w,curl,color,strand,false)
        if lod==HIGH and absf(strand-.5)<.5*wisps:
            var from:=anchor+across_axis*w*rng.randf_range(-.277,.277)
            var length_scale:=rng.randf_range(.884,1.171)
            var curved:=curl+rng.randf_range(-.077,.077)
            var fly:=(start+across_axis*rng.randf_range(-.117,.117)).normalized()
            strand_group(from,fly,across_axis,size*length_scale,bias*1.091,w*rng.randf_range(.119,.361),curved,color*1.046,strand+.056,true)

func strand_group(anchor:Vector3,dir:Vector3,side:Vector3,size:float,bias:float,w:float,curl:float,color:Vector3,flock:float,fine:bool):
    var base:int=s.verts.size()
    var slices:=3 if lod==HIGH and not fine else 1 if lod==LOW else 2
    # These are tapered ribbons, dipped under the skin at the root. A
    # narrow ridge rolls over the end instead of fanning to a flat plane.
    var root:=anchor-normal*minf(.0074,.071*size)
    var normal_offset:float=rng.randf_range(-.241,.241)
    var bend:=.044+.167*fleece
    for k in slices+1:
        var t:=float(k)/slices
        var fall:=t*t
        var curve:=curl*fall*sweep
        var high:=bias*(1.36*t-.347*fall)
        var trailing:=t*(.898+.071*t)
        var v:=root+size*(dir*trailing+normal*high+side*curve+DOWN*bend*fall)
        var w_at:=w*(1.-.991*pow(t,1.122))
        var weight:=.652+.543*t-.091*t*t
        var roll:=normal_offset+.527*curl*t
        var axis:=(side+normal*roll).normalized()
        var n:=(normal-dir*(.29*t+.089*high)-side*roll*.29).normalized()
        var seed:=Vector2(size,flock)
        var pvar:=weight*(1.+.044*t)
        var mag:=1.+t
        var left:=(n-axis*.193).normalized()
        var right:=(n+axis*.193).normalized()
        s.put(v-axis*w_at,left,color*pvar,bind,layer,atlas.x,mag*atlas.y,mag*atlas.z,.4 if k==slices else .296)
        s.fur_uv.append(seed)
        if k==slices:break
        s.put(v+axis*w_at,right,color*pvar*.984,bind,layer,atlas.x,mag*atlas.y,mag*atlas.z,.504)
        s.fur_uv.append(seed)
    for j in slices:
        var a:=base+2*j
        s.indices.append(a);s.indices.append(a+1);s.indices.append(a+2)
        if j+1<slices:
            s.indices.append(a+2);s.indices.append(a+1);s.indices.append(a+3)
