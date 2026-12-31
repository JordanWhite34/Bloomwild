extends RefCounted
const Parts=preload("res://simulation/parts.gd")
const Design=preload("res://simulation/designs.gd")
const Lineage=preload("res://simulation/lineage.gd")

var original:Dictionary
var state:Dictionary
var active=0
var draft:Dictionary:
    get:return state.family[str(active)] if active else state.model
var founder:Dictionary:
    get:return state.model
var family:Dictionary:
    get:return state.get("family",{})
var moniker:String:
    get:return state.name
    set(value):state.name=value
var picked:int=-1
const Spine=Design.Spine
var node=2
var pair=0
var joint=0
var joint_set:Dictionary:
    get:return Parts.Joints.limb(draft,pair)
var pair_count:int:
    get:return 3 if draft.form.feet=="six" else 2
var ornaments:Array:
    get:return draft.decorations
var selected:Dictionary:
    get:return ornaments[picked] if picked>=0 and picked<ornaments.size() else {}
var rank=1
var dna=0
var owned:Array=[]
var before:Dictionary={}
var prior:Array=[]
var future:Array=[]
var versions:Array=[]
var is_dirty:bool:
    get:return not original.recursive_equal(state,32)
var pending:Array:
    get:
        var result=[]
        for id in Parts.loadout(draft,Wild.book.slots):
            if not id in owned:result.append(id)
        return result
var locked:Array:
    get:
        var missing=[]
        for id in pending:
            if int(Wild.book.parts[id].level)>rank:missing.append(id)
        return missing
var price:int:
    get:
        var total=0
        for id in pending:total+=cost_of(id)
        return total
var taught:Array=[]

func cost_of(id:String)->int:
    return Parts.price(id,taught)

var restriction:String:
    get:
        if locked.size():
            var item=Wild.book.parts[locked[0]]
            return item.title+" requires level "+str(int(item.level))
        if price>dna:return "Need %d more DNA"%(price-dna)
        return ""

func _init(p:Dictionary,level:int):
    owned=p.owned.duplicate()
    rank=level
    dna=p.dna
    taught=p.get("taught",[]).duplicate()
    original={"name":p.name,"model":Design.clean(p.model)}
    if p.has("family"):original.family=p.family.duplicate(true)
    if p.has("habits"):original.habits=p.habits.duplicate()
    state=original.duplicate(true)
    node=draft.spine.size()>>1
    versions=Design.read_designs()

func start():
    if before.is_empty():before={"state":state.duplicate(true),"picked":picked,"node":node,"active":active}

func commit():
    if before.is_empty():return
    if not before.state.recursive_equal(state,32):
        prior.append(before)
        if prior.size()>80:prior.pop_front()
        future.clear()
    before={}

func undo(reverse:bool=false):
    commit()
    var origin=future if reverse else prior
    if origin.is_empty():return
    var other=prior if reverse else future
    other.append({"state":state,"picked":picked,"node":node,"active":active})
    var entry=origin.pop_back()
    state=entry.state
    active=entry.get("active",0)
    node=clampi(entry.node,0,draft.spine.size()-1)
    pair=mini(pair,pair_count-1)
    picked=-1 if ornaments.is_empty() else clampi(entry.picked,0,ornaments.size()-1)

func load_model(snapshot:Dictionary):
    start()
    if active:state.family[str(active)]=Design.clean(snapshot.model)
    else:
        state.name=Design.label(snapshot.name)
        state.model=Design.clean(snapshot.model)
    picked=ornaments.size()-1
    node=draft.spine.size()>>1
    pair=mini(pair,pair_count-1)
    commit()

# A photographic survey of the herd never touches these edits. Accepting
# a split, a relink, a new ratio or a restoration is one undoable step.
func edit_family(data:Dictionary,form:int):
    if not state.has("family"):return
    start()
    state.family=data.duplicate(true)
    active=clampi(form,0,2)
    if active and not state.family.has(str(active)):
        state.family[str(active)]=Design.clean(Lineage.member(state.model,{},active))
    picked=-1
    node=draft.spine.size()>>1
    pair=mini(pair,pair_count-1)
    commit()

func restore_population(source:Dictionary):
    if not state.has("family"):
        load_model(source)
        return
    start()
    active=0
    state.family=source.get("family",{}).duplicate(true)
    state.model=Design.clean(source.model)
    state.name=Design.label(source.name)
    picked=-1
    node=draft.spine.size()>>1
    pair=mini(pair,pair_count-1)
    commit()

