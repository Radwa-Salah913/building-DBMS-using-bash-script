
#!/bin/bash

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DB_DIR="$PROJECT_DIR/DB"

read -p "Enter the database you want to select from: " db_name

if [[ -d "$DB_DIR/$db_name" ]]; then

    read -p "Enter the table you want to select from: " table_name

    if [[ -f "$DB_DIR/$db_name/$table_name" ]]; then

        meta_path="$DB_DIR/$db_name/$table_name.meta"

        if [[ -f "$meta_path" ]]; then

            read -p "Enter the column names you want to select (separated by commas, or *): " columns

            read -p "Do you want to add a WHERE condition? (y/n): " choice

            if [[ "$choice" == "y" ]]; then
                read -p "Enter the WHERE column: " where_column
                read -p "Enter the WHERE operator (=, !=, >, <, >=, <=): " operator
                read -p "Enter the WHERE value: " where_value
            fi

            # Find the position of the WHERE column
            column_count=0
            where_position=0

            while read -r line || [[ -n "$line" ]]
            do
                column_name=$(echo "$line" | cut -d':' -f1)

                if [[ "$column_name" != "" ]]; then
                    column_count=$((column_count + 1))

                    if [[ "$column_name" == "$where_column" ]]; then
                        where_position=$column_count
                    fi
                fi

            done < "$meta_path"

            if [[ "$choice" == "y" && "$where_position" -eq 0 ]]; then
                echo "Column doesn't exist."
                exit 1
            fi

            # Find the positions of the selected columns
            selected_positions=()

            if [[ "$columns" == "*" || "$columns" == "" ]]; then

                column_count=0

                while read -r line || [[ -n "$line" ]]
                do
                    column_name=$(echo "$line" | cut -d':' -f1)

                    if [[ "$column_name" != "" ]]; then
                        column_count=$((column_count + 1))
                        selected_positions+=("$column_count")
                    fi

                done < "$meta_path"

            else

                requested_count=$(echo "$columns" | tr ',' '\n' | wc -l)

                for ((i=1; i<=requested_count; i++))
                do
                    requested_column=$(echo "$columns" | cut -d',' -f"$i")
                    column_count=0
                    found=0

                    while read -r line || [[ -n "$line" ]]
                    do
                        column_name=$(echo "$line" | cut -d':' -f1)

                        if [[ "$column_name" != "" ]]; then
                            column_count=$((column_count + 1))

                            if [[ "$column_name" == "$requested_column" ]]; then
                                selected_positions+=("$column_count")
                                found=1
                            fi
                        fi

                    done < "$meta_path"

                    if [[ "$found" -eq 0 ]]; then
                        echo "Column $requested_column doesn't exist."
                        exit 1
                    fi

                done
            fi

            # Display matching records
            echo "Selected records:"

            found_rows=0

            while read -r line
            do
                if [[ "$choice" == "y" ]]; then

                    value=$(echo "$line" | cut -d'|' -f"$where_position")
                    match=0

                    case "$operator" in
                        "=")
                            [[ "$value" == "$where_value" ]] && match=1
                            ;;
                        "!=")
                            [[ "$value" != "$where_value" ]] && match=1
                            ;;
                        ">")
                            [[ "$value" -gt "$where_value" ]] && match=1
                            ;;
                        "<")
                            [[ "$value" -lt "$where_value" ]] && match=1
                            ;;
                        ">=")
                            [[ "$value" -ge "$where_value" ]] && match=1
                            ;;
                        "<=")
                            [[ "$value" -le "$where_value" ]] && match=1
                            ;;
                        *)
                            echo "Invalid operator."
                            exit 1
                            ;;
                    esac

                else
                    match=1
                fi

                if [[ "$match" -eq 1 ]]; then

                    for position in "${selected_positions[@]}"
                    do
                        value=$(echo "$line" | cut -d'|' -f"$position")
                        printf "%s|" "$value"
                    done

                    echo
                    found_rows=1
                fi

            done < "$DB_DIR/$db_name/$table_name"

            if [[ "$found_rows" -eq 0 ]]; then
                echo "No matching records found."
            else
                echo "Records displayed successfully."
            fi

        else
            echo "Metadata file doesn't exist."
        fi

    else
        echo "Table doesn't exist. Check your tables again."
    fi

else
    echo "Database doesn't exist."
fi

