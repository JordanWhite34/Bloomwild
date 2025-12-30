extends RefCounted

# Terrain colours are printed in the overview. Engrave local landmarks
# separately so crowns, shadows and canopies remain crisp at any scale.
const Streams=preload("res://simulation/streams.gd")
const STAMPS=preload("res://assets/plates/landmarks.svg")
const INDEX={
    "rosewood":0,"honey":0,"amber":1,"pearl":2,"mooncap":3,
    "fan":4,"bottle":4,"ribbon":4,"arch":5,"crags":6,"spire":7,
    "redvault":8,"mossdrake":9,"mistwood":10,"starTree":11}
const TITLES=["Redvault","Mossdrake","Mistwood","Star tree"]
const ANCHOR=Vector2(59.,96.)/128.

static func paint(book):
    var px:float=book.meters/book.unit
    if px>=.73:return
    var viewport:Rect2=book.map_box
    var start:Vector2=book.world_coord(viewport.position)
    var end:Vector2=book.world_coord(viewport.end)
    var origin:Vector2=viewport.position-start/book.meters
    var local=1.-smoothstep(.172,.307,px)
    var near=1.-smoothstep(.101,.191,px)
    if local>.016:
        var corner=Vector2i((start/Wild.TREE_CELL).floor())
        var last=Vector2i((end/Wild.TREE_CELL).floor())
        var area=Rect2(start,end-start)
        for z in range(corner.y,last.y+1):
            for x in range(corner.x,last.x+1):
                var key=Vector2i(x,z)
                if not Wild.tree_cells.has(key):continue
                for prop:Dictionary in Wild.tree_cells[key]:
                    if prop.get("giant",false) or prop.kind=="starTree":continue
                    var id=INDEX.get(prop.kind,0)
                    var point=Vector2(prop.x,prop.z)
                    if not area.has_point(point) or (id==6 and (prop.scale<.89 or near<.016)):continue
                    var at=origin+point/book.meters
                    var size=clampf((1.11 if id==6 else 2.46)*clampf(prop.scale,.65,1.42)/book.meters,6.,31. if id==6 else 49.)
                    var rect=Rect2(at-size*ANCHOR,Vector2.ONE*size)
                    if not viewport.encloses(rect):continue
                    var src=Rect2((id%4)*128.,floorf(id*.25)*128.,128.,128.)
                    book.draw_texture_rect_region(STAMPS,rect,src,Color(1.,1.,1.,.613*near if id==6 else .874*local))
    var wash=Color(1.,1.,1.,.95*(1.-smoothstep(.44,.73,px)))
    for prop in Wild.tree_giants:
        var point=Vector2(prop.x,prop.z)
        var at=origin+point/book.meters
        if not viewport.has_point(at):continue
        var size=clampf(5.95*clampf(prop.scale,.65,1.42)/book.meters,9.,83.)
        var rect=Rect2(at-size*ANCHOR,Vector2.ONE*size)
        if not viewport.encloses(rect):continue
        var id=INDEX.get(prop.kind,0)
        var src=Rect2((id%4)*128.,floorf(id*.25)*128.,128.,128.)
        book.draw_texture_rect_region(STAMPS,rect,src,wash)
        if id>=8 and wash.a>.36:
            var title=prop.get("name",TITLES[id-8])
            var region=rect.grow(maxf(-size*.116,(14.-size)*.5))
            var key="poi:grove:%d,%d"%[roundi(point.x*100.),roundi(point.y*100.)]
            var text=title+"   ·   "+book.metric(book.w.player.pos.distance_to(point))
            if prop.get("height",.0)>0.:text+="   ·   %.1f m tall"%prop.height
            book.hit(key,region,text,{"title":title,"tree":prop})


# Aim toward the player first. Search each side of the trunk when that
# part of the canopy hangs over a bank, water or another tree's roots.
static func landmark(player:Vector2,entry:Dictionary)->Dictionary:
    var tree=entry.tree
    var foot=Wild.at(tree)
    var facing=foot.direction_to(player)
    if facing.is_zero_approx():facing=Vector2.RIGHT
    var radius=tree.get("radius",1.)+1.25
    var tint=Color("afd4a9")
    for ring in [radius,radius+1.21]:
        for j in 16:
            var angle=ceili(j*.5)*PI/8.*(1. if j%2 else -1.)
            var here=foot+facing.rotated(angle)*ring
            var level=Wild.soil(here)
            if level<=.021 or Streams.wet(here):continue
            if Wild.resolve(here,.69,level).distance_squared_to(here)>.0001:continue
            return {"title":entry.title,"pos":here,"type":"Great tree","icon":"tree","color":tint}
    return {}
