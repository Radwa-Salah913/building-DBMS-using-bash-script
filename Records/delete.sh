#!/bin/bash

# Compare one record value with one condition value.
# Numbers are compared as numbers (5 = 5.0); anything else (text, NULL)
# only supports = and != as plain text, and never matches > < >= <=.
value_matches()
{
    local left="$1"
    local operator="$2"
    local right="$3"
    local bc_operator
    local result

    if [[ "$left" =~ ^-?[0-9]+([.][0-9]+)?$ &&
          "$right" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then

        bc_operator="$operator"

        if [[ "$operator" == "=" ]]; then
            bc_operator="=="
        fi

        result=$(echo "$left $bc_operator $right" | bc -l)

        [[ "$result" == "1" ]]
        return
    fi

    case "$operator" in
        "=")
            [[ "$left" == "$right" ]]
            ;;
        "!=")
            [[ "$left" != "$right" ]]
            ;;
        *)
            return 1
            ;;
    esac
}

read -r -p "Enter the table you want to delete from: " table_name

table_path="$DB_DIR/$db_name/$table_name"
meta_path="$DB_DIR/$db_name/$table_name.meta"

if [[ ! -f "$table_path" || ! -f "$meta_path" ]]; then
    echo "Table or metadata file does not exist."
    return 1
fi

conditions_path="$table_path.conditions.$$"
temp_path="$table_path.tmp.$$"
matched_path="$table_path.matched.$$"

> "$conditions_path"

# 1. Get WHERE conditions

add_condition="y"

