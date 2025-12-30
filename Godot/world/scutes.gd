extends MeshInstance3D
# Thin flakes of a shed shoulder shield, broken along its growth rings.
# Each end and lip is cut from the same plane. Banks vary in elevation
# across a single fragment so the low corner is buried in the local soil.
const EPIC=preload("res://simulation/epic.gd")
const SURFACE=preload("res://shaders/fragment.gdshader")
const PORE=preload("res://assets/materials/dermis.png")
const N=17
const M=9
var fragment_material=ShaderMaterial.new()
var brush
var active=false
var nearby=false
var detector=.0
var ground

func face(s:SurfaceTool,p:Array,u:Array,tone:float):
    var color=Color(tone,tone*.94,tone*.91,1.)
    for i in [0,1,2,2,3,0]:
        s.set_color(color)
        s.set_uv(u[i])
        s.add_vertex(p[i])

func piece(s:SurfaceTool,id:int,delta:Vector2,yaw:float,length:float,breadth:float,lift:float):
    var center=EPIC.BANK+delta
    var direction=Wild.dir(yaw)
    var side=direction.orthogonal()
    var outside=PackedVector3Array()
    var inside=PackedVector3Array()
    var uv=PackedVector2Array()
    var seed=id*13.346
    for j in range(M+1):
        var t=j/float(M)
        for i in range(N+1):
            var u=i/float(N)
            var arc=2.*u-1.
            var tremor=.56*sin(37.112*arc+seed)+.432*cos(14.41*u+seed)
            var end=.806-.461*arc*arc+.046*tremor+.169*u
            var cleft=.137*smoothstep(.768,.958,sin(16.841*u+seed))
            var root=-.284+.184*arc+.299*cleft+.053*tremor
            var v=lerpf(root,end-cleft,t)
            var z=v*length
            var x=breadth*arc*(.721+.26*t+.084*cos(t*39.+seed))
            var rise=lift*t-.044+.104*length*(1.-arc*arc)*sin(PI*t)+.007*tremor
            var p=Wild.point(center+direction*z+side*x,rise)
            outside.append(p)
            inside.append(p-Vector3.UP*length*(.013+.032*(1.-t)))
            uv.append(Vector2(u,t))
            if j==0 or i==0:continue
            var a=(N+1)*(j-1)+i-1
            var b=a+1
            var c=b+N+1
            var d=c-1
            face(s,[outside[a],outside[b],outside[c],outside[d]],[uv[a],uv[b],uv[c],uv[d]],.57+.47*t)
            face(s,[inside[d],inside[c],inside[b],inside[a]],[uv[d],uv[c],uv[b],uv[a]],.41)
            var edges=[]
            if i==1:edges.append([a,d])
            if i==N:edges.append([c,b])
            if j==M:edges.append([d,c])
            if j==1:edges.append([b,a])
            for row in edges:
                var l=row[0]
                var r=row[1]
                face(s,[outside[l],outside[r],inside[r],inside[l]],[uv[l],uv[r],uv[r],uv[l]],1.38)

func setup(material):
    ground=material
    name="Cast and moult"
    fragment_material.shader=SURFACE
    fragment_material.set_shader_parameter("pore",PORE)
    material_override=fragment_material
    var st=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.set_smooth_group(-1)
    piece(st,1,Vector2(-.69,-.19),-.173,.664,.347,.341)
    piece(st,2,Vector2(-.967,-.076),2.361,.541,.21,.132)
    piece(st,3,Vector2(-.459,.641),1.183,.457,.221,.084)
    piece(st,4,Vector2(.438,-.192),2.417,.241,.097,.099)
    piece(st,5,Vector2(-.816,-.79),-2.823,.152,.136,.079)
    piece(st,6,Vector2(-.528,-.648),.72,.252,.127,.111)
    st.generate_normals()
    st.index()
    mesh=st.commit()
    active=true

func step(w):
    var p=EPIC.BANK
    var close=w.player.pos.distance_squared_to(p)<48.*48.
    var live=close and w.epic.visible_clue
    if live!=active or not nearby:
        visible=live
        ground.set_shader_parameter("crossing_trace",Vector3(p.x,p.y,1. if live else .0))
        active=live
        nearby=true
    if not live:return
    var glow=.0
    if w.epic.eligible(w):
        var gain=smoothstep(.0,.76,w.scanned)
        if w.epic.found:gain=maxf(.14,gain)
        glow=gain*(.52+.216*sin(w.clock*4.294))
    if not is_equal_approx(glow,detector):
        detector=glow
        fragment_material.set_shader_parameter("sensed",glow)

