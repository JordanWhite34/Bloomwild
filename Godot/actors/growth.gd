extends RefCounted
# Body size and skeletal maturation follow the same curve in wildlife, the
# nursery, and studio tests. The parent's ArrayMesh and rest rig stay shared.
const NEWBORN=.327
const YEARLING=.548
const LATE=.766

static func immaturity(relative_size:float)->float:
    return 1.-smoothstep(.286,1.,relative_size)

static func cranium(frame,young:float)->Vector3:
    # Young have a broad, deep braincase before their bill or muzzle reaches
    # its final length. Compress long bills less than an adult carnivore snout.
    var head=frame.size
    var jaw=clampf(frame.head_span,.58,1.65)
    var profile=clampf(.926-.275*(head-1.),.63,1.143)
    if frame.creeping:profile*=.566
    if frame.colossus:profile*=.644
    var k=young*profile
    return Vector3(1.+.228*k,1.+.201*k,1.+(.098-.039*jaw)*k)

static func point(anchor:Vector3,stretch:Vector3)->Transform3D:
    var axes=Basis.IDENTITY.scaled(stretch)
    return Transform3D(axes,anchor-axes*anchor)

static func skeleton(b):
    var r=b.r
    var weight=b.juvenile
    var cranial=cranium(r,weight)
    var bone=b.pose[b.HEAD]
    # A growing head sits slightly higher behind the eyes on a low skull.
    var shift=Vector3(.0,maxf(.0,1.-r.head.y)*.096*weight,.0)
    if b.browser.weight>0.:shift*=1.-b.browser.weight
    bone.origin+=shift
    b.pose[b.HEAD]=bone*point(r.head,cranial)

static func shorten_tail(b):
    var r=b.r
    var young=b.juvenile
    if r.caudal.stub:return
    var gain=(.116 if r.creeping else .219)*young
    # Contract along the tail tangent so broad tail fans stay broad and
    # coiled tails follow their own arc. Each child starts at the previous
    # bone's posed tip, including the two moving joints.
    var last=Vector3.ZERO
    for j in 3:
        var i=[b.TAIL,b.MID,b.TIP][j]
        var start:Vector3=r.tail[j]
        var dir:Vector3=r.tail[j+1]-start
        if dir.length_squared()<.000001:continue
        dir=dir.normalized()
        var m=Basis.IDENTITY
        m.x-=dir*(gain*dir.x)
        m.y-=dir*(gain*dir.y)
        m.z-=dir*(gain*dir.z)
        var old:Transform3D=b.pose[i]
        var pivot:Vector3=old*start if not j else last
        var result=Transform3D(old.basis*m,Vector3.ZERO)
        result.origin=pivot-result.basis*start
        b.pose[i]=result
        last=result*r.tail[j+1]

