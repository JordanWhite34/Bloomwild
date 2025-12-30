extends RefCounted
# Overlapping osteoderms. Each row grows from the same dorsal line used
# for editor mounts, so stretching the spine also changes the plate beds.
# Anterior margins are embedded. The posterior flanges are lifted and
# thinner, with a worn lip, a central keel and an irregular undercut.
const INK=Vector3(.103,.091,.084)
const BONE=Vector3(.766,.669,.518)
const RAW=Vector3(.322,.284,.287)
const Myology=preload("res://actors/myology.gd")
const HIGH=0
const MED=1
const LOW=2
const STATIONS=[
    [0.,.073,.143,.219,.288,.36,.416,.471,.52,.573,.619,.666,.711,.756,.802,.846,.893,.933,.967,.984,.996,1.],
    [0.,.241,.412,.561,.707,.848,.929,.981,1.],
    [0.,.418,.721,.931,1.]]
const SECTIONS=[28,14,8]
var s
var r
var g:Dictionary
var full:bool
var mantle:bool
var scale:float
var width:float
var tone:Vector3
var heat:Vector3
var frost:Vector3
var lod:int
var tail_factor:float
var coat:Vector3
var hip_end:Vector2
var front_end:Vector2

func _init(sculpt):
    s=sculpt
    r=s.r
    g=s.g
    full=s.f.back=="plates"
    mantle=s.f.back=="smooth" and g.dorsum=="mantle"
    coat=s.coat
    var strength:=float(g.quills)*(.62+.38*float(g.maneDensity))
    var bred:=.608+.392*sqrt(g.backSize)
    scale=bred*sqrt(s.f.bulk)*(1.391 if full else .908*clampf(strength+.279,.073,1.251))
    width=clampf(pow(g.backSize,.311)*(.887+.157*g.maneDensity),.544,1.238)
    if not full:width*=smoothstep(.013,.47,strength)*.476+.524
    if mantle:
        hip_end=shell_reference(.201)
        front_end=shell_reference(.762)
        width*=1.025
        scale*=1.137
    width=clampf(width*g.scuteBreadth,.439,1.388)
    tone=s.dark.lerp(coat,.27).lerp(s.accent,.166).lerp(RAW,.347)
    heat=tone.lerp(s.accent,.137).lerp(RAW,.239)
    frost=s.belly.lerp(BONE,.293+.361*g.scuteEdge)
    lod=s.lod
    tail_factor=clampf(r.caudal.length/(2.*r.half),.136,.81)

