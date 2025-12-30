extends RefCounted

# All eight populations can be reconstructed without a single bespoke mesh.
# The sources, regions, body sliders, fitted parts and brush marks below are
# exactly those available to a player. We keep the source recipe alongside
# the profile so the field guide can demonstrate how an animal was made.
const Founder=preload("res://simulation/founders.gd")
const Inherit=preload("res://simulation/inheritance.gd")
const Breed=preload("res://simulation/breeding.gd")
const Design=Founder.Design
const PROFILES={
    "tallow":{
        "name":"Tallow bull","habitat":"glade","temper":"wary","color":"#b79561",
        "size":1.489,"health":167,"power":18,"speed":2.359,"notes":5,
        "description":"The shaggy bulls strip lichen from old trunks with a flexible upper lip. Two pale ridges mark the shoulders. A feeding adult keeps a calf on its sheltered side.",
        "gift":"Each berry restores 5 extra food.",
        "stock":"dust","inherit":[["sentinel",{"frame":.417,"limbs":.528}],["pipkin",{"skin":.589,"senses":.361}],["grazer",{"crown":.68}]]},
    "reed":{
        "name":"Heronbill","habitat":"fen","temper":"gentle","color":"#89aba3",
        "size":1.021,"health":82,"power":8,"speed":3.228,"notes":4,
        "description":"A long bill and high-set nostrils let it search below the scum for fry. Look for a pair standing motionless on the edge of a pool before the bill strikes.",
        "gift":"Swimming costs 40% less sprint stamina.",
        "stock":"piper","inherit":[["jet",{"head":.767,"mouth":1.,"feet":.657,"skin":.848}],["glint",{"frame":.359,"senses":.417}],["zephyr",{"tail":.736}]]},
    "skerry":{
        "name":"Reef snake","habitat":"coast","temper":"wary","color":"#70acb2",
        "size":1.138,"health":114,"power":15,"speed":3.202,"notes":4,
        "description":"It lies across a warm rock until the tide breaks over it. A broad rudder tail pushes it through the shallows. The mottled gill curtains fold flat against its throat.",
        "gift":"Gain 8 stamina whenever you take off from water.",
        "stock":"littoral","inherit":[["nautil",{"head":.81,"senses":.834,"coat":.667}],["leviathan",{"back":.498}],["grazer",{"frame":.137}]]},
    "scoria":{
        "name":"Glassback","habitat":"basalt","temper":"gentle","color":"#d88c51",
        "size":.701,"health":71,"power":10,"speed":2.91,"notes":4,
        "description":"Six feet spread its weight across flakes of loose basalt. Low, polished shields flash in the sun when a colony comes out to forage between the vents.",
        "gift":"Fossils yield two extra DNA.",
        "stock":"horn","inherit":[["brist",{"back":.639,"frame":.284,"skin":.449}],["veil",{"head":.569,"senses":.58}]]},
    "kite":{
        "name":"Snow kite","habitat":"summit","temper":"wary","color":"#c8d0c8",
        "size":1.213,"health":126,"power":18,"speed":3.718,"notes":5,
        "description":"The dark stripe under each eye cuts reflected light. Adults take turns riding the air above a cliff while one stays behind to guard the brood.",
        "gift":"Sink 18% slower while gliding.",
        "stock":"jet","inherit":[["redwind",{"frame":.604,"back":.886,"tail":.861}],["mippit",{"head":.744,"mouth":.901,"senses":.85}],["zephyr",{"limbs":.833,"feet":1.}]]},
    "tor":{
        "name":"Snowmane","habitat":"summit","temper":"gentle","color":"#aea791",
        "size":1.242,"health":151,"power":13,"speed":2.847,"notes":4,
        "description":"A heavy overcoat and split hooves carry it across the windward slopes. At a distance the pale band running from neck to rump looks like a seam of quartz.",
        "gift":"Sprinting on land uses 12% less stamina.",
        "stock":"grazer","inherit":[["flint",{"tail":.705,"skin":.784,"senses":.686}],["dust",{"frame":.402,"limbs":.357}],["brist",{"mouth":.627,"head":.648}]]},
    "sable":{
        "name":"Blackthorn","habitat":"basalt","temper":"hunter","color":"#ae6853",
        "size":1.062,"health":146,"power":20,"speed":4.253,"notes":5,
        "description":"It hunts along the edges of the lava fields. Look for narrow spines above the grass and a pale flash as it raises its lower jaw.",
        "gift":"An additional 6 damage on the third bite in a chain.",
        "stock":"stalker","inherit":[["flint",{"frame":.699,"limbs":.712,"feet":.768}],["cinder",{"head":.972,"senses":.887,"mouth":.946}],["drifter",{"tail":.612,"coat":.586}]]},
    "cairn":{
        "name":"Cairnback","habitat":"ridge","temper":"wary","color":"#b8a078",
        "size":1.386,"health":187,"power":16,"speed":2.417,"notes":5,
        "description":"Thick, overlapping scales turn rain away from the spine. Soft fans at the tips of the paired feelers help the herd track the scent of new grass.",
        "gift":"Rest with a Cairnback to halve the next hit.",
        "stock":"stalker","inherit":[["brist",{"frame":.348,"limbs":.397,"skin":.576}],["grazer",{"senses":.411,"coat":.45,"feet":.694}],["sentinel",{"back":.754}]]}
}

