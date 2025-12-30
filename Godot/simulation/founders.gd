extends RefCounted
# A new lineage starts with the same DNA and the same shop rules as the
# builder. Only the chosen parts will be purchased on leaving the nest.
const Plans=preload("res://simulation/templates.gd")
const Design=Plans.Design
const Parts=Plans.Store
const KIN={
    "stalker":["Ash stalker","Veyr","paw","A sturdy all-rounder. Keep all your DNA\nto spend on new parts as you grow.","breath",.94],
    "piper":["Lake piper","Cala","fruit","Crack sunfruit with a curved bill to\nrecover more health and earn extra DNA.","whistle",1.097],
    "veil":["Veil stalker","Ysil","bite","Hunt with split jaws. Every third bite\ncuts deep.","trill",.77],
    "littoral":["Tide viper","Oryn","waves","Glide through water on a finned tail.\nA broad bill filters food as you swim.","coo",.71],
    "dust":["Loam digger","Moru","leaf","Track food by scent and reach distant\nfruit with a long, curling trunk.","call",.887],
    "flint":["Flint runner","Rauk","claw","Run down prey on powerful hind legs.\nHooked claws give your bite extra reach.","growl",.93]
}

static func design(id:String)->Dictionary:
    if id not in KIN:return {}
    var g=Design.clean(Wild.book.base) if id=="stalker" else Plans.sculpt(id)
    g.decorations=[]
    g.foundation=id
    g.form.mouth={"piper":"beak","veil":"shears","littoral":"sieve","dust":"sip"}.get(id,"snout")
    g.form.back="smooth"
    g.form.feet="claws" if id=="flint" else "paws"
    g.form.tail="leaf"
    if not g.form.crown in Wild.book.defaultParts:g.form.crown="bare"
    match id:
        "piper":
            g.joints[0].sole="bird"
            g.joints[0].digits=3
            g.joints[0].nails="short"
        "veil":
            g.joints[0].sole="rake"
            g.joints[1].sole="grip"
            g.joints[1].digits=4
        "dust":
            g.joints[1].sole="rake"
            g.joints[1].digits=5
            g.joints[1].nails="hook"
        "flint":
            g.joints[0].sole="spring"
            g.joints[1].sole="paw"
            g.joints[1].nails="hook"
    return Design.clean(g)

# Paying for a preset is an acquisition. Only a purchase the player made
# in the builder counts towards the first adaptation objective. A changed
# color, name or preview choice alone should never finish the objective.
static func hatch(w,id:String,g:Dictionary,species:String)->bool:
    if id not in KIN:return false
    var inherited=Parts.loadout(design(id),Wild.book.slots)
    var owned=w.player.owned.duplicate()
    if not w.evolve(g,species):return false
    var intentional=false
    for k in w.player.owned:
        if k not in inherited and k not in owned:
            intentional=true
            break
    if not intentional:w.p.mutations=0
    w.refresh_goals()
    return true

static func cost(id:String)->int:
    var amount=0
    var g=design(id)
    if g.is_empty():return 0
    for trait_id in Parts.loadout(g,Wild.book.slots):
        if trait_id not in Wild.book.defaultParts:
            amount+=int(Wild.book.parts[trait_id].price)
    return amount