func current_record()->Dictionary:
    return {"name":moniker+(" "+Lineage.NAMES[active] if active else ""),"model":draft}

const EPIC_TRAITS={"ridgeBill":["mouth","nut"],"bracers":["back","plates"],"colossus":["feet","six"]}

func style_epic(key:String,enabled:bool):
    if not key in EPIC_TRAITS:return
    var part=EPIC_TRAITS[key]
    var six=draft.form.feet=="six"
    start()
    if enabled:
        draft.form[part[0]]=part[1]
        draft[key]=true
    else:draft.erase(key)
    fit_feet(six)
    commit()

func equip(slot:String,value:String):
    if not value in Wild.book.partNames[slot]:return
    start()
    var six=draft.form.feet=="six"
    draft.form[slot]=value
    if slot=="tail":
        if draft.caudal=="none":draft.caudal="taper"
        if draft.fanSize<=.026:draft.fanSize=.864
    for item in EPIC_TRAITS:
        var part=EPIC_TRAITS[item]
        if part[0]==slot and part[1]!=value:draft.erase(item)
    fit_feet(six)
    commit()

func tail_profile(kind:String):
    if not Design.Caudal.TYPES.has(kind):return
    start()
    draft.caudal=kind
    if kind=="none":draft.form.tail="leaf"
    commit()

func fit_feet(six:bool):
    if six!=(draft.form.feet=="six"):
        preload("res://simulation/inheritance.gd").select_legs(draft,six)
        if pair>0:pair=pair_count-1

func revert_locked():
    start()
    var six=draft.form.feet=="six"
    for k in Wild.book.slots:
        if draft.form[k] not in owned:draft.form[k]=original.model.form[k]
    fit_feet(six)
    for i in range(ornaments.size()-1,-1,-1):
        if not Parts.shop_name(ornaments[i].type) in owned:Design.Grafts.remove(ornaments,i)
    picked=mini(picked,ornaments.size()-1)
    commit()

func choose_plan(i:int):
    start()
    Wild.set_plan(draft,i)
    node=draft.spine.size()>>1
    commit()

func add(type:String,mirrored:bool,at:Dictionary={})->bool:
    if ornaments.size()>=Design.MAX_DETAILS:return false
    start()
    picked=ornaments.size()
    var item=Design.ornament(type,mirrored,picked)
    item.merge(at,true)
    # Click-to-fit claws and webbing should land on an existing foot.
    if at.is_empty() and item.zone.begins_with("foot"):
        for zone in Parts.anatomy_zones(draft):
            if zone.begins_with("foot"):
                item.zone=zone
                break
    ornaments.append(item)
    Parts.Joints.repair(draft)
    commit()
    return true

func reset_part():
    if selected.is_empty():return
    start()
    var item=Design.ornament(selected.type,selected.mirrored,picked)
    # A local socket needs its original body region as well as the site.
    # Preserve the chosen mount while resetting shape, color and motion.
    for key in ["zone","u","angle","site"]:
        if selected.has(key):item[key]=selected[key]
    ornaments[picked]=item
    Parts.Joints.repair(draft)
    commit()

func copy()->bool:
    if ornaments.size()>=Design.MAX_DETAILS or selected.is_empty():return false
    start()
    var item=selected.duplicate(true)
    if item.get("site"):
        item.tilt=clampf(item.tilt+.471,-1.414,1.414)
        item.offset=clampf(item.offset+.046,-.123,.117)
    else:item.u=clampf(item.u+(.126 if item.u<.38 else -.114),.001,.999)
    ornaments.append(item)
    picked=ornaments.size()-1
    commit()
    return true

func remove():
    if selected.is_empty():return
    start()
    Design.Grafts.remove(ornaments,picked)
    picked=mini(picked,ornaments.size()-1)
    commit()

func limb_mode(mode:String):
    start()
    joint_set.mode=mode
    Parts.Joints.repair(draft)
    commit()

func foot_style(field:String,value:String,fitted=false):
    if fitted and selected.get("type") not in Parts.MOVING_LIMBS:return
    var j=Parts.Joints
    var settings=selected.limb if fitted else joint_set
    if field=="sole" and value in j.SOLES:
        start()
        settings.sole=value
        var style=value if fitted else j.sole(draft,pair)
        if settings.digits not in j.DIGITS.get(style,[]):settings.digits=0
    elif field=="digits" and value.to_int() in j.DIGITS.get(settings.sole if fitted else j.sole(draft,pair),[]):
        start()
        settings.digits=value.to_int()
    elif field=="nails" and value in j.NAILS:
        start()
        settings.nails=value
    else:return
    commit()

