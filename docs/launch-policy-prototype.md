# Launch policy prototype

ScopeBuddy accepts explicit launch controls.

```sh
HYPR_WORKSPACE=6 HYPR_FULLSCREEN=1 HYPR_HDR=1 HYPR_DND=1 scb -- command
```

- read launch controls through `hypr/dotfiles/launch_options.lua`; keep autostart identity and scope fallback there too
- apply workspace/fullscreen once through `placement.lua`; preserve later manual changes
- register managed apps in `windows.lua` before starting the launch policy
- start placement, HDR, and DND once through `launch_policy.setup()` in `hypr/dotfiles.lua` after Omarchy loads
- keep HDR while a local ScopeBuddy launch lives, including on another workspace
- keep the existing pre-launch wait so the game sees HDR before probing display capabilities
- release only the exiting launch; restore the previous color mode after all local demand ends
- leave stream HDR to Punktfunk; export `HYPR_HDR=0` for streamed launches

## Focus-sensitive DND

- default local ScopeBuddy launches to `HYPR_DND=1`; use `HYPR_DND=0` to opt out
- force `HYPR_DND=0` for streamed launches and exclude `PF-*` outputs
- enable Omarchy DND while the focused opted-in window is fullscreen or matches its monitor's logical bounds within two pixels
- disable DND on focus loss, workspace changes, resize to a smaller window, or exit
- use focus events and a 250 ms geometry fallback in `dnd.lua`, sending IPC only when the desired state changes
- save no prior DND value; this policy owns DND transitions and does not preserve manual DND
- keep Omarchy's normal DND exceptions, including verification codes

## Lifetime

The pre-hook registers ScopeBuddy's PID and process start time. A small file in
the current Hyprland runtime directory preserves those identities across config
reloads, including before the first game window appears. Dead processes, zombies,
and reused PIDs lose ownership. ScopeBuddy normally waits for its game; a game
that detaches from the launcher needs separate lifetime validation.

The tracker reconciles on config reload, monitor addition, and window events.
A one-second timer covers DPMS wake, missed cleanup, and actual preset drift.

ScopeBuddy selects the sole enabled local output or the focused one when there
are several. It passes that connector to both acquire and ready. Focus changes
never move an active request. Children inherit `HYPR_HDR_OUTPUT` for recovery.
The controller restores each output's pre-game color mode independently.
The desktop controls resolution, position, scale, VRR, bit depth and SDR
brightness. On final
release it requests the saved mode even if HDR has yet to take effect. It
keeps the saved mode until the display confirms restoration. Manual preset
changes during a game are temporary. If asleep or
disconnected, restoration waits until the output returns.

ScopeBuddy calls `launch_policy.hdr.acquire`, `ready` and `release`. If the
display cannot enter HDR, the pre-launch hook aborts. Use `HYPR_HDR=0` to opt
out. Streamed launches skip these hooks. An unwrapped local window with
`HYPR_HDR=1` requests HDR only while mapped to the local output.

## One-time cutover

- finish active games and back up `~/.config/hypr` before switching
- compare local edits, then restore Omarchy's stock `hyprland.lua`, `monitors.lua`, `input.lua`, `bindings.lua`, `looknfeel.lua` and `autostart.lua` together so old modules cannot run twice
- stop before applying if the entrypoint still imports `hypr.windows` or `hypr.launch_policy`, or if `monitors.lua` still registers a monitor with the old controller
- keep a named rule for each gaming connector in the unmanaged `~/.config/hypr/monitors.lua` before applying. Hyprland merges partial updates by output name. A wildcard or description alone can lose geometry when HDR starts
- preserve panel settings and let OmaControl add its import when saving settings. The personal scrolling layout, column width, single-column fullscreen and workspace animation settings load last and override those panel controls
- apply the new tree and check that `require("hypr.dotfiles")` appears once at the end
- compare `hyprctl monitors` before, during and after a game. Check resolution, position, scale 1, 10-bit output and SDR brightness. Selecting HDR alone does not enable 10-bit output
- verify a local HDR game, overlapping launches, exit, reload and wake, then a concurrent Punktfunk stream. Check actual HDR signaling as well as the reported preset

For example, on the current desktop the gaming connector is `DP-1`. Use the
name from `hyprctl monitors` in the local rule after restoring stock monitors.lua. Match the local mode, position and scale to the panel. After a fresh login,
check `printenv GDK_SCALE` in a new terminal and repeat the geometry check.
Omarchy sets `render.cm_auto_hdr = 0`. Verify with `hyprctl getoption render:cm_auto_hdr`
if fullscreen content changes HDR signaling.

```lua
hl.env("GDK_SCALE", "1")
hl.monitor({
  output = "DP-1", mode = "preferred", position = "0x0", scale = 1,
  bitdepth = 10, vrr = 2, sdrbrightness = 1.35,
})
```
