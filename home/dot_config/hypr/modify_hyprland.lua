-- chezmoi:modify-template
{{ $root := env "OMARCHY_PATH" | default "/usr/share/omarchy" -}}
{{ $base := or .chezmoi.stdin (include (joinPath $root "config/hypr/hyprland.lua")) -}}
{{ $custom := include "dot_config/hypr/.hyprland.lua" -}}
{{ $clean := regexReplaceAll `(?ms)^-- BEGIN dotfiles\n.*?^-- END dotfiles\n` $base "" -}}
{{ $anchors := regexFindAll `(?m)^require\(["'](hypr\.monitors|default\.hypr\.toggles)["']\)` $clean -1 -}}
{{ if ne (join " " $anchors | replace "'" `"`) `require("hypr.monitors") require("default.hypr.toggles")` -}}
{{ fail "Expected monitors before display toggles in hyprland.lua" -}}
{{ end -}}
{{ regexReplaceAllLiteral `(?m)^require\(["']default\.hypr\.toggles["']\)` $clean (print $custom (last $anchors)) -}}
