#!/bin/bash
# -------------------------------------------------------
# yt-dlp-dialog.sh
# Version: 1.0
# -------------------------------------------------------
# DESCRIPTION:
# Dialog-based (console) UI for video download program: yt-dlp
#
# DEPENDENCIES:
# - yt-dlp (official binary, do not build yourself)
# - dialog
# - curl
# - ffmpeg (for audio conversion)
# -------------------------------------------------------

# ---- CLI options ----
FORCE_NOT_FOUND=0
[ "$1" = "-nf" ] && FORCE_NOT_FOUND=1

# ---- check yt-dlp exists ----
if [ "$FORCE_NOT_FOUND" -eq 1 ]; then
    YTDLP_BIN=""
else
    YTDLP_BIN=$(command -v yt-dlp 2>/dev/null)
fi

if [ -z "$YTDLP_BIN" ]; then
    dialog --title "yt-dlp Not Found" \
    --msgbox "yt-dlp was not found in your PATH.

Install it manually (x86_64 Linux):

wget https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_linux
chmod +x yt-dlp_linux
mv yt-dlp_linux /usr/local/bin/yt-dlp

Then re-run this program." 15 90
    clear
    exit 1
fi

TMPFILE=$(mktemp)

# ---- version check ----
get_versions() {
    LOCAL_VER=$("$YTDLP_BIN" --version 2>/dev/null)

    REMOTE_VER=$(curl -s https://api.github.com/repos/yt-dlp/yt-dlp/releases/latest \
        | sed -n 's/.*"tag_name": *"v\?\([^"]*\)".*/\1/p' | head -1)
}

# ---- update screen ----
update_screen() {
    get_versions

    if [ -z "$REMOTE_VER" ]; then
        dialog --msgbox "Unable to check latest version (network issue?)" 8 50
        return
    fi

    if [ "$LOCAL_VER" != "$REMOTE_VER" ]; then
        dialog --title "Update Available" \
        --yes-label "UPDATE" --no-label "CANCEL" \
        --yesno "YOUR VERSION:  $LOCAL_VER
LATEST VERSION: $REMOTE_VER

Update now?" 10 60

        if [ $? -eq 0 ]; then
            clear
            echo "Updating yt-dlp..."
            "$YTDLP_BIN" -U
            read -p "Done. Press ENTER..."
        fi
    else
        dialog --title "Up To Date" \
        --msgbox "YOUR VERSION:  $LOCAL_VER
LATEST VERSION: $REMOTE_VER

yt-dlp is up to date." 10 60
    fi
}

# ---- defaults ----
URL=""
SAVEDIR="$HOME/Downloads"
COMMAND=""

while true; do

    dialog --clear --backtitle "yt-dlp UI" \
    --title "Download Options" \
    --ok-label "Download Video" \
    --extra-button --extra-label "Download Audio Only" \
    --help-button --help-label "Update yt-dlp" \
    --cancel-label "Cancel" \
    --form "Enter download details (TAB to buttons):" 13 90 3 \
    "SOURCE URL:"      1 1 "$URL"     1 25 50 0 \
    "SAVE DIRECTORY:"  2 1 "$SAVEDIR" 2 25 50 0 \
    2> "$TMPFILE"

    RET=$?

    if [ $RET -eq 2 ]; then
        update_screen
        continue
    elif [ $RET -eq 3 ]; then
        ACTION="audio"
    elif [ $RET -eq 0 ]; then
        ACTION="video"
    else
        clear
        break
    fi

    URL=$(sed -n '1p' "$TMPFILE")
    SAVEDIR=$(sed -n '2p' "$TMPFILE")

    [ -z "$URL" ] && continue
    [ -z "$SAVEDIR" ] && SAVEDIR="$HOME/Downloads"

    SAVEDIR=$(eval echo "$SAVEDIR")

    # ---- build command ----
    if [ "$ACTION" = "audio" ]; then
        COMMAND="yt-dlp -x --audio-format mp3 -o \"%(title)s.%(ext)s\" -P \"$SAVEDIR\" \"$URL\""
    else
        COMMAND="yt-dlp -f \"bv*+ba/b\" --merge-output-format mp4 -o \"%(title)s.%(ext)s\" -P \"$SAVEDIR\" \"$URL\""
    fi

    dialog --clear --backtitle "yt-dlp UI" \
    --title "Confirm / Edit Command" \
    --inputbox "Edit command (TAB to OK/CANCEL):" 18 100 \
    "$COMMAND" 2> "$TMPFILE"

    RET2=$?

    # ---- CANCEL on page 2 keeps URL ----
    if [ $RET2 -ne 0 ]; then
        continue
    fi

    COMMAND=$(cat "$TMPFILE")

    clear
    echo "---------------------------------------"
    echo "Running command:"
    echo "$COMMAND"
    echo "---------------------------------------"
    echo

    eval $COMMAND

    echo
    echo "---------------------------------------"
    read -p "Done. Press ENTER to continue..."

    # ---- clear URL after successful run ----
    URL=""

done

rm -f "$TMPFILE"
clear
