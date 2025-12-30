extends RefCounted
# An eye socket, continuous lid margin and the brow over the optical axis.
# Coordinates are in the neutral corneal frame. The skull, jaw and eyelid
# joints stay independent, so the lip of the eyelid slides over the eye.
const INK=Vector3(.064,.048,.038)
const DUCT=Vector3(.349,.158,.143)
const HIGH=0
const MED=1
const LOW=2
const EDGE=[
    # Horizontal extent, height, anterior projection and crease pigment.
    Vector4(.963,.966,.083,.241),
    Vector4(1.014,1.071,.089,.428),
    Vector4(1.053,1.194,.087,.711),
    Vector4(1.097,1.321,.083,.411),
    Vector4(1.127,1.478,.086,.721),
    Vector4(1.197,1.751,.089,.953),
    Vector4(1.314,2.038,.079,.914),
    Vector4(1.437,2.217,.069,.727),
    Vector4(1.504,2.346,.068,.946),
    Vector4(1.579,2.528,.065,.968),
    Vector4(1.522,2.834,.042,.852),
    Vector4(1.779,3.57,-.014,.997),
    Vector4(2.161,4.661,-.113,.897),
    Vector4(2.416,5.099,-.291,.793)]
var s
var r
var g:Dictionary
var lod:int
var coat:Vector3
var dark:Vector3
var rim:Vector3
var coarse:bool
var single:bool
var multi:bool
var axis:Basis
var side:float
var radius:float
var center:Vector3
var bone:int
var aux:bool
var mass:float

func _init(builder):
    s=builder
    r=s.r
    g=s.g
    lod=s.lod
    coat=s.coat
    dark=s.dark
    rim=dark.lerp(INK,.569)
    coarse=g.coatType in ["hide","scales"]
    multi=g.vision in ["four","six"]
    single=g.vision=="cyclops"
    mass=.088+.911*pow(g.brow,.718)

func build():
    for i in r.orbits.size():
        var eye:Dictionary=r.orbits[i]
        center=eye.center
        side=eye.side
        axis=eye.axis
        radius=eye.radius
        bone=eye.bone
        aux=i>=2
        if not s.fitting_only:
            lid(1.)
            lid(-1.)
            if lod==HIGH and not aux:caruncle()
    # Both anterior ledges share one socket. Editor attachments can follow
    # the eyelid's bony frame without inheriting blinking or saccades.
    var begin:int=s.verts.size()
    var start:int=s.indices.size()
    for i in mini(2,r.orbits.size()):
        var eye:Dictionary=r.orbits[i]
        center=eye.center
        side=eye.side
        axis=eye.axis
        radius=eye.radius
        bone=eye.bone
        aux=false
        ridges()
    if lod==HIGH and begin<s.verts.size() and not single:
        s.register_organ("brows","orbit_ridge",begin,start,-1)

