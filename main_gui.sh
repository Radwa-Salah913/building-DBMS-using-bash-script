#!/bin/bash

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"

source "$PROJECT_DIR/lib/config.sh"
source "$PROJECT_DIR/lib/functions.sh"
source "$PROJECT_DIR/lib/gui.sh"

# --------------------------------------------------
# Requirements
# --------------------------------------------------

if ! command -v zenity >/dev/null 2>&1; then
    echo "zenity is required. Install it with: sudo dnf install zenity"
    exit 1
fi

if [[ -z "$DISPLAY" && -z "$WAYLAND_DISPLAY" ]]; then
    echo "No graphical session found. Run this from the desktop, or use main.sh."
    exit 1
fi

trap 'rm -f "$GUI_OUT"' EXIT

# --------------------------------------------------
# Helpers
# --------------------------------------------------

# Let the user pick an existing database from a list
pick_database()
{
    local dir
    local -a names=()

    for dir in "$DB_DIR"/*/
    do
        if [[ -d "$dir" ]]; then
            names+=("$(basename "$dir")")
        fi
    done

    if [[ "${#names[@]}" -eq 0 ]]; then
        show_message info "There are no databases yet. Create one first."
        return 1
    fi

    zenity --list --title="$GUI_TITLE" --text="Choose a database" \
        --column="Database" "${names[@]}" \
        --width=350 --height=350 2>/dev/null
}

# Menu shown after connecting to a database
database_menu()
{
    local choice

    while true
    do
        choice=$(zenity --list --title="$GUI_TITLE - Database: $db_name" \
            --text="Database: $db_name" --column="Operation" \
            "Create Table" "List Tables" "Update Table" "Drop Table" \
            "Insert" "Select" "Update" "Delete" "Back to Main Menu" \
            --width=380 --height=420 2>/dev/null) || break

        case "$choice" in
            "Create Table")
                run_script "$PROJECT_DIR/tables/create_table.sh"
                ;;
            "List Tables")
                run_script "$PROJECT_DIR/tables/list_table.sh"
                ;;
            "Update Table")
                run_script "$PROJECT_DIR/tables/update_table.sh"
                ;;
            "Drop Table")
                run_script "$PROJECT_DIR/tables/drop_table.sh"
                ;;
            "Insert")
                run_script "$PROJECT_DIR/Records/insert.sh"
                ;;
            "Select")
                run_script "$PROJECT_DIR/Records/select.sh"
                ;;
            "Update")
                run_script "$PROJECT_DIR/Records/update.sh"
                ;;
            "Delete")
                run_script "$PROJECT_DIR/Records/delete.sh"
                ;;
            "Back to Main Menu")
                break
                ;;
        esac
    done

    db_name=""
}

# --------------------------------------------------
# Main menu
# --------------------------------------------------

while true
do
    main_choice=$(zenity --list --title="$GUI_TITLE" --text="Main Menu" \
        --column="Option" \
        "Create Database" "List Databases" "Connect to Database" \
        "Drop Database" "Exit" \
        --width=350 --height=330 2>/dev/null) || break

    case "$main_choice" in
        "Create Database")
            run_script "$PROJECT_DIR/Database/create_db.sh"
            ;;
        "List Databases")
            run_script "$PROJECT_DIR/Database/list_db.sh"
            ;;
        "Connect to Database")
            input_db=$(pick_database)

            if [[ -n "$input_db" && -d "$DB_DIR/$input_db" ]]; then
                db_name="$input_db"
                database_menu
            fi
            ;;
        "Drop Database")
            run_script "$PROJECT_DIR/Database/drop_db.sh"
            ;;
        "Exit")
            break
            ;;
    esac
done
