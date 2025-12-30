extends RefCounted

# The large items are sculpted in Blender. The little leaves and droplets
# trailing them are generated once per effect and instanced as particles.
const FINDS={"sentinel":"fallen","leviathan":"scallop","redwind":"quill"}
var mesh=SurfaceTool.new()
var light=.0

func build(k:String,loose=true)->Mesh:
    if loose:return preload("res://world/flora_mesh.gd").build(FINDS[k])
    mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    if k=="leviathan":
        light=.46
        oval(Vector3.ZERO,Vector3(.044,.095,.044),Color("41a9bd"),Color("ebfff6"),7,4)
    else:
        var hue=Color("d3b747") if k=="sentinel" else Color("b599d1") if k=="drifter" else Color("ce873c")
        light=.32
        blade(Vector3.ZERO,Vector3(.09,.071,.293),Vector3(.17,0.,0.),hue.darkened(.53),hue)
    mesh.index()
    mesh.generate_normals()
    return mesh.commit()

func vertex(p:Vector3,c:Color):
    mesh.set_color(c)
    mesh.set_uv(Vector2(.0,-light))
    mesh.set_uv2(Vector2.ZERO)
    mesh.add_vertex(p)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,low:Color,high:Color):
    vertex(a,low);vertex(b,low);vertex(c,high)
    vertex(a,low);vertex(c,high);vertex(d,high)

func oval(center:Vector3,radii:Vector3,base:Color,tip:Color,n,h):
    var last=[]
    var before=base
    for j in range(h+1):
        var t=float(j)/h
        var level=t*3.118+.011
        var c=base.lerp(tip,t)
        var row=[]
        for i in range(n+1):
            var angle=float(i)/n*TAU
            var r=sin(level)
            var p=center+radii*Vector3(sin(angle)*r,-cos(level),cos(angle)*r)
            row.append(p)
            if i and j:quad(last[i-1],last[i],p,row[i-1],before,c)
        last=row
        before=c

func blade(root:Vector3,tip:Vector3,wing:Vector3,c:Color,d:Color):
    var a=root
    var b=root
    var l=root
    var color=c
    for i in range(1,7):
        var u=float(i)/6.
        var along=root.lerp(tip,u)
        var wave=sin(u*PI)
        var v=along+wing*.57*wave
        var w=along-wing*.57*wave
        var mid=along+Vector3.UP*(.036*wave)
        var shade=c.lerp(d,u)
        quad(a,l,mid,v,color,shade)
        quad(l,b,w,mid,color.darkened(.18),shade.darkened(.18))
        a=v;b=w;l=mid;color=shade
