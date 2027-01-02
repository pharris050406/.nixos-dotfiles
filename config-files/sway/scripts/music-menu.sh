#!/usr/bin/env bash

# music-menu — pick a playlist, album or track in the bar's menu and play it.
# Recently played first. The bar follows mpd by itself (MPRIS).

command -v mpc >/dev/null || { echo "mpc not found"; exit 1; }

HISTFILE="$HOME/.cache/wmenu-music-history"
touch "$HISTFILE" 2>/dev/null

# Position of a URI in the current queue, empty if not queued.
queue_pos() {
  mpc playlist -f '%position%\t%file%' 2>/dev/null \
    | awk -F'\t' -v u="$1" '$2 == u { print $1; exit }'
}

# 1. Fetch current MPD items
CURRENT_ITEMS=$(
  {
    mpc lsplaylists | sed 's/^/Playlist: /'
    mpc list album | grep '\S' | sed 's/^/Album: /'
    mpc listall | awk -F/ '{
      fname = $NF
      sub(/\.[^.]+$/, "", fname)
      artist = (NF >= 2) ? $1 : ""
      if (artist != "") {
        print "Track: " fname " - " artist
      } else {
        print "Track: " fname
      }
    }'
  }
)

# 2. Prune dead entries from HISTFILE, PRESERVING recency order.
#    History is the input, the library is the pattern list — so output
#    order follows HISTFILE (newest first), not MPD's listing order.
if [ -s "$HISTFILE" ]; then
  grep -F -x -f <(printf '%s\n' "$CURRENT_ITEMS") "$HISTFILE" > "$HISTFILE.tmp" 2>/dev/null
  mv -f "$HISTFILE.tmp" "$HISTFILE"
fi

# 3. Combine valid history + current MPD items
SELECTION=$(
  {
    cat "$HISTFILE"
    echo "$CURRENT_ITEMS"
  } | awk 'NF && !seen[$0]++' | MENU_DIM=label "$HOME/.config/quickshell/scripts/menu" -i -p music
)

[ -z "$SELECTION" ] && exit 0

grep -v -F -x "$SELECTION" "$HISTFILE" > "$HISTFILE.tmp" 2>/dev/null
echo "$SELECTION" | cat - "$HISTFILE.tmp" | head -n 20 > "$HISTFILE"
rm -f "$HISTFILE.tmp"

if [[ "$SELECTION" == Playlist:* ]]; then
  NAME="${SELECTION#Playlist: }"
  mpc clear
  mpc load "$NAME"
  mpc play

elif [[ "$SELECTION" == Album:* ]]; then
  NAME="${SELECTION#Album: }"
  mpc clear
  mpc findadd album "$NAME"
  mpc play

elif [[ "$SELECTION" == Track:* ]]; then
  NAME="${SELECTION#Track: }"
  URI=$(mpc listall | awk -F/ -v sel="$NAME" '{
    fname = $NF
    sub(/\.[^.]+$/, "", fname)
    artist = (NF >= 2) ? $1 : ""
    display = (artist != "") ? fname " - " artist : fname
    if (display == sel) {
      print $0
      exit
    }
  }')

  if [ -n "$URI" ]; then
    # Already queued? Jump to it. Otherwise append and jump to the end,
    # so the existing queue survives instead of being wiped.
    POS=$(queue_pos "$URI")
    if [ -n "$POS" ]; then
      mpc play "$POS"
    else
      mpc add "$URI"
      mpc play "$(mpc playlist | wc -l)"
    fi
  fi
fi
