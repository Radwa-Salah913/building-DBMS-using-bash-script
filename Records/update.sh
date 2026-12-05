
#!/bin/bash

# --------------------------------------------------
# Helper functions
# --------------------------------------------------

cleanup()
{
    rm -f "$conditions_file" "$matched_file" "$old_values_file"
    rm -f "$parent_tmp" "$child_tmp"
}

fail()
{
    echo "Error: $1"
    cleanup
    return 1
}

get_column_position()
{
    position=0

    while read -r line || [[ "$line" != "" ]]
    do
        position=$((position + 1))
        column_name=$(echo "$line" | cut -d':' -f1)s

        if [[ "$column_name" == "$2" ]]; then
            echo "$position"
            return 0
        fi
    done < "$1"

    return 1
}

get_meta_field()
{
    echo "$1" | cut -d':' -f"$2"
}

get_record_field()
{
    echo "$1" | cut -d'|' -f"$2"
}

compare_values()
{
    left="$1"
    operator="$2"
    right="$3"
    dtype="$4"

    if [[ "$dtype" == "number" ]]; then

        result=$(echo "$left $operator $right" | bc -l)

        if [[ "$result" == "1" ]]; then
            return 0
        else
            return 1
        fi

    else

        case "$operator" in
            "=")
                [[ "$left" == "$right" ]]
                ;;
            "!=")
                [[ "$left" != "$right" ]]
                ;;
            ">")
                [[ "$left" > "$right" ]]
                ;;
            "<")
                [[ "$left" < "$right" ]]
                ;;
            ">=")
                [[ "$left" > "$right" || "$left" == "$right" ]]
                ;;
            "<=")
                [[ "$left" < "$right" || "$left" == "$right" ]]
                ;;
            *)
                return 1
                ;;
        esac

    fi
}

validate_value()
{
    value="$1"
    dtype="$2"
    nullable="$3"
    has_check="$4"
    check_operator="$5"
    check_value="$6"

    if [[ "$value" == "NULL" || "$value" == "" ]]; then

        if [[ "$nullable" == "True" ]]; then
            return 0
        else
            return 1
        fi

    fi

    if [[ "$dtype" == "number" ]]; then

        if [[ ! "$value" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
            return 1
        fi

    elif [[ "$dtype" == "string" ]]; then

        first_character=$(echo "$value" | cut -c1)

        if [[ ! "$first_character" =~ ^[a-zA-Z_]$ ]]; then
            return 1
        fi

    else
        return 1
    fi

    if [[ "$has_check" == "True" ]]; then

        if ! compare_values "$value" "$check_operator" "$check_value" "$dtype"; then
            return 1
        fi

    fi

    return 0
}

record_matches()
{
    record="$1"
    condition_number=0

    while [[ "$condition_number" -lt "$condition_count" ]]
    do
        position="${where_positions[$condition_number]}"
        dtype="${where_types[$condition_number]}"
        operator="${where_operators[$condition_number]}"
        expected="${where_values[$condition_number]}"

        actual=$(get_record_field "$record" "$position")

        if ! compare_values "$actual" "$operator" "$expected" "$dtype"; then
            return 1
        fi

        condition_number=$((condition_number + 1))
    done

    return 0
}

# --------------------------------------------------
# Get table
# --------------------------------------------------

read -r -p "Enter the table you want to update: " table_name

if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
    echo "Invalid table name."
    return 1
fi

table_path="$DB_DIR/$db_name/$table_name"
meta_path="$table_path.meta"

if [[ ! -f "$table_path" || ! -f "$meta_path" ]]; then
    echo "Table does not exist."
    return 1
fi

# --------------------------------------------------
# Get column to update
# --------------------------------------------------

read -r -p "Enter the column you want to update: " update_column

update_pos=$(get_column_position "$meta_path" "$update_column")

if [[ "$update_pos" == "" ]]; then
    echo "Column does not exist."
    return 1
fi

update_meta=$(sed -n "${update_pos}p" "$meta_path")

update_type=$(get_meta_field "$update_meta" 2)
update_pk=$(get_meta_field "$update_meta" 3)
update_nullable=$(get_meta_field "$update_meta" 4)
update_unique=$(get_meta_field "$update_meta" 5)
update_fk=$(get_meta_field "$update_meta" 6)
update_ref_table=$(get_meta_field "$update_meta" 7)
update_ref_column=$(get_meta_field "$update_meta" 8)
update_check=$(get_meta_field "$update_meta" 12)
update_operator=$(get_meta_field "$update_meta" 13)
update_check_value=$(get_meta_field "$update_meta" 14)

read -r -p "Enter the new value: " new_value

if ! validate_value "$new_value" "$update_type" "$update_nullable" \
    "$update_check" "$update_operator" "$update_check_value"; then
    echo "The new value violates the column constraints."
    return 1
fi

# --------------------------------------------------
# Prepare temporary files
# --------------------------------------------------

conditions_file="$DB_DIR/$db_name/.conditions_$$"
matched_file="$DB_DIR/$db_name/.matched_$$"
old_values_file="$DB_DIR/$db_name/.old_values_$$"
parent_tmp="$DB_DIR/$db_name/.parent_tmp_$$"
child_tmp="$DB_DIR/$db_name/.child_tmp_$$"

touch "$conditions_file" "$matched_file" "$old_values_file"

# --------------------------------------------------
# Get WHERE conditions
# --------------------------------------------------

read -r -p "How many WHERE conditions do you want? " condition_count

if [[ ! "$condition_count" =~ ^[1-9][0-9]*$ ]]; then
    fail "Invalid number of conditions."
    return 1
fi

declare -a where_positions
declare -a where_types
declare -a where_operators
declare -a where_values

counter=0

while [[ "$counter" -lt "$condition_count" ]]
do
    echo "Condition $((counter + 1))"

    read -r -p "Enter column name: " where_column

    where_pos=$(get_column_position "$meta_path" "$where_column")

    if [[ "$where_pos" == "" ]]; then
        fail "WHERE column does not exist."
        return 1
    fi

    where_meta=$(sed -n "${where_pos}p" "$meta_path")
    where_type=$(get_meta_field "$where_meta" 2)

    echo "1. ="
    echo "2. !="
    echo "3. >"
    echo "4. <"
    echo "5. >="
    echo "6. <="

  read -r -p "Choose operator: " choice

case "$choice" in
    1 | "=")
        operator="="
        ;;
    2 | "!=")
        operator="!="
        ;;
    3 | ">")
        operator=">"
        ;;
    4 | "<")
        operator="<"
        ;;
    5 | ">=")
        operator=">="
        ;;
    6 | "<=")
        operator="<="
        ;;
    *)
        fail "Invalid WHERE operator."
        ;;
