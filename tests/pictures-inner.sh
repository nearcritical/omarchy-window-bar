#!/usr/bin/env bash
# The steps of pictures.test.sh, run by it inside the hidden Hyprland.
THEME=$2; export OMARCHY_PATH=$1 PATH=$PATH:$1/bin
here=$(cd "$(dirname "$0")" && pwd); cd "$OUT" || exit 1
ok() { if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got [${2:0:300}], expected [$3]"; fi; }
I=io.github.nearcritical.window-bar; C=~/.config/omarchy
hyprctl eval 'hl.monitor({output="", mode="preferred", position="auto", scale=1.6})'
hyprctl eval 'hl.config({general={layout="scrolling"}})'
mkdir -p $C/plugins ~/.local/state/omarchy/current
ln -s "$OMARCHY_PATH/themes/$THEME" ~/.local/state/omarchy/current/theme
cp -rL "$here/.." $C/plugins/$I; rm -rf $C/plugins/$I/{tests,.git}
# What is drawn and shown, said in the log. The roll is slowed to be caught.
sed -i '0,/^  readonly property var strip:/s//  readonly property int rollMs: rollAnim.duration\n  onRollMsChanged: console.log("MS " + rollMs)\n  onRollingChanged: console.log("ROLL " + rolling + " " + rollDir)\n  onStripChanged: console.log("STRIP " + JSON.stringify({ws: strip.ws, width: strip.width, xs: strip.blocks.map(b => b.x + b.w \/ 2), names: strip.blocks.map(b => (b.floating ? "~" : b.onScreen ? "" : "-") + (windowAt(b.address) || {title: "?"}).title)}))\n&/; s/Style.duration(360)/Style.duration(2000)/' $C/plugins/$I/BarWidget.qml
sed -i '0,/^  property bool open: false/s//&\n  onOpenChanged: { console.log("OPEN " + open); if (open) said.restart() }\n  Timer { id: said; interval: 700; onTriggered: console.log("CARD " + JSON.stringify({open: root.open, title: root.title, picture: image.status === Image.Ready ? [image.width, image.height] : null, seen: root.seen !== "", kept: Object.keys(root.kept).length}))}/' $C/plugins/$I/Peek.qml
# Each picture as the widget holds it, for grim blacks out a private window itself.
sed -i "s#^    if (shot === null) return#&\n    shot.held.saveToFile('$OUT/kept-' + address + '.png')#" $C/plugins/$I/Peek.qml
jq '.bar.layout.left = [{"id":"'$I'","floatingIgnore":["menu"]}] | .idle = {"screensaver":0,"lock":0}' "$OMARCHY_PATH/config/omarchy/shell.json" > $C/shell.json
socat -u "UNIX-CONNECT:$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock" - > events.log 2>/dev/null &
strip() { grep -o 'STRIP .*' qs.log | tail -1 | cut -c7- | jq -c "$1"; }
card() { grep -o 'CARD .*' qs.log | tail -1 | cut -c6- | jq -c "$1"; }
geo() { qs -p "$OMARCHY_PATH/shell" ipc call shell debugBarGeometry 2>/dev/null | jq -c --arg i $I '.[] | select(.id == $i)'; }
d() { hyprctl dispatch "$1" >/dev/null; sleep .4; }
w() { foot -o colors-dark.background=$2 -f monospace:size=${3:-40} -T $1 bash -c "printf '\n\n   $1\n'; sleep 99" 2>/dev/null & sleep .7; }
shot() { grim -g "0,0 640x320" "$1.png"; }
# Three windows before the bar is there: the first is off screen by then.
w A 7a2f35; w B 2f6b3a; w C 2f4a7a; sleep .5
qs -p "$OMARCHY_PATH/shell" --no-color > qs.log 2>&1 & Q=$!
for _ in $(seq 60); do sleep .5; [[ -n $(geo) && $(strip '.names | length') == 3 ]] && break; done; sleep 1.5
coproc HAND { python3 "$here/mouse.py"; }; sleep .3
hover() { local g x; d 'hl.dsp.cursor.move({x=1200, y=800})'; echo "move 1 0" >&${HAND[1]}; sleep .6; g=$(geo); x=$(jq -n --argjson g "$g" --argjson s "$(strip .)" --argjson i "$1" '($g.x + ($g.width - $s.width) / 2 + $s.xs[$i]) | floor'); hyprctl dispatch "hl.dsp.cursor.move({x=$x, y=12})" >/dev/null; sleep .1; echo "move 1 0" >&${HAND[1]}; sleep 1.6; }
echo "row $(strip .names)"
ok "the first window is scrolled off screen" "$(strip '.names[0]')" '"-A"'
hover 0; shot 1-never
ok "one not seen since the bar started: its name, no picture" "$(card '[.open, .title, .picture, .seen]')" '[true,"A",null,false]'
hover 2; shot 2-now
ok "one on screen: a picture of now" "$(card '[.open, .title, .picture != null, .seen]')" '[true,"C",true,false]'
d 'hl.dsp.focus({window="title:^A$"})'; sleep 1.6; d 'hl.dsp.focus({window="title:^C$"})'; sleep 2
hover 0; shot 3-seen
ok "one scrolled off again: the picture it left, with its time" "$(card '[.open, .title, .picture != null, .seen]')" '[true,"A",true,true]'
# Floating windows stand after the row; one named in floatingIgnore, or a few
# pixels in size, does not. A click raises the one that lay underneath.
w F 6a5a20 20; d 'hl.dsp.window.float({window="title:^F$"})'; d 'hl.dsp.window.resize({x=900, y=600, window="title:^F$"})'
w G 5a2a6a 20; d 'hl.dsp.window.float({window="title:^G$"})'; d 'hl.dsp.window.resize({x=900, y=600, window="title:^G$"})'
w menu 555555 10; d 'hl.dsp.window.float({window="title:^menu$"})'; sleep 1
hyprctl clients -j | jq -c '.[]|[.title,.floating,.at,.size]'; echo "row $(strip .names)"
ok "floating windows follow the row, the ignored one does not" "$(strip '[.names[-2:][]] | sort')" '["~F","~G"]'
ok "and nothing else is floating there" "$(strip '[.names[] | select(startswith("~"))] | length')" 2
kept() { magick "kept-$(hyprctl clients -j | jq -r --arg t $1 '.[] | select(.title == $t) | .address').png" -gravity center -crop 1x1+0+0 +repage -depth 8 rgb:- | od -An -tx1 | tr -d ' '; }
over() { grim -g "1400,500 1x1" -t ppm - | tail -c 3 | od -An -tx1 | tr -d ' '; }
ok "the one opened last lies on top" "$(over)" 555555
i=$(strip '.names | index("~F")'); hover $i; shot 4-floating
ok "a floating window has its picture" "$(card '[.open, .title, .picture != null, .seen]')" '[true,"F",true,false]'
for s in down up; do echo $s >&${HAND[1]}; sleep .15; done; sleep 1
ok "a click gives it the focus" "$(hyprctl activewindow -j | jq -r .title)" F
ok "and brings it to the top" "$(over)" 6a5a20
ok "and the card is gone" "$(grep -o 'OPEN .*' qs.log | tail -1)" "OPEN false"
shot 5-raised
# With animations off, as so far here, the strip changes at once.
d 'hl.dsp.focus({workspace="2"})'; sleep .8; d 'hl.dsp.focus({workspace="1"})'; sleep .8
ok "no roll while animations are off" "$(grep -c 'ROLL true' qs.log)" 0
# The shell reads the setting again only after a reload, which also puts the
# session's own back, so it is a race: tried until the widget has seen it.
for _ in $(seq 10); do
  hyprctl reload >/dev/null; hyprctl eval 'hl.config({animations={enabled=true}, general={layout="scrolling"}})' >/dev/null; sleep 1.5
  [[ $(grep -o 'MS .*' qs.log | tail -1) == "MS 2000" ]] && break
done
# The roll, up to a higher number and down to a lower one, and none otherwise.
rolls=$(grep -c 'ROLL true' qs.log)
ok "nothing has rolled on one workspace" "$rolls" 0
hyprctl dispatch 'hl.dsp.focus({workspace="2"})' >/dev/null; sleep .25; shot 6-to-empty; sleep 2.3
ok "it rolls away to an empty workspace" "$(grep -o 'ROLL .*' qs.log | tr '\n' ' ')" "ROLL true 1 ROLL false 1 "
w H 2f6b6b; w J 7a4a2f; d 'hl.dsp.cursor.move({x=1200, y=800})'; sleep 1
hyprctl dispatch 'hl.dsp.focus({workspace="1"})' >/dev/null; for n in 1 2 3 4; do shot 7-down-$n; sleep .15; done; sleep 2.5
hyprctl dispatch 'hl.dsp.focus({workspace="2"})' >/dev/null; for n in 1 2 3 4; do shot 8-up-$n; sleep .15; done; sleep 2.5
ok "down to a lower number, up to a higher one" "$(grep -o 'ROLL true.*' qs.log | tail -2 | tr '\n' ' ')" "ROLL true -1 ROLL true 1 "
shot 9-after
d 'hl.dsp.window.move({workspace="special:scratchpad", follow=false, window="title:^H$"})'; n=$(grep -c 'ROLL true' qs.log)
d 'hl.dsp.workspace.toggle_special("scratchpad")'; sleep 1; d 'hl.dsp.workspace.toggle_special("scratchpad")'; sleep 1
ok "the scratchpad does not roll" "$(grep -c 'ROLL true' qs.log)" "$n"
# A window kept out of screen sharing gives nothing away: its picture is black.
hyprctl eval 'hl.window_rule({match={title="^P$"}, no_screen_share=true})'; hyprctl dispatch 'hl.dsp.focus({workspace="3"})' >/dev/null; sleep 2.5
w P a03020; sleep .5; hover 0; shot 10-private
ok "a window kept out of screen sharing: a black picture" "$(card '[.open, .title, .picture != null]') $(kept P)" '[true,"P",true] 000000'
ok "and one that is not, in its color" "$(kept F)" 6a5a20
echo "events $(cut -d'>' -f1 events.log | sort | uniq -c | tr '\n' ' ')"
ok "the shell is alive, without complaints of ours" "$(kill -0 $Q && echo yes)$(grep -E 'WARN|ERROR' qs.log | grep -F $I | grep -v 'outside of the config folder' | head -5)" yes
echo END
