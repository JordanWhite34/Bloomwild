extends Node
# Every tree beyond the mesh tiers has one card, and no tree has both.
const Climate=preload("res://world/climate.gd")
const Garden=preload("res://world/foliage.gd")
const Sim=preload("res://simulation/simulation.gd")
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Woodline "+label)

func _ready():
    var w=Sim.new()
    var weather=Climate.new()
    add_child(weather)
    weather.setup()
    var garden=Garden.new()
    add_child(garden)
    garden.setup(w,weather)
    var wood=garden.woodline
    var living={}
    for prop in Wild.island.trees:
        if prop.form in wood.FORMS and not prop.get("giant",false):
            living[Vector2(prop.x,prop.z)]=prop
    var cards=[]
    var draws=0
    var plan=wood.plan(garden)
    check(plan.size()==wood.stands.size(),"a stand for each square")
    for k in plan.size():
        var stand=wood.stands[k]
        for card in plan[k][1]:
            var root:Vector3=card[0].origin
            cards.append([Vector2(root.x,root.z),card[0],card[1],plan[k][0].grow(.02)])
        check(stand.multimesh.instance_count==plan[k][1].size() and stand.multimesh.custom_aabb==plan[k][0],"planted as planned")
        check(stand.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no distant shadows")
        draws+=1
    check(cards.size()==living.size() and cards.size()==wood.total,"one card per tree")
    check(draws<330,"batches")
    var matched=0
    for card in cards:
        var prop=living.get(card[0])
        if prop==null:continue
        var strip=wood.frame(garden.template(prop.form+"_sky"))
        var size=prop.pose.basis.x.length()
        var tr:Transform3D=card[1]
        var fits=absf(tr.basis.y.length()-strip.size.y*size)<.01 and absf(tr.basis.x.length()-strip.size.x*size)<.01
        fits=fits and wood.FORMS[card[2]]==prop.form
        fits=fits and card[3].has_point(tr.origin) and card[3].has_point(tr.origin+Vector3.UP*tr.basis.y.length())
        if fits:matched+=1
    check(matched==cards.size(),"form, height and bounds")
    # Compare the shader's cutoff with the trees that foliage will draw.
    for at in [w.nest.pos,Vector2(400,-120),Vector2(-520,310)]:
        for reach in [214.,321.,411.]:
            garden.extent=reach
            garden.sight_cell=Vector2i(9999,9999)
            garden.trees(at)
            var center=wood.material.get_shader_parameter("center")
            var edge=wood.material.get_shader_parameter("extent")
            check(center==at and edge==reach,"follows the mesh cutoff")
            var meshed={}
            for form in wood.FORMS:
                for pose in garden.groups[form].source:
                    var p=Vector2(pose.origin.x,pose.origin.z)
                    if p.distance_squared_to(at)<=reach*reach:meshed[p]=true
            var gaps=0
            var hidden=0
            for card in cards:
                var near=card[0].distance_squared_to(center)<edge*edge
                if near and card[0] not in meshed:gaps+=1
            for k in plan.size():
                if wood.stands[k].visible:continue
                for card in plan[k][1]:
                    var p=card[0].origin
                    if Vector2(p.x,p.z).distance_squared_to(center)>=edge*edge:hidden+=1
            check(gaps==0,"no gap at the handover")
            check(hidden==0,"no stand hidden early")
    var sheet=load("res://assets/materials/woodline.png").get_image()
    if sheet.is_compressed():sheet.decompress()
    check(sheet.get_size()==Vector2i(wood.CELL.x*wood.FORMS.size(),wood.CELL.y*2),"sheet size")
    for i in wood.FORMS.size():
        for side in 2:
            var solid=0
            var rim=0
            for y in range(0,wood.CELL.y,2):
                for x in wood.CELL.x:
                    if sheet.get_pixel(i*wood.CELL.x+x,side*wood.CELL.y+y).a<.4:continue
                    solid+=1
                    if x==0 or x==wood.CELL.x-1:rim+=1
            check(solid>900 and rim==0,wood.FORMS[i]+" fills its own cell")
    print("Woodline ",cards.size()," trees ",draws," batches ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
