#!/usr/bin/env bash
# clip-menu — clipboard history in the bar's menu; the pick goes back on the
# clipboard, ready to paste.
#
#   clip-menu.sh          pick something
#   clip-menu.sh watch    record what's copied (sway starts this)
#   clip-menu.sh wipe     forget everything
#
# Kept in $XDG_RUNTIME_DIR, which is memory and is gone when you log out.
# Copies that a password manager marks as sensitive aren't recorded, but a
# password copied any other way is: that's what wipe is for.
db=${XDG_RUNTIME_DIR:?}/clip-history

case ${1:-} in
  watch) umask 077; exec wl-paste --watch cliphist -db-path "$db" -max-items 200 store ;;
  wipe)  exec cliphist -db-path "$db" wipe ;;
esac

# "id<TAB>preview", newest first. Previews are cut short, so two long copies
# can look the same: number the repeats, so the pick maps back to one id.
rows=$(cliphist -db-path "$db" -preview-width 300 list |
  awk -F'\t' '{ id = $1; sub(/^[^\t]*\t/, ""); n = ++seen[$0]; print id "\t" $0 (n > 1 ? "  (" n ")" : "") }')

pick=$(printf '%s\n' "$rows" | cut -f2- | "$HOME/.config/quickshell/scripts/menu" -i -p clip) || exit 0
id=$(printf '%s\n' "$rows" | PICK=$pick awk '{ t = $0; sub(/^[^\t]*\t/, "", t) } t == ENVIRON["PICK"] { sub(/\t.*/, ""); print; exit }')
[ -n "$id" ] || exit 0
printf '%s\t' "$id" | cliphist -db-path "$db" decode | wl-copy
