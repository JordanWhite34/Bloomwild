extends RefCounted
# The walkthrough for a new lineage. Each lesson waits for the real action,
# so nobody can read past something they have not tried. It never pauses the
# island, moves the player or hands out rewards.
# id, title, why it matters, keyboard, gamepad
const LESSONS=[
    ["walk","Take a look around","This is your animal. Walk a few steps and turn the view to see where you hatched.",
        [["WASD","Walk"],["Drag","Look around"]],[["LS","Walk"],["RS","Look around"]]],
    ["run","Run and jump","Sprinting uses stamina, the lower bar. It comes back when you slow down.",
        [["Shift","Hold to sprint"],["Space","Jump"]],[["LT","Hold to sprint"],["A","Jump"]]],
    ["sense","Use your senses","Sense shows food, tracks and animals nearby. Use it whenever you wonder what to do next.",
        [["Q","Sense"]],[["LB","Sense"]]],
    ["eat","Find something to eat","Follow the gold marker to an orange sunfruit. Food heals you. It also earns DNA when you’re hungry, which pays for new body parts.",
        [["F","Eat nearby fruit"]],[["Left","Eat nearby fruit"]]],
    ["meet","Meet a wild animal","Walk up to one. Its level is next to its name. Animals far above your level will not trust you yet, and are too tough to hunt.",
        [["Y","Call out"]],[["Up","Call out"]]],
    ["instinct","Choose an instinct","You reached level 2. Every level brings one instinct, a lasting gift. Pick the one that suits you.",
        [["K","Open Instincts"]],[["LT + Down","Open Instincts"]]],
    ["skill","Spend your first skill point","Earning DNA also earns skill points. Skills make you tougher, sharper or easier to trust.",
        [["6","Open Skills"]],[["View","Then choose Skills"]]],
    ["friend","Make a friend, or hunt","Sing, then repeat the notes you hear to befriend an animal. Or bite until it falls. Start with one at level 1 or 2.",
        [["2","Sing"],["1","Bite"]],[["RB","Sing"],["RT","Bite"]]],
    ["evolve","Change your body","Spend DNA on a new part and drag it onto your animal. Parts change what you can do. More unlock at each level.",
        [["V","Open the builder"]],[["LT + View","Open the builder"]]],
    ["plan","See where to go next","The map shows the island. Your Journey lists what to do to reach the next level.",
        [["M","Map"],["L","Journey"]],[["LT + Up","Map"],["LT + Right","Journey"]]]
]
const DONE="done"
var index=-2
var walked=.0
var start=.0
var turned=.0
var heading=.0
var sprinted=.0
var jumped=false
var sensed=false
var visited={}
var praise=.0
var farewell=.0
var age=.0

func begin(w):
    index=w.p.lesson
    walked=.0
    start=w.p.distance
    turned=.0
    heading=NAN
    sprinted=.0
    jumped=false
    sensed=false
    visited.clear()
    praise=.0
    age=.0

static func id(w)->String:
    return LESSONS[w.p.lesson][0] if w.p.lesson>=0 and w.p.lesson<LESSONS.size() else ""

# What is left to do in this lesson, as [label, done].
func tasks(w)->Array:
    match id(w):
        "walk":return [["Walk",walked>=7.],["Turn the view",turned>=.7]]
        "run":return [["Sprint",sprinted>=1.],["Jump",jumped]]
        "sense":return [["Use Sense",sensed]]
        "eat":return [["Eat sunfruit  %d / 2"%mini(2,w.p.eaten),w.p.eaten>=2 or w.p.stage>0]]
        "meet":return [["Walk up to an animal",w.p.met>0 or w.p.stage>0]]
        "instinct":return [["Learn an instinct",w.p.instincts[0]!=""]]
        "skill":return [["Learn a skill",not w.p.skills.is_empty()]]
        "friend":return [["Befriend or hunt an animal",w.p.friends+w.p.defeated>0 or w.p.stage>1]]
        "evolve":return [["Buy and fit a new part",w.p.mutations>0 or w.p.stage>1]]
        "plan":return [["Open the map",visited.has("map")],["Open your Journey",visited.has("goals")]]
    return []

func complete(w)->bool:
    var rows=tasks(w)
    return not rows.is_empty() and rows.all(func(r):return r[1])

func observe(w,yaw:float,dt:float):
    if index!=w.p.lesson:begin(w)
    farewell=maxf(.0,farewell-dt)
    if w.p.lesson<0:return
    age+=dt
    if is_finite(heading):turned+=absf(angle_difference(heading,yaw))
    heading=yaw
    walked=w.p.distance-start
    if w.b.sprint and w.b.moving>.4:sprinted+=dt
    jumped=jumped or w.b.jump>.2
    sensed=sensed or w.scanned>.0

# True once, when a lesson has just been finished.
func advance(w,dt:float)->bool:
    if w.p.lesson<0:return false
    if praise>.0:
        praise-=dt
        if praise>.0:return false
        next(w)
        return false
    if not complete(w):return false
    # Skip what an experienced lineage has already done.
    if age<.2:next(w);return false
    praise=1.3
    return true

func next(w):
    w.p.lesson+=1
    if w.p.lesson>=LESSONS.size():
        w.p.lesson=-1
        farewell=14.
    begin(w)
    w.save()

func skip(w):
    w.p.lesson=-1
    farewell=.0
    begin(w)
    w.save()