func grow():
    var begin:int=s.verts.size()
    var triangles:int=s.indices.size()
    var flank:=.717 if mantle else .658 if full else .563
    var n:=7
    for j in n:
        var anchor:=.982-.147*j
        var arch:=.877+.132*sin(float(j)*.548)
        var hue:=.977+.063*sin((j+3.)*19.631)
        # Alternate the paired shields and axial plates. The posterior
        # edges overlap their neighbours even on a crouching animal.
        plate(j,.008+anchor,(.337 if mantle else .315)*arch,.0,(.714 if mantle else .58)*width,(1.095 if mantle else .966)*arch,hue)
        for side in [-1.,1.]:
            var a:float=side*(flank+.036*sin(3.078*j+.273)-.069*cos(j*PI*.32))
            var broad:=.469 if mantle else .456 if full else .37
            plate(j+7,anchor-.083 if mantle else anchor-.024,(.284 if mantle else .273)*arch,a,broad*width,(.853 if mantle else .779)*arch,hue*.91)
        if full and lod!=LOW:
            for side in [-1.,1.]:
                plate(j+14,anchor-.011,.219*arch,side*1.013,.259*width,.431*arch,hue*.884,1)
    if mantle:
        # Stagger the outer ranks down the shoulders. Keep these after
        # the main plates so existing decorations retain the same IDs.
        for j in n:
            var berth:=.941-.144*j
            var dip:=.974-.163*cos(1.68*j)
            for side in [-1.,1.]:
                plate(j+36,berth,.224*dip,side*(1.146+.061*sin(1.53*j)),.292*width,.626*dip,.663,1)
                if lod!=LOW and j in [0,4,5]:
                    plate(j+44,berth-.074,.176*dip,side*(1.381+.079*cos(1.491*j)),.207*width,.411*dip,.568,1)
    if lod==HIGH:s.register_organ("dorsal","shield_carapace",begin,triangles,-1)
    if r.caudal.stub:return
    begin=s.verts.size()
    triangles=s.indices.size()
    # A short fan of ossicles protects the flexible base of the tail.
    # Keep a reproducible topology for surface mounts across all lengths.
    var terminus:=.637 if mantle else .627 if full else .453
    for j in (4 if lod==LOW and not mantle else 6):
        var fraction:=float(j)/5.
        var t:float=terminus*(.042+.958*fraction) if mantle else terminus*(.261+.739*fraction)
        var worn:=(.712-.463*fraction) if mantle else .67-.567*fraction
        var breadth:=(.867 if mantle else .743)*width
        var span:=terminus*((.344-.156*fraction) if mantle else (.372-.182*fraction))
        plate(21+j,-t*tail_factor,span*tail_factor,.0,breadth,worn,.989-.167*fraction,1)
        if j<2 and lod!=LOW:
            for side in [-1.,1.]:
                plate(27+j,-(t+.063 if mantle else t+.034)*tail_factor,span*.872*tail_factor,side*(.89 if mantle else .777),
                    (.433 if mantle else .383)*width,worn*(.757 if mantle else .636),.887,1)
    if mantle and lod!=LOW:
        for j in 6:
            var fraction:=float(j)/5.
            var distance:=terminus*(.042+.958*fraction)
            var span:=terminus*(.322-.167*fraction)
            var worn:=.817-.591*fraction
            for side in [-1.,1.]:
                if j>=2:plate(54+j,-(distance+.062)*tail_factor,span*.936*tail_factor,side*.922,.451*width,worn*.767,.74,1)
                if j<2:plate(60+j,-(distance+.017)*tail_factor,span*.734*tail_factor,side*1.354,.318*width,worn*.649,.671,1)
    if lod==HIGH:s.register_organ("tailshield","shield_caudal",begin,triangles,-1)

# Extend the osseous ridge past a truncated tail. Its sweep changes
# slope smoothly before reaching the end of the sacrum, allowing the
# free margin to taper over several sections instead of one narrow fold.
func rump(v:float)->float:
    var turn:=.057
    var approach:=clampf(1.+v/turn,.0,2.)
    var rate:=.398
    return r.half*(-1.+v*rate+approach*approach*turn*.25*(2.-rate))

# Parameterized in units of body length. Cache the radial section per
# transverse loop. The keratin rolls over the rounded mass of the muscle.
func bed(v:float)->Array:
    if v<.0:
        var u:=clampf(-v/tail_factor,.0,.994)
        var c=r.caudal
        var b:=Basis.IDENTITY
        var axis:Vector3=c.point(u)
        var radius:Vector2=c.radii(u)
        if c.stub:
            # On a tailless pelvis the marginal plates overlap the
            # rounded sacrum, with a free lip beyond the end of the skin.
            axis.z=rump(v)
        elif c.kind=="curl":
            # The inside of a curled tail has a shorter arc than the
            # centreline. Delay the rotation at the base. When the edited
            # radius approaches the bend radius, seat the scute deeper
            # so neighbouring rows never pivot around the same point.
            var bend:float=c.bend*u+.42*g.tailArc*smoothstep(.0,.68,u)
            var clearance:float=c.length/c.bend/maxf(.064,c.base.w*g.caudalDepth)
            var swivel:=.503+.084*smoothstep(.211,.417,u)+.413*smoothstep(.447,.936,u)
            var sweep:=smoothstep(.847,1.328,clearance)
            swivel=lerpf(.855+.145*smoothstep(.19,.637,u),swivel,sweep)
            if sweep<1.:
                var shoulder:float=c.length/c.bend
                var radius_limit:float=shoulder*(.599+.189*smoothstep(.059,.541,u))
                radius.y=lerpf(radius.y,minf(radius_limit,radius.y),(1.-sweep)*smoothstep(.0,.264,u))
            b=Basis(Vector3.RIGHT,bend*swivel)
        else:
            b=c.axes(u)
            var turn:=smoothstep(.635,1.814,c.length/maxf(.1,radius.length()))
            if turn<1.:b=Basis.IDENTITY.slerp(b,.07+.93*turn)
        return [axis,b.x,b.y,radius,r.binding("tail",1.-u/.931),u]
    var u:=minf(1.,v)
    var q:Vector4=r.section(u)
    if r.caudal.stub and v<.057:q.z=rump(v)
    return [Vector3(0,q.y,q.z),Vector3.RIGHT,Vector3.UP,Vector2(q.x,q.w),r.binding("body",u),u]

