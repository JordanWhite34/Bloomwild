extends RefCounted
# Studio-local. Keep only geometric data that the brush and animator never
# write. A recalled mesh always gets a new articulated rig and coat canvas.
const Sculpt=preload("res://actors/sculpt.gd")
const MAX_VERTICES=421000
const MAX_DESIGNS=5
var lru:Array[String]=[]
var saved:Dictionary={}
var count=0
var hits=0

func remember(complete:Dictionary):
    if complete.lod!=Sculpt.HIGH or complete.verts>MAX_VERTICES:return
    var id=Wild.recipe_key(complete.rig.g)
    if saved.has(id):
        lru.erase(id)
        lru.append(id)
        return
    while count+complete.verts>MAX_VERTICES or lru.size()>=MAX_DESIGNS:
        var key=lru.pop_front()
        count-=saved[key].verts
        saved.erase(key)
    var copy=complete.duplicate(false)
    # Triangle ranges are filled by the mesh writer, not by rig_only.
    # Keep the offsets so a part can still be mounted on a recalled claw,
    # spine, membrane or fingertip using the precise triangle that was hit.
    var sites=[]
    for pair in complete.rig.carriers:
        var row=[]
        for mount in pair:
            var fields={}
            if mount.has("first"):fields.first=mount.first
            if mount.has("chain"):
                fields.section=mount.chain.section.duplicate()
                fields.first_vertex=mount.chain.first_vertex
            row.append(fields)
        sites.append(row)
    copy["ranges"]=sites
    copy.erase("coat_canvas")
    copy.erase("rig")
    saved[id]=copy
    lru.append(id)
    count+=complete.verts

func recall(g:Dictionary)->Dictionary:
    var id=Wild.recipe_key(g)
    if not saved.has(id):return {}
    hits+=1
    lru.erase(id)
    lru.append(id)
    var copy=saved[id].duplicate(false)
    copy.rig=Sculpt.new().rig_only(g.duplicate(true),Sculpt.HIGH)
    for i in copy.ranges.size():
        var row=copy.ranges[i]
        for j in row.size():
            var mount=copy.rig.carriers[i][j]
            if row[j].has("first"):mount.first=row[j].first
            if row[j].has("section"):
                mount.chain.section=row[j].section.duplicate()
                mount.chain.first_vertex=row[j].first_vertex
    copy.erase("ranges")
    return copy

