#!/bin/bash

# This script is sourced by the menu, so it uses "return" and relies on
# $DB_DIR and $db_name coming from the caller.

# Reset variables so values from a previous run never leak into this one
selected_positions=()
header=""
where_column=""
operator=""
where_value=""
choice=""

read -r -p "Enter the table you want to select from: " table_name

table_path="$DB_DIR/$db_name/$table_name"
meta_path="$table_path.meta"

if [[ -f "$table_path" ]]; then

    if [[ -f "$meta_path" ]]; then

        read -r -p "Enter the column names you want to select (separated by commas, or *): " columns
        read -r -p "Do you want to add a WHERE condition? (y/n): " choice

        if [[ "$choice" == "y" ]]; then

            read -r -p "Enter the WHERE column: " where_column
            read -r -p "Enter the WHERE operator (=, !=, >, <, >=, <=): " operator
            read -r -p "Enter the WHERE value: " where_value

            case "$operator" in
                "="|"!="|">"|"<"|">="|"<=")
                    ;;
                *)
                    echo "Invalid operator."
                    return 1
                    ;;
            esac

        elif [[ "$choice" != "n" ]]; then
            echo "Invalid choice."
            return 1
        fi

        # Find the position and datatype of the WHERE column

        column_count=0
        where_position=0
        where_type=""

        while read -r line || [[ -n "$line" ]]
        do
            column_name=$(echo "$line" | cut -d':' -f1)

            if [[ "$column_name" != "" ]]; then

                column_count=$((column_count + 1))

                if [[ "$column_name" == "$where_column" ]]; then
                    where_position=$column_count
                    where_type=$(echo "$line" | cut -d':' -f2)
                fi

            fi

        done < "$meta_path"

        if [[ "$choice" == "y" && "$where_position" -eq 0 ]]; then
            echo "Column doesn't exist."
            return 1
        fi

        # Validate numeric WHERE values

        if [[ "$choice" == "y" && "$where_type" == "number" ]]; then

            if [[ ! "$where_value" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
                echo "Invalid numeric value."
                return 1
            fi

        fi

        # Find positions (and names) of selected columns

        if [[ "$columns" == "*" || "$columns" == "" ]]; then

            column_count=0

            while read -r line || [[ -n "$line" ]]
            do
                column_name=$(echo "$line" | cut -d':' -f1)

                if [[ "$column_name" != "" ]]; then
                    column_count=$((column_count + 1))
                    selected_positions+=("$column_count")

                    if [[ "$header" == "" ]]; then
                        header="$column_name"
                    else
                        header="$header|$column_name"
                    fi
                fi

            done < "$meta_path"

        else

            requested_count=$(echo "$columns" | tr ',' '\n' | wc -l)

            for ((i=1; i<=requested_count; i++))
            do
                requested_column=$(echo "$columns" | cut -d',' -f"$i")

                # Remove spaces around the column name

                requested_column=$(echo "$requested_column" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')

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

                            if [[ "$header" == "" ]]; then
                                header="$column_name"
                            else
                                header="$header|$column_name"
                            fi
                        fi

                    fi

                done < "$meta_path"

                if [[ "$found" -eq 0 ]]; then
                    echo "Column $requested_column doesn't exist."
                    return 1
                fi

            done

        fi

        # Display matching records

        echo "Selected records:"
        echo "$header"

        found_rows=0
        line_number=0

        while read -r line || [[ -n "$line" ]]
        do

            line_number=$((line_number + 1))

            # Skip the header line of the table file
            if [[ "$line_number" -eq 1 ]]; then
                continue
            fi

            # Skip blank lines
            if [[ "$line" == "" ]]; then
                continue
            fi

            match=1

            if [[ "$choice" == "y" ]]; then

                value=$(echo "$line" | cut -d'|' -f"$where_position")

                if [[ "$value" == "NULL" ]]; then

                    # NULL never matches a comparison
                    match=0

                elif [[ "$where_type" == "number" ]]; then

                    # In bc, a single = is assignment, so use ==
                    bc_operator="$operator"

                    if [[ "$operator" == "=" ]]; then
                        bc_operator="=="
                    fi

                    result=$(echo "$value $bc_operator $where_value" | bc -l)

                    if [[ "$result" != "1" ]]; then
                        match=0
                    fi

                else

                    case "$operator" in
                        "=")
                            [[ "$value" == "$where_value" ]] || match=0
                            ;;
                        "!=")
                            [[ "$value" != "$where_value" ]] || match=0
                            ;;
                        ">")
                            [[ "$value" > "$where_value" ]] || match=0
                            ;;
                        "<")
                            [[ "$value" < "$where_value" ]] || match=0
                            ;;
                        ">=")
                            [[ "$value" > "$where_value" || "$value" == "$where_value" ]] || match=0
                            ;;
                        "<=")
                            [[ "$value" < "$where_value" || "$value" == "$where_value" ]] || match=0
                            ;;
                    esac

                fi

            fi

            if [[ "$match" -eq 1 ]]; then

                selected_record=""
                first=1

                for position in "${selected_positions[@]}"
                do
                    value=$(echo "$line" | cut -d'|' -f"$position")

                    if [[ "$first" -eq 1 ]]; then
                        selected_record="$value"
                        first=0
                    else
                        selected_record="$selected_record|$value"
                    fi
                done

                echo "$selected_record"
                found_rows=1

            fi

        done < "$table_path"

        if [[ "$found_rows" -eq 0 ]]; then
            echo "No matching records found."
        else
            echo "Records displayed successfully."
        fi

    else
        echo "Metadata file doesn't exist."
        return 1
    fi

else
    echo "Table doesn't exist. Check your tables again."
    return 1
fi

return 0
