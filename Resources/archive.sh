#!/bin/bash
# FCP Archiver engine. Copy-only: never changes or deletes the original library.
# Copyright © 2026 Magdy Matbooly
# Uses only tools that ship with macOS (bash, rsync, find, stat, df, du). No downloads needed.
#
# Usage: archive.sh --library /path/Name.fcpbundle --dest /folder [--note "text"]
#                   [--lang en|ar] [--dry-run] [--deep] [--progress-file FILE] [--log]
#                   [--encrypt] [--skip-fonts] [--skip-templates] [--used-only] [--pack]
#                   [--compress store|balanced|smallest]  (balanced and smallest pack into one .dmg)
#                   --unpack IMAGE.dmg --to FOLDER [--on-conflict keep-both|replace]
#                   --unpack-check IMAGE.dmg --to FOLDER  (reads only: says what an unpack would touch)
#                   (password in PA_PASSWORD when encrypted)

LIB=""; DEST=""; NOTE=""; LANGX="en"; DRY=0; DEEP=0; PFILE=""; SHOWLOG=0; MODE=""; ENCRYPT=0; A1=""; A2=""; SKEY=""; SVAL=""; DAYS=30; SKIPF=0; SKIPT=0; USEDT=0; PACK=0; UNPACK=""; TODIR=""; VNAME=""; RESUME=""; ARCHNAME=""; COMPRESS="store"; ONCONFLICT="keep-both"
while [ $# -gt 0 ]; do
  case "$1" in
    --library) LIB="$2"; shift 2;;
    --dest) DEST="$2"; shift 2;;
    --note) NOTE="$2"; shift 2;;
    --video-name) VNAME="$2"; shift 2;;
    --name) ARCHNAME="$2"; shift 2;;
    --lang) LANGX="$2"; shift 2;;
    --dry-run) DRY=1; shift;;
    --deep) DEEP=1; shift;;
    --skip-fonts) SKIPF=1; shift;;
    --skip-templates) SKIPT=1; shift;;
    --used-only) USEDT=1; shift;;
    --pack) PACK=1; shift;;
    --unpack) MODE="unpack"; UNPACK="$2"; shift 2;;
    --unpack-check) MODE="check"; UNPACK="$2"; shift 2;;
    --on-conflict) ONCONFLICT="$2"; shift 2;;
    --compress) COMPRESS="$2"; shift 2;;
    --to) TODIR="$2"; shift 2;;
    --progress-file) PFILE="$2"; shift 2;;
    --log) SHOWLOG=1; shift;;
    --encrypt) ENCRYPT=1; shift;;
    --resume) RESUME="$2"; shift 2;;
    --compare) MODE="compare"; A1="$2"; A2="$3"; shift 3;;
    --remind) MODE="remind"; shift;;
    --days) DAYS="$2"; shift 2;;
    --get-setting) MODE="get"; SKEY="$2"; shift 2;;
    --set-setting) MODE="set"; SKEY="$2"; SVAL="$3"; shift 3;;
    *) echo "unknown option: $1" >&2; exit 2;;
  esac
done

case "$COMPRESS" in store|balanced|smallest) ;; *) COMPRESS="store";; esac
case "$ONCONFLICT" in replace) ;; *) ONCONFLICT="keep-both";; esac
# Compression only exists inside one image, so asking for it turns packing on.
if [ "$COMPRESS" != "store" ]; then PACK=1; fi

HOME_DIR="${HOME:-/tmp}"
LOGFILE="$HOME_DIR/Documents/Project Archiver Log.txt"

# ---------- messages ----------
m() {
  if [ "$LANGX" = "ar" ]; then
    case "$1" in
      title) echo "أرشيف المشروع";;
      lib) echo "المكتبة";;
      dest) echo "مكان الحفظ";;
      size) echo "الحجم المتوقع";;
      free) echo "المساحة الفارغة";;
      files) echo "عدد الملفات";;
      links) echo "وسائط مرتبطة ستُنسخ داخل المكتبة";;
      missing) echo "وسائط ناقصة (Missing)";;
      nomiss) echo "لا توجد وسائط ناقصة";;
      fonts) echo "الخطوط المخصصة";;
      templ) echo "قوالب Motion";;
      usedt) echo "قوالب Motion التي يستخدمها المشروع";;
      skipped) echo "ما يُتخطّى (ملفات العرض والوسائط الوكيلة والمحسّنة، وتُنشأ من جديد)";;
      nospace) echo "المساحة غير كافية. اختر مكاناً آخر.";;
      dry) echo "هذا فحص فقط، ولم يُنسخ شيء.";;
      done) echo "اكتمل الأرشيف";;
      resuming) echo "يُستأنف الأرشفة من حيث توقفت (تُتخطى الملفات المنسوخة سابقاً)";;
      interrupted) echo "توقف النسخ قبل أن يكتمل (فُصل القرص أو نفدت المساحة؟). الأرشيف الجزئي محفوظ. شغّل التطبيق واضغط استئناف.";;
      noresume) echo "لم أجد الأرشيف الجزئي لأستأنف منه";;
      verify) echo "التحقق: نُسخت كل الملفات بالحجم نفسه";;
      verifybad) echo "تحذير: ملفات حجمها مختلف أو ناقصة";;
      folder) echo "المجلد";;
      nolib) echo "تعذّر العثور على المكتبة. يجب أن تكون ملفاً بامتداد fcpbundle.";;
      destin) echo "مكان الحفظ داخل المكتبة نفسها. اختر مكاناً آخر.";;
      note) echo "ملاحظة";;
      packed) echo "جُمع في ملف واحد";;
      packfail) echo "فشل التجميع، وبقي المجلد العادي";;
      unpacked) echo "فُكّ في";;
      badopen) echo "تعذّر فتح الملف (هل كلمة السر خاطئة؟)";;
      nomac) echo "يتطلب macOS";;
      *) echo "$1";;
    esac
  else
    case "$1" in
      title) echo "Project Archive";;
      lib) echo "Library";;
      dest) echo "Save location";;
      size) echo "Expected size";;
      free) echo "Free space";;
      files) echo "Files";;
      links) echo "Linked media to be copied into the library";;
      missing) echo "Missing media";;
      nomiss) echo "No missing media";;
      fonts) echo "Custom fonts";;
      templ) echo "Motion templates";;
      usedt) echo "Motion templates used by the project";;
      skipped) echo "Skipped (render, proxy and optimized files, Final Cut rebuilds them)";;
      nospace) echo "Not enough free space. Pick another location.";;
      dry) echo "This was a check only. Nothing was copied.";;
      done) echo "Archive finished";;
      resuming) echo "Resuming from where it stopped (files already copied are skipped)";;
      interrupted) echo "The copy stopped before it finished (drive unplugged or out of space?). The partial archive is kept. Open the app and press Resume.";;
      noresume) echo "The partial archive to resume from was not found";;
      verify) echo "Verification: every file copied with the same size";;
      verifybad) echo "Warning: some files differ in size or are missing";;
      folder) echo "Folder";;
      nolib) echo "Library not found. It must be a .fcpbundle file.";;
      destin) echo "The save location is inside the library itself. Pick another one.";;
      note) echo "Note";;
      packed) echo "Packed into one file";;
      packfail) echo "Packing failed, plain folder kept";;
      unpacked) echo "Unpacked to";;
      badopen) echo "Could not open the image (wrong password?)";;
      nomac) echo "Needs macOS";;
      *) echo "$1";;
    esac
  fi
}

