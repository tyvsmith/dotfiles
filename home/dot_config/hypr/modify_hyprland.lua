-- chezmoi:modify-template
{{ $root := env "OMARCHY_PATH" | default "/usr/share/omarchy" -}}
{{ $base := or .chezmoi.stdin (include (joinPath $root "config/hypr/hyprland.lua")) -}}
{{ $anchors := regexFindAll `(?m)^require\(["'](hypr\.monitors|default\.hypr\.toggles)["']\)` $base -1 -}}
{{ if ne (join " " $anchors | replace "'" `"`) `require("hypr.monitors") require("default.hypr.toggles")` -}}
{{ fail "Expected one monitor import before one toggle import in hyprland.lua" -}}
{{ end -}}
{{ $lines := splitList "\n" (trimSuffix "\n" $base) -}}
{{ $windows := `require("hypr.windows")` -}}
{{ $policy := `launch_policy = require("hypr.launch_policy").setup()` -}}
{{ range without $lines $windows $policy `require("hypr.personal") -- loads require("hypr.omacontrol")` -}}
{{ if hasPrefix (last $anchors) . -}}
{{ range list `require("hypr.hlsovpp")` `require("hypr.omacontrol")` -}}
{{ if not (has . $lines) }}{{ . }}
{{ end -}}
{{ end -}}
{{ end -}}
{{ . }}
{{ if hasPrefix (first $anchors) . -}}
{{ $windows }}
{{ $policy }}
{{ end -}}
{{ end -}}
