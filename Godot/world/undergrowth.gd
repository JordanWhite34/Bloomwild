extends RefCounted

# Patches of related plants grow together. The distribution is addressable
# by cell so walking, flying or revisiting a saved game all find the same
# individual flower at the same point, including its rotation and size.
const Growth=preload("res://world/succession.gd")
const Water=preload("res://simulation/streams.gd")
const HEATH=["oats","heath","heath","sorrel","fieldfern","prairie","stonecrop","oats"]
const HABITATS={
    "coast":["saltwort","wrack","oats","prairie","fieldfern","sorrel","heath"],
    "fen":["sedge","cradle","prairie","cascade","sorrel","fieldfern","sedge","curls"],
    "glade":["fieldfern","cascade","sorrel","fern","broadleaf","fieldfern","pepper","mushrooms","lint"],
    "summit":["heath","heath","oats","stonecrop","stonecrop","scatter","cascade"],
    "basalt":["ashbrush","scatter","stonecrop","coalblossom","heath","ashbrush"],
    "ridge":["stonecrop","prairie","oats","sorrel","heath","oats","scatter"]}
const BLOSSOMS=["buttercup","aster","daisy","iris","sunwheel","prairie","sorrel","moonbell"]
const SHINGLE=["rock","rock","scatter","scatter","lint"]
var pending:Dictionary[Vector2i,int]={}
var previous=Vector2i(99999,99999)

func nursery(garden):
    var rng=RandomNumberGenerator.new()
    rng.seed=801619
    for clump in [
            ["fieldfern",-15.26,-.48,1.21],["heath",-14.77,.32,.93],
            ["oats",-12.51,-.82,1.03],["fieldfern",-11.48,2.36,.72],
            ["fieldfern",-14.68,5.55,1.24],["fieldfern",-14.35,5.41,.74],
            ["sorrel",-13.56,5.7,.88],["heath",-17.81,4.22,1.31],
            ["oats",-12.33,4.48,.85],["fieldfern",-14.17,7.24,.92],
            ["fieldfern",-24.32,9.84,1.146],["oats",-22.36,8.18,1.35]]:
        var site=Vector2(clump[1],clump[2])
        if Wild.soil(site)>.033 and Water.margin(site)>.192:
            garden.herb_position(clump[0],Wild.point(site,-.022),clump[3],rng.randf()*TAU)

func release_old_cells(garden,here:Vector2i):
    if previous==here:return
    previous=here
    for cell in pending.keys():
        var delta:Vector2i=(cell-here).abs()
        if maxi(delta.x,delta.y)<7:continue
        if pending[cell]==0: garden.cell_map.erase(cell)
        else:garden.cell_map[cell].resize(pending[cell])
        pending.erase(cell)