while [[ "$add_condition" == "y" || "$add_condition" == "Y" ]]
do
    read -r -p "Enter the column name: " column_name

    column_position=0
    column_found="False"
    data_type=""

    while read -r meta_line || [[ -n "$meta_line" ]]
    do
        current_column=$(echo "$meta_line" | cut -d':' -f1)
        current_type=$(echo "$meta_line" | cut -d':' -f2)

        if [[ "$current_column" == "$column_name" ]]; then
            column_found="True"
            data_type="$current_type"
            break
        fi

        column_position=$((column_position + 1))
    done < "$meta_path"

    if [[ "$column_found" == "False" ]]; then
        echo "Column does not exist."
        rm -f "$conditions_path"
        return 1
    fi

    read -r -p "Enter the operator (=, !=, >, <, >=, <=): " operator

    if [[ "$operator" != "=" && "$operator" != "!=" &&
          "$operator" != ">" && "$operator" != "<" &&
          "$operator" != ">=" && "$operator" != "<=" ]]; then
        echo "Invalid operator."
        rm -f "$conditions_path"
        return 1
    fi

    if [[ "$data_type" == "string" &&
          "$operator" != "=" && "$operator" != "!=" ]]; then
        echo "String columns only support = and !=."
        rm -f "$conditions_path"
        return 1
    fi

    read -r -p "Enter the value: " condition_value

    if [[ "$condition_value" == *"|"* ]]; then
        echo "Value cannot contain the | delimiter."
        rm -f "$conditions_path"
        return 1
    fi

    if [[ "$data_type" == "number" || "$data_type" == "int" ]]; then
        if [[ "$condition_value" != "" &&
              ! "$condition_value" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
            echo "Invalid number."
            rm -f "$conditions_path"
            return 1
        fi
    fi

    echo "$column_position" >> "$conditions_path"
    echo "$operator" >> "$conditions_path"
    echo "$condition_value" >> "$conditions_path"

    read -r -p "Add another condition? (y/n): " add_condition
done

# 2. Find matching parent records

> "$temp_path"
> "$matched_path"

line_number=0

while read -r line || [[ -n "$line" ]]
do
    line_number=$((line_number + 1))

    # The header line and blank lines are always kept, never matched
    if [[ "$line_number" -eq 1 || "$line" == "" ]]; then
        echo "$line" >> "$temp_path"
        continue
    fi

    record_matches="True"

    while read -r condition_position
    do
        read -r condition_operator
        read -r condition_value

        record_value=$(echo "$line" | cut -d'|' -f$((condition_position + 1)))

        if ! value_matches "$record_value" "$condition_operator" "$condition_value"; then
            record_matches="False"
            break
        fi

    done < "$conditions_path"

    if [[ "$record_matches" == "True" ]]; then
        echo "$line" >> "$matched_path"
    else
        echo "$line" >> "$temp_path"
    fi

done < "$table_path"

matched_count=$(grep -c '' "$matched_path")

if [[ "$matched_count" -eq 0 ]]; then
    echo "No records matched the conditions."
    rm -f "$conditions_path" "$temp_path" "$matched_path"
    return 0
fi

echo "Records that will be deleted:"
cat "$matched_path"

read -r -p "Are you sure? (y/n): " confirmation

if [[ "$confirmation" != "y" && "$confirmation" != "Y" ]]; then
    echo "Deletion cancelled."
    rm -f "$conditions_path" "$temp_path" "$matched_path"
    return 0
fi

# 3. Check all RESTRICT references

for child_meta_path in "$DB_DIR/$db_name"/*.meta
do
    if [[ -f "$child_meta_path" ]]; then

        child_table=$(echo "$child_meta_path" | sed 's|.*/||; s/\.meta$//')
        child_table_path="$DB_DIR/$db_name/$child_table"

        if [[ "$child_table" != "$table_name" &&
              -f "$child_table_path" ]]; then

            child_column_position=0

            while read -r child_meta_line || [[ -n "$child_meta_line" ]]
            do
                is_FK=$(echo "$child_meta_line" | cut -d':' -f6)
                reference_table=$(echo "$child_meta_line" | cut -d':' -f7)
                reference_column=$(echo "$child_meta_line" | cut -d':' -f8)
                on_delete=$(echo "$child_meta_line" | cut -d':' -f9)

                action=$(echo "$on_delete" | tr '[:upper:]' '[:lower:]')
                action=$(echo "$action" | tr '_' ' ')

                if [[ "$is_FK" == "True" &&
                      "$reference_table" == "$table_name" ]]; then

                    if [[ "$action" != "restrict" &&
                          "$action" != "cascade" &&
                          "$action" != "set null" ]]; then

                        echo "Unsupported ON DELETE action: $on_delete"
                        rm -f "$conditions_path" "$temp_path" "$matched_path"
                        return 1
                    fi

                    parent_column_position=0
                    parent_column_found="False"

                    while read -r parent_meta_line || [[ -n "$parent_meta_line" ]]
                    do
                        parent_column=$(echo "$parent_meta_line" | cut -d':' -f1)

                        if [[ "$parent_column" == "$reference_column" ]]; then
                            parent_column_found="True"
                            break
                        fi

                        parent_column_position=$((parent_column_position + 1))

                    done < "$meta_path"

                    if [[ "$parent_column_found" == "False" ]]; then
                        echo "Referenced parent column does not exist."
                        rm -f "$conditions_path" "$temp_path" "$matched_path"
                        return 1
                    fi

                    if [[ "$action" == "set null" ]]; then
                        nullable=$(echo "$child_meta_line" | cut -d':' -f4)

                        if [[ "$nullable" != "True" ]]; then
                            echo "SET_NULL requires a nullable FK column."
                            rm -f "$conditions_path" "$temp_path" "$matched_path"
                            return 1
                        fi
                    fi

                    if [[ "$action" == "restrict" ]]; then

                        child_line_number=0

                        while read -r child_line || [[ -n "$child_line" ]]
                        do
                            child_line_number=$((child_line_number + 1))

                            # Skip the header line and blank lines
                            if [[ "$child_line_number" -eq 1 || "$child_line" == "" ]]; then
                                continue
                            fi

                            child_value=$(echo "$child_line" | cut -d'|' -f$((child_column_position + 1)))

                            # An empty FK does not reference anything
                            if [[ "$child_value" == "" || "$child_value" == "NULL" ]]; then
                                continue
                            fi

                            while read -r parent_line || [[ -n "$parent_line" ]]
                            do
                                parent_value=$(echo "$parent_line" | cut -d'|' -f$((parent_column_position + 1)))

                                if [[ "$child_value" == "$parent_value" ]]; then
                                    echo "Deletion blocked by RESTRICT."
                                    echo "Referenced by table: $child_table"
                                    rm -f "$conditions_path" "$temp_path" "$matched_path"
                                    return 1
                                fi

                            done < "$matched_path"

                        done < "$child_table_path"

                    fi
                fi

                child_column_position=$((child_column_position + 1))

            done < "$child_meta_path"
        fi
    fi
done

# 4. Apply CASCADE and SET_NULL

for child_meta_path in "$DB_DIR/$db_name"/*.meta
do
    if [[ -f "$child_meta_path" ]]; then

        child_table=$(echo "$child_meta_path" | sed 's|.*/||; s/\.meta$//')
        child_table_path="$DB_DIR/$db_name/$child_table"

        if [[ "$child_table" != "$table_name" &&
              -f "$child_table_path" ]]; then

            child_column_position=0

            while read -r child_meta_line || [[ -n "$child_meta_line" ]]
            do
                is_FK=$(echo "$child_meta_line" | cut -d':' -f6)
                reference_table=$(echo "$child_meta_line" | cut -d':' -f7)
                reference_column=$(echo "$child_meta_line" | cut -d':' -f8)
                on_delete=$(echo "$child_meta_line" | cut -d':' -f9)

                action=$(echo "$on_delete" | tr '[:upper:]' '[:lower:]')
                action=$(echo "$action" | tr '_' ' ')

                if [[ "$is_FK" == "True" &&
                      "$reference_table" == "$table_name" &&
                      ( "$action" == "cascade" || "$action" == "set null" ) ]]; then

                    parent_column_position=0
                    parent_column_found="False"

                    while read -r parent_meta_line || [[ -n "$parent_meta_line" ]]
                    do
                        parent_column=$(echo "$parent_meta_line" | cut -d':' -f1)

                        if [[ "$parent_column" == "$reference_column" ]]; then
                            parent_column_found="True"
                            break
                        fi

                        parent_column_position=$((parent_column_position + 1))

                    done < "$meta_path"

                    if [[ "$parent_column_found" == "False" ]]; then
                        echo "Referenced parent column does not exist."
                        rm -f "$conditions_path" "$temp_path" "$matched_path"
                        return 1
                    fi

                    child_column_count=$(grep -c '' "$child_meta_path")
                    child_temp_path="$child_table_path.tmp.$$"

                    > "$child_temp_path"

                    child_line_number=0

                    while read -r child_line || [[ -n "$child_line" ]]
                    do
                        child_line_number=$((child_line_number + 1))

                        # Keep the header line and blank lines as they are
                        if [[ "$child_line_number" -eq 1 || "$child_line" == "" ]]; then
                            echo "$child_line" >> "$child_temp_path"
                            continue
                        fi

                        child_value=$(echo "$child_line" | cut -d'|' -f$((child_column_position + 1)))
                        child_matches="False"

                        # An empty FK does not reference anything
                        if [[ "$child_value" != "" && "$child_value" != "NULL" ]]; then

                            while read -r parent_line || [[ -n "$parent_line" ]]
                            do
                                parent_value=$(echo "$parent_line" | cut -d'|' -f$((parent_column_position + 1)))

                                if [[ "$child_value" == "$parent_value" ]]; then
                                    child_matches="True"
                                    break
                                fi

                            done < "$matched_path"

                        fi

                        if [[ "$action" == "cascade" ]]; then

                            if [[ "$child_matches" == "False" ]]; then
                                echo "$child_line" >> "$child_temp_path"
                            fi

                        else

                            if [[ "$child_matches" == "True" ]]; then

                                new_line=""
                                field_position=1

                                while [[ "$field_position" -le "$child_column_count" ]]
                                do
                                    if [[ "$field_position" -eq $((child_column_position + 1)) ]]; then
                                        field_value="NULL"
                                    else
                                        field_value=$(echo "$child_line" | cut -d'|' -f"$field_position")
                                    fi

                                    if [[ "$field_position" -eq 1 ]]; then
                                        new_line="$field_value"
                                    else
                                        new_line="$new_line|$field_value"
                                    fi

                                    field_position=$((field_position + 1))
                                done

                                echo "$new_line" >> "$child_temp_path"

                            else
                                echo "$child_line" >> "$child_temp_path"
                            fi

                        fi

                    done < "$child_table_path"

                    mv "$child_temp_path" "$child_table_path"

                    echo "$action applied to $child_table."
                fi

                child_column_position=$((child_column_position + 1))

            done < "$child_meta_path"
        fi
    fi
done

# 5. Delete parent records

mv "$temp_path" "$table_path"

echo "Records deleted successfully."

rm -f "$conditions_path" "$matched_path"

return 0
