-- chezmoi:modify-template
{{ $stock := joinPath (env "OMARCHY_PATH" | default "/usr/share/omarchy") "config/hypr/hyprland.lua" -}}
{{ $base := or .chezmoi.stdin (include $stock) -}}
{{ $clean := regexReplaceAll `(?ms)^-- BEGIN dotfiles\n.*?^-- END dotfiles\n` $base "" -}}
{{ $imports := regexFindAll `(?m)^require\(["'](hypr\.monitors|default\.hypr\.toggles)["']\)` $clean -1 -}}
{{ if ne (join " " $imports | replace "'" `"`) `require("hypr.monitors") require("default.hypr.toggles")` -}}
{{ fail "Expected monitors before display toggles" }}{{ end -}}
{{ regexReplaceAllLiteral `(?m)^require\(["']default\.hypr\.toggles["']\)` $clean (print (include "dot_config/hypr/.hyprland.lua") (last $imports)) -}}