# A short foot rolls into the skin beneath the plate. Use the actual
# shoulder envelope and brush, once per plate. Carry each ring as a
# unit so the beveled margins keep their thickness around the keel.
func socket(u:float,sn:float,cn:float,cs:Vector3,radii:Vector2)->Vector3:
    var muscle:=Myology.barrel(u,sn,cn)
    var hide:Vector3=r.skin_sample("body",u,sn,cn,cs,Vector3(radii.x*sn*muscle.x,radii.y*cn*muscle.y+muscle.z,.0))
    var radius:=hide-cs
    var mobile:=smoothstep(.568,.928,absf(sn))
    var inset:=.042+mobile*(.032+.069*smoothstep(.086,.214,u)*(1.-smoothstep(.806,.949,u)))
    return hide-radius*clampf(inset/maxf(.037,radius.length()),.069,.236)

# Measure against the exact skin and sit a little below its tendons.
# A compressed curl turns more slowly at the inside of the bend, so
# shift along the plate normal there instead of shortening its arc.
func tail_socket(t:float,sn:float,cn:float,cs:Vector3,right:Vector3,up:Vector3,p:Vector3)->Vector3:
    var normal:=right*sn+up*cn
    var hide:Vector3=r.caudal.surface(t,atan2(sn,cn))
    var axis:=hide-cs
    var radius:=axis.length()
    var depth:=minf(minf(.019+.073*radius,.296*radius),.127*r.caudal.length)
    var footprint:=maxf(.0,(p-hide).dot(normal)+depth)
    var bias:=maxf(.0,(p-cs).length()-radius+depth)
    var interior:=-(p-cs).normalized()*bias
    var drop:=(-footprint*normal).lerp(interior,.771)
    if r.caudal.kind=="curl":return drop
    # A turned fin spans the pivot above and below the shaft. Let
    # those wider plates slide farther down the local cross section.
    var ratio:float=maxf(r.caudal.base.w,r.caudal.base.x)/r.caudal.length
    var fin:bool=r.caudal.kind in ["rudder","brush"]
    var sweep:=hide-axis.normalized()*depth-p
    var move:=drop.lerp(sweep,.887 if fin else .846)
    if r.caudal.kind in ["taper","brush"]:
        # A flat or extremely abbreviated tail changes radius over less
        # than a plate length. Limit travel on the inside of a bend.
        var flat:=1.-smoothstep(.41,.94,g.caudalDepth/g.caudalWidth)
        var narrow:=maxf(flat*smoothstep(.263,.581,ratio),.598*smoothstep(.51,.978,ratio))
        move*=1.-.831*narrow
    if r.caudal.kind=="whip":
        # Keep the whip sleeve clear of the deep flexor groove.
        var tight:=smoothstep(.178,.278,ratio)
        move*=1.-.769*tight*smoothstep(.146,.269,t)
    return move.limit_length(.026+r.caudal.length*(.347 if fin else .122))

