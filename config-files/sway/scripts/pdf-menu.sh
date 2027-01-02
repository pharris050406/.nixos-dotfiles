#!/usr/bin/env bash
# pdf-menu — pick a PDF from ~/Documents in the bar's menu, open it in zathura.
# The ones you opened last come first, then the newest files. Searches every
# subfolder except hidden ones, and looks fresh each time.

docs=$HOME/Documents
hist=${XDG_STATE_HOME:-$HOME/.local/state}/pdf-menu-history
mkdir -p "${hist%/*}"
touch "$hist"

# Paths relative to ~/Documents, newest first, without the ".pdf".
all=$(find "$docs/" -mindepth 1 -name '.*' -prune -o \
        -type f -iname '*.pdf' -printf '%T@ %P\n' 2>/dev/null |
    sort -rn | cut -d' ' -f2- | sed 's/\.pdf$//')

pick=$(
    { grep -Fxf <(printf '%s\n' "$all") "$hist"; printf '%s\n' "$all"; } |
        awk 'NF && !seen[$0]++' |
        MENU_DIM=path "$HOME/.config/quickshell/scripts/menu" -i -p pdf
) || exit 0

file=$docs/$pick.pdf
[ -f "$file" ] || file=$docs/$pick          # kept its extension: "SCAN.PDF"
if [ ! -f "$file" ]; then
    notify-send -a pdf "no such file" "$pick"
    exit 1
fi

{ printf '%s\n' "$pick"; grep -vxF -e "$pick" "$hist"; } | head -n 20 > "$hist.tmp"
mv -f "$hist.tmp" "$hist"

exec zathura -- "$file"
