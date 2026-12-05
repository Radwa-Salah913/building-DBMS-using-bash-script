
#!/bin/bash

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"

source "$PROJECT_DIR/lib/config.sh"
source "$PROJECT_DIR/lib/functions.sh"

# Main Menu

while true
do
    echo "1) Create Database"
    echo "2) List Databases"
    echo "3) Connect to Database"
    echo "4) Drop Database"
    echo "5) Exit"


    read -r -p "Choose an option: " main_choice
    main_choice=$(echo "$main_choice" | tr '[:upper:]' '[:lower:]')

    case "$main_choice" in
        "1" | "create database")
            source "$PROJECT_DIR/Database/create_db.sh"
            ;;

        "2" | "list databases")
            source "$PROJECT_DIR/Database/list_db.sh"
            ;;

        "3" | "connect to database")
            read -r -p "Enter database name: " input_db

            if [[ -d "$DB_DIR/$input_db" ]]; then
                db_name="$input_db"
                echo "Connected to database: $db_name"

                # Connected Database Menu

                while true
                do

                    echo "Database: $db_name"

                    echo "1) Create Table"
                    echo "2) List Tables"
                    echo "3) Update Table"
                    echo "4) Drop Table"
                    echo "5) Insert"
                    echo "6) Select"
                    echo "7) Update"
                    echo "8) Delete"
                    echo "9) Back to Main Menu"


                    read -r -p "Choose an operation: " connected_choice
                    connected_choice=$(echo "$connected_choice" | tr '[:upper:]' '[:lower:]')

                    case "$connected_choice" in
                        "1" | "create table")
                            source "$PROJECT_DIR/tables/create_table.sh"
                            ;;

                        "2" | "list tables")
                            source "$PROJECT_DIR/tables/list_table.sh"
                            ;;

                        "3" | "update table")
                            source "$PROJECT_DIR/tables/update_table.sh"
                            ;;

                        "4" | "drop table")
                            source "$PROJECT_DIR/tables/drop_table.sh"
                            ;;

                        "5" | "insert")
                            source "$PROJECT_DIR/Records/insert.sh"
                            ;;

                        "6" | "select")
                            source "$PROJECT_DIR/Records/select.sh"
                            ;;

                        "7" | "update")
                            source "$PROJECT_DIR/Records/update.sh"
                            ;;

                        "8" | "delete")
                            source "$PROJECT_DIR/Records/delete.sh"
                            ;;

                        "9" | "back to main menu")
                            db_name=""
                            break
                            ;;

                        *)
                            echo "Invalid choice."
                            ;;
                    esac
                done

            else
                echo "Database does not exist."
            fi
            ;;

        "4" | "drop database")
            source "$PROJECT_DIR/Database/drop_db.sh"
            ;;

        "5" | "exit")
            echo "Goodbye!"
            break
            ;;

        *)
            echo "Invalid choice."
            ;;
    esac
done