# Smooth the inside of the arc over the caudal vertebrae. Keep both
# end rows untouched: the root seats at its anchor and the lip keeps
# its full length and asymmetric edge.
func flex_tail(base:int,n:int,rows:int):
    var tail=r.caudal
    var crowded:=smoothstep(.26,.59,maxf(tail.base.w,tail.base.x)/tail.length)
    var bend:=.661*crowded
    if tail.kind=="curl":bend=.435 if rows>5 else .0
    if tail.kind=="brush":
        var broad:=smoothstep(1.005,2.11,g.caudalWidth/g.caudalDepth)
        crowded*=1.-.739*broad
        bend*=1.-.695*broad
    if bend<.003:return
    if tail.kind!="curl":
        # Spread the lift through to the first shoulder of the plate.
        var station:=5 if rows>9 else 3 if rows>5 else 2
        for i in n:
            var id:=base+i
            var line:Vector3=s.verts[id+station*n]-s.verts[id]
            for j in range(1,station):
                var index:=id+j*n
                var p:Vector3=s.verts[id]+line*(float(j)/station)
                s.verts[index]=s.verts[index].lerp(p,.828*crowded)
    for i in n:
        var a:int=base+i
        var prior:Vector3=s.verts[a]
        for j in range(1,rows-1):
            a+=n
            var p:Vector3=s.verts[a]
            s.verts[a]=p.lerp((prior+s.verts[a+n])*.5,bend)
            prior=p

# On a very wide plate fitted to a sharp bend the short bevel can
# dominate the longer face. Ease only the grazing corners towards the
# plane of their shared face, preserving the silhouette and UVs.
func bevel(n:int,steps:Array,tail:=false):
    var count:=2 if n<=8 else 3 if n<=14 else 4 if n<=20 else 6
    if tail:count=steps.size()-1
    var grazing:=.163
    var limit:=.28
    if tail:
        if r.caudal.kind=="curl":
            grazing=.248
        else:
            grazing=.392
            limit=.398
    var begin:int=s.indices.size()-6*(steps.size()-1)*n
    for j in range(begin,begin+count*n*6,3):
        var a:int=s.indices[j]
        var b:int=s.indices[j+2]
        var c:int=s.indices[j+1]
        var p:Vector3=s.verts[a]
        var normal:Vector3=(s.verts[b]-p).cross(s.verts[c]-p).normalized()
        var mean:Vector3=s.normals[a]+s.normals[b]+s.normals[c]
        var alignment:=normal.dot(mean.normalized())
        if alignment<grazing:
            var lift:=normal*minf(limit,.914*(grazing-alignment))
            s.normals[a]=(s.normals[a]+lift).normalized()
            s.normals[b]=(s.normals[b]+lift).normalized()
            s.normals[c]=(s.normals[c]+lift).normalized()