func lid(up:float):
    var sample_sets=[[0,1,2,3,4,5,6,7,8,9,10,11,12,13],[0,1,3,6,7,8,10,12,13],[0,2,6,9,13]]
    var samples:Array=sample_sets[lod]
    if lod==HIGH:
        # Two vertices on each side of the wet hairless margin stop the
        # skin atlas from stretching over the tear film on a blink.
        samples=samples.duplicate()
        samples.insert(3,2)
    var steps:int=([27,16,8] if not aux else [16,10,6])[lod]
    var upper:=up>0.
    var shade:=coat.lerp(dark,.324 if upper else .415)
    var bone_id:=bone+(2 if upper else 3)
    var shape:=.046+.007*(1.-mass) if upper else .049
    if g.pupil=="horizontal":shape*=.887
    if g.cranium=="feline":shape*=1.16
    if single or aux:shape*=1.176
    var width:=.123 if not single else .126
    var tilt:=.132+.047*smoothstep(.43,1.37,mass)
    if g.cranium=="feline":tilt=.16
    var angular:=.657 if coarse else .702
    if aux:angular=.527
    var start:int=s.verts.size()
    var span_z:float=maxf(.347,(r.skull(r.socket_u+.029).x-r.skull(r.socket_u-.029).x)*.912/(.058*r.size))
    var span_y:float=maxf(.169,r.skull(r.socket_u).w/r.size)
    # Project the margins onto the same skull used by the builder's picker.
    # The far end of a fold is embedded slightly, its normal matched to skin.
    var seats=[]
    var colors=[]
    var uv=[]
    for i in steps+1:
        var a:=-1.+2.*float(i)/steps
        var arc:=sqrt(maxf(.0,1.-a*a))*.873+.127
        var u:float=(r.socket_u-.088)/.912
        var angle:=acos(clampf(r.socket_c,-1.,1.))
        if aux:
            u=.149 if bone>=62 else .234
            angle=1.373 if bone>=62 else 1.19
        var span:float=clampf(.202*radius/r.size,.052,.246)
        var ragged:=1.+.036*sin(12.33*a+5.626*up)
        if single:
            u=.376-.174*g.browSpace-span*.444*arc*up
            angle=asin(clampf(span*a/.348,-.971,.971))
        else:
            u-=span*side*a*.851*ragged
            var tilt_up:=.226*a*side+.069*up
            angle=(angle-(arc*up*.729+tilt_up)*span/.322)*side
        u=clampf(u,.036,.681)
        var t:Transform3D=r.mount("head",u,angle)
        var b:=t.basis.y.normalized()
        var seat:=t.origin-b*(.027 if single else .035)
        seats.append([seat,b])
        var mandible=smoothstep(.169,.611,-cos(angle))
        var hue:=coat.lerp(s.belly,.88*mandible)
        colors.append(hue*(.942-.056*cos(angle)))
        uv.append(Vector3(.795+.205*u,sin(angle),cos(angle)))
    for j in samples.size():
        var k:int=samples[j]
        var dermis:=j>=3 if lod==HIGH else k>=3
        var section:Vector4=EDGE[k]
        var gate:=smoothstep(1.41,11.39,k)
        for i in steps+1:
            var a:=-1.+2.*float(i)/steps
            var span:=pow(maxf(.0,1.-a*a),angular)
            var corner:=pow(maxf(.0,1.-a*a),.419)
            var skew:=a*side if not single else .0
            var inner:=maxf(.0,-skew)
            var outer:=maxf(.0,skew)
            var x:=width*section.x*a
            var y0:=up*shape*section.y
            var hood:=.149*mass*smoothstep(-.712,.429,skew) if upper else .0
            var fall:=.293*pow(outer,2.)+.206*pow(inner,3.)
            var y:=(y0*span*(1.-fall-hood))+tilt*x*side
            if single:y-=tilt*x*side
            var z:=.014+(section.z-.014)*corner-.003*inner
            var thickness:=smoothstep(.21,3.82,k)*(1.-smoothstep(5.2,10.,k))
            z+=.003*thickness*cos(6.31*a+1.273*k)
            z-=gate*(.135*a*a+.019*skew+.026)
            # The cartilage rounds over the limbus, then relaxes into
            # two oblique folds before merging with the bony socket.
            var fan:=smoothstep(.13,.92,absf(a))
            var roll:=.437*skew+1.647*k+.331*up+1.213*sin(3.9*skew)
            var wrinkle:=thickness*(.718+.282*fan)
            z+=.0037*wrinkle*sin(roll)
            if upper:z+=.008*span*smoothstep(3.,5.,k)
            else:z-=.012*span*smoothstep(4.,7.44,k)
            y+=up*wrinkle*(.003*sin(roll+1.41)-.0057*skew)
            y+=up*gate*(.049*(1.-span)+.017*span)
            var u:=side*x
            var p:=center+axis*Vector3(x,y,z)*radius
            var local:=Vector3(1.237*a,up*(.332+.717*gate),1.+.31*span)
            local.y+=.148*thickness*sin(7.36*a+1.129*k)-up*.31*wrinkle*cos(roll)
            local.z+=.352*thickness*cos(1.496*k-.528*u)
            var n:=(axis*local).normalized()
            var c:=INK.lerp(shade,section.w)
            if k==1:c=rim.lerp(DUCT,.442*inner)
            elif k>=6:c=c.lerp(coat,.571*gate+.267*outer)
            c*=.869+.139*span+.047*sin(.731*x+3.231*k+.523*a)
            var lid_weight:=corner*(1.-smoothstep(.794,8.233,k))
            var lower:=smoothstep(3.47,13.,float(k))
            if k<3:
                var turn:=smoothstep(.62,1.,absf(a))
                var outward:=axis*Vector3(a,-up*(.656 if k==0 else .271),.841).normalized()
                n=n.lerp(outward,.643*turn+.217).normalized()
            if k>4:
                var fade:=smoothstep(3.45,12.72,k)
                p=p.lerp(seats[i][0],fade)
                p+=axis.z*.009*radius*sin(PI*lower)*span
                var edge:=smoothstep(.26,1.,absf(a))
                var face_blend:=smoothstep(3.41,7.61,k)*.911
                var cover:=smoothstep(-.158,.616,n.dot(seats[i][1]))
                n=n.lerp(seats[i][1],maxf(.386*edge,face_blend)*(.196+.786*cover)).normalized()
                c=c.lerp(colors[i],fade*.66)
            if dermis:
                var atlas:Vector3=uv[i]
                var reach:=clampf((p.z-center.z)/r.size,-.288,.288)
                var lateral:float=side*acos(clampf(r.socket_c+(p.y-center.y)/(span_y*r.size),-.989,.989))
                var station:float=.795+.205*((r.socket_u-.088)/.912+reach/span_z)
                if not single and not aux:
                    atlas=Vector3(station,sin(lateral),cos(lateral)).lerp(atlas,.334*smoothstep(8.,13.,k))
                    if k>4:
                        var land:float=.088+.912*(atlas.x-.795)/.205
                        var muscles:Vector4=r.facial_planes(land,atlas.y,atlas.z)
                        var dye:Vector3=s.skin_tint(land,atlas.z,muscles)
                        var root:=smoothstep(3.64,7.43,k)
                        c=c.lerp(dye,.934*root)
                        c*=.973+.073*wrinkle*sin(roll)
                s.put(p,n,c,Vector3(1.,bone_id,lid_weight),1.,atlas.x,atlas.y,atlas.z)
            else:
                s.put(p,n,c,Vector3(1.,bone_id,lid_weight),-4.,
                    .0,.0,1.,.118 if k<2 else .089 if k==2 else .046)
    if lod==HIGH:
        sheet(start,steps,2,not upper)
        sheet(start+3*(steps+1),steps,samples.size()-4,not upper)
    else:sheet(start,steps,samples.size()-1,not upper)

