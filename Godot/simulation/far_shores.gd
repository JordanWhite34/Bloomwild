extends RefCounted

# The ranges here are in the same 8 metre cells as the original migration
# chart. Fixed resident positions are recorded in the survey's world metres.
# Maintain each table in order so records, discovered nests and herd members
# keep the same identities across saves.

const DENS=[
    ["reed",10.75,137.125,"Sundew Pool","bower"],
    ["skerry",-108.125,42.625,"The Spit","reef"],
    ["kite",52.0,-88.25,"Old Sky","eyrie"],
    ["tallow",-134.0,-91.25,"Heartwood","bower"],
    ["cairn",75.625,44.875,"Hoofstone","ring"],
    ["tor",37.75,-134.75,"Cloudshadow","ring"],
    ["scoria",110.875,25.375,"Shard Field","ring"],
    ["sable",125.5,-10.25,"Split Fang","lair"],
    ["reed",67.375,82.75,"Marlwater","bower"],
    ["skerry",-60.125,79.0,"Drift Rock","reef"],
    ["kite",-38.375,-116.375,"Frost Rim","eyrie"],
    ["tallow",-98.75,-12.875,"The Green Hall","bower"],
    ["cairn",22.375,-60.125,"Fallow Crag","ring"],
    ["tor",-71.75,-150.125,"Grey Crown","ring"],
    ["scoria",124.375,-87.875,"Ember Bluff","ring"],
    ["sable",100.0,-96.125,"The Crucible","lair"]
]
const CIRCUITS=[
    ["tor",7,[[65.5,-95.25],[64.25,-96.75],[64.625,-97.625],[65.875,-97.625],[67.25,-96.375],[68.125,-96.5],[67.375,-95.75],[67.375,-95.125]]],
    ["tallow",4,[[-61.25,-44.75],[-60.875,-44.375],[-59.625,-44.375],[-59.25,-44.75],[-58.0,-44.5],[-59.25,-43.25],[-59.25,-42.75],[-60.125,-43.0],[-61.625,-42.25],[-62.25,-43.0],[-62.25,-43.75]]],
    ["scoria",8,[[156.375,26.125],[156.875,26.125],[157.75,24.75],[159.25,25.875],[157.75,28.125],[155.875,27.75],[154.875,26.625],[156.125,26.625]]],
    ["reed",6,[[-88.875,100.0],[-88.125,99.125],[-87.25,99.0],[-85.5,97.125],[-85.5,97.875],[-84.875,98.25],[-83.0,98.0],[-81.625,98.375],[-82.375,98.875],[-82.375,99.625],[-80.75,102.125],[-81.875,103.5],[-82.5,103.625],[-84.875,105.875],[-84.875,106.625],[-84.0,107.5],[-85.0,107.125],[-85.875,107.625],[-88.0,107.875],[-88.125,106.25],[-89.5,105.125],[-90.0,105.125],[-89.625,104.75],[-89.375,100.75]]],
    ["cairn",5,[[27.875,-68.25],[28.875,-67.875],[29.375,-68.375],[29.375,-69.5],[28.75,-70.25],[29.75,-70.25],[30.5,-71.0],[31.75,-69.625],[31.75,-67.25],[30.125,-65.375],[28.25,-66.125]]],
    ["tor",7,[[25.75,-105.375],[26.875,-105.5],[27.75,-104.0],[27.5,-102.875],[26.625,-101.875],[25.5,-102.375]]],
    ["skerry",6,[[-67.0,58.25],[-68.625,57.25],[-68.375,56.125],[-67.0,55.125],[-64.875,55.25],[-64.0,56.125],[-64.375,58.375]]],
    # Small parties leave the salt bank, cross the lee ridge and graze
    # below the plateau. Each circuit follows open ground in the survey.
    ["nautil",4,[[-42.25,11.875],[-41.875,12],[-41.25,11.75],[-40.75,11.375],[-40.375,10.75],[-40.25,10.25],[-40.5,10],[-41.125,10],[-41.625,10.25],[-42.125,10.875],[-42.375,11.375]]],
    ["brist",3,[[47.875,-38.125],[47.875,-38.625],[47.625,-39.125],[47.125,-39.625],[46.5,-39.875],[46,-39.875],[45.75,-39.5],[45.75,-39],[46.25,-38.5],[46.875,-38.125],[47.5,-38]]],
    ["tor",4,[[7.125,-82.25],[7,-82.625],[6.375,-83],[5.75,-83.125],[5,-83],[4.625,-82.625],[4.625,-82.25],[5,-81.875],[5.625,-81.625],[6.375,-81.625],[6.875,-81.875]]]
]
const GROUPS=[
    ["tor",-148,-1534,4],
    ["vesper",-1402,-448,1],
    ["kite",668,-1303,3],
    ["skerry",1322,-478,3],
    ["tallow",-1303,-115,3],
    ["reed",866,743,3],
    ["pipkin",-1048,-379,2],
    ["skerry",-1084,542,2],
    ["reed",-109,881,2],
    ["brist",80,-1345,2],
    ["reed",566,932,4],
    ["skerry",1373,-46,3],
    ["cinder",869,-1057,2],
    ["zephyr",-268,-1189,4],
    ["reed",-127,1097,4],
    ["skerry",-787,140,3],
    ["kite",644,-1063,3],
    ["skerry",1067,-379,4],
    ["cairn",398,395,3],
    ["zephyr",-742,-1051,3],
    ["tor",-601,-826,4],
    ["reed",-265,704,4],
    ["skerry",755,512,2],
    ["skerry",-1189,272,3],
    ["tallow",-1069,-151,3],
    ["vesper",-1222,-571,2],
    ["kite",449,-1258,2],
    ["skerry",1007,350,4],
    ["skerry",773,8,2],
    ["skerry",-721,455,3],
    ["vesper",-835,-430,1],
    ["tallow",680,776,3],
    ["reed",227,1007,2],
    ["tallow",56,215,3],
    ["skerry",-925,500,4],
    ["reed",-892,779,2],
    ["tor",-196,-1351,2],
    ["vesper",-991,-544,1],
    ["skerry",1154,-181,4],
    ["kite",-523,-985,3],
    ["zephyr",-763,-844,2],
    ["tor",83,-1159,3],
    ["skerry",713,224,2],
    ["skerry",-1207,113,4],
    ["skerry",-604,314,4],
    ["sable",830,350,1],
    ["reed",407,977,3],
    ["reed",-337,575,3],
    ["brist",386,-877,3],
    ["skerry",-904,41,2],
    ["reed",215,1145,4],
    ["kite",749,-928,4],
    ["reed",-22,1010,4],
    ["pipkin",-1249,-397,2],
    ["cinder",380,-79,1],
    ["tallow",-1168,-46,4],
    ["cairn",44,-469,4],
    ["scoria",1193,-574,2],
    ["skerry",-532,14,2],
    ["reed",-220,821,3],
    ["scoria",1115,2,4],
    ["skerry",-928,632,2],
    ["kite",-67,-1180,3],
    ["brist",449,830,2],
    ["tallow",-82,-412,2],
    ["cairn",581,224,4],
    ["sable",977,-505,1],
    ["skerry",-733,269,3],
    ["kite",-46,-1375,3],
    ["tallow",-928,-817,3],
    ["grazer",689,632,2],
    ["cairn",545,-532,4],
    ["tor",572,-1195,3],
    ["tallow",-550,-118,2],
    ["reed",-421,1037,4],
    ["cairn",608,-202,2],
    ["skerry",-691,65,2],
    ["kite",-364,-1270,4],
    ["cairn",-142,185,3],
    ["tallow",-109,-304,4],
    ["skerry",1238,-67,4],
    ["skerry",947,26,3],
    ["scoria",842,-652,3],
    ["kite",-187,-889,3],
    ["cairn",293,305,2],
    ["pipkin",-670,-460,3],
    ["tallow",-388,-183,3],
    ["scoria",358,-197,3]
]

