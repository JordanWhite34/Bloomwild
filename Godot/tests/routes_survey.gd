extends Control
const Archive=preload("res://simulation/archive.gd")
func _ready():
    var g=Archive.World.new()
    var r=g.ranges
    var passg=r.passage
    for source in passg.TRAILS:
        var prior=r.dens[source]
        var trail=passg.TRAILS[source]
        var dest=r.dens[trail[0]]
        var gap=prior.pos.distance_to(dest.pos)
        var j={"start":prior.pos,"trail":trail,"length":gap,"axis":prior.pos.direction_to(dest.pos)}
        j.flank=j.axis.orthogonal()
        var issues=[]
        var wet=[]
        var lo=INF
        var rocks=[]
        var top=.0
        for i in ceili(gap):
            var p=passg.place(j,float(i))
            var h=Wild.soil(p)
            if h<.2:wet.append(i)
            lo=minf(lo,h)
            var delta=maxf(.1,absf(h-Wild.soil(passg.place(j,i+1.))))
            top=maxf(top,delta)
            if delta>.41:issues.append("%d/%.1f"%[i,delta])
            if Wild.resolve(p,1.68,h).distance_to(p)>.04:rocks.append(i)
        print(source," ",prior.pos," to ",dest.pos," gap ",gap," high ",top," low ",lo)
        print("Wet ",wet.slice(0,18)," steeps ",issues.slice(0,18)," stones ",rocks.slice(0,32))
    get_tree().quit()