func plate(id:int,start:float,span:float,angle:float,half_width:float,height:float,hue:float,detail:int=0):
    if start>=.0:span*=g.scuteLength
    else:span*=.75+.25*g.scuteLength
    angle+=signf(angle)*g.scuteTurn*smoothstep(.0,1.03,absf(angle))*.517
    if full and r.colossus and g.get("bracers",false) and id<21:
        preload("res://actors/armament.gd").dorsal(self,id,start,span,angle,half_width,height,hue,detail)
        return
    if mantle:
        lamina(id,start,span,angle,half_width,height,hue,detail)
        return
    var level:=mini(LOW,lod+detail)
    var base:int=s.verts.size()
    var steps:Array=STATIONS[level]
    var n:int=SECTIONS[level]
    var seed:=.9437+float(id)*23.197
    var drift:=sin(seed*2.193)*.025
    var root:=tone.lerp(INK,.266)*hue
    var edge:=frost.lerp(heat,.467+.136*cos(seed))
    var crown:=heat.lerp(tone,.467+.316*cos(1.475*seed))*hue*.777
    var long:float=span*(.77+.23*g.backSize)
    # Short tails must leave room for the free edge before the end of
    # the sweep. Clamping individual rings would stack the last stations.
    if not r.caudal.stub:long=minf(long,start+tail_factor*.846)
    var thick:float=scale*height*clampf(float(r.half)*.983,.603,1.289)*sqrt(g.scuteDepth)
    var signum:=signf(angle)
    var rolled:bool=r.caudal.stub and start<long
    var fine_edge:bool=not full and (r.caudal.kind=="brush" or rolled)
    var pinch:=.267 if start>.0 else .213
    var wound:bool=start<.0 and r.caudal.kind=="curl"
    if wound:pinch=.171
    var onset:=(-.047 if wound else -.067) if start<.0 else -.064
    var shoulder_end:=(.406 if wound else .454) if start<.0 else .362
    var target:=Vector3.ZERO
    var center:=Vector3.ZERO
    for q in steps:
        var t:float=q
        var weight:=1.-smoothstep(onset,shoulder_end,t)
        var v:=start-long*t
        var seat:=bed(v)
        var cs:Vector3=seat[0]
        var right:Vector3=seat[1]
        var up:Vector3=seat[2]
        var radii:Vector2=seat[3]
        var bind:Vector3=seat[4]
        var u:float=seat[5]
        # A blunt, asymmetric kite, widest just behind the buttress.
        var width_at:=.439+.579*smoothstep(-.013,.517,t)
        width_at*=pow(maxf(.0029 if level==HIGH else .013 if level==MED else .037,1.-pow(t,5.671)),.583)
        width_at*=.979+.015*sin(16.916*t+seed)+.012*cos(28.377*t+seed)
        var a:=angle+signum*((t-.137)*.129+drift)
        var arch:=sin(PI*pow(t,1.37))
        var curled:=smoothstep(.782,1.,t)
        var bed_rise:=thick*(-.036+.113*smoothstep(.079,.917,t)+.024*arch-.017*curled)
        var lip_depth:=thick*(.009+.009*arch+.004*curled)*(.941+.176*cos(seed))
        var high:=thick*(.016+.011*arch)*(.917+.112*sin(seed+2.381))
        var tooth:=.631+.111*sin(seed*1.679)
        var tip:=smoothstep(.928,1.,t)
        var fade:=1.-smoothstep(.867,.991,t)
        var plate:=1.-.814*tip
        var wall:=lip_depth*plate
        if fine_edge:wall*=1.+1.28*smoothstep(.787,1.,t)
        if level==MED:wall*=1.231+1.693*tip
        elif level==LOW:wall*=1.821+1.757*tip
        if rolled:fade*=1.-.421*(1.-smoothstep(-.051,.083,v))
        var seat_angle:=.187*(1.-smoothstep(-.079,.041,v)) if rolled else .0
        var anterior:=smoothstep(.041,.614,t)
        var patina:=root.lerp(crown,anterior)
        for j in n:
            var phase:=TAU*j/n
            var left:=-sin(phase)
            var normal:=cos(phase)
            var above:=maxf(.0,normal)
            var lateral:=absf(left)
            var margin:=smoothstep(.898,.998,lateral)
            var raw:=left*signum if signum else left
            var hatch:=cos(17.34*raw+2.176*seed+2.665*t)
            var crack:=sin(11.34*raw-16.776*t+seed)
            var abrasion:=.621*crack+.379*hatch
            var scored:=maxf(.0,sin(48.661*t+12.953*raw+.571*seed+1.198*crack))
            var chip:=exp(-622.*(t-tooth)*(t-tooth))*(.841+.147*signf(raw))
            var dtheta:=left*half_width*width_at*(1.-.062*chip*lateral+.011*abrasion*fade)
            var ax:=a+dtheta
            var sn:=sin(ax)
            var cn:=cos(ax)
            var area:=Vector2.ONE
            var z:=.0
            if v<.0:
                area=area.lerp(r.caudal.chords(u,sn,cn),.365)
                if u<.136 and r.caudal.stub:
                    var root_footprint:=1.-smoothstep(.0,.136,u)
                    area=area.lerp(Vector2(1.064,1.038),root_footprint)
                    z=.032*root_footprint
            else:
                var muscle:=Myology.barrel(u,sn,cn)
                area=Vector2(.826+.237*muscle.x,.664+.372*muscle.y)
                z=.032+.08*muscle.z
            var p:=cs+right*(radii.x*sn*area.x)+up*(radii.y*cn*area.y+z)
            if seat_angle>.0:
                p+=(right*(radii.x*sin(a))+up*(radii.y*cos(a)))*(seat_angle*(1.-cos(dtheta)))
            if r.contours:
                # Offset the plate bed together with its underlying skin.
                # The rim thickness and undercut are applied afterwards.
                var fraction:float=1.-u/.931 if v<.0 else u
                var moving:float=r.contours.sample("tail" if v<.0 else "body",fraction,sn,cn)
                p+=(p-cs)*moving
            var y:=(right*sn+up*cn)
            # The keel and growth bands have real relief in grazing light.
            var crest:=1.-smoothstep(.013,.312,absf(raw+.047*crack))
            var wing:=.72+.28*cos(PI*raw)
            var dome:=above*high*(.277+.539*crest+.281*wing)
            var abrasion_lip:=thick*(.00307*abrasion+.0063*scored-.0114*chip*margin)
            var gravure:=sin(t*47.759+7.777*raw*raw+1.317*crack)
            var raised:=wall*signf(normal)*sqrt(absf(normal))+(dome+abrasion_lip)*plate*fade
            if full:raised+=.033*thick*pow(above,4.)*smoothstep(.119,.728,t)*fade*(1.-.413*tip)
            raised+=bed_rise+thick*(.005*crack-.018*lateral*lateral)*arch*fade
            if v<0.:raised+=.024*(1.-smoothstep(.0,.427,u))*(smoothstep(.0,.112,u) if rolled else 1.)
            elif signum==0.:raised+=.014*arch
            var wear:=clampf((margin*.553+tip*.844+.084*crest)*(.823+.268*abrasion),.0,.987)
            var color:=patina.lerp(edge,wear)*(.471+.531*smoothstep(-.084,.273,normal))
            color*=1.+.119*gravure+.084*abrasion-.113*chip+.037*crest
            p+=y*raised
            if weight>.0:
                if j==0:
                    center=p
                    if t==.0:
                        if start>.0:target=socket(u,sn,cn,cs,radii)-p
                        else:target=tail_socket(u,sn,cn,cs,right,up,p)
                p+=weight*(target-pinch*(p-center))
            s.put(p,y,color,bind,-7.,t,raw,3.,.038+.094*wear)
    s.row_indices(base,n,steps.size())
    if start<.0:flex_tail(base,n,steps.size())
    s.row_normals(base,n,steps.size(),false,true)
    bevel(n,steps,start<.0)