progress() { [ -n "$PFILE" ] && echo "$1" > "$PFILE"; }
fail() { echo "$1"; progress "FAILED"; exit 1; }

# Step timing: each stage line also records how long the step before it took (printed at the end).
STAGE_NOW=""; STAGE_T0=$SECONDS; TIMING=""
stage() {
  if [ -n "$STAGE_NOW" ]; then TIMING="$TIMING $STAGE_NOW=$((SECONDS - STAGE_T0))s"; fi
  STAGE_NOW="$1"; STAGE_T0=$SECONDS
  echo "STAGE=$1"
}
fsize() { # size in bytes, following symlinks
  if [ "$(uname)" = "Darwin" ]; then stat -L -f%z "$1" 2>/dev/null; else stat -L -c%s "$1" 2>/dev/null; fi
}
hashf() { if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1; else sha256sum "$1" | cut -d' ' -f1; fi; }
mb() { awk -v k="$1" 'BEGIN{ if (k>=1048576) printf "%.1f GB", k/1048576; else printf "%.0f MB", k/1024 }'; }

if [ "$SHOWLOG" = 1 ]; then
  [ -f "$LOGFILE" ] && cat "$LOGFILE" || echo "(empty)"
  exit 0
fi


SETDIR="$HOME_DIR/Library/Application Support/Project Archiver"; SETFILE="$SETDIR/settings"
if [ "$MODE" = "get" ]; then [ -f "$SETFILE" ] && grep "^$SKEY=" "$SETFILE" | tail -n 1 | cut -d= -f2-; exit 0; fi
if [ "$MODE" = "set" ]; then
  mkdir -p "$SETDIR"; [ -f "$SETFILE" ] && grep -v "^$SKEY=" "$SETFILE" > "$SETFILE.new"; echo "$SKEY=$SVAL" >> "$SETFILE.new"; mv "$SETFILE.new" "$SETFILE"; exit 0
fi
if [ "$MODE" = "check" ]; then
  # Read-only: attach the image, say where it would go and which files there would be replaced,
  # then detach. Nothing is copied and nothing is written, so the app can ask before a restore.
  [ -f "$UNPACK" ] || { echo "CHECK_ERROR=image not found"; progress "FAILED"; exit 2; }
  [ -d "$TODIR" ] || { echo "CHECK_ERROR=destination folder not found"; progress "FAILED"; exit 2; }
  command -v hdiutil >/dev/null 2>&1 || { echo "CHECK_ERROR=hdiutil not found (macOS only)"; progress "FAILED"; exit 2; }
  MP="$(mktemp -d "${TMPDIR:-/tmp}/pa_chk.XXXXXX")"
  if [ -n "$PA_PASSWORD" ]; then
    printf '%s' "$PA_PASSWORD" | hdiutil attach -readonly -nobrowse -noverify -stdinpass -mountpoint "$MP" "$UNPACK" >/dev/null 2>"$MP.err" || RC=1
  else
    hdiutil attach -readonly -nobrowse -noverify -mountpoint "$MP" "$UNPACK" >/dev/null 2>"$MP.err" || RC=1
  fi
  if [ "${RC:-0}" = 1 ]; then echo "$(m badopen)"; head -n 3 "$MP.err"; rm -f "$MP.err"; rmdir "$MP" 2>/dev/null; progress "FAILED"; exit 3; fi
  rm -f "$MP.err"
  NAME="$(basename "$UNPACK" .dmg)"; TARGET="$(cd "$TODIR" && pwd -P)/$NAME"
  NEEDU=$(du -sk "$MP" 2>/dev/null | cut -f1); FREEU=$(df -k "$TODIR" | awk 'NR==2{print $4}')
  echo "UNPACK_TARGET=$TARGET"
  echo "NEED_KB=${NEEDU:-0}"; echo "FREE_KB=${FREEU:-0}"
  NDIFF=0
  if [ -d "$TARGET" ]; then
    LIST="$(mktemp "${TMPDIR:-/tmp}/pa_chklist.XXXXXX")"
    rsync -an --itemize-changes --exclude ".fseventsd" --exclude ".Spotlight-V100" --exclude ".Trashes" --exclude ".DS_Store" "$MP/" "$TARGET/" 2>/dev/null > "$LIST"
    # ">f+++++++++" is a file the destination does not have yet. Any other ">f" line is a file
    # that is already there and differs, so it is the one the restore would replace.
    NDIFF=$(awk '/^>f/ && $1 != ">f+++++++++" { c++ } END { print c+0 }' "$LIST")
    awk '/^>f/ && $1 != ">f+++++++++" { print "CONFLICT=" $2 }' "$LIST" | head -n 50
    rm -f "$LIST"
  fi
  echo "CONFLICTS=$NDIFF"
  hdiutil detach "$MP" >/dev/null 2>&1 || hdiutil detach -force "$MP" >/dev/null 2>&1
  rmdir "$MP" 2>/dev/null
  echo "CHECK_DONE=1"; progress "DONE"; exit 0
