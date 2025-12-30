extends RefCounted
# Only translate authored prompts. Avoid changing wildlife names or personal text.
# Replacements happen in a single pass, so X (use) cannot be mistaken for Y (hail).
const PAD={"O":"LT + RS","K":"LT + Down","E":"X","Q":"LB","X":"Y","Y":"D-pad Up","R":"Down",
    "F":"D-pad Left","Z":"Right","M":"LT + Up","L":"LT + Right","J":"LT + Left",
    "P":"View  ›  Photo mode","V":"LT + View","Space":"A","Esc":"B","Enter":"A",
    "Shift":"LT","H":"View  ›  Controls","G":"RS","1":"RT","2":"RB","3":"B","4":"LB","5":"LT + Y"}
var expression=RegEx.new()
var translations={}

func _init():
    expression.compile(r"\b(?:Space|Esc|Enter|Shift|[KEQXYRFZMLJPVHGO])\b|(?<=\[)[1-5](?=\])|(?<=[Pp]ress )[1-5]\b")

func for_pad(text:String)->String:
    if text.is_empty():return text
    if text in translations:return translations[text]
    var source=text
    if text.contains("Press P") or text.contains("press P"):
        source=source.replace("F to focus","‹focus› to focus")
        source=source.replace("Press P","Open Photo mode from View").replace("press P","open Photo mode from View")
    elif text.begins_with("Go to an orange fruit"):
        source="Go to an orange fruit and press F. Press Q to reveal nearby food."
    elif text.begins_with("Press V, drag"):
        source="Press V. Hold ‹grab› to drag a part onto your animal. Press Menu to apply."
    var value=""
    var pos=0
    for result in expression.search_all(source):
        value+=source.substr(pos,result.get_start()-pos)+PAD[result.get_string()]
        pos=result.get_end()
    value+=source.substr(pos)
    value=value.replace("‹focus›","Y").replace("‹grab›","A")
    if translations.size()>=256:translations.clear()
    translations[text]=value
    return value

