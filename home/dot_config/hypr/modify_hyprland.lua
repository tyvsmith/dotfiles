-- chezmoi:modify-template
{{ $root := env "OMARCHY_PATH" | default "/usr/share/omarchy" -}}
{{ $base := or .chezmoi.stdin (include (joinPath $root "config/hypr/hyprland.lua")) -}}
{{ $custom := include ".chezmoitemplates/hyprland.lua" -}}
{{ $anchors := regexFindAll `(?m)^require\(["'](hypr\.monitors|default\.hypr\.toggles)["']\)` $base -1 -}}
{{ if ne (join " " $anchors | replace "'" `"`) `require("hypr.monitors") require("default.hypr.toggles")` -}}
{{ fail "Expected monitors before display toggles in hyprland.lua" -}}
{{ end -}}
{{ $clean := regexReplaceAll `(?ms)^-- BEGIN dotfiles\n.*?^-- END dotfiles\n` $base "" -}}
{{ $legacy := splitList "\n" (trimSuffix "\n" $custom) -}}
{{ range splitList "\n" (trimSuffix "\n" $clean) -}}
{{ if and (eq $base $clean) (has . $legacy) }}{{ continue }}{{ end -}}
{{ if hasPrefix (last $anchors) . }}{{ $custom }}{{ end -}}
{{ . }}
{{ end -}}
