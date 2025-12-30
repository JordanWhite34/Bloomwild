extends "res://tests/stance.gd"
const Parts=preload("res://actors/water_organs.gd")
const Bones=preload("res://actors/portable_rig.gd")
const Grafts=preload("res://simulation/grafts.gd")

func draft()->Dictionary:
    var g=Family.design("stalker")
    g.decorations=[]
    for k in Parts.NAMES:
        var item=Design.ornament(k,true,g.decorations.size())
        item.phase=.131+.277*g.decorations.size()
        if k=="sails":Design.Shape.preset(item,"Sweep")
        if k=="gills":item.flip=true
        g.decorations.append(item)
    return Design.clean(g)

func geometry(g:Dictionary):
    for lod in [0,1,2]:
        var tool=Sculpt.new()
        var model=tool.run(g,lod,false,true)
        var f=model.rig
        var r=Sculpt.new().rig_only(g,lod)
        test(r.joint_count==f.joint_count and r.living.size()==10,"bone layout")
        var count=0
        for group in f.carriers:
            for piece in group:
                if not piece.has("paddle"):continue
                var block={}
                var next=model.handles[count]
                count+=1
                var joints_seen={}
                for j in range(next.begin,next.end):
                    var id=tool.indices[j]
                    if block.has(id):continue
                    block[id]=true
                    var valid=true
                    for n in 2:
                        var bone=tool.bones[id*4+n]
                        var amount=tool.weights[id*4+n]
                        if amount>.011:joints_seen[bone]=true
                        valid=valid and bone>=piece.start and bone<piece.start+3 and amount>=0. and amount<=1.
                    if not valid:
                        test(false,"invalid band "+piece.kind)
                        break
                test(joints_seen.size()==3,"all joints "+piece.kind)
        test(count==10,"both sides")
        if lod!=0:continue
        var rig_export=Bones.new()
        test(rig_export.build(r),"portable skeleton")
        for part in r.living:
            for j in 3:test(part.index+j in rig_export.keys,"export "+str(j))
        var row=model.handles[0]
        var part=f.carriers[0][0]
        var tri=row.begin
        for i in range(row.begin,row.end-2,3):
            var v=tool.indices[i]*4
            if tool.bones[v+1]==part.start+2 and tool.weights[v+1]>.98:tri=i;break
        var surface=Grafts.hit(part,row,tri,model.data,Vector3(.347,.319,.334),g.decorations[0])
        var item=Design.ornament("eyes",false,5)
        item.merge(surface,true)
        item.site.weights=[0.,0.,0.]
        var child=Grafts.frame(f.carriers[0],item,0,tool)
        test(child[1].y==part.start+2 and child[1].z>.79,"restore accessory on blade tip")

func movement(g:Dictionary):
    var b=rig(g)
    b.walking=1.
    b.swimming=true
    b.wetness=1.
    var previous={}
    var peaks={}
    var t=.0
    var largest=.0
    var largest_delta=.0
    for i in 147:
        t=i*.024
        b.phase=t*7.939
        b.walking=.54+.42*sin(t*3.821)
        b.run=.661+.318*sin(t*1.74)
        b.animate(t)
        for item in b.r.living:
            var o=item.paddle
            var j=int(item.index)
            var where=b.pose[j]*o.start
            var expected=b.bound(o.start,item.binding)
            test(expected.distance_to(where)<.0004,"socket")
            test(where.distance_to(b.pose[j+1]*o.start)<.0004,"heel")
            test((b.pose[j+1]*o.hinge).distance_to(b.pose[j+2]*o.hinge)<.0004,"bend")
            var end=b.pose[j+2]*o.end
            test(end.is_finite() and b.pose[j+2].basis.determinant()>.39,"blade")
            var relative=b.pose[j].affine_inverse()*end
            var deflection=relative.distance_to(o.end)
            peaks[j]=maxf(peaks.get(j,.0),deflection)
            largest=maxf(largest,deflection)
            var diff=relative.distance_to(previous.get(j,relative))
            largest_delta=maxf(largest_delta,diff)
            previous[j]=relative
    for item in b.r.living:
        test(peaks[item.index]>.014,"stroke "+item.part.type)
    print("Peak stroke ",largest," m, peak step ",largest_delta," m")
    test(largest_delta<.312,"continuous motion")
    b.free()

func _ready():
    var genome=draft()
    geometry(genome)
    movement(genome)
    print("Swim joints ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