func sheet(base:int,n:int,rows:int,reverse:bool):
    var first:int=s.indices.size()
    for j in rows:
        for i in n:
            var a=base+j*(n+1)+i
            var b=a+n+1
            if reverse:s.indices.append_array(PackedInt32Array([a,b+1,b,a,a+1,b+1]))
            else:s.indices.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))

    if lod==HIGH:align_margin(base,first)

# Where a lid turns tightly at the corner, the normal from the cheek
# can face into the fold. Keep the artistic gradient while ensuring it
# stays on the visible side of the margin on every custom skull.
func align_margin(base:int,first:int):
    var points:PackedVector3Array=s.verts
    var faces:PackedInt32Array=s.indices
    var count:=points.size()-base
    var summed:=PackedVector3Array()
    summed.resize(count)
    for i in range(first,faces.size(),3):
        var a:=faces[i]
        var b:=faces[i+1]
        var c:=faces[i+2]
        var up:=(points[c]-points[a]).cross(points[b]-points[a])
        summed[a-base]+=up
        summed[b-base]+=up
        summed[c-base]+=up
    for j in count:
        var ref:=summed[j].normalized()
        if ref.length_squared()<.7:continue
        var n:Vector3=s.normals[base+j]
        var q:=ref.dot(n)
        if q<.48:s.normals[base+j]=(n+ref*(.579-q)).normalized()