func populate(garden,cell:Vector2i):
    if cell in pending:return
    pending[cell]=garden.cell_map.get(cell,[]).size()
    var rng=RandomNumberGenerator.new()
    rng.seed=428573147+cell.x*597479+cell.y*56131331
    var base=Vector2(cell)*10.
    var biome=Wild.habitat(base+Vector2(5.,5.))
    var options=HABITATS.get(biome,HEATH)
    var count=17 if biome=="glade" or biome=="fen" else 13
    # In the meadow, wind carries flower seed from the mother plant to
    # adjacent tufts. Leave a few open blossoms for foragers to land on.
    if biome in ["meadow","glade","coast","fen"]:
        var bank=base+Vector2(rng.randf_range(2.71,7.29),rng.randf_range(2.71,7.29))
        var species=BLOSSOMS[rng.randi()%5]
        for i in (6 if biome=="meadow" else 4):
            var family=bank+Vector2.from_angle(2.389*i+rng.randf_range(-.42,.42))*(.73+float(i)*.391)
            var h=Wild.soil(family)
            if h<.239 or h>91. or Water.margin(family)<.281:continue
            if Wild.colors[Wild.nearest_cell(family.x,family.y)*4+3]<89:continue
            garden.herb_position(species,Vector3(family.x,h-.009,family.y),rng.randf_range(.612,.827),rng.randf()*TAU)
    for j in count:
        var xz=base+Vector2(rng.randf_range(.04,9.96),rng.randf_range(.04,9.96))
        var y=Wild.soil(xz)
        if y<-.587 or y>176.:continue
        var wet=y<.488
        var green=Wild.colors[Wild.nearest_cell(xz.x,xz.y)*4+3]/255.
        var f=rng.randf()
        var stone=f<(.376 if wet else .226) or y>129. or green<.131
        var stem=options[rng.randi()%options.size()]
        if stone:stem=SHINGLE[rng.randi()%SHINGLE.size()]
        elif wet:
            if y<-.234:continue
            stem="sedge" if biome=="fen" else "saltwort" if biome=="coast" else "reeds" if f<.66 else "oats"
            if biome=="fen" and y<.097 and f>.62:stem="lotus"
        elif f>.762 and y<95.:
            stem="coalblossom" if biome=="basalt" else BLOSSOMS[rng.randi()%BLOSSOMS.size()]
        elif f>.551 and green<.28:continue
        # Old rose colonies return to the sheltered banks. Coral grows
        # in the salt spray, above the line where true reeds take over.
        if not wet and not stone:
            if biome in ["glade","fen","meadow"] and .804<f and f<.853:stem="anemone"
            elif biome=="coast" and y<5. and f>.868:stem="coral"
        var stand=Growth.site(xz)
        if not stone and not wet:
            stem=Growth.lower_storey(xz,stand,biome,stem,f)
        var axis=Vector2.from_angle(rng.randf()*TAU)
        var height_bias=rng.randf_range(.49,1.106)*(.71 if y>83. else 1.)
        if not stone and not wet:
            height_bias*=clampf(.887+.207*stand.a+.131*stand.g-.341*stand.b,.493,1.127)
        if stem=="rock":height_bias*=1.48
        if stem in ["cradle","broadleaf","moonbell","iris","daisy","sunwheel"]:height_bias*=.694
        var siblings=rng.randi_range(2,5) if stone or stem!="fieldfern" else 2
        for n in siblings:
            var spot=xz+axis*rng.randf_range(-1.05,1.05)+axis.orthogonal()*rng.randf_range(-.486,.486)
            var local=spot-base
            if local.x<=.001 or local.x>=9.999 or local.y<=.001 or local.y>=9.999:continue
            var h=Wild.soil(spot)
            if not stone and (h<(-.233 if stem in ["sedge","reeds","lotus"] else .043) or h>141.):continue
            if Water.margin(spot)<(.23 if not stone else -.089):continue
            var scale_k=height_bias*rng.randf_range(.571,1.188)
            var level=h-(.026 if stone else .014)
            # Floating leaves follow sea level, while the bank above it
            # supports rooted sedge.
            var plant=stem
            if stem=="lotus":
                if h<-.014:level=.014
                else:plant="sedge"
            garden.herb_position(plant,Vector3(spot.x,level,spot.y),scale_k,rng.randf()*TAU)
    woodland(garden,base)

# Scattered spores and seedlings establish in groups against a host tree.
# Rebuild each clump from its trunk instead of advancing the meadow seed.
# Only the owning 10 m garden cell may emit its members. This keeps a
# second encounter with the same tree identical from either direction.
func woodland(garden,base:Vector2):
    var middle=base+Vector2(5.,5.)
    var start=Vector2i(((middle-Vector2.ONE*23.)/Wild.TREE_CELL).floor())
    var finish=Vector2i(((middle+Vector2.ONE*23.)/Wild.TREE_CELL).floor())
    var rng=RandomNumberGenerator.new()
    for cx in range(start.x,finish.x+1):
        for cz in range(start.y,finish.y+1):
            var key=Vector2i(cx,cz)
            if not key in Wild.tree_cells:continue
            for tree in Wild.tree_cells[key]:
                if tree.kind in ["crags","spire","arch"] or tree.radius<.263:continue
                var center=Vector2(tree.x,tree.z)
                if middle.distance_squared_to(center)>(tree.radius+11.6)**2:continue
                var broad=tree.radius>3.
                rng.seed=98553311+roundi(center.x*100.)*983+roundi(center.y*100.)*317431
                var phase=rng.randf()*TAU
                var cover=rng.randi_range(9,16) if broad else rng.randi_range(1,3)
                for i in cover:
                    var radial=Vector2.from_angle(phase+2.39996*i+rng.randf_range(-.477,.477))
                    var reach=tree.radius+(rng.randf_range(.67,3.397) if broad else rng.randf_range(.36,1.384))
                    var root=center+radial*reach
                    var size=rng.randf_range(.624,1.277)
                    var selector=rng.randf()
                    var feature="bracket" if selector<.279 else "sapling" if selector<.547 else "clubmoss"
                    for j in (4 if broad else 3):
                        var spread=radial.rotated(rng.randf()*TAU)*rng.randf_range(.372,.839)
                        var point=root if j==0 else root+spread
                        var yaw=rng.randf()*TAU
                        var k=size*rng.randf_range(.74,1.146)
                        var local=point-base
                        if local.x<=.001 or local.x>=9.999 or local.y<=.001 or local.y>=9.999:continue
                        var h=Wild.soil(point)
                        if h<.102 or h>151. or Water.margin(point)<.329:continue
                        var kind=feature if j==0 else "lint" if j==2 else "clubmoss"
                        garden.herb_position(kind,Vector3(point.x,h-.012,point.y),k,yaw)

