extends RefCounted
# Three skin regions per organ. The insertion stays on the parent's
# animated surface. The first joint drives from the socket and the second
# yields behind it. Compute bind weights before the user bends the rest
# shape, so the same vertices remain on their original side of the joint.
const NAMES={
    "flippers":["Paddle socket","Paddle blade","Paddle tip"],
    "web":["Web heel","Webbing","Web edge"],
    "gills":["Gill arch","Gill cover","Mantle edge"],
    "lure":["Lure root","Filament","Bait"],
    "sails":["Sail root","Sail ridge","Sail edge"]
}

var index:int
var start:Vector3
var hinge:Vector3
var end:Vector3
var axis:Basis
var span:float
var kind:String
var timing:float
var stroke:float
var flexibility:float
var offset:float
var flip:float

func _init(slot:Dictionary,shape):
    var item=slot.part
    kind=item.type
    index=slot.index
    var mount=slot.base.scaled_local(slot.size)
    start=mount.origin
    hinge=mount*shape.station(1)
    end=mount*shape.station(2)
    span=shape.height
    timing=item.get("phase",.0)
    stroke=item.get("stride",1.)
    flexibility=item.get("bend",1.)
    offset=.831*start.z+1.37*absf(start.x)
    flip=signf(mount.basis.determinant())
    axis=mount.basis.orthonormalized()
    # Bent, attached and arbitrarily scaled blades keep their same
    # socket and hinge, while limiting pull on oversize resting shapes.
    var reach=hinge.distance_to(start)+end.distance_to(hinge)
    flexibility*=clampf(1.66*span/maxf(.01,reach),.48,1.)

func weights(p:Vector3,root:int)->Vector3:
    var v=p.y/span
    if v<.364:return Vector3(root,root+1,smoothstep(-.041,.269,v))
    return Vector3(root+1,root+2,smoothstep(.364,.761,v))

func swing(b,base:Transform3D,t:float):
    b.pose[index]=base
    var wet=1. if b.swimming else .0
    var gait=.393+.488*b.walking+.119*b.run
    var beat=b.phase+timing+offset
    var tidal=t*2.654+offset+timing
    var curl=sin(tidal)
    var rot=Vector3.ZERO
    var follow=Vector3.ZERO
    match kind:
        "flippers","web":
            var web=kind=="web"
            var prop=stroke*wet*gait*(.519 if web else 1.)
            var a=beat+(.785*flip if web else .0)
            var sweep=sin(a)
            var recovery=cos(a)
            var exit=smoothstep(-.17,.726,recovery)
            # Broad face on the power stroke, narrow edge first on return.
            rot.x=.694*prop*sweep+.027*curl-.083*(1.-wet)
            rot.y=prop*(-.459*exit+.217*(1.-exit))
            rot.z=.473*prop*recovery+.021*cos(tidal*.871)
            follow.x=prop*(.349*sin(a-1.416)-.119)
            follow.z=prop*(.127+.17*cos(a-.821))+.039*curl
        "gills":
            # Oscillating covers follow respiration on shore. Faster
            # pulses flush water through the lamellae during pursuit.
            var w=tidal+b.phase*(.189+.278*wet)
            var flare=.5+.5*sin(w)
            rot.x=stroke*(.074+.313*flare)*(.46+.622*wet+.377*b.call_amt)
            follow.x=stroke*(.048+.153*sin(w-.67))*(.37+.77*wet)
        "lure":
            var lift=.127*curl+wet*gait*.137*sin(beat-1.07)-.129*b.nod
            rot=stroke*Vector3(lift,.079*sin(tidal*.665),.093*cos(.866*tidal)-.164*b.call_amt)
            follow=stroke*Vector3(.131*sin(tidal-1.37)+.156*wet*gait*sin(beat-2.28),.0,.147*sin(tidal*.78+1.19))
        "sails":
            rot.z=stroke*(.066*curl+wet*gait*.186*sin(beat))
            rot.x=.093*b.call_amt-.054*wet*gait
            follow.z=stroke*(.089*sin(tidal-1.162)+wet*gait*.227*sin(beat-1.06))
    # Transform via the signed local axes to preserve reflection symmetry.
    var r=axis*Basis.from_euler(rot)*axis.transposed()
    var f=axis*Basis.from_euler(follow*flexibility)*axis.transposed()
    var b1=base*Transform3D(r,start-r*start)
    b.pose[index+1]=b1
    b.pose[index+2]=b1*Transform3D(f,hinge-f*hinge)

