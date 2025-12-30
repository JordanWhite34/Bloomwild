extends RefCounted
# Paired crown feelers and a graduated file of nuchal quills. The longest
# hairs sit on the outer edge of the paddle, leaving the centre a furrow.
# The pinnae carry the motion at the tip, with a firm root on the skull.
const HIGH=0
const MED=1
const LOW=2
const BONE=Vector3(.758,.648,.501)
const SHADE=Vector3(.127,.103,.081)
const RUSSET=Vector3(.474,.214,.139)
const SPINE=[
    Vector3(-.067,-.129,.047),
    Vector3(.018,.034,-.019),
    Vector3(.072,.179,-.083),
    Vector3(.099,.361,-.067),
    Vector3(.121,.454,.029),
    Vector3(.148,.472,.139),
    Vector3(.159,.426,.237)]
var s
var r
var g:Dictionary
var lod:int
var root:Vector3
var bark:Vector3
var tint:Vector3
var flesh:Vector3
var ends:Vector3
var scale:float
var side:float
var pinna:int

func _init(builder):
    s=builder
    r=s.r
    g=s.g
    lod=s.lod
    bark=s.coat.lerp(s.dark,.296).lerp(SHADE,.213)
    flesh=s.accent.lerp(s.coat,.257).lerp(RUSSET,.278)
    tint=flesh.lerp(SHADE,.28)
    ends=s.belly.lerp(BONE,.427)

func sprout(antlers:bool,nape:bool):
    if antlers:
        var first:int=s.verts.size()
        var start:int=s.indices.size()
        scale=r.size*pow(g.crownSize,.861)
        for i in 2:
            side=2.*i-1.
            pinna=i+4
            root=r.point_on("head",.126,.57*side)
            stalk()
            fan()
        if lod==HIGH:s.register_organ("crown","sensory_frills",first,start,-1)
    if nape:collar()

func spine(t:float)->Vector3:
    var u:=t*6.
    var j:=clampi(int(u),0,5)
    var p:Vector3=SPINE[j].cubic_interpolate(SPINE[j+1],SPINE[maxi(0,j-1)],SPINE[mini(6,j+2)],u-j)
    var asym:=smoothstep(.239,.867,t)
    if side<.0:
        p.y-=.023*asym
        p.z+=.027*asym
        p.x-=.024*sin(PI*t)*asym
    # Vary spread at the free end. The basal collar is never displaced
    # from its point on the curved skull. Curl is measured in radians.
    var shaft:=smoothstep(.142,.724,t)
    var angle:float=g.sensorCurl*smoothstep(.326,1.,t)
    var delta:=Vector2(p.y-.254,p.z+.038).rotated(angle)
    p.y=delta.x+.254
    p.z=delta.y-.038
    p.x*=lerpf(1.,g.sensorSpread,shaft)
    p.y*=lerpf(1.,g.sensorLength,smoothstep(.153,.417,t))
    return root+Vector3(p.x*side,p.y,p.z)*scale

static func frame(dir:Vector3)->Basis:
    var x:=Vector3.RIGHT.slide(dir).normalized()
    return Basis(x,dir.cross(x),dir)

func stalk():
    var base:int=s.verts.size()
    var rows:int=[54,22,9][lod]
    var n:int=[16,9,6][lod]
    for j in rows:
        var t:=float(j)/(rows-1)
        var p:=spine(t)
        var axes:=frame((spine(t+.013)-spine(t-.013)).normalized())
        var annulus:=pow(.5+.5*cos(87.391*t),1.92)
        var adhesion:=1.-smoothstep(.108,.331,t)
        var ruff:=exp(-811.*(t-.148)*(t-.148))
        var pad:=smoothstep(.592,.809,t)*(1.-smoothstep(.859,1.013,t))
        var diameter:=(.023+.038*adhesion+.0041*annulus+.011*ruff+.033*pad)*(1.-.941*smoothstep(.964,1.,t))
        var radial:=diameter*scale*(.351+.649*smoothstep(.0,.097,t))*lerpf(1.,g.sensorGirth,smoothstep(.126,.342,t))
        var weight:=.82*smoothstep(.17,.961,t)
        var pigment:=bark.lerp(tint,.623*t).lerp(flesh,.838*pad)
        pigment=pigment.lerp(ends,.171*ruff+.179*annulus)
        pigment*=.776+.341*smoothstep(.099,.263,t)
        for i in n:
            var a:=TAU*i/n
            var tooth:=.5+.5*cos(5.*a+3.*t)
            var v:=(axes.x*sin(a)+axes.y*cos(a)*(.947-.447*pad))
            var color:=pigment*(.82+.234*tooth)
            var w:=radial*(.968+.107*tooth+.021*sin(8.*a-12.*t))
            s.put(p+v*w,v,color,Vector3(1,pinna,weight),-5.,t,sin(a),1.,.042)
    s.row_indices(base,n,rows)
    s.row_normals(base,n,rows)

