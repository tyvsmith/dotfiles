-- chezmoi:modify-template
{{ $stock := joinPath (env "OMARCHY_PATH" | default "/usr/share/omarchy") "config/hypr/hyprland.lua" -}}
{{ $base := or .chezmoi.stdin (include $stock) -}}
{{ $import := `require("hypr.dotfiles")` -}}
{{ range without (splitList "\n" (trimSuffix "\n" $base)) $import -}}
{{ . }}
{{ end -}}
{{ $import }}
