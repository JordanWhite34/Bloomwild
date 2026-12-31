extends RefCounted
# A personal part is a short list of ordinary purchased placements. The
# first has a skin mount, the rest have local sockets on previous entries.
# Local numbering keeps it portable between animals and across lineages.
const D=preload("res://simulation/designs.gd")
const Parts=D.Parts
const Graft=D.Grafts
const MAX_SAVED=40
const PATH="crafted-parts.json"

static func pack(decor:Array,root:int)->Array:
    var branch=Graft.subtree(decor,root)
    var out=[]
    var indices={}
    for id in branch:
        var d=decor[id].duplicate(true)
        if id==root:
            # A saved root has no dependency on the exact triangle or the
            # carrier on its donor animal. Retain the coarser anchor for
            # click-to-fit and keep every angle, proportion and tint.
            d.erase("site")
        else:d.site.parent=indices[d.site.parent]
        indices[id]=out.size()
        out.append(d)
    return out

static func verified(raw)->Array:
    if not raw is Array or raw.is_empty() or raw.size()>D.MAX_DETAILS:return []
    var trial=Wild.book.base.duplicate(true)
    # Keep all six potential foot zones valid while reading on another plan.
    trial.form.feet="six"
    trial.joints=Parts.Joints.clean([{"mode":"walk"},{"mode":"walk"},{"mode":"walk"}])
    trial.decorations=raw
    var result=D.clean(trial).decorations
    if result.size()!=raw.size():return []
    if result[0].get("site"):return []
    for i in range(1,result.size()):
        var site=result[i].get("site",{})
        if not site or site.get("parent",-1)<0 or site.parent>=i:return []
    return result

static func load_shelf()->Array:
    var data=D.read_json(Wild.save_dir+PATH,12000000)
    var list=[]
    if not data is Array:return list
    for raw in data.slice(0,MAX_SAVED):
        if not raw is Dictionary:continue
        var parts=verified(raw.get("parts"))
        if not parts:continue
        var image=raw.get("preview","")
        if not image is String or not image.begins_with("RIFF_") or image.length()>62444:image=""
        list.append({"name":D.label(raw.get("name")),"parts":parts,"preview":image})
    return list

static func add_to(list:Array,title:String,parts:Array,image:String="")->bool:
    if list.size()>=MAX_SAVED or image.length()>62444:return false
    var validated=verified(parts)
    if not validated:return false
    var record={"name":D.label(title),"parts":validated,"preview":image}
    if not D.write_json(Wild.save_dir+PATH,list+[record]):return false
    list.append(record)
    return true

static func edit_entry(list:Array,index:int,title:String,remove=false)->bool:
    if index<0 or index>=list.size():return false
    var next=list.duplicate()
    if remove:next.remove_at(index)
    else:
        next[index]=list[index].duplicate()
        next[index].name=D.label(title)
    if not D.write_json(Wild.save_dir+PATH,next):return false
    list.assign(next)
    return true

static func offer(w,parts:Array)->Dictionary:
    var types=[]
    var cost=0
    var level=1
    var in_use=w.owned+w.pending
    var names=[]
    for part in parts:
        var key=Parts.shop_name(part.type)
        if key in types:continue
        types.append(key)
        var tag=Wild.book.parts[key]
        names.append(Parts.OPTIONS[part.type][0])
        if key in in_use:continue
        level=maxi(level,tag.level)
        cost+=w.cost_of(key)
    var slots=D.MAX_DETAILS-w.ornaments.size()
    return {"price":cost,"level":level,"titles":names,"room":slots>=parts.size(),"slots":slots,"fits":w.dna>=cost+w.price}

static func placement(model:Dictionary,parts:Array,location:Dictionary={}) -> Array:
    var start=model.decorations.size()
    if not parts or start+parts.size()>D.MAX_DETAILS:return []
    var result=parts.duplicate(true)
    var root=result[0]
    if location:
        for key in ["zone","u","angle","site"]:
            if location.has(key):root[key]=location[key]
        if root.get("site"):root.site=root.site.duplicate(true)
    elif not root.zone in Parts.anatomy_zones(model):
        var foot=root.zone.begins_with("foot")
        root.zone="body"
        for zone in Parts.anatomy_zones(model):
            if zone.begins_with("foot" if foot else "leg"):
                root.zone=zone
                break
    for k in range(1,result.size()):
        var item=result[k]
        if not item.get("site") or item.site.parent<0 or item.site.parent>=k:return []
        item.site.parent+=start
        # If a carrier is removed, re-seat its children near this mount.
        item.zone=root.zone
        item.u=root.u
        item.angle=root.angle
    return result

static func install(w,parts:Array,location:Dictionary={})->bool:
    var attachments=placement(w.draft,parts,location)
    if not attachments:return false
    w.start()
    w.picked=w.ornaments.size()
    w.ornaments.append_array(attachments)
    Parts.Joints.repair(w.draft)
    w.commit()
    return true

static func duplicate_tree(w)->bool:
    if w.selected.is_empty():return false
    var parts=pack(w.ornaments,w.picked)
    if not parts:return false
    var loc={}
    if w.selected.get("site"):
        loc.site=w.selected.site
        parts[0].tilt=clampf(parts[0].tilt+.471,-1.414,1.414)
        parts[0].offset=clampf(parts[0].offset+.046,-.123,.117)
    else:parts[0].u=clampf(parts[0].u+(.126 if parts[0].u<.38 else -.114),.001,.999)
    return install(w,parts,loc)