fi
if [ "$MODE" = "unpack" ]; then
  [ -f "$UNPACK" ] || { echo "image not found: $UNPACK"; progress "FAILED"; exit 2; }
  [ -d "$TODIR" ] || { echo "destination folder not found: $TODIR"; progress "FAILED"; exit 2; }
  command -v hdiutil >/dev/null 2>&1 || { echo "hdiutil not found (macOS only)"; progress "FAILED"; exit 2; }
  MP="$(mktemp -d "${TMPDIR:-/tmp}/pa_mnt.XXXXXX")"
  if [ -n "$PA_PASSWORD" ]; then
    printf '%s' "$PA_PASSWORD" | hdiutil attach -readonly -nobrowse -noverify -stdinpass -mountpoint "$MP" "$UNPACK" >/dev/null 2>"$MP.err" || RC=1
  else
    hdiutil attach -readonly -nobrowse -noverify -mountpoint "$MP" "$UNPACK" >/dev/null 2>"$MP.err" || RC=1
  fi
  if [ "${RC:-0}" = 1 ]; then echo "$(m badopen)"; head -n 3 "$MP.err"; rm -f "$MP.err"; rmdir "$MP" 2>/dev/null; progress "FAILED"; exit 3; fi
  rm -f "$MP.err"
  NAME="$(basename "$UNPACK" .dmg)"; DESTU="$(cd "$TODIR" && pwd -P)/$NAME"
  NEEDU=$(du -sk "$MP" 2>/dev/null | cut -f1); FREEU=$(df -k "$TODIR" | awk 'NR==2{print $4}')
  if [ "${FREEU:-0}" -lt $((NEEDU + NEEDU/20 + 10240)) ]; then
    echo "$(m nospace)"; hdiutil detach "$MP" >/dev/null 2>&1; rmdir "$MP" 2>/dev/null; progress "FAILED"; exit 3
  fi
  # keep-both: the archive lands in a folder of its own, next to whatever is already there.
  # replace: the files that are already there are replaced by the archive's copies, and nothing
  # else in that folder is removed (no delete, so files the archive does not carry stay).
  if [ "$ONCONFLICT" = "replace" ]; then
    mkdir -p "$DESTU" || { hdiutil detach "$MP" >/dev/null 2>&1; progress "FAILED"; exit 1; }
  else
    [ ! -e "$DESTU" ] || DESTU="${DESTU}_$(date +%H%M%S)"
    mkdir -p "$DESTU" || { hdiutil detach "$MP" >/dev/null 2>&1; progress "FAILED"; exit 1; }
  fi
  progress "0 1"
  rsync -a --exclude ".fseventsd" --exclude ".Spotlight-V100" --exclude ".Trashes" --exclude ".DS_Store" "$MP/" "$DESTU/" 2>"$DESTU.err"; RS=$?
  hdiutil detach "$MP" >/dev/null 2>&1 || hdiutil detach -force "$MP" >/dev/null 2>&1
  rmdir "$MP" 2>/dev/null
  if [ "$RS" -ne 0 ]; then echo "Copy out failed (code $RS)"; head -n 3 "$DESTU.err"; rm -f "$DESTU.err"; progress "FAILED"; exit 1; fi
  rm -f "$DESTU.err"
  echo "$(m unpacked): $DESTU"; echo "OUT_PATH=$DESTU"; progress "DONE"; exit 0
fi
if [ "$MODE" = "compare" ]; then
  A1="${A1%/}"; A2="${A2%/}"
  for a in "$A1" "$A2"; do [ -d "$a/Library" ] || { echo "not an archive folder: $a"; exit 2; }
    ( cd "$a" && find Library Fonts "Motion Templates" -type f ! -name .DS_Store 2>/dev/null | while IFS= read -r f; do
        if [ "$(uname)" = "Darwin" ]; then z=$(stat -f%z "$f"); else z=$(stat -c%s "$f"); fi; printf '%s\t%s\n' "$f" "$z"; done | sort ) > "/tmp/pa_cmp_$$_$(basename "$a")"
  done
  F1="/tmp/pa_cmp_$$_$(basename "$A1")"; F2="/tmp/pa_cmp_$$_$(basename "$A2")"
  # strip the library folder name so two archives of the same project line up
  norm() { sed -E 's#^Library/[^/]*\.fcpbundle/#Library/#' "$1" | sort; }
  norm "$F1" > "$F1.n"; norm "$F2" > "$F2.n"
  echo "Compare: $(basename "$A1")  <>  $(basename "$A2")"
  echo "--- only in first:";  cut -f1 "$F1.n" | sort > "$F1.p"; cut -f1 "$F2.n" | sort > "$F2.p"; comm -23 "$F1.p" "$F2.p" | head -n 100
  echo "--- only in second:"; comm -13 "$F1.p" "$F2.p" | head -n 100
  echo "--- same name, different size:"
  join -t "$(printf '\t')" "$F1.n" "$F2.n" | awk -F'\t' '$2!=$3{print $1"  ("$2" -> "$3" bytes)"}' | head -n 100
  echo "--- identical files: $(join -t "$(printf '\t')" "$F1.n" "$F2.n" | awk -F'\t' '$2==$3' | wc -l | tr -d ' ')"
  rm -f /tmp/pa_cmp_$$_*; exit 0
