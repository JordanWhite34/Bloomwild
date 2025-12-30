extends RefCounted
# Long views open along the valley floor. Keep the tall trees on the
# shoulders. The same clearings govern collision, distant trees, and trails.
const GUIDES=[
    [Vector2(33.,6.),Vector2(23.,21.),5.12,8.2],
    [Vector2(25.,20.),Vector2(13.,67.),7.28,19.13],
    [Vector2(-9.,-11.),Vector2(-8.,6.),5.01,6.94],
    [Vector2(-9.,2.),Vector2(-4.,44.),6.62,15.21],
    [Vector2(-42.,-88.),Vector2(-41.,-64.),4.26,7.48],
    [Vector2(-41.,-65.),Vector2(-26.,-34.),7.51,12.78],
    [Vector2(-76.,-87.),Vector2(-77.,-68.),5.791,7.872]
]

static func meadow(p:Vector2)->float:
    var gap=99.
    for arm in GUIDES:
        var u=p-arm[0]
        var v=arm[1]-arm[0]
        var a=clampf(u.dot(v)/v.length_squared(),0.,1.)
        var width=lerpf(arm[2],arm[3],a)
        gap=minf(gap,(u-v*a).length()-width)
    return gap

static func shape(island:Dictionary):
    var all=[]
    var removed={}
    for tree in island.trees:
        var p=Vector2(tree.x,tree.z)
        var standing=tree.kind not in ["crags","arch","starTree","spire","mooncap"]
        var crowded=standing and meadow(p)+1.21*sin(p.x*.594+p.y*1.14)<.0
        if tree.kind=="crags":
            for e in [Vector2(27.92,12.97),Vector2(26.53,15.97),Vector2(-7.76,-6.31)]:
                if p.distance_to(e)<1.761+tree.radius:crowded=true
        if crowded:removed[p]=true
        else:all.append(tree)
    island.trees=all
    island.obstacles=island.obstacles.filter(func(o):return not removed.has(Vector2(o.x,o.z)))