# The short axial plates overlap on a shallow, continuous saddle over
# the rib cage. Interpolate across the lumbar hollow, leaving headroom
# for the hips to translate under the coat during the gait.
func shell_reference(u:float)->Vector2:
    var q:Vector4=r.section(u)
    return Vector2(q.x*(1.119+.083*u),q.y+q.w*(1.077+.052*u))

func lamina(id:int,start:float,span:float,angle:float,half_width:float,height:float,hue:float,detail:int):
    var level:=mini(LOW,lod+detail)
    var steps:Array=STATIONS[level]
    var n:int=SECTIONS[level]
    if lod==HIGH and detail and absf(angle)<1.103:
        steps=[0.,.143,.288,.416,.52,.619,.711,.802,.893,.942,.982,.997,1.]
        n=20
    var base:int=s.verts.size()
    var side:=signf(angle)
    var seed:=11.31*float(id)+.383*side
    var axial:=side==.0
    var rump:=start<.0
    var lateral:=absf(angle)
    var weather:=.5+.5*sin(seed*2.156)
    var distal:=lateral>1.09
    var pitch:=(.146 if rump else .174 if not distal else .181)*side+.029*cos(seed*3.31)
    var girth:float=clampf((.68+.32*r.half)*scale*pow(g.scuteDepth,.624),.11,1.796)*height
    var thick:=girth*.0431
    var breadth:=half_width*(1.016 if rump else 1.043 if axial else .791 if distal else .877)
    var reach:float=span*(1.043+.151*g.backSize)
    if rump:reach=span*(.973+.179*g.backSize)
    if distal:reach*=1.094
    if lateral>1.29:reach*=.879
    if not rump and not axial:
        start=minf(.969,start+.043 if not distal else start-.019)
        if distal:angle-=side*.087
    if not r.caudal.stub:reach=minf(reach,start+tail_factor*.889)
    var rank:=1. if axial else .946 if not distal else .897
    var dye:=rank*(.739+.154*hue)*(.889+.138*weather)
    var basal:=tone.lerp(Vector3(.106,.092,.071),.279)*dye
    var surface:=coat.lerp(heat,.463).lerp(Vector3(.251,.189,.171),.473)*dye
    var lip:=coat.lerp(BONE,.197+.653*g.scuteEdge)*dye
    var nick:=.686+.171*cos(seed*.487)
    var gouge:=.771+.111*cos(seed*6.531)
    var pinch:=.267 if start>.0 else .213
    var wound:bool=start<.0 and r.caudal.kind=="curl"
    if wound:pinch=.171
    var onset:=(-.047 if wound else -.067) if start<.0 else -.064
    var shoulder_end:=(.406 if wound else .454) if start<.0 else .362
    var target:=Vector3.ZERO
    var center:=Vector3.ZERO
    for sample in steps:
        var t:float=sample
        var weight:=1.-smoothstep(onset,shoulder_end,t)
        var v:=start-t*reach
        var seat:=bed(v)
        var cs:Vector3=seat[0]
        var right:Vector3=seat[1]
        var up:Vector3=seat[2]
        var bind:Vector3=seat[4]
        var u:float=seat[5]
        var radii:Vector2=seat[3]
        var tail:=v<.0
        var unit:=1.
        var shoulder:=.0
        var bridge:=.0
        var lip_height:=.0
        if tail:
            unit=clampf((radii.x+radii.y)*1.837,.071,1.)
            bridge=1.-smoothstep(.0,.179,u)
            radii.x*=1.027+.096*bridge
            radii.y*=1.019+.088*bridge
            lip_height=.014*bridge
        else:
            var wood:=clampf(1.731*(u-.183),.0,1.)
            var ridge:=hip_end.lerp(front_end,wood)
            bridge=smoothstep(.029,.183,u)*(1.-smoothstep(.756,.943,u))
            shoulder=Myology.hill((u-.246)*7.818)+Myology.hill((u-.733)*7.314)
            var depth:=radii.y*(1.023+.059*u)
            var wd:=radii.x*(1.048+.054*u)
            radii.y=lerpf(depth,maxf(depth,ridge.y-cs.y),bridge*.866)
            radii.x=lerpf(wd,maxf(wd,ridge.x),bridge*.624)
            lip_height=.023+.014*bridge
        var crest:=sin(PI*t)
        var pocket:=smoothstep(.067,.863,t)
        var arch:=smoothstep(.049,.29,t)
        var dry:=smoothstep(.716,.997,t)
        var undercut:=1.-.929*smoothstep(.935,1.011,t)
        # A broad chisel margin is carried almost to the end. Keep a small
        # thickness through the last ring for the polished bevel.
        var taper:=pow(maxf(.001,1.-pow(t,3.434 if axial else 3.112 if rump else 2.589)),.526 if axial or rump else .681)
        var width_at:=(.431+.621*smoothstep(.061,.447,t))*taper
        width_at*=.991+.022*sin(18.513*t+seed)
        var align:=angle+pitch*(t-.378)+.017*sin(6.217*t+seed)
        var spur:=exp(-387.*(t-nick)*(t-nick))
        var scar:=exp(-543.*(t-gouge)*(t-gouge))
        var patina:=basal.lerp(surface,.661+.329*pocket)
        var rise:=smoothstep(.16,.781,t)
        var crown:=(.109 if axial else .11)*rise+.028*dry
        var lift:=girth*((-.037 if axial else -.052 if rump else -.078)+crown)
        if axial and not rump:lift+=.017*arch
        if distal and not rump:lift-=.012*arch
        if rump:lift*=1.316
        var outline:=thick*undercut*(.39+.181*crest+.271*dry)
        for j in n:
            var angle_at:=TAU*j/n
            var raw:=-sin(angle_at)
            var normal:=cos(angle_at)
            var left:=raw*(.879+.121*raw*raw)
            var distance:=absf(left)
            var margin:=smoothstep(.887,1.,distance)
            var upper:=maxf(.0,normal)
            var local:=left*side if side else left
            var long_mark:=cos(14.671*local+1.421*seed+3.874*t)
            var hatch:=sin(32.38*local-8.361*t+.931*seed)
            var wave:=sin(47.671*t+4.382*local*local+1.37*long_mark)
            var tear:=(spur if local<.0 else scar)*margin
            var edge:=.73+.27*margin
            var wane:=1.-smoothstep(.691,.987,t)
            var scratch:=.581*hatch+.419*long_mark
            # Damage may recede along an edge. Across a section the radius
            # still increases monotonically towards the undercut.
            var nick_depth:=(spur if local<.0 else scar)
            var k:=1.-.089*nick_depth*distance+.009*long_mark*wane+.015*wave*edge*wane
            var ax:=align+left*breadth*width_at*k
            var sn:=sin(ax)
            var cn:=cos(ax)
            var side_lift:=smoothstep(.385,1.259,absf(ax))
            var radius:=Vector2(1.+.047*cn*cn,1.+.103*sn*sn)
            if tail:
                radius=radius.lerp(r.caudal.chords(u,sn,cn),.318)
            var p:=cs+right*(radii.x*sn*radius.x)+up*(radii.y*cn*radius.y+lip_height)
            if r.contours:
                var fraction:float=1.-u/.931 if tail else u
                var moving:float=r.contours.sample("tail" if tail else "body",fraction,sn,cn)
                p+=(p-cs)*moving
            var direction:=right*sn+up*cn
            var keel:=1.-smoothstep(.029,.396,absf(local+.069*long_mark-.061))
            var channel:=exp(-191.*(distance-.371)*(distance-.371))
            var valance:=upper*(.453*keel-.161*channel+.184*distance)
            var side_allowance:=.11*shoulder*side_lift+.024*bridge*side_lift
            var grain:=.072*scratch+.081*wave+.094*long_mark
            var rib:=thick*(grain*wane-.267*tear)*undercut
            var raise:=lift+outline*(normal+valance)+rib+girth*.003*distance*distance*crest
            if not tail:
                raise-=.01*side_lift+.017*arch*bridge*side_lift
                if lateral>1.29:raise-=.037*side_lift
                if not axial and not distal:raise+=.015*arch*pocket
            var growth:=t+.213*local*local-.026*scratch
            var burnish:=.5+.5*cos(21.397*growth+.053*seed)
            var worn:=clampf((.587*margin+.456*dry+.087*keel+.209*tear)*(.818+.191*scratch+.137*burnish),.0,1.)
            var color:=patina.lerp(lip,worn*(.467+.478*g.scuteEdge))
            color*=.629+.371*smoothstep(-.114,.331,normal)
            color*=.799+.172*arch+.103*wave+.082*scratch-.093*channel-.166*tear+.083*keel+.107*burnish
            p+=direction*(side_allowance+raise*unit)
            if weight>.0:
                if j==0:
                    center=p
                    if t==.0:
                        if not rump:target=socket(u,sn,cn,cs,seat[3])-p
                        else:target=tail_socket(u,sn,cn,cs,right,up,p)
                p+=weight*(target-pinch*(p-center))
            s.put(p,direction,color,bind,-7.,.122+.865*t,local,3.,.049+.083*worn)
    s.row_indices(base,n,steps.size())
    if rump:flex_tail(base,n,steps.size())
    s.row_normals(base,n,steps.size(),false,n<17 or start<.0 or r.caudal.kind=="curl" or r.caudal.stub or r.contours or g.scuteDepth<.793)
    bevel(n,steps,rump)