fi
if [ "$MODE" = "remind" ]; then
  # find libraries in ~/Movies and warn when none of their archives is newer than DAYS days
  found=0
  find "$HOME_DIR/Movies" -maxdepth 3 -name "*.fcpbundle" 2>/dev/null | while IFS= read -r l; do
    n="$(basename "$l" .fcpbundle)"
    last=$(grep -F "$(printf '\t%s\t' "$n")" "$LOGFILE" 2>/dev/null | tail -n 1 | cut -f1 | cut -c1-10)
    if [ -z "$last" ]; then echo "NO_ARCHIVE $n"
    else
      if [ "$(uname)" = "Darwin" ]; then age=$(( ( $(date +%s) - $(date -j -f %Y-%m-%d "$last" +%s) ) / 86400 )); else age=$(( ( $(date +%s) - $(date -d "$last" +%s) ) / 86400 )); fi
      [ "$age" -gt "$DAYS" ] && echo "OLD_ARCHIVE $n ${age}d"
    fi
  done
  exit 0
fi

LIB="${LIB%/}"
[ -d "$LIB" ] && case "$LIB" in *.fcpbundle) ;; *) fail "$(m nolib)";; esac
[ -d "$LIB" ] || fail "$(m nolib)"
[ -n "$DEST" ] || fail "no destination"
DEST="${DEST%/}"
[ -d "$DEST" ] || fail "destination folder not found: $DEST"
LIBABS="$(cd "$LIB" && pwd -P)"; DESTABS="$(cd "$DEST" && pwd -P)"
case "$DESTABS/" in "$LIBABS"/*) fail "$(m destin)";; esac

LIBNAME="$(basename "$LIB" .fcpbundle)"
STAMP="$(date +%Y-%m-%d_%H%M%S)"
# Optional archive name: used for the folder and the .dmg. Slashes and colons become dashes.
ARCHSAFE="$(printf '%s' "$ARCHNAME" | tr '/:\\' '---' | sed 's/^[ .-]*//; s/[ .-]*$//' | cut -c1-80)"
BASE="${ARCHSAFE:-$LIBNAME}"
OUT="$DESTABS/${BASE}_${STAMP}"
stage precheck
if [ -n "$RESUME" ]; then
  [ -d "$RESUME/Library" ] || fail "$(m noresume)"
  OUT="${RESUME%/}"
fi

EXCL_DIRS="Render Files|Transcoded Media|Analysis Files"
FONTS_SRC="$HOME_DIR/Library/Fonts"
TEMPL1="$HOME_DIR/Movies/Motion Templates.localized"
TEMPL2="$HOME_DIR/Movies/Motion Templates"

# ---------- scan ----------
TMP="$(mktemp -d "${TMPDIR:-/tmp}/pa.XXXXXX")"; trap 'rm -rf "$TMP"' EXIT
: > "$TMP/exclude"; : > "$TMP/missing"; : > "$TMP/links"

echo "/.DS_Store" >> "$TMP/exclude"; echo ".DS_Store" >> "$TMP/exclude"
mkdir -p "$TMP/none"
# excluded folders (anywhere in the library)
find "$LIB" -type d \( -name "Render Files" -o -name "Transcoded Media" -o -name "Analysis Files" \) -prune -print > "$TMP/exdirs"
while IFS= read -r d; do
  rel="${d#$LIB/}"
  echo "/$rel/" | sed 's/[][*?\\]/\\&/g' >> "$TMP/exclude"
done < "$TMP/exdirs"

# linked media: symlinks that point outside the bundle's skipped folders
find "$LIB" \( -name "Render Files" -o -name "Transcoded Media" -o -name "Analysis Files" \) -prune -o -type l -print > "$TMP/allinks"
NLINKS=0; NMISS=0
while IFS= read -r l; do
  [ -n "$l" ] || continue
  if [ -e "$l" ]; then NLINKS=$((NLINKS+1)); echo "$l" >> "$TMP/links"
  else NMISS=$((NMISS+1)); echo "$l" >> "$TMP/missing"
       echo "/${l#$LIB/}" | sed 's/[][*?\\]/\\&/g' >> "$TMP/exclude"; fi
done < "$TMP/allinks"

# size: added up below from the exact list of files that will be copied
FONTK=0
if [ "$SKIPF" != 1 ] && [ -d "$FONTS_SRC" ]; then FONTK=$(du -sk "$FONTS_SRC" 2>/dev/null | cut -f1); FONTK=${FONTK:-0}; fi

