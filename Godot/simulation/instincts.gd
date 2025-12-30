extends RefCounted
# Each rank supplies one choice. The fourth rank gives a fifth action.
# Choices carry with a lineage, independently of anatomical design files.
const STEPS=["Senses","Kinship","Wild call","Survival","Legacy"]
const OPTIONS=[
    ["trail","fruit","fleet"],
    ["retort","pack","mimic"],
    ["roar","spring","gust"],
    ["slip","bound","tide"],
    ["alpha","revive","tracker"]
]
const INDEX={
    "trail":["Far sight","eye","Sense reaches 14 m farther. You can see nearby fossils even when Sense is resting."],
    "fruit":["Seed keeper","fruit","Save two gifts from each sunfruit. Eating fruit or berries restores 10 more health."],
    "fleet":["Endurance","run","Sprinting uses 40% less stamina. Dash recovers 20% faster."],
    "retort":["Counterbite","jaws","Dodge a charge with Dash. Your next bite within four seconds deals double damage."],
    "pack":["Pack tactics","paw","Companions bite 50% harder and attack 25% more often."],
    "mimic":["Echo memory","sing","Two extra chances in each duet. A new friendship earns another 8 DNA."],
    "roar":["Thunder","voice","Press 5 to stagger attackers within 9 m for 3 s. Giants and guardians recover after 1.5 s. Recharges in 21 s."],
    "spring":["Sanctuary","heart","Press 5 to heal yourself and your pack by 36 health. Resist damage for 2 s. Recharges in 32 s."],
    "gust":["Tailwind","wind","Press 5 to run and swim 32% faster for 8 s. Sprint for free while it lasts. Recharges in 24 s."],
    "slip":["Soft step","moon","Wild hunters detect you at half their usual distance. At night your first bite deals 50% more damage."],
    "bound":["Vault","jump","Jump once more in midair, even with spring legs. Glide falls 30% slower."],
    "tide":["River lungs","waves","Swim 40% faster and regain 5 health each second in water while out of combat."],
    "alpha":["Matriarch","crown","Invite a third companion to your pack. Each companion protects you from 4% of incoming damage."],
    "revive":["Second wind","heart","Once per day, survive a lethal blow with half your health and three seconds of protection."],
    "tracker":["Living archive","shell","Discoveries earn 12 extra DNA. Digging up fossils and helping nests doubles their DNA rewards."]
}
const COOLDOWN={"roar":21.,"spring":32.,"gust":24.}
const SOUND={"roar":"roar","spring":"chime","gust":"whoosh"}
const COLORS={"roar":Color("fa9c6a"),"spring":Color("88d4a7"),"gust":Color("88cee8")}

static func sanitize(value,rank:int)->Array:
    var result=["","","","",""]
    if value is Array:
        for i in mini(5,mini(rank-1,value.size())):
            if value[i] is String and value[i] in OPTIONS[i]:result[i]=value[i]
    return result

static func tier(id:String)->int:
    for i in OPTIONS.size():
        if id in OPTIONS[i]:return i
    return -1

static func next_choice(p:Dictionary)->int:
    for i in p.level-1:
        if not p.instincts[i]:return i
    return -1