func ridges():
    var start:int=s.verts.size()
    var first:int=s.indices.size()
    var rows:int=[26,14,8][lod]
    var n:int=[19,12,6][lod]
    var crown:=mass
    var heavy:bool=coarse or g.cranium in ["shield","shelf"]
    var inner:=.117+.066*crown
    var outer:=.196+.083*crown
    var reach:=.036+.028*crown
    if single:inner=.198;outer=.198
    if multi:outer*=.711
    var color:=coat.lerp(s.belly,.067 if coarse else .118)
    for j in rows+1:
        var t:=float(j)/rows
        var u:=-1.+2.*t
        var x:=(inner if u<.0 else outer)*u
        var head_peak:=pow(maxf(.0,sin(PI*t)),.746)
        var base_y:=.084+.026*x+.066*head_peak-.044*pow(maxf(.0,u),2.)
        if single:base_y-=.044*x
        var crest:=.027+.036*crown
        var field:=sin(PI*(.099+.856*t))
        if not single:
            base_y+=.161*x
            base_y-=.011*pow(maxf(.0,1.-1.961*t),2.)
        var across:=.016+.041*field
        for k in n:
            var a:=TAU*k/n
            var sn:=sin(a)
            var cn:=cos(a)
            # The superciliary arch flattens above the inner corner
            # and broadens into the temple. A low undercut catches a
            # moving shadow without intersecting the opening eyelid.
            var rake:=.637*sn+.21*side+.244*cn
            var groove:=pow(maxf(.0,cos(43.318*t+rake+.633*sin(14.31*t))),4.)*head_peak
            var channel:=pow(maxf(.0,-sin(3.54*a+.662*t-.214*side)),3.)
            var scale:=.856+.144*absf(cn)
            var h:=crest*cn*scale*(.671+.329*field)
            var height:=.927 if heavy else .852
            var y:=base_y+h*height+.006*channel-.024*maxf(.0,u)*field
            if heavy:y-=.006*field+.01*sn
            else:y-=.003*sn
            var z:=reach*(.176+.691*head_peak)+across*sn
            z-=.033+.061*u*u+.141*pow(absf(u),5.)
            if not single:z-=.061*maxf(.0,u)-.033*maxf(.0,-u)
            z+=.006*channel-.018*cn*field+.0028*maxf(.0,-cn)
            if heavy:z+=.005*sn*field-.0043*groove
            else:z-=.011*head_peak
            var point:=center+axis*Vector3(side*x,y,z)*radius
            var shade:=.267+.582*pow(maxf(.0,-cn),1.642)
            var tone:=color.lerp(dark,shade)
            var power:=.904+.072*field+.038*sn-.159*groove+.054*sin(j*.713+k*.337)
            tone*=power
            var atlas:float=.795+.205*clampf((r.socket_u-.088)/.912+(point.z-center.z)/r.size,.071,.751)
            var phi:float=acos(clampf(r.socket_c+(point.y-center.y)/(.348*r.size),-.936,.936))
            var land:float=.088+.912*(atlas-.795)/.205
            var skin:Vector3=s.skin_tint(land,cos(phi),r.facial_planes(land,side*sin(phi),cos(phi)))
            tone=tone.lerp(skin,.88*smoothstep(-.61,.732,cn))
            s.put(point,Vector3.UP,tone,Vector3(1,1,0),1.,atlas,side*sin(phi),cos(phi))
    s.row_indices(start,n,rows+1,side>0.)
    s.row_normals(start,n,rows+1,side>0.)
    # Ease the high surface into the frontal bone. Keep the lower
    # shelf darker on the outward-facing crest above the moving lid.
    for j in rows+1:
        var t:=float(j)/rows
        var u:=t*2.-1.
        var proximal:=smoothstep(.036,.72,absf(u))
        for k in n:
            var id:=start+j*n+k
            var cn:=cos(TAU*k/n)
            var sn:=sin(TAU*k/n)
            var ramp:=smoothstep(-.599,.654,cn)
            var fit:=clampf(.279+.677*ramp+.311*proximal,.0,.968)*smoothstep(-.496,.236,sn)
            var blend:Vector3=axis*Vector3(side*(u*.748-.238),.043+.496*cn,1.).normalized()
            var contact:=smoothstep(-.126,.36,s.normals[id].dot(blend))
            s.normals[id]=s.normals[id].lerp(blend,fit*contact).normalized()

    if lod==HIGH:align_margin(start,first)

func caruncle():
    if single:return
    var start:int=s.verts.size()
    var n:=8
    var rows:=7
    for j in rows+1:
        var t:=float(j)/rows
        var b:=.001+.007*sin(PI*t)
        for k in n:
            var a:=TAU*k/n
            var x:=-side*(.097+.031*t)
            var y:=-.012-.011*t+b*cos(a)
            var z:=.042-.035*t+b*sin(a)
            var point:=center+axis*Vector3(x,y,z)*radius
            var c:=DUCT.lerp(INK,.438+.236*t)
            s.put(point,Vector3.UP,c,Vector3(1.,bone+3.,.22),-4.,.0,.0,1.,.153)
    s.row_indices(start,n,rows+1,side<0.)
    s.row_normals(start,n,rows+1,side<0.)