func reset_fitted_joint(joint_id:int):
    if selected.get("type") not in Parts.MOVING_LIMBS or joint_id<1 or joint_id>3:return
    start()
    for field in Parts.Joints.KEYS[joint_id]:
        selected.limb[field]=Parts.Joints.DEFAULT[field]
    commit()

func reset_pair():
    start()
    draft.joints[Parts.Joints.index(pair,pair_count>2)]=Parts.Joints.DEFAULT.duplicate()
    commit()

func limit(k:String)->Array:
    if k.begins_with("j_") or k.begins_with("f_"):return Parts.Joints.RANGES[k.substr(2)]
    if k.begins_with("d_"):
        var id=k.substr(2)
        if id in Wild.Wings.Patagium.CONTROLS:return Wild.Wings.Patagium.CONTROLS[id]
        return Design.Shape.LIMITS[id] if id in Design.Shape.LIMITS else Design.CONTROLS[id]
    if k=="station":return Spine.span(draft.spine,node)
    if k in Spine.LIMITS:return Spine.LIMITS[k]
    return Wild.book.limits[k]

func target(k:String)->Dictionary:
    if k.begins_with("j_"):return joint_set
    if k.begins_with("f_"):return selected.limb
    if k.begins_with("d_"):return selected
    if k in Spine.LIMITS or k=="station":return draft.spine[node]
    if draft.form.has(k):return draft.form
    return draft

func value(k:String)->float:
    return target(k)[k.trim_prefix("d_").trim_prefix("j_").trim_prefix("f_")]

func adjust(k:String,v:float):
    var l=limit(k)
    target(k)[k.trim_prefix("d_").trim_prefix("j_").trim_prefix("f_")]=clampf(v,l[1],l[2])

func reset_control(k:String):
    start()
    var id=k.trim_prefix("d_").trim_prefix("j_").trim_prefix("f_")
    if k.begins_with("j_") or k.begins_with("f_"):adjust(k,Parts.Joints.DEFAULT[id])
    elif k.begins_with("d_"):
        adjust(k,Design.ornament(selected.type,selected.mirrored,picked)[id])
    elif k in ["width","ribHeight"]:adjust(k,1)
    elif k=="station":adjust(k,midpoint())
    elif k=="lift":adjust(k,0)
    elif draft.form.has(k):adjust(k,Wild.book.base.form[k])
    else:adjust(k,Wild.book.base[k])
    commit()

func randomize_design():
    start()
    Design.mutate(draft,randi())
    node=draft.spine.size()>>1
    picked=0 if ornaments else -1
    commit()

func save_design(preview:String="",snapshot:Dictionary={})->bool:
    if versions.size()>=Design.MAX_DESIGNS:return false
    var record=(snapshot if snapshot else current_record()).duplicate(true)
    record.name=Design.label(record.name)
    record.preview=preview
    versions.push_front(record)
    if not Design.write_designs(versions):
        versions.pop_front()
        return false
    return true

func delete_design(i:int):
    if i<0 or i>=versions.size():return false
    var b=versions.pop_at(i)
    if Design.write_designs(versions):return true
    versions.insert(i,b)
    return false


func middle()->bool:
    return node>0 and node<draft.spine.size()-1

func midpoint()->float:
    if middle():return (draft.spine[node-1].station+draft.spine[node+1].station)*.5
    return draft.spine[node].station

func insert_rib()->bool:
    var rows=draft.spine
    var i=Spine.candidate(rows,node)
    if i<0:return false
    start()
    var u=(rows[i].station+rows[i+1].station)*.5
    var profile=Spine.new(rows)
    node=i+1
    rows.insert(node,Spine.make(u,profile.at(u)))
    commit()
    return true

func remove_rib()->bool:
    if not middle() or draft.spine.size()<=Spine.MIN_COUNT:return false
    start()
    draft.spine.remove_at(node)
    node=mini(node,draft.spine.size()-2)
    commit()
    return true

func reset_rib():
    start()
    draft.spine[node]=Spine.make(midpoint())
    commit()
