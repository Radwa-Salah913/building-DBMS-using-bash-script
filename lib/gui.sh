#!/bin/bash

# --------------------------------------------------
# GUI layer for the DBMS (zenity)
#
# The existing scripts (create_db.sh, insert.sh, select.sh ...) are NOT changed.
# They keep using "read -p" and "echo". This file makes that work in windows:
#   - every prompt ("read -p") becomes an entry dialog
#   - everything the script printed becomes a message / table dialog
# --------------------------------------------------

GUI_TITLE="Bash DBMS"
GUI_OUT=""

# The scripts may call clear; in a GUI it would only add junk to the dialogs
clear()
{
    :
}

# Make text safe for zenity labels (they use markup, so < > & must be escaped)
gui_escape()
{
    sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'
}

# --------------------------------------------------
# read replacement: prompts become dialogs
# --------------------------------------------------

read()
{
    local _gui_args=("$@")
    local _gui_prompt=""
    local _gui_has_prompt=0
    local _gui_vars=()
    local _gui_i
    local _gui_arg
    local _gui_text
    local _gui_pending
    local _gui_answer

    for ((_gui_i=0; _gui_i<${#_gui_args[@]}; _gui_i++))
    do
        _gui_arg="${_gui_args[$_gui_i]}"

        case "$_gui_arg" in
            -t|-n|-N|-d|-u|-i|-a)
                # options we do not translate: use the real read
                builtin read "$@"
                return
                ;;
            -*p*)
                _gui_prompt="${_gui_args[$((_gui_i + 1))]}"
                _gui_has_prompt=1
                _gui_i=$((_gui_i + 1))
                ;;
            -*)
                ;;
            *)
                _gui_vars+=("$_gui_arg")
                ;;
        esac
    done

    # Reading lines from a file ("while read ... done < file") is not a prompt
    if [[ "$_gui_has_prompt" -eq 0 && ! -t 0 ]]; then
        builtin read "$@"
        return
    fi

    # Only one variable is supported by the dialog
    if [[ "${#_gui_vars[@]}" -gt 1 ]]; then
        builtin read "$@"
        return
    fi

    # "Press Enter to continue" prompts: just show what was printed
    if [[ "$_gui_prompt" == *ress*nter* ]]; then
        show_output
        return 0
    fi

    # Whatever the script printed before this prompt goes into the dialog
    _gui_pending=""

    if [[ -n "$GUI_OUT" && -s "$GUI_OUT" ]]; then
        _gui_pending=$(sed 's/\x1b\[[0-9;]*[A-Za-z]//g' "$GUI_OUT")
        : > "$GUI_OUT"
    fi

    _gui_text="$_gui_pending"

    if [[ -n "$_gui_prompt" ]]; then
        if [[ -n "$_gui_text" ]]; then
            _gui_text="$_gui_text"$'\n\n'"$_gui_prompt"
        else
            _gui_text="$_gui_prompt"
        fi
    fi

    if [[ -z "$_gui_text" ]]; then
        _gui_text="Enter a value:"
    fi

    # Cancel / closing the window stops the running script (it runs in a subshell)
    _gui_answer=$(zenity --entry --title="$GUI_TITLE" --width=450 \
        --text="$(printf '%s' "$_gui_text" | gui_escape)" 2>/dev/null) || exit 130

    printf -v "${_gui_vars[0]:-REPLY}" '%s' "$_gui_answer"
    return 0
}

# --------------------------------------------------
# Output dialogs
# --------------------------------------------------

show_message()
{
    # usage: show_message info|error "text"
    zenity "--$1" --title="$GUI_TITLE" --width=400 \
        --text="$(printf '%s' "$2" | gui_escape)" 2>/dev/null
}

show_text()
{
    local tmp_file

    tmp_file=$(mktemp)
    printf '%s\n' "$1" > "$tmp_file"

    zenity --text-info --title="$GUI_TITLE" --filename="$tmp_file" \
        --width=600 --height=400 2>/dev/null

    rm -f "$tmp_file"
}

# Output of select.sh -> a real table
show_records()
{
    local content="$1"
    local header
    local line
    local line_number=0
    local row_count=0
    local ncols
    local i
    local fallback=0
    local -a columns=()
    local -a fields=()
    local -a zenity_args=()

    header=$(sed -n '2p' <<< "$content")
    IFS='|' builtin read -r -a columns <<< "$header"
    ncols="${#columns[@]}"

    if [[ "$ncols" -eq 0 ]]; then
        show_text "$content"
        return 0
    fi

    for ((i=0; i<ncols; i++))
    do
        zenity_args+=("--column=${columns[$i]}")
    done

    while IFS= builtin read -r line || [[ -n "$line" ]]
    do
        line_number=$((line_number + 1))

        if [[ "$line_number" -le 2 ]]; then
            continue
        fi

        if [[ "$line" == "Records displayed successfully." ]]; then
            continue
        fi

        if [[ "$line" == "No matching records found." ]]; then
            show_message info "$line"
            return 0
        fi

        fields=()
        IFS='|' builtin read -r -a fields <<< "$line"

        if [[ "${#fields[@]}" -gt "$ncols" ]]; then
            fallback=1
            break
        fi

        while [[ "${#fields[@]}" -lt "$ncols" ]]
        do
            fields+=("")
        done

        zenity_args+=("${fields[@]}")
        row_count=$((row_count + 1))

    done <<< "$content"

    if [[ "$fallback" -eq 1 ]]; then
        show_text "$content"
        return 0
    fi

    if [[ "$row_count" -eq 0 ]]; then
        show_message info "No matching records found."
        return 0
    fi

    zenity --list --title="$GUI_TITLE" --text="$row_count record(s)" \
        --width=700 --height=420 "${zenity_args[@]}" >/dev/null 2>&1
}

# Show (and clear) everything the script has printed so far
show_output()
{
    local content

    if [[ -z "$GUI_OUT" || ! -s "$GUI_OUT" ]]; then
        return 0
    fi

    content=$(sed 's/\x1b\[[0-9;]*[A-Za-z]//g' "$GUI_OUT")
    : > "$GUI_OUT"

    if [[ -z "$content" ]]; then
        return 0
    fi

    if [[ "$content" == *"Selected records:"* ]]; then
        show_records "$content"

    elif [[ "$content" == *successfully* || "$content" == *completed* ]]; then
        show_message info "$content"

    elif grep -qiE "error|invalid|does not|doesn't|cannot|violat|duplicate|failed|unknown" <<< "$content"; then
        show_message error "$content"

    elif [[ "$(grep -c '' <<< "$content")" -gt 1 ]]; then
        show_text "$content"

    else
        show_message info "$content"
    fi
}

# --------------------------------------------------
# Run one of the existing scripts inside the GUI
# --------------------------------------------------

run_script()
{
    local script="$1"
    local status

    GUI_OUT=$(mktemp)

    # Subshell: "exit" / "return" in a script only ends that script,
    # not the whole program, and its variables never leak into the next run.
    ( source "$script" ) >> "$GUI_OUT" 2>&1
    status=$?

    # 130 = the user pressed Cancel in a dialog
    if [[ "$status" -ne 130 ]]; then
        show_output
    fi

    rm -f "$GUI_OUT"
    GUI_OUT=""
}
