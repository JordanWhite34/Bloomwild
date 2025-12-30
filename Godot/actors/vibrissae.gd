extends RefCounted
# Whisker roots follow the cheek or upper lip. The distal bristle leaves
# that surface on a curved tangent and thins to a natural pale tip.
const OCHRE=Vector3(.708,.618,.487)
const INK=Vector3(.116,.084,.081)
const HIGH=0
var s
var r
var g:Dictionary
var lod:int
var rng=RandomNumberGenerator.new()
var hue:Vector3
var tone:Vector3
var natural:float
var anchor:Vector3
var direction:Vector3
var size:float
var amount:float
var bind:=Vector3(1.,1.,.0)
var shorn:bool

func _init(builder):
    s=builder
    r=s.r
    g=s.g
    lod=s.lod
    hue=s.belly.lerp(OCHRE,.508)
    tone=s.dark.lerp(INK,.491)
    natural=g.whiskers
    size=r.size
    amount=sqrt(natural)
    shorn=g.coatType in ["hide","scales"]
    rng.seed=6418709

func grow():
    var count:int=clampi(roundi(2.+12.*pow(natural,.719)),3,19)
    if lod!=HIGH:count=mini(7,1+count/2)
    for side in [-1.,1.]:
        for i in count:
            var row:=i%3
            var u:=float(i)/count
            var spread:=.47*u+.192*row
            var cheek:bool=r.custom_jaw
            var offset=.29+.226*spread if not cheek else .171+.16*u
            var angle=(1.672+.127*row+.099*spread)*side
            var at:Transform3D=r.mount("head",.269+.177*u if cheek else .436+.232*u,angle)
            anchor=at.origin
            if not cheek:
                # The cuticle can stand a little proud of the cheek pad,
                # so take the exposed portion of both surfaces into account.
                var y:float=-.049-.025*row
                var x:float=(.28-.109*smoothstep(.218,.629,offset))*side
                var face:Vector3=r.head+r.snout_point(Vector3(x,y,offset))*size+r.mouth_shift
                if absf(face.x)>absf(anchor.x)*.972:anchor=face
            anchor.x-=side*minf(.028,.077*natural)*size
            var pitch:=.232-.259*row-.317*u
            var front:float=-.577+.766*spread+rng.randf_range(-.193,.233)
            direction=Vector3(side,pitch+.097*rng.randf(),front).normalized()
            var length:float=.414*natural*size*rng.randf_range(.671,1.128)
            if shorn:length*=.526
            shaft(length,u,row,side)
        if lod==HIGH and g.coatType in ["fur","plumage"] and r.orbits.size()>=2:
            var eye:Dictionary=r.orbits[int(side>0.)]
            var spacing:float=eye.radius
            for k in 5:
                anchor=eye.center+eye.axis*Vector3(side*(-.021+.042*k),.116,-.062)*spacing
                direction=Vector3(side,.511+.102*k,-.357-.103*k).normalized()
                shaft(.156*natural*size*rng.randf_range(.715,1.063),k*.15,0,side)

func shaft(length:float,u:float,row:int,side:float):
    var first:int=s.verts.size()
    var steps:=9 if lod==HIGH else 5
    var columns:=5 if lod==HIGH else 3
    var tilt:=Vector3(side*.031,.313-.261*u,-.257-.263*u)
    var swivel:=Vector3(-.163*side,-.638+.117*row,-.247)
    var width:=size*(.00181+.00156*rng.randf())*clampf(amount,.419,1.132)
    var ivory:=hue.lerp(tone,rng.randf_range(.0,.631))
    for i in steps+1:
        var t:=float(i)/steps
        var p:=anchor+length*(direction*t+tilt*t*t+swivel*t*t*t*.434)
        var tangent:=(direction+tilt*(2.*t)+swivel*1.302*t*t).normalized()
        var x:=tangent.cross(Vector3.UP).normalized()
        var y:=tangent.cross(x)
        var w:=width*(1.-.937*t)*(.962+.517*exp(-134.*t*t))
        for j in columns:
            var phi:=TAU*j/columns
            var radial:=x*sin(phi)+y*cos(phi)
            var c:=tone.lerp(ivory,smoothstep(.139,.731,t))
            s.put(p+radial*w,radial,c,bind,-5.,t,sin(phi),1.,.067)
    s.row_indices(first,columns,steps+1)
