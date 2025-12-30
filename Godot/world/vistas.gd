extends RefCounted

# Use the actual island ridges and trees as the skyline. Lower detail
# outcrops bed into the local slope so a distant eroded bank stays solid.
var outcrop:ShaderMaterial

func setup(_parent:Node3D):
    outcrop=ShaderMaterial.new()
    outcrop.shader=preload("res://shaders/headlands.gdshader")
    outcrop.set_shader_parameter("stone",load("res://assets/materials/rock_face_04_diff.jpg"))
    outcrop.set_shader_parameter("grain",Wild.noise_map())
    outcrop.set_shader_parameter("lichen",load("res://assets/materials/mossy_rock_diff.jpg"))

func bed(a:Transform3D,size:float,distance:float)->Transform3D:
    var p=Wild.pos(a.origin)
    var x=Wild.height(p.x-.5,p.y)-Wild.height(p.x+.5,p.y)
    var z=Wild.height(p.x,p.y-.5)-Wild.height(p.x,p.y+.5)
    var n=Vector3(x,1.,z).normalized()
    var depth=smoothstep(14.,42.,distance)
    a.basis=Basis(Quaternion(Vector3.UP,Vector3.UP.lerp(n,.74*depth).normalized()))*a.basis
    a.origin-=n*size*(.143+.887*(1.-n.y))*depth
    return a
