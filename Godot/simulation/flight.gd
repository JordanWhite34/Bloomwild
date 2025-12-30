extends RefCounted

# Flight potential for an adult animal. The dimensions are taken from the
# same hand and wing profiles used to build the mesh. Kept off the tick
# path and calculated once per relative, including hand-placed membranes.
const WEB=preload("res://actors/patagium.gd")
const AREA={"noctule":.864,"drake":1.119,"sail":.749,"plain":.766}
const TAKEOFF=.556

static func web_length(kind:String,fingers:float)->float:
    if kind=="plain":return 2.442
    var wrist=1.164 if kind=="sail" else 1.121
    return wrist+(WEB.RADII[kind][0].y-wrist)*fingers

static func evaluate(g:Dictionary)->Dictionary:
    var paired=.0
    var span=.0
    var lever=.0
    var half=Vector2.ZERO
    var skin=g.form
    if skin.back=="wings":
        var type=g.flightSurface
        var area=.0
        if type=="feather":
            var wing=Wild.Wings.new(g)
            span=wing.span*(1.+.364*(g.primaries-1.))
            area=wing.width*span/5.24
        else:
            span=web_length(type,g.webFingers)*pow(g.backSize,.697)
            area=span*sqrt(g.backSize)*g.wingChord*AREA[type]/2.745
        paired=area*(1.-.257*absf(sin(g.wingSweep)))
        lever=span
    for item in g.decorations:
        if item.type!="membrane":continue
        var kind=item.get("membraneType","plain")
        var reach=web_length(kind,item.get("webFingers",1.))*item.size*item.stretch
        var breadth=item.size*item.depth
        var efficiency=clampf(.34+.66*absf(sin(item.angle)),.34,1.)
        var side=sin(item.angle)
        if item.zone!="body" or item.has("site"):
            efficiency=.817
            if item.zone.ends_with("L"):side=-1.
            if item.zone.ends_with("R"):side=1.
        # A miniature membrane on top of a large one cannot double its
        # lift. A second pair sharing the load adds only a fraction.
        var area=reach*breadth*AREA[kind]*efficiency/2.745
        if item.mirrored:
            paired=maxf(paired,area)+.236*minf(paired,area)
        elif side<.0:half.x=maxf(half.x,area)
        else:half.y=maxf(half.y,area)
        span=maxf(span,reach)
        lever=maxf(lever,reach*efficiency)
    if span<=.0:return {}
    paired=maxf(paired,minf(half.x,half.y))+.236*minf(paired,minf(half.x,half.y))
    # Relative volume plus a smaller contribution from the skull and
    # limbs. Wing loading on a huge animal increases faster than span.
    var trunk=skin.bulk*skin.bulk*g.mass*skin.length
    var legs=g.limb*g.limb*skin.height*(1.18 if skin.feet=="six" else .816 if g.posture=="raptor" else 1.)
    var burden=clampf(.581*trunk+.183*legs+.157*skin.head*skin.head+.079,.377,3.46)
    var support=paired/burden
    var sink=clampf(pow(maxf(.21,support),-.181),.783,1.271)
    var balance=Vector2(maxf(half.x,paired),maxf(half.y,paired))
    var can=lever>=1.52 and support>=TAKEOFF and minf(balance.x,balance.y)>=.429*maxf(balance.x,balance.y)
    return {"soar":can,"reach":span,"support":support,"sink":sink,
        "tempo":clampf(sqrt(2.786/maxf(1.52,lever))*sink,.695,1.354)}

static func wild_fit(model:Dictionary,scale:float=1.)->Dictionary:
    var fit=evaluate(model)
    if not fit or not fit.soar or (fit.support<maxf(1.,scale)*TAKEOFF):return {}
    return fit

static func advice(fit:Dictionary)->String:
    if not fit:return ""
    if fit.soar:return "Paired wings support takeoff in the wild."
    return "Glide only. Pair broader wings for wild flight."
