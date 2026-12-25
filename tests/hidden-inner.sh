#!/usr/bin/env bash
# The steps of hidden.test.sh, run by it inside the hidden Hyprland.
hide=$1 THEME=$3; export OMARCHY_PATH=$2 PATH=$PATH:$2/bin
here=$(cd "$(dirname "$0")" && pwd); cd "$OUT" || exit 1
ok() { if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got [${2:0:300}], expected [$3]"; fi; }
I=io.github.nearcritical.window-bar; C=~/.config/omarchy
hyprctl eval 'hl.monitor({output="", mode="preferred", position="auto", scale=1.6})'
mkdir -p $C/plugins ~/.local/state/omarchy/current
ln -s "$OMARCHY_PATH/themes/$THEME" ~/.local/state/omarchy/current/theme
cp -rL "$here/.." $C/plugins/$I; rm -rf $C/plugins/$I/{tests,.git}
# A line for each change of the strip, so the test reads what is drawn.
sed -i '0,/^  readonly property var strip:/s//  onStripChanged: console.log("STRIP " + JSON.stringify({frame: strip.frame !== null, at: strip.frame ? strip.frame.x : null, blocks: strip.blocks.map(b => (b.hidden ? "o" : "f") + b.w), xs: strip.blocks.map(b => b.x + b.w \/ 2), width: strip.width, names: strip.blocks.map(b => windowAt(b.address).title)}))\n&/' $C/plugins/$I/BarWidget.qml
jq --arg hide "$hide" '.bar.layout.left = [{"id":"'$I'","hiddenWorkspace":"special:desk{id}","hiddenCommand":[$hide]}] | .idle = {"screensaver":0,"lock":0}' "$OMARCHY_PATH/config/omarchy/shell.json" > $C/shell.json
qs -p "$OMARCHY_PATH/shell" --no-color > qs.log 2>&1 & Q=$!
strip() { grep -o 'STRIP .*' qs.log | tail -1 | cut -c7- | jq -r "$1"; }
look='"\(.blocks | join(" ")) \(if .frame then "frame" else "no frame" end) \(.names | join(""))"'
geo() { qs -p "$OMARCHY_PATH/shell" ipc call shell debugBarGeometry 2>/dev/null | jq -c --arg i $I '.[] | select(.id == $i)'; }
d() { hyprctl dispatch "$1" >/dev/null; sleep .3; }
shot() { grim -g "0,0 400x26" "$1.png"; }
for _ in $(seq 60); do sleep .5; [[ -n $(geo) ]] && break; done; sleep 1
for t in A B C; do foot -T $t sleep 99 2>/dev/null & sleep .8; done
d 'hl.dsp.focus({window="title:^B$"})'; d 'hl.dsp.window.fullscreen({mode="maximized"})'; sleep 1
before=$(strip "$look"); echo "before: $before"; geo; hyprctl clients -j | jq -c '.[]|[.title,.workspace.name,.at,.size]'; shot 1-shown
"$hide"; sleep 1.2; hyprctl clients -j | jq -c '.[]|[.title,.workspace.name,.at,.size]'
ok "hidden: the same row in outline, no frame" "$(strip "$look")" "$(sed 's/f\([0-9]\)/o\1/g; s/frame/no frame/' <<<"$before")"
shot 2-hidden
foot -T N sleep 99 2>/dev/null & sleep 1.5; echo "new: $(strip "$look")"; shot 3-new
ok "a window opened meanwhile: filled, framed, beside the outlines" "$(strip '"\(.blocks | map(.[0:1]) | join("")) \(.frame) \(.names | join(""))"')" "fooo true NABC"
# A real click on the second block, found by the strip's place on the bar.
coproc HAND { python3 "$here/mouse.py"; }; sleep .3
g=$(geo); echo "$g"
x=$(jq -n --argjson g "$g" --argjson s "$(strip .)" '($g.x + ($g.width - $s.width) / 2 + $s.xs[1]) | floor')
d "hl.dsp.cursor.move({x=$x, y=12})"; for w in "move 1 0" down up; do echo "$w" >&${HAND[1]}; sleep .1; done; sleep 2
ok "a click brings them back" "$(hyprctl clients -j | jq -r '[.[] | select(.workspace.id == 1)] | length')/$(strip '.blocks | map(.[0:1]) | join("")')/$(strip .frame)" "4/ffff/true"
ok "the window clicked has the focus, not the one that had it before" "$(hyprctl activewindow -j | jq -r .title)" A
echo "after: $(strip "$look")"; echo "pointer $(hyprctl cursorpos), clicked at $x"
ok "the pointer stays on the bar" "$(hyprctl cursorpos -j | jq '.y < 26')" true
ok "the warp setting is put back" "$(hyprctl getoption cursor:no_warps -j | jq -c 'if has("bool") then .bool else .int end')" "$(echo false)"
shot 4-back
# A drag moves a window along the row; a middle click does nothing. Positions are
# read afresh each time: the row and the strip change with every step.
hand() { local w; for w in "$@"; do echo "$w" >&${HAND[1]}; sleep .15; done; }
titles() { hyprctl clients -j | jq -r '[.[] | select(.workspace.id == 1)] | sort_by(.at[0]) | map(.title) | join("")'; }
over() { local g; g=$(geo); jq -n --argjson g "$g" --argjson s "$(strip .)" --argjson i "$1" '($g.x + ($g.width - $s.width) / 2 + $s.xs[$i]) | floor'; }
hyprctl eval 'hl.config({general={layout="scrolling"}})' >/dev/null; sleep 1; hyprctl dispatch 'hl.dsp.event("window-bar")' >/dev/null; sleep 1
snapped=$(geo); row=$(titles); from=$(over 0); to=$(over 2); echo "row $row, drag $from to $to"
d "hl.dsp.cursor.move({x=$from, y=12})"; hand "move 1 0" down "move 4 0"; shot 5-slip; hand up; sleep 1.2
ok "a slip of a few pixels moves nothing" "$(titles)" "$row"
from=$(over 0); to=$(over 2); d "hl.dsp.cursor.move({x=$from, y=12})"
hand "move 1 0" down "move 8 0" "move $((to - from - 9 + 4)) 0"; shot 6-drag; hand up; sleep 1.5
ok "dragged past the third: it lands after it" "$(titles)" "${row:1:2}${row:0:1}${row:3}"
ok "the strip follows" "$(strip '.names | join("")')" "${row:1:2}${row:0:1}${row:3}"
ok "the widget itself stays where it was" "$(geo | jq .x)" "$(jq .x <<<"$snapped")"
ok "the dragged window has the focus" "$(hyprctl activewindow -j | jq -r .title)" "${row:0:1}"
ok "the pointer is still on the bar" "$(hyprctl cursorpos -j | jq '.y < 26')" true
from=$(over 2); to=$(over 0); d "hl.dsp.cursor.move({x=$from, y=12})"
hand "move 1 0" down "move -8 0" "move $((to - from + 7 - 4)) 0" up; sleep 1.5
ok "dragged back to the front" "$(titles)" "$row"
d "hl.dsp.cursor.move({x=$(over 1), y=12})"; hand "move 1 0" middle; sleep 1.5
ok "a middle click closes nothing" "$(titles)" "$row"
# A window half off screen has the focus from the pointer alone; the click then
# scrolls it into view without an event from Hyprland. The frame must follow.
at() { hyprctl clients -j | jq --arg t "$1" '.[] | select(.title == $t) | .at[0]'; }
wide=$(hyprctl clients -j | jq -r 'max_by(.size[0]).title'); next=$(titles); next=${next#*"$wide"}; next=${next:0:1}; echo "wide $wide, then $next"
d "hl.dsp.cursor.move({x=1800, y=700})"; d "hl.dsp.focus({window=\"title:^$wide\$\"})"
d "hl.dsp.cursor.move({x=1800, y=700})"; d "hl.dsp.focus({window=\"title:^$next\$\"})"; sleep 1
d "hl.dsp.cursor.move({x=300, y=700})"; hand "move 1 0" "move 2 0"; sleep 1
ok "the pointer gives the half-visible window the focus, the view stays" "$(hyprctl activewindow -j | jq -r .title) $(( $(at "$wide") < 0 ))" "$wide 1"
cut=$(strip .at); lines=$(grep -c STRIP qs.log); sleep 2
ok "nothing is drawn anew while nothing moves" "$(grep -c STRIP qs.log)" "$lines"
hand down up; sleep 1.2; now=$(strip .at); echo "frame at $cut, after the click at $now"
ok "the click scrolls it into view" "$(( $(at "$wide") >= 0 ))" 1
hyprctl dispatch 'hl.dsp.event("window-bar")' >/dev/null; sleep 1
ok "the frame had followed the click" "$now $(( now != cut ))" "$(strip .at) 1"
# The open scratchpad is told from a workspace by the accent color alone, so it
# must be there while it is open and gone when it closes. Exact color, any count.
accent() { grim -t ppm -g "0,0 400x26" - | python3 -c 'import sys; d = sys.stdin.buffer.read(); h = bytes.fromhex(sys.argv[1]); b = d.split(b"\n", 3)[3]; print(sum(b[i:i+3] == h for i in range(0, len(b), 3)) > 100)' "$(sed -n 's/^accent *= *"#\(.*\)"/\1/p' "$OMARCHY_PATH/themes/$THEME/colors.toml")"; }
no=$(accent); d 'hl.dsp.window.move({workspace="special:scratchpad", follow=false, window="title:^C$"})'
d 'hl.dsp.workspace.toggle_special("scratchpad")'; sleep 1.5; yes=$(accent); shot 7-scratchpad
d 'hl.dsp.workspace.toggle_special("scratchpad")'; sleep 1.5
ok "the scratchpad in the accent color, only while it is open" "$no $yes $(accent)" "False True False"
# A maximized window keeps its place in the row: no block may lie on another
# (2026-12-23, the scratchpad with Chrome maximized beside a PDF), in either layout.
apart() { strip '[.xs, (.blocks | map(.[1:] | tonumber))] | transpose | sort | . as $b | [range(1; length) | $b[. - 1][0] + $b[. - 1][1] / 2 <= $b[.][0] - $b[.][1] / 2] | "\(length + 1) \(all)"'; }
d 'hl.dsp.window.move({workspace="special:scratchpad", follow=false, window="title:^A$"})'
for lay in dwindle scrolling; do
  hyprctl eval "hl.config({general={layout=\"$lay\"}})" >/dev/null; sleep .5
  d 'hl.dsp.workspace.toggle_special("scratchpad")'; d 'hl.dsp.focus({window="title:^C$"})'
  d 'hl.dsp.window.fullscreen({mode="maximized"})'; sleep 1.2; shot 8-maximized-$lay
  hyprctl clients -j | jq -c '.[] | select(.workspace.name == "special:scratchpad") | [.title, .fullscreen, .at, .size]'
  ok "a maximized window beside another, $lay: two blocks, side by side" "$(apart)" "2 true"
  d 'hl.dsp.window.fullscreen({mode="maximized"})'; d 'hl.dsp.workspace.toggle_special("scratchpad")'; sleep 1
done
ok "the shell is alive, without complaints of ours" "$(kill -0 $Q && echo yes)$(grep -E 'WARN|ERROR' qs.log | grep -F $I | grep -v 'outside of the config folder' | head -3)" yes
echo END