# Slim, tapered lamellae spread around the shaft in staggered pairs.
func fan():
    var ranks:int=[13,9,6][lod]
    var rows:int=[5,4,3][lod]
    var n:int=[5,4,3][lod]
    var count:int=[8,5,4][lod]
    for k in ranks:
        var q:=float(k)/(ranks-1)
        var t:=.612+.368*q
        var p:=spine(t)
        var axes:=frame((spine(t+.009)-spine(t-.009)).normalized())
        var weight:=.82*smoothstep(.17,.961,t)
        var opening:=sin(PI*pow(q,.928))
        var reach:float=(.037+.056*opening)*scale*g.sensorFan*sqrt(g.sensorGirth)
        for j in count:
            var a:=TAU*(j+.398*(k%2))/count+.318*sin(3.1*q)
            var tooth:=float(k)*11.614+17.217*j
            var length:=reach*(.98+.125*cos(tooth))
            var radial:=axes.x*sin(a)+axes.y*cos(a)*.929
            var rise:=axes.z*(.379+.133*sin(tooth*2.119)+.654*q)
            var blade:=(radial+rise).normalized()
            var plane:=axes.z.cross(radial).normalized()
            var radius:=scale*(.0091+.00171*lod+.0021*cos(tooth))*sqrt(g.sensorGirth*clampf(g.sensorFan,.31,1.))
            var pigment:=flesh.lerp(ends,.117+.098*sin(tooth))
            var base:int=s.verts.size()
            for i in rows:
                var f:=float(i)/(rows-1)
                var path:=p+length*(blade*f+axes.z*(.192*f*f-.141*f))
                var across:=(blade+axes.z*(.432*f-.057)).normalized().cross(plane)
                var width:=radius*(1.036-.893*pow(f,1.658))
                var c:=tint.lerp(pigment,smoothstep(.226,.721,f)).lerp(ends,.573*smoothstep(.796,1.,f))
                for z in n:
                    var phase:=TAU*z/n
                    var vec:=plane*sin(phase)+across*(cos(phase)*.617)
                    s.put(path+vec*width,vec,c,Vector3(1,pinna,weight),-5.,f,sin(phase),1.,.017)
            s.row_indices(base,n,rows)
            s.row_normals(base,n,rows)

# Nuchal spines lean out of the hide before following the sweep
# of the neck. A darker shoulder and a pale cutting ridge flank a
# worn socket at the base. Keep the original rings for saved mounts.
func collar():
    var first:int=s.verts.size()
    var start:int=s.indices.size()
    var n:int=[12,7,4][lod]
    var rows:int=[14,8,5][lod]
    var magnitude:float=clampf(g.quills,.0,1.39)*sqrt(g.backSize)*(.517+.483*g.maneDensity)
    for i in (5 if lod==LOW else 7):
        var u:float=(.913-.126*i if lod!=LOW else .913-.192*i)
        var p:Vector3=r.point_on("neck",u,.0)
        var bind:Vector3=r.binding("neck",u)
        var base:int=s.verts.size()
        var rising:=sin(PI*u*.928)
        var seed:=u*31.089
        var size:=magnitude*(.088+.106*rising)*(.956+.096*sin(seed))
        var radius:=minf(.418*size+.007,sqrt(magnitude)*(.033+.024*rising))
        var sweep:=.888-.323*u+.082*cos(seed)
        var tilt:=.083*sin(6.483*seed)
        var embed:=clampf(.619*radius+.042,.042,.098)
        var tangent:Vector3=r.point_on("neck",u+.052,.0)-r.point_on("neck",u-.052,.0)
        var pitch:=clampf(atan2(tangent.y,tangent.z),-.497,.497)
        var seat:=Basis(Vector3.RIGHT,-pitch*.498)
        var socket:Vector4=r.throat_section(u)
        var lift:Vector3=p-Vector3(.0,socket.y,socket.z)
        embed=minf(embed,.283*lift.length())
        var correction:Vector3=embed*(seat.y-lift.normalized())
        # Thick necks fold over themselves in a full lateral nod.
        # Grow the foot inwards along the local throat section.
        var buried:=smoothstep(.317,.456,lift.length())*maxf(.0,.449*lift.length()-embed)
        var stem:=buried*lift.normalized()
        var pigment:=bark.lerp(ends,.437+.078*cos(seed))
        for j in rows:
            var t:=float(j)/(rows-1)
            var reach:=t*(embed+size)
            var rise:=Vector3(tilt*t*reach,reach-embed,-(.124+sweep*t)*t*size)
            var axis:=seat*frame(Vector3(2.*tilt*reach,embed+size,-(.124+2.*t*sweep)*size).normalized())
            var roll:=exp(-142.*(t-.371)*(t-.371))
            var flute:=cos(27.84*t+seed*.371)
            var station:=p+seat*rise+correction*(1.-t)*(1.-t)-stem*(1.-smoothstep(.0,.32,t))
            var polish:=smoothstep(.396,.972,t)
            var color:=bark.lerp(SHADE,.496*(1.-t)).lerp(pigment,polish)
            var girth:=radius*(1.-.969*pow(t,1.352))*(.184+.816*smoothstep(-.034,.298,t))
            girth*=.926+.061*flute+.222*roll
            for k in n:
                var a:=TAU*k/n
                var sn:=sin(a)
                var cn:=cos(a)
                var ridge:=cn*cn*cn*cn
                var channel:=cos(4.*a+.609*t+.102*seed)
                var v:=axis.x*sn*(.93-.237*t)+axis.y*cn*(1.129+.16*ridge)
                var weather:=.064*sin(17.2*t+4.*sn+seed)+.136*channel
                var dye:=color.lerp(ends,.177*ridge+.073*roll)
                dye*=.923+.121*roll+.146*flute+weather
                v*=.967+.064*channel
                s.put(station+v*girth,v,dye,bind,-7.,t,sn,1.,.047+.067*t)
        s.row_indices(base,n,rows)
        s.row_normals(base,n,rows)
    if lod==HIGH:s.register_organ("nape","nuchal_row",first,start,-1)
