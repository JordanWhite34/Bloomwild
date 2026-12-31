extends RefCounted
# Things worth bragging about. Each one reads the lineage's own record, so an
# older save is credited quietly for whatever it has already done.
# id: title, what it takes, icon, how many
const INDEX={
    "bite":["First bite","Eat something","fruit",1],
    "bond":["Not alone","Befriend an animal","heart",1],
    "hunt":["First hunt","Bring down a wild animal","claw",1],
    "adapt":["Something new","Buy a body part","dna",1],
    "pack":["Good company","Travel with two companions","paw",2],
    "score":["Settled score","Beat or befriend a rival","claw",1],
    "bonds":["Friend of the valley","Befriend six species","sing",6],
    "hunts":["Food chain","Hunt six species","jaws",6],
    "body":["Built different","Buy 15 body parts","adaptation",15],
    "seen":["Naturalist","Discover ten species","eye",10],
    "zones":["Island walker","Visit every region","map",0],
    "walk":["Long road","Travel 10 km","run",10],
    "fossils":["Old bones","Dig up five fossils","shell",5],
    "fish":["Quick jaws","Catch ten fish","fish",10],
    "glide":["Long way down","Glide 100 m without landing","feather",100],
    "night":["Night shift","Hunt five times after dark","moon",5],
    "shelter":["Home from home","Build three shelters","nest",3],
    "branch":["Specialist","Finish one branch of skills","level",5],
    "feuds":["Long memory","Settle five rivalries","shield",5],
    "wealth":["Deep gene pool","Earn 1,000 DNA","dna",1000],
    "giant":["Legend hunter","Win over a giant or rogue","crown",1],
    "giants":["Living legends","Win over all four","mountain",4],
    "colossus":["Still standing","Defeat or calm the Colossus","mountain",1],
    "founder":["Founder","Finish the story","crown",1]
}

static func goal(id:String)->int:
    return Wild.regions.size() if id=="zones" else INDEX[id][3]

static func count(w,id:String)->int:
    var p=w.p
    match id:
        "bite":return p.eaten
        "bond","bonds":return p.friendships.size()
        "hunt","hunts":return p.rivals.size()
        "adapt","body":return p.mutations
        "pack":return w.party.size()
        "score","feuds":return p.feuds
        "seen":return p.seen.size()
        "zones":return p.zones.size()
        "walk":return floori(p.distance/1000.)
        "fossils":return p.fossils.size()
        "fish":return p.catches
        "glide":return floori(p.longestGlide)
        "night":return p.nightHunts
        "shelter":return p.shelters.size()
        "wealth":return p.earned
        "giant","giants":return p.trophies.size()
        "colossus":return int(p.colossus>=2)
        "founder":return int(p.finished)
        "branch":
            var best=0
            for b in w.Skills.BRANCHES.size():
                best=maxi(best,p.skills.filter(func(k):return w.Skills.INDEX[k][2]==b).size())
            return best
    return 0

static func step(w,quiet=false):
    for id in INDEX:
        if id in w.p.feats or count(w,id)<goal(id):continue
        w.p.feats.append(id)
        if quiet:continue
        w.toast("Feat   ·   "+INDEX[id][0],"trophy",w.GOLD)
        w.sound("ring",.92,.8)
        w.save()
