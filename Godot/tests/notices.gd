extends SceneTree
# Use the same Godot editor version as the export templates. From the source root:
# godot --headless --path Godot --script res://tests/notices.gd -- --qa
const DESTINATION = "res://assets/Godot.txt"

func _initialize():
    var version = Engine.get_version_info()
    var components = Engine.get_copyright_info()
    var licenses = Engine.get_license_info()
    var engine = Engine.get_license_text()
    if components.is_empty() or licenses.is_empty() or engine.is_empty():
        push_error("The editor did not provide its full license information.")
        quit(1)
        return
    var release = "%d.%d.%d" % [version.major, version.minor, version.patch]
    var revision = version.hash if version.hash else release + "-stable"
    var repo = "https://github.com/godotengine/godot/"
    var lines = PackedStringArray([
        "Godot Engine " + release,
        "==================",
        "",
        "Bloomwild uses Godot Engine under the MIT license.",
        "The source for this version of the engine is available at",
        repo + "tree/" + revision,
        "",
        "Godot Engine license",
        "--------------------",
        engine,
        "Acknowledgments",
        "---------------",
        "This software is based in part on the work of the Independent JPEG Group.",
        "This software is based in part on the work of the FreeType Team."
    ])
    for component in components:
        if component.name == "The FreeType Project":
            var dates = component.parts[0].copyright[0].get_slice(",", 0)
            lines.append("Portions of this software are copyright © " + dates + " The FreeType Project")
            lines.append("(https://freetype.org). All rights reserved.")
    lines.append_array(PackedStringArray([
        "",
        "Mozilla contributors provide the CA certificates under the Mozilla",
        "Public License 2.0. You can obtain the source for this bundle at",
        repo + "blob/" + revision + "/thirdparty/certs/ca-bundle.crt",
        "",
        "Component notices",
        "-----------------",
        "Godot lists components across all supported platforms. The paths below",
        "refer to the engine source tree. Full license texts follow the notices."
    ]))
    var count = 0
    for component in components:
        lines.append("")
        lines.append(component.name)
        for part in component.parts:
            count += 1
            lines.append("  License    " + part.license)
            for holder in part.copyright:
                lines.append("  Copyright (c) " + holder)
            for path in part.files:
                lines.append("  " + path)
    lines.append("\nLicense texts\n-------------")
    var names = licenses.keys()
    names.sort()
    for id in names:
        lines.append("\n" + id)
        lines.append("~".repeat(id.length()))
        # Godot 4.7.2 decodes the UTF-8 copyright symbol in the FTL as Latin-1.
        lines.append(licenses[id].replace("\u00c2\u00a9", "©"))
    var text = "\n".join(lines)
    var file = FileAccess.open(DESTINATION, FileAccess.WRITE)
    if not file:
        push_error("Could not open " + DESTINATION + " for writing.")
        quit(1)
        return
    file.store_string(text)
    file.close()
    if FileAccess.get_file_as_string(DESTINATION) != text:
        push_error("Could not verify " + DESTINATION)
        quit(1)
        return
    print("Wrote ", DESTINATION, " for Godot ", release, " with ", components.size(),
        " components, ", count, " notices and ", names.size(), " license texts.")
    quit()