static func source(id:String)->Dictionary:
    if id in Founder.KIN:return Founder.design(id)
    return Founder.Plans.sculpt(id)

static func inherited(id:String)->Dictionary:
    var record=PROFILES[id]
    var g=source(record.stock)
    g.decorations=[]
    for cross in record.inherit:
        g=Inherit.weave(g,source(cross[0]),cross[1])
    return g

static func fit(g:Dictionary,kind:String,zone:String,along:float,bearing:float,scale:float,tilt:float,tone="coat",width=1.,stretch=1.,inset=-.024):
    var d=Design.ornament(kind,true,g.decorations.size())
    d.merge({"zone":zone,"u":along,"angle":bearing,"size":scale,"tilt":tilt,
        "offset":inset,"tone":tone,"width":width,"stretch":stretch},true)
    g.decorations.append(d)

static func mark(g:Dictionary,coord:Array,ink:String,size:float,strength:float,brush="soft"):
    g.marks.append({"surface":0,"points":coord,"brush":brush,"ink":ink,
        "size":size,"strength":strength,"mirrored":true})

static func sliders(g:Dictionary,skin:Array,values:Dictionary):
    Wild.style(g,skin)
    for key in values:
        var table=g.form if key in g.form else g
        table[key]=values[key]

static func adapt(id:String)->Dictionary:
    var g=inherited(id)
    g.foundation=id
    g.marks=[]
    match id:
        "tallow":
            sliders(g,["#473932","#a58d68","#755437"],{
                "motif":"saddle","height":1.23,"length":1.326,"bulk":1.19,"mouth":"sip","tail":"leaf",
                "furLength":1.272,"maneDensity":1.307,"coatType":"fur","dorsum":"bare","gait":"lumber",
                "crownSize":.793,"iris":"#a37832","pupil":"horizontal","nose":"ridge","earType":"round",
                "snout":1.147,"mouthDepth":1.153,"mass":1.313,"limb":1.244,"forearm":1.199,"caudal":"none"})
            for j in [0,1]:
                g.joints[j].merge({"sole":"hoof","digits":3,"paw":1.132,"mode":"walk","nails":"short"},true)
            fit(g,"bristles","neck",.153,.29,.814,-.415,"accent",1.375,.786)
            fit(g,"tufts","neck",.443,1.52,.688,-.719,"belly",1.314,1.361)
            mark(g,[.24,.641,.32,.726,.37,.751],"#bd9763",.066,.39)
        "reed":
            sliders(g,["#4d5757","#c3bfa5","#8b5831"],{
                "motif":"freckles","neck":1.683,"liftHead":.067,"back":"smooth","crown":"bare",
                "bulk":.764,"height":1.535,"length":1.131,"head":.819,"throat":.627,
                "coatType":"plumage","dorsum":"plumes","quills":.342,"iris":"#dd9f3b","nose":"high",
                "pupil":"round","tailSize":.72,"gait":"wade","earType":"none","vision":"paired",
                "limb":.877,"pawSize":.97,"toeSpread":1.167,"clawSize":.764,"caudal":"taper"})
            g.joints[0].merge({"sole":"bird","digits":4,"reach":.104,"bow":.108,"nails":"short"},true)
            fit(g,"plumes","head",.167,.49,.568,-.926,"accent",.824,1.152)
            mark(g,[.71,.638,.75,.672,.78,.713],"#dbd3c1",.032,.714)
        "skerry":
            sliders(g,["#33494b","#ac9d82","#796643"],{
                "motif":"marble","back":"fins","backSize":.774,"gait":"slink","mouth":"sieve","crown":"bare",
                "coatType":"slick","vision":"paired","nose":"high","dorsum":"bare","iris":"#ce9849",
                "bulk":.835,"height":.628,"length":1.493,"neck":1.038,"caudal":"rudder",
                "caudalDepth":1.513,"tailSize":1.418,"tailSway":1.226,"tailBase":1.109,"quills":.133})
            fit(g,"gills","neck",.672,1.333,.797,-.777,"accent",.874,1.194)
            fit(g,"flippers","body",.623,1.875,.782,-.868,"coat",1.11,1.012)
            mark(g,[.4,.647,.421,.696,.468,.737,.483,.764],"#c2ad80",.026,.46)
        "scoria":
            sliders(g,["#373634","#88674b","#99502d"],{
                "motif":"bands","patternScale":.713,"back":"plates","crown":"bare","tail":"sting",
                "vision":"four","pupil":"round","iris":"#b66f24","nose":"pit","height":.775,"length":1.166,
                "scuteBreadth":1.134,"scuteDepth":1.21,"scuteTurn":-.057,"backSize":.927,
                "coatType":"scales","dorsum":"shingle","tailSize":.746,"tailArc":.46,"tipTurn":.784,"jaw":1.085})
            for j in 3:g.joints[j].merge({"sole":"gecko","digits":3,"nails":"hook","paw":.921},true)
            fit(g,"feelers","head",.148,.799,.682,-.068,"accent",.777,1.124)
            fit(g,"barbs","body",.538,1.282,.67,-.557,"accent",1.24,1.081)
        "kite":
            sliders(g,["#a79e8f","#d5cdbd","#433834"],{
                "motif":"saddle","head":.909,"neck":.942,"throat":.827,"back":"wings","crown":"bare",
                "wingProfile":"taper","wingTips":"finger","coatType":"plumage","dorsum":"plumes",
                "earType":"none","gait":"pace","nose":"nares","caudal":"taper","tailSize":.964,
                "pupil":"round","iris":"#b37c34","backSize":1.236,"fanSize":1.19,"pawSize":.99})
            g.joints[0].merge({"sole":"bird","digits":4,"nails":"hook"},true)
            fit(g,"plumes","neck",.786,.95,.523,-.819,"belly",1.12,.885)
            mark(g,[.825,.703,.848,.717,.88,.722],"#332b2b",.025,.78)
        "tor":
            sliders(g,["#776756","#aa9275","#beb39d"],{
                "motif":"saddle","tail":"leaf","back":"smooth","crown":"horn","mouth":"snout",
                "neck":1.145,"throat":1.036,"bulk":1.145,"height":1.293,"length":1.201,"head":.929,
                "crownSize":1.184,"earType":"swept","ear":.886,"nose":"leaf","pupil":"horizontal","iris":"#875933",
                "coatType":"fur","furLength":1.149,"maneDensity":1.22,"dorsum":"bare",
                "gait":"pace","caudal":"brush","tailSize":.719,"limb":1.091,"mass":1.053,"pawSize":1.06})
            for j in [0,1]:g.joints[j].merge({"sole":"hoof","digits":2,"nails":"short"},true)
            fit(g,"bristles","neck",.127,.38,.833,-.477,"accent",1.182,.939)
            mark(g,[.235,.597,.326,.584,.431,.585,.559,.563,.617,.565,.687,.571],"#dfd0b8",.044,.67)
        "sable":
            sliders(g,["#302d2d","#ac8663","#614536"],{
                "motif":"rosettes","crown":"bare","back":"smooth","mouth":"fangs","tail":"leaf",
                "coatType":"hide","dorsum":"shingle","caudal":"whip","gait":"slink","scuteBreadth":.751,
                "scuteDepth":.736,"scuteLength":.859,"neck":.998,"throat":1.027,"head":1.083,
                "jaw":1.163,"height":1.032,"bulk":.947,"length":1.317,"tailSize":1.244,
                "pupil":"slit","iris":"#be762a","nose":"valve","earType":"none","snout":1.091,"brow":1.196})
            fit(g,"bristles","neck",.331,.467,.875,-.548,"coat",.781,1.271)
            fit(g,"barbs","body",.762,.917,.737,-.58,"accent",.881,1.111)
            mark(g,[.274,.819,.336,.838,.396,.878],"#c2a58c",.017,.595,"scar")
        "cairn":
            sliders(g,["#635044","#ad9575","#453831"],{
                "motif":"marble","mouth":"snout","crown":"frills","back":"plates","coatType":"hide",
                "dorsum":"mantle","sensors":"feelers","sensorLength":1.214,"sensorGirth":.971,"sensorCurl":.72,
                "backSize":1.074,"scuteBreadth":1.156,"scuteLength":1.078,"scuteDepth":.88,
                "vision":"paired","earType":"none","nose":"ridge","iris":"#b78b42","quills":.986,
                "neck":1.06,"throat":1.121,"tailSize":1.159,"caudal":"taper","pawSize":1.088,"gait":"lumber"})
            for j in [0,1]:g.joints[j].merge({"sole":"rake","digits":3,"nails":"short"},true)
            mark(g,[.516,.712,.552,.743,.575,.771],"#d5b892",.018,.512,"scar")
    Design.Markings.native(g,id)
    preload("res://actors/larynx.gd").native(g,id)
    Breed.support(g,false)
    return Design.clean(g)

static func register(book:Dictionary):
    for id in PROFILES:
        var profile=PROFILES[id].duplicate(true)
        profile.look=adapt(id)
        book.bestiary[id]=profile
        book.species.append(id)
