extends RefCounted
# Album order, original cue names, location or dramatic use, /score file.
const CUES=[
    ["Sunpetal Vale","First steps","vale"],
    ["The Long Crossing","Migration","crossing"],
    ["On the Wind","Open country","expanse"],
    ["Blood in the Reeds","The hunt","chase"],
    ["Under Two Moons","Nightfall","moon"],
    ["Bone and Feather","Creature builder","forge"],
    ["Where the Stone Sings","Ember Heights","sound"],
    ["Ridgeback at Longwater","The colossus","longwater"],
    ["First Light","A new generation","awakening"]]

static func timestamp(seconds:float)->String:
    var n=maxi(0,roundi(seconds))
    return "%d:%02d"%[n/60,n%60]

static func index_of(id:String)->int:
    for i in CUES.size():
        if CUES[i][2]==id:return i
    return 0