# ---------- detect which Motion templates and FxPlug plug-ins the project uses ----------
# Effect uids live in the library databases (.fcpevent / .flexolibrary, SQLite):
#   ~/Titles.localized/Cat/Name/Name.moti          a user Motion template (~ = Motion Templates root)
#   /Library/Application Support/Final Cut Pro/Templates.localized/...   a system-wide template
#   .../Titles.localized/...                       a built-in FCP template (ships with FCP, never copied)
#   FxPlug:UUID                                    a native plug-in
USEDLIST="$TMP/usedtpl"; : > "$USEDLIST"
: > "$TMP/fxuids"
TALL=0
if [ "$USEDT" = 1 ] && [ "$SKIPT" != 1 ] && command -v strings >/dev/null 2>&1; then
  SYSROOT="${FCP_SYS_ROOT:-/Library/Application Support/Final Cut Pro}"
  find "$LIB" \( -name "*.fcpevent" -o -name "*.flexolibrary" \) -print 2>/dev/null | while IFS= read -r db; do
    if [ -d "$db" ]; then find "$db" -type f 2>/dev/null; else printf '%s\n' "$db"; ls -1 "$db"-wal "$db"-shm 2>/dev/null; fi
  done > "$TMP/dbfiles"
  : > "$TMP/uids"
  # The pre-archive check already read these databases. Reuse its result when none of the
  # database files changed (same path, size and modified time). Otherwise read them again.
  if [ "$(uname)" = "Darwin" ]; then STATFP='stat -f %N|%z|%m'; else STATFP='stat -c %n|%s|%Y'; fi
  DBFP="$(tr '\n' '\0' < "$TMP/dbfiles" | xargs -0 $STATFP 2>/dev/null | cksum)"
  TPLCACHE="${TMPDIR:-/tmp}/pa-tplcache-$(printf '%s' "$LIBABS" | cksum | cut -d' ' -f1)"
  if [ -f "$TPLCACHE/fp" ] && [ "$(cat "$TPLCACHE/fp" 2>/dev/null)" = "$DBFP" ] && [ -f "$TPLCACHE/uids" ] && [ -f "$TPLCACHE/fxuids" ]; then
    cp "$TPLCACHE/uids" "$TMP/uids"; cp "$TPLCACHE/fxuids" "$TMP/fxuids"
  else
    while IFS= read -r f; do
      { strings -a "$f" 2>/dev/null || strings "$f" 2>/dev/null; } > "$TMP/strings.out"
      grep -oE '(~|/)[^"<>]*\.(moti|motr|moef|motn)' "$TMP/strings.out" >> "$TMP/uids"
      grep -oE 'FxPlug:[A-Fa-f0-9-]{36}' "$TMP/strings.out" >> "$TMP/fxuids"
    done < "$TMP/dbfiles"
    sort -u "$TMP/uids" -o "$TMP/uids" 2>/dev/null
    sort -u "$TMP/fxuids" -o "$TMP/fxuids" 2>/dev/null
    if mkdir -p "$TPLCACHE" 2>/dev/null; then
      cp "$TMP/uids" "$TPLCACHE/uids" 2>/dev/null; cp "$TMP/fxuids" "$TPLCACHE/fxuids" 2>/dev/null
      printf '%s' "$DBFP" > "$TPLCACHE/fp" 2>/dev/null
    fi
  fi
  while IFS= read -r u; do
    [ -n "$u" ] || continue
    case "$u" in
      "~"/*)
        rel="${u#"~"/}"
        for r in "$TEMPL1" "$TEMPL2"; do
          if [ -f "$r/$rel" ]; then
            d="$(dirname "$rel")"
            printf '%s/%s\t%s\n' "$r" "$d" "$d" >> "$USEDLIST"
            break
          fi
        done
        ;;
      "/Library/Application Support/Final Cut Pro/"*)
        rel="${u#/Library/Application Support/Final Cut Pro/}"
        if [ -f "$SYSROOT/$rel" ]; then
          d="$(dirname "$rel")"
          printf '%s/%s\tsystem/%s\n' "$SYSROOT" "$d" "$d" >> "$USEDLIST"
        fi
        ;;
    esac
  done < "$TMP/uids"
  sort -u "$USEDLIST" -o "$USEDLIST"
fi
if [ "$USEDT" = 1 ] && [ ! -s "$USEDLIST" ]; then TALL=1; fi   # nothing found: fall back to copying all
NUSED=$(wc -l < "$USEDLIST" | tr -d ' ')

TEMPK=0
if [ "$SKIPT" != 1 ]; then
  if [ "$USEDT" = 1 ] && [ "$TALL" = 0 ]; then
    while IFS="$(printf '\t')" read -r src dst; do
      [ -n "$src" ] || continue
      k=$(du -skL "$src" 2>/dev/null | cut -f1); TEMPK=$((TEMPK + ${k:-0}))
    done < "$USEDLIST"
  else
    for t in "$TEMPL1" "$TEMPL2"; do if [ -d "$t" ]; then k=$(du -skL "$t" 2>/dev/null | cut -f1); TEMPK=$((TEMPK + ${k:-0})); fi; done
  fi
fi
rsync -anLv --exclude-from="$TMP/exclude" "$LIB/" "$TMP/none/" 2>/dev/null | grep -v '/$' | grep -v '^$' | grep -v -e '^sending ' -e '^sent ' -e '^total size' -e '^building ' -e '^created ' > "$TMP/filelist"
NFILES=$(wc -l < "$TMP/filelist" | tr -d ' ')

# expected size in KB: the exact files rsync will copy, links followed. Counting the
# copy list itself (not library-minus-skipped-folders) can never go negative, even
# when folders inside the bundle share files with the skipped folders.
if [ "$(uname)" = "Darwin" ]; then STATZ='stat -L -f%z'; else STATZ='stat -L -c %s'; fi
TOTB=$(cd "$LIB" && tr '\n' '\0' < "$TMP/filelist" | xargs -0 $STATZ 2>/dev/null | awk '{s+=$1} END{print s+0}')
TOTK=$(( (${TOTB:-0} + 1023) / 1024 ))

NEEDK=$((TOTK + FONTK + TEMPK))
NEEDCHK=$NEEDK
if [ "$PACK" = 1 ] || [ "$ENCRYPT" = 1 ]; then NEEDCHK=$((NEEDK * 2)); fi   # folder and image exist together for a moment
FREEK=$(df -k "$DESTABS" | awk 'NR==2{print $4}')
if [ -n "$RESUME" ]; then   # what is already copied does not need space again
  EXISTK=$(du -sk "$OUT" 2>/dev/null | cut -f1)
  NEEDCHK=$((NEEDCHK - ${EXISTK:-0})); [ "$NEEDCHK" -gt 0 ] || NEEDCHK=0
fi

report_head() {
  echo "$(m title)"
  echo "$(m lib): $LIBNAME"
  echo "$(m dest): $DESTABS"
  echo "$(m size): $(mb $NEEDK)   ($(m fonts): $(mb $FONTK), $(m templ): $(mb $TEMPK))"
  echo "$(m free): $(mb ${FREEK:-0})"
  echo "$(m files): $NFILES"
  echo "$(m links): $NLINKS"
  if [ "$USEDT" = 1 ] && [ "$SKIPT" != 1 ]; then echo "$(m usedt): $NUSED"; fi
  if [ "$NMISS" -gt 0 ]; then
    echo "$(m missing): $NMISS"
    head -n 10 "$TMP/missing" | while IFS= read -r x; do echo "  - ${x#$LIB/}"; done
  else echo "$(m nomiss)"; fi
  echo "$(m skipped)"
  if [ "$DRY" = 1 ]; then
    # machine-readable lines for the app (the pre-archive check)
    echo "PRE_SIZE_KB=$NEEDK"; echo "PRE_NEED_KB=$NEEDCHK"; echo "PRE_FREE_KB=${FREEK:-0}"
    echo "PRE_FILES=$NFILES"; echo "PRE_LINKS=$NLINKS"; echo "PRE_MISSING=$NMISS"
    head -n 10 "$TMP/missing" | while IFS= read -r x; do echo "PRE_MISSING_ITEM=${x#$LIB/}"; done
    echo "PRE_DONE=1"
  fi
}

if [ "${FREEK:-0}" -lt $((NEEDCHK + NEEDCHK/20 + 10240)) ]; then
  report_head; echo; echo "$(m nospace)"; progress "FAILED"; exit 3
fi

if [ "$DRY" = 1 ]; then report_head; echo; echo "$(m dry)"; exit 0; fi

# ---------- copy ----------
mkdir -p "$OUT/Library" "$OUT/Fonts" "$OUT/Motion Templates" "$OUT/Documents" || fail "cannot create $OUT"
echo "OUT_PARTIAL=$OUT"
if [ -n "$RESUME" ]; then
  echo "$(m resuming)"
  # leftovers of the file that was being copied when it stopped (only inside the archive copy)
  find "$OUT/Library" -type f -name '.*.[A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9]' -delete 2>/dev/null
fi
stage copy
progress "0 $NFILES"
rsync -aL -v --exclude-from="$TMP/exclude" "$LIB/" "$OUT/Library/$LIBNAME.fcpbundle/" 2>"$TMP/rsync.err" | grep -v '/$' | grep -v '^$' | grep -v -e '^sending ' -e '^sent ' -e '^total size' -e '^building ' -e '^created ' | awk -v pf="$PFILE" -v tot="$NFILES" '{n++; if (pf!="" && n%5==0) { print n" "tot > pf; close(pf) } }'
RSYNC_RC=${PIPESTATUS[0]}
STOPPED=0
if [ "$RSYNC_RC" -ne 0 ]; then
  # 23 and 24 mean some files could not be read or vanished: that is reported by the check below.
  if [ "$RSYNC_RC" -ne 23 ] && [ "$RSYNC_RC" -ne 24 ]; then STOPPED=1; fi
  # The destination vanished or is full: stop and keep what was copied.
  if ! { touch "$OUT/.pa-probe" 2>/dev/null && rm -f "$OUT/.pa-probe"; }; then STOPPED=1; fi
  [ "$(df -k "$DESTABS" 2>/dev/null | awk 'NR==2{print $4}')" -ge 10240 ] 2>/dev/null || STOPPED=1
fi
if [ "$STOPPED" = 1 ]; then
  echo "$(m interrupted)"; head -n 3 "$TMP/rsync.err"
  echo "OUT_PARTIAL=$OUT"; progress "FAILED"; exit 5
fi
stage extras
[ "$SKIPF" = 1 ] || [ ! -d "$FONTS_SRC" ] || rsync -a "$FONTS_SRC/" "$OUT/Fonts/"
if [ "$SKIPT" != 1 ]; then
  if [ "$USEDT" = 1 ] && [ "$TALL" = 0 ]; then
    while IFS="$(printf '\t')" read -r src dst; do
      [ -n "$src" ] || continue
      mkdir -p "$OUT/Motion Templates/$(dirname "$dst")"
      rsync -aL "$src/" "$OUT/Motion Templates/$dst/"
    done < "$USEDLIST"
  else
    [ ! -d "$TEMPL1" ] || rsync -aL "$TEMPL1/" "$OUT/Motion Templates/"
    [ ! -d "$TEMPL2" ] || rsync -aL "$TEMPL2/" "$OUT/Motion Templates/"
  fi
fi

# ---------- verify ----------
stage verify
BAD=0; CHECKED=0
cd "$LIB" || exit 1
# Sizes of the source and the copy come from one stat run each (not one process per file).
# Same rule as before: a file in the list that is a file in the library must exist in the copy
# with the same size (and the same SHA-256 when Deep check is on).
if [ "$(uname)" = "Darwin" ]; then STATNAME='stat -L -f %z|%N'; else STATNAME='stat -L -c %s|%n'; fi
tr '\n' '\0' < "$TMP/filelist" | xargs -0 $STATNAME 2>/dev/null > "$TMP/vsrc"
( cd "$OUT/Library/$LIBNAME.fcpbundle" 2>/dev/null && tr '\n' '\0' < "$TMP/filelist" | xargs -0 $STATNAME 2>/dev/null ) > "$TMP/vdst"
awk -v bad="$TMP/bad" -v okf="$TMP/vok" '
  function nm(l) { return substr(l, index(l, "|") + 1) }
  function sz(l) { return substr(l, 1, index(l, "|") - 1) }
  FNR==NR { d[nm($0)] = sz($0); next }
  { n++; k = nm($0); if (!(k in d) || d[k] != sz($0)) { b++; print k >> bad } else { print k >> okf } }
  END { print n+0, b+0 > "/dev/stderr" }' "$TMP/vdst" "$TMP/vsrc" 2> "$TMP/vcount"
read -r CHECKED BAD < "$TMP/vcount"; CHECKED=${CHECKED:-0}; BAD=${BAD:-0}
if [ "$DEEP" = 1 ] && [ -s "$TMP/vok" ]; then
  if command -v shasum >/dev/null 2>&1; then HASHCMD='shasum -a 256'; else HASHCMD='sha256sum'; fi
  ( cd "$LIB" && tr '\n' '\0' < "$TMP/vok" | xargs -0 -n 40 -P 4 $HASHCMD 2>/dev/null ) > "$TMP/hsrc"
  ( cd "$OUT/Library/$LIBNAME.fcpbundle" && tr '\n' '\0' < "$TMP/vok" | xargs -0 -n 40 -P 4 $HASHCMD 2>/dev/null ) > "$TMP/hdst"
  awk -v bad="$TMP/bad" '
    function nm(l) { return substr(l, index(l, " ") + 2) }
    function hs(l) { return substr(l, 1, index(l, " ") - 1) }
    FNR==NR { d[nm($0)] = hs($0); next }
    { k = nm($0); if (!(k in d) || d[k] != hs($0)) { b++; print k >> bad } }
    END { print b+0 }' "$TMP/hdst" "$TMP/hsrc" > "$TMP/hcount"
  BAD=$((BAD + $(cat "$TMP/hcount")))
fi

# ---------- documents ----------
stage report
FCPV="$(defaults read "/Applications/Final Cut Pro.app/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo unknown)"
MACV="$(sw_vers -productVersion 2>/dev/null || uname -sr)"
{
  echo "FCP Archiver manifest"
  echo "Date: $(date '+%Y-%m-%d %H:%M')"
  echo "Library: $LIBNAME"
  echo "Final Cut Pro version: $FCPV"
  echo "macOS: $MACV"
  [ -n "$NOTE" ] && echo "Note: $NOTE"
  echo "Files in library copy: $NFILES, linked media copied inside: $NLINKS, missing media: $NMISS"
  echo "Compression: $COMPRESS"
  echo "Size: $(mb $NEEDK)"
  echo
  echo "Events:"; ls -1 "$LIB" | grep -v -e '^__' -e '\.plist$' -e '\.flexolibrary$' | sed 's/^/  - /'
  echo
  echo "Missing media:"; if [ "$NMISS" -gt 0 ]; then sed "s|^$LIB/|  - |" "$TMP/missing"; else echo "  none"; fi
  echo
  echo "Custom fonts copied:"; if [ "$SKIPF" = 1 ]; then echo "  (not included)"; else ls -1 "$OUT/Fonts" 2>/dev/null | sed 's/^/  - /'; fi
  echo
  if [ "$USEDT" = 1 ] && [ "$TALL" = 0 ]; then
    echo "Motion templates copied (only the ones this project uses):"
    cut -f2 "$USEDLIST" | sed 's/^/  - /'
  else
    if [ "$USEDT" = 1 ]; then echo "Motion templates copied (used-template detection found nothing, so ALL were copied):"; else echo "Motion template folders copied (includes any paid packs):"; fi
    for c in "$OUT/Motion Templates"/*; do [ -d "$c" ] && { echo "  $(basename "$c"):"; ls -1 "$c" | sed 's/^/    - /'; }; done
  fi
  echo
  echo "FxPlug plug-ins THIS PROJECT uses (NOT copied, install again on a new Mac):"
  if [ -s "$TMP/fxuids" ]; then
    while IFS= read -r uuid; do
      uid="${uuid#FxPlug:}"; name=""
      for pdir in "/Library/Plug-Ins/FxPlug" "$HOME_DIR/Library/Plug-Ins/FxPlug"; do
        [ -d "$pdir" ] || continue
        for plug in "$pdir"/*.fxplug "$pdir"/*.bundle; do
          [ -e "$plug" ] || continue
          if command -v defaults >/dev/null 2>&1; then
            if defaults read "$plug/Contents/Info" ProPlugPlugInList 2>/dev/null | grep -qi "$uid"; then name="$(basename "$plug")"; fi
          fi
        done
      done
      if [ -n "$name" ]; then echo "  - $name ($uid)"; else echo "  - $uid"; fi
    done < "$TMP/fxuids"
  else
    echo "  none detected (or detection unavailable)"
  fi
  echo
  echo "FxPlug plug-ins installed on the source Mac:"
  for p in "/Library/Plug-Ins/FxPlug" "$HOME_DIR/Library/Plug-Ins/FxPlug"; do [ -d "$p" ] && ls -1 "$p" | sed 's/^/  - /'; done
} > "$OUT/Documents/manifest.txt"

{
  echo "ARCHIVE NOTES"
  echo
  echo "Video name: ${VNAME:-$LIBNAME}"
  echo "Library: $LIBNAME.fcpbundle"
  echo "Archived on: $(date '+%Y-%m-%d %H:%M')"
  echo "Final Cut Pro version: $FCPV"
  echo "macOS: $MACV"
  echo "Size: $(mb $NEEDK)"
  echo "Missing media when archived: $NMISS"
  [ -n "$NOTE" ] && echo "Note: $NOTE"
} > "$OUT/Documents/ARCHIVE_NOTES.txt"

cat > "$OUT/Documents/HOW_TO_RESTORE.txt" <<'EOT'
HOW TO RESTORE / كيفية الاستعادة

English
1. Install the fonts: open the Fonts folder, select all, double click, Install in Font Book (or copy them to ~/Library/Fonts).
2. Copy the contents of the "Motion Templates" folder into ~/Movies/Motion Templates.localized (merge folders if asked).
3. Install any paid plug-ins listed in manifest.txt (they are not copied). A folder named "system" inside Motion Templates belongs in /Library/Application Support/Final Cut Pro/Templates.localized, which needs the Mac password.
4. (If the archive is one .dmg file, use Unpack in Project Archiver, or open the .dmg and copy the folder out first, because an opened .dmg is read-only.) Double click the .fcpbundle inside the Library folder. Final Cut opens the project. Media is inside the library.
5. If Final Cut is older than the one in manifest.txt, update it first.

عربي
1. ثبّت الخطوط: افتح مجلد Fonts، وحدّد الكل، ثم انقر نقراً مزدوجاً، ثم Install في Font Book.
2. انسخ محتوى مجلد Motion Templates إلى ~/Movies/Motion Templates.localized (ادمج المجلدات إن سُئلت).
3. ثبّت الإضافات المدفوعة المذكورة في manifest.txt (لا تُنسخ). المجلد المسمى system داخل Motion Templates مكانه /Library/Application Support/Final Cut Pro/Templates.localized، ويتطلب كلمة سر جهاز Mac.
4. (إن كان الأرشيف ملف dmg واحداً: استخدم Unpack في التطبيق، أو افتحه وانسخ المجلد إلى الخارج أولاً لأنه للقراءة فقط.) انقر نقراً مزدوجاً على ملف fcpbundle داخل مجلد Library. يفتح Final Cut المشروع وتكون الوسائط بداخله.
5. إن كانت نسخة Final Cut لديك أقدم من المذكورة في manifest.txt، فحدّثها أولاً.
EOT

if [ "$BAD" -eq 0 ]; then VERMSG="$(m verify) ($CHECKED)"; else VERMSG="$(m verifybad): $BAD"; fi
echo "VERIFY_CHECKED=$CHECKED VERIFY_BAD=$BAD"
{ echo "$(m done)"; report_head; echo "$VERMSG"; [ -n "$NOTE" ] && echo "$(m note): $NOTE"; echo "$(m folder): $OUT"; } > "$OUT/Documents/report.txt"


# ---------- thumbnail (best effort, macOS only) ----------
if command -v qlmanage >/dev/null 2>&1; then
  vid=$(find "$OUT/Library" -type f \( -iname '*.mov' -o -iname '*.mp4' -o -iname '*.mxf' \) 2>/dev/null | head -n 1)
  if [ -n "$vid" ]; then qlmanage -t -s 400 -o "$OUT/Documents" "$vid" >/dev/null 2>&1 && mv "$OUT/Documents/$(basename "$vid").png" "$OUT/Documents/thumbnail.png" 2>/dev/null; fi
fi

# ---------- optional encryption (macOS hdiutil, password via PA_PASSWORD env, sent on stdin) ----------
cp "$OUT/Documents/report.txt" "$TMP/report.txt" 2>/dev/null
FINAL="$OUT"
if { [ "$ENCRYPT" = 1 ] || [ "$PACK" = 1 ]; } && [ "$BAD" -eq 0 ]; then
  stage pack
  if ! command -v hdiutil >/dev/null 2>&1; then echo "Packing unavailable (needs macOS), plain folder kept: $OUT"
  elif [ "$ENCRYPT" = 1 ] && [ -z "$PA_PASSWORD" ]; then echo "Encryption needs a password, plain folder kept: $OUT"
  else
    # One read-only image. Store writes it uncompressed (fast; media is already compressed),
    # Balanced compresses with zlib, Smallest with bzip2. All three open the same way.
    case "$COMPRESS" in
      balanced) IMGFMT=UDZO;;
      smallest) IMGFMT=UDBZ;;
      *) IMGFMT=UDRO;;
    esac
    packit() {
      if [ "$ENCRYPT" = 1 ]; then
        printf '%s' "$PA_PASSWORD" | hdiutil create -encryption AES-256 -stdinpass -fs "$1" -format "$IMGFMT" -volname "$BASE" -srcfolder "$OUT" -ov "$OUT.dmg" >/dev/null 2>&1
      else
        hdiutil create -fs "$1" -format "$IMGFMT" -volname "$BASE" -srcfolder "$OUT" -ov "$OUT.dmg" >/dev/null 2>&1
      fi
    }
    verifyit() {
      if [ "$ENCRYPT" = 1 ]; then printf '%s' "$PA_PASSWORD" | hdiutil verify -stdinpass "$OUT.dmg" >/dev/null 2>&1
      else hdiutil verify "$OUT.dmg" >/dev/null 2>&1; fi
    }
    if { packit APFS || packit "HFS+"; } && verifyit; then
      rm -rf "$OUT"; FINAL="$OUT.dmg"; echo "$(m packed): $FINAL"
    else rm -f "$OUT.dmg"; echo "$(m packfail): $OUT"; fi
  fi
fi
mkdir -p "$(dirname "$LOGFILE")"
printf '%s\t%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M')" "$LIBNAME" "$(mb $NEEDK)" "$FINAL" "$NOTE" >> "$LOGFILE"

cat "$TMP/report.txt"
if [ -n "$STAGE_NOW" ]; then TIMING="$TIMING $STAGE_NOW=$((SECONDS - STAGE_T0))s"; fi
echo "TIMING:$TIMING"
echo "OUT_PATH=$FINAL"
progress "DONE"
[ "$BAD" -eq 0 ] || exit 4
exit 0