esac

    read -r -p "Enter comparison value: " where_value

    if [[ "$where_type" == "number" &&
          ! "$where_value" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
        fail "Invalid numeric WHERE value."
        return 1
    fi

    where_positions[$counter]="$where_pos"
    where_types[$counter]="$where_type"
    where_operators[$counter]="$operator"
    where_values[$counter]="$where_value"

    counter=$((counter + 1))
done

# --------------------------------------------------
# Find matching records
# --------------------------------------------------

line_number=0
match_count=0

while read -r line || [[ "$line" != "" ]]
do
    line_number=$((line_number + 1))

    if record_matches "$line"; then

        old_value=$(get_record_field "$line" "$update_pos")

        if [[ "$old_value" != "$new_value" ]]; then
            echo "$line_number" >> "$matched_file"
            echo "$old_value" >> "$old_values_file"
            match_count=$((match_count + 1))
        fi

    fi

done < "$table_path"

if [[ "$match_count" -eq 0 ]]; then
    fail "No records need to be updated."
    return 1
fi

echo "Matching records: $match_count"

# --------------------------------------------------
# Build updated parent table
# --------------------------------------------------

line_number=0

while read -r line || [[ "$line" != "" ]]
do
    line_number=$((line_number + 1))

    matched=$(grep -x "$line_number" "$matched_file")

    if [[ "$matched" != "" ]]; then

        new_record=""
        column_number=1

        while [[ "$column_number" -le "$(wc -l < "$meta_path")" ]]
        do
            if [[ "$column_number" -eq "$update_pos" ]]; then
                value="$new_value"
            else
                value=$(get_record_field "$line" "$column_number")
            fi

            if [[ "$column_number" -eq 1 ]]; then
                new_record="$value"
            else
                new_record="$new_record|$value"
            fi

            column_number=$((column_number + 1))
        done

        echo "$new_record" >> "$parent_tmp"

    else
        echo "$line" >> "$parent_tmp"
    fi

done < "$table_path"

# --------------------------------------------------
# Check UNIQUE constraint
# --------------------------------------------------

if [[ "$update_unique" == "True" || "$update_pk" == "True" ]]; then

    duplicate=$(cut -d'|' -f"$update_pos" "$parent_tmp" |
        grep -v '^$' | sort | uniq -d)

    if [[ "$duplicate" != "" ]]; then
        fail "Duplicate value violates UNIQUE or PRIMARY KEY."
        return 1
    fi

fi

# --------------------------------------------------
# Check foreign key when updating an FK column
# --------------------------------------------------

if [[ "$update_fk" == "True" && "$new_value" != "NULL" ]]; then

    reference_table="$DB_DIR/$db_name/$update_ref_table"
    reference_meta="$reference_table.meta"

    if [[ ! -f "$reference_table" || ! -f "$reference_meta" ]]; then
        fail "Referenced table does not exist."
        return 1
    fi

    reference_pos=$(get_column_position "$reference_meta" "$update_ref_column")

    if [[ "$reference_pos" == "" ]]; then
        fail "Referenced column does not exist."
        return 1
    fi

    found=False

    while read -r reference_record || [[ "$reference_record" != "" ]]
    do
        reference_value=$(get_record_field "$reference_record" "$reference_pos")

        if [[ "$reference_value" == "$new_value" ]]; then
            found=True
            break
        fi

    done < "$reference_table"

    if [[ "$found" == "False" ]]; then
        fail "Foreign key value does not exist."
        return 1
    fi

fi

# --------------------------------------------------
# Apply ON UPDATE actions in child tables
# --------------------------------------------------

for child_meta in "$DB_DIR/$db_name"/*.meta
do
    if [[ -f "$child_meta" ]]; then

        child_table=$(echo "$child_meta" | sed 's/\.meta$//')

        if [[ "$child_table" != "$table_path" ]]; then

            child_position=0

            while read -r child_line || [[ "$child_line" != "" ]]
            do
                child_position=$((child_position + 1))

                child_fk=$(get_meta_field "$child_line" 6)
                child_ref_table=$(get_meta_field "$child_line" 7)
                child_ref_column=$(get_meta_field "$child_line" 8)
                child_action=$(get_meta_field "$child_line" 10)

                if [[ "$child_fk" == "True" &&
                      "$child_ref_table" == "$table_name" &&
                      "$child_ref_column" == "$update_column" ]]; then

                    case "$child_action" in

                        RESTRICT|restrict)

                            while read -r child_record || [[ "$child_record" != "" ]]
                            do
                                child_value=$(get_record_field "$child_record" "$child_position")

                                if [[ "$child_value" != "" ]]; then
                                    old_match=$(grep -F -x "$child_value" "$old_values_file")

                                    if [[ "$old_match" != "" ]]; then
                                        fail "ON UPDATE RESTRICT: child records reference the old value."
                                        return 1
                                    fi
                                fi

                            done < "$child_table"

                            ;;

                        CASCADE|cascade|SET_NULL|set_null)

                            child_tmp="$child_table.tmp_$$"
                            child_changed=False

                            while read -r child_record || [[ "$child_record" != "" ]]
                            do
                                child_value=$(get_record_field "$child_record" "$child_position")
                                old_match=$(grep -F -x "$child_value" "$old_values_file")

                                if [[ "$old_match" != "" ]]; then

                                    new_record=""
                                    column_number=1

                                    while [[ "$column_number" -le "$(wc -l < "$child_meta")" ]]
                                    do
                                        if [[ "$column_number" -eq "$child_position" ]]; then

                                            if [[ "$child_action" == "CASCADE" ||
                                                  "$child_action" == "cascade" ]]; then
                                                value="$new_value"
                                            else
                                                value="NULL"
                                            fi

                                        else
                                            value=$(get_record_field "$child_record" "$column_number")
                                        fi

                                        if [[ "$column_number" -eq 1 ]]; then
                                            new_record="$value"
                                        else
                                            new_record="$new_record|$value"
                                        fi

                                        column_number=$((column_number + 1))
                                    done

                                    echo "$new_record" >> "$child_tmp"
                                    child_changed=True

                                else
                                    echo "$child_record" >> "$child_tmp"
                                fi

                            done < "$child_table"

                            if [[ "$child_changed" == "True" ]]; then
                                mv "$child_tmp" "$child_table"
                            else
                                rm -f "$child_tmp"
                            fi

                            ;;

                        *)
                            fail "Unknown ON UPDATE action."
                            return 1
                            ;;

                    esac

                fi

            done < "$child_meta"

        fi
    fi
done

# --------------------------------------------------
# Save parent table
# --------------------------------------------------

mv "$parent_tmp" "$table_path" || {
    fail "Could not update parent table."
    return 1
}

cleanup

echo "Update completed successfully."
return 0