# A local band forages together within sight of a pool, a stand of trees,
# or near the shelter of a windward ridge. Home, size and appearance never
# depend on the order in which these bands come into view.
static func inhabit(wild):
    var rng=RandomNumberGenerator.new()
    for i in GROUPS.size():
        var row=GROUPS[i]
        var label=row[0]
        var profile=wild.book.bestiary[label]
        var origin=Vector2(row[1],row[2])
        rng.seed=2203037+i*113
        var offset=rng.randf_range(-PI,PI)
        var flock=[]
        var count=row[3]
        for k in count:
            var size=profile.size*rng.randf_range(.842,1.133)
            var ground=pick(wild,origin,flock,size,offset+k*2.39996,0 if k==0 else 1)
            var a={"kind":label,"id":"reach_%d_%d"%[i,k],"size":size,"x":ground.x,"z":ground.y,
                "seed":rng.randf(),"yaw":offset+1.571+rng.randf_range(-1.15,1.15),"timer":rng.randf_range(.313,6.1)}
            if profile.temper!="hunter" and rng.randf()<.51:a.graze=rng.randf_range(.506,.961)
            flock.append(a)
            wild.island.actors.append(a)

static func pick(wild,p:Vector2,flock:Array,s:float,angle:float,index:int)->Vector2:
    var best=-INF
    var goal=p
    for i in 23:
        var along=0. if index==0 and i==0 else 2.79+.206*i
        var at=p+Vector2.from_angle(angle+float(i)*2.39996)*along
        var h=wild.soil(at)
        var floor_h=wild.floor_at(at)
        var rt=wild.resolve(at,.532*s+.19,floor_h+.09)
        if rt.distance_to(at)>.03 or h<.17:continue
        var grade=maxf(absf(wild.soil(at+Vector2.RIGHT)-h),absf(wild.soil(at+Vector2.DOWN)-h))
        var gap=5.
        for other in flock:gap=minf(gap,at.distance_to(Vector2(other.x,other.z))/(.5*(s+other.size)))
        var value=minf(gap,3.88)-.17*along-grade*2.63
        if gap>=3.736 and grade<.193:return at
        if value>best:
            best=value
            goal=at
    return goal
