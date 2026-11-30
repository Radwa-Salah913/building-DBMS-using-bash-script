
#!/usr/bin/bash

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DB_DIR="$PROJECT_DIR/DB"

# --------------------------------------------------
# Helper functions
# --------------------------------------------------

cleanup()
{
    rm -f "$conditions_file" "$matched_file" "$old_values_file"
    rm -f "$parent_tmp" "$manifest_file"

    if [[ -n "$child_tmp" ]]; then
        rm -f "$child_tmp"
    fi

    if [[ -n "$next_tmp" ]]; then
        rm -f "$next_tmp"
    fi
}

fail()
{
    echo "Error: $1"
    cleanup
    exit 1
}

get_column_position()
{
    awk -F: -v name="$2" '
        $1 == name { print NR; exit }
    ' "$1"
}

get_meta_field()
{
    echo "$1" | cut -d':' -f"$2"
}

get_record_field()
{
    echo "$1" | cut -d'|' -f"$2"
}

# Compare two values.
compare_values()
{
    local left="$1"
    local operator="$2"
    local right="$3"
    local dtype="$4"

    if [[ "$dtype" == "number" ]]; then
        awk -v a="$left" -v b="$right" -v op="$operator" '
        BEGIN {
            if (op == "=")  result = (a == b)
            if (op == "!=") result = (a != b)
            if (op == ">")  result = (a > b)
            if (op == "<")  result = (a < b)
            if (op == ">=") result = (a >= b)
            if (op == "<=") result = (a <= b)

            exit !result
        }'
    else
        case "$operator" in
            "=")  [[ "$left" == "$right" ]] ;;
            "!=") [[ "$left" != "$right" ]] ;;
            ">")  [[ "$left" > "$right" ]] ;;
            "<")  [[ "$left" < "$right" ]] ;;
            ">=") [[ "$left" > "$right" || "$left" == "$right" ]] ;;
            "<=") [[ "$left" < "$right" || "$left" == "$right" ]] ;;
            *) return 1 ;;
        esac
    fi
}

# Validate a value against datatype, nullability and CHECK.
validate_value()
{
    local value="$1"
    local dtype="$2"
    local nullable="$3"
    local has_check="$4"
    local check_operator="$5"
    local check_value="$6"

    if [[ "$value" == "" ]]; then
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
    elif [[ "$dtype" != "string" ]]; then
        return 1
    fi

    if [[ "$has_check" == "True" ]]; then
        if ! compare_values "$value" "$check_operator" "$check_value" "$dtype"; then
            return 1
        fi
    fi

    return 0
}

# Find whether a value exists in a referenced column.
value_exists()
{
    local value="$1"
    local ref_table="$2"
    local ref_column="$3"
    local ref_meta="$DB_DIR/$db_name/$ref_table.meta"
    local ref_data="$DB_DIR/$db_name/$ref_table"
    local ref_pos
    local line
    local field

    [[ -f "$ref_meta" && -f "$ref_data" ]] || return 1

    ref_pos=$(get_column_position "$ref_meta" "$ref_column")

    [[ -n "$ref_pos" ]] || return 1

    while read line || [[ -n "$line" ]]
    do
        field=$(get_record_field "$line" "$ref_pos")

        if [[ "$field" == "$value" ]]; then
            return 0
        fi
    done < "$ref_data"

    return 1
}

# Validate all column constraints in a table.
validate_table()
{
    local table_name="$1"
    local meta_file="$2"
    local data_file="$3"

    local meta_line
    local position=0
    local column_name
    local dtype
    local pk
    local nullable
    local unique
    local fk
    local ref_table
    local ref_column
    local has_check
    local check_operator
    local check_value
    local value
    local line
    local pk_positions=""
    local duplicate
    local ref_data

    if [[ ! -f "$meta_file" || ! -f "$data_file" ]]; then
        return 1
    fi

    while read meta_line || [[ -n "$meta_line" ]]
    do
        position=$((position + 1))

        column_name=$(get_meta_field "$meta_line" 1)
        dtype=$(get_meta_field "$meta_line" 2)
        pk=$(get_meta_field "$meta_line" 3)
        nullable=$(get_meta_field "$meta_line" 4)
        unique=$(get_meta_field "$meta_line" 5)
        fk=$(get_meta_field "$meta_line" 6)
        ref_table=$(get_meta_field "$meta_line" 7)
        ref_column=$(get_meta_field "$meta_line" 8)
        has_check=$(get_meta_field "$meta_line" 12)
        check_operator=$(get_meta_field "$meta_line" 13)
        check_value=$(get_meta_field "$meta_line" 14)

        if [[ "$pk" == "True" ]]; then
            pk_positions+="$position,"
        fi

        while read line || [[ -n "$line" ]]
        do
            value=$(get_record_field "$line" "$position")

            if ! validate_value "$value" "$dtype" "$nullable" \
                "$has_check" "$check_operator" "$check_value"; then
                echo "Validation failed in table $table_name, column $column_name."
                return 1
            fi

            if [[ "$fk" == "True" && "$value" != "" ]]; then

                # When a child references the parent column being
                # updated, check against the staged parent data.
                if [[ "$ref_table" == "$table_name" &&
                      "$ref_column" == "$update_column" ]]; then

                    ref_pos="$update_pos"
                    ref_data="$parent_tmp"

                    if ! awk -F'|' -v p="$ref_pos" -v v="$value" '
                        $p == v { found=1 }
                        END { exit !found }
                    ' "$ref_data"; then
                        echo "Foreign key validation failed in $table_name."
                        return 1
                    fi

                else
                    if ! value_exists "$value" "$ref_table" "$ref_column"; then
                        echo "Foreign key validation failed in $table_name."
                        return 1
                    fi
                fi
            fi

        done < "$data_file"

        if [[ "$unique" == "True" ]]; then
            duplicate=$(cut -d'|' -f"$position" "$data_file" |
                grep -v '^$' | sort | uniq -d)

            if [[ "$duplicate" != "" ]]; then
                echo "UNIQUE validation failed in column $column_name."
                return 1
            fi
        fi

    done < "$meta_file"

    # Check the complete primary-key combination.
    if [[ "$pk_positions" != "" ]]; then
        pk_positions="${pk_positions%,}"

        if ! awk -F'|' -v cols="$pk_positions" '
            BEGIN {
                count = split(cols, positions, ",")
            }

            {
                key = ""

                for (i=1; i<=count; i++) {
                    key = key SUBSEP $positions[i]
                }

                if (seen[key]++) {
                    exit 1
                }
            }
        ' "$data_file"; then
            echo "PRIMARY KEY validation failed in table $table_name."
            return 1
        fi
    fi

    return 0
}

# Check whether a record satisfies all WHERE conditions.
record_matches()
{
    local record="$1"
    local condition
    local position
    local dtype
    local operator
    local expected
    local actual

    while read condition || [[ -n "$condition" ]]
    do
        position=$(echo "$condition" | cut -d'|' -f1)
        dtype=$(echo "$condition" | cut -d'|' -f2)
        operator=$(echo "$condition" | cut -d'|' -f3)
        expected=$(echo "$condition" | cut -d'|' -f4)

        actual=$(get_record_field "$record" "$position")

        if ! compare_values "$actual" "$operator" "$expected" "$dtype"; then
            return 1
        fi

    done < "$conditions_file"

    return 0
}

# --------------------------------------------------
# Get database and table
# --------------------------------------------------

read -p "Enter the database you want to update: " db_name

if [[ ! "$db_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
    echo "Invalid database name."
    exit 1
fi

if [[ ! -d "$DB_DIR/$db_name" ]]; then
    echo "Database does not exist."
    exit 1
fi

read -p "Enter the table you want to update: " table_name

if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
    echo "Invalid table name."
    exit 1
fi

table_path="$DB_DIR/$db_name/$table_name"
meta_path="$table_path.meta"

if [[ ! -f "$table_path" || ! -f "$meta_path" ]]; then
    echo "Table does not exist."
    exit 1
fi

# --------------------------------------------------
# Get column to update
# --------------------------------------------------

read -p "Enter the column you want to update: " update_column

update_pos=$(get_column_position "$meta_path" "$update_column")

if [[ "$update_pos" == "" ]]; then
    echo "Column does not exist."
    exit 1
fi

update_meta=$(sed -n "${update_pos}p" "$meta_path")

update_type=$(get_meta_field "$update_meta" 2)
update_pk=$(get_meta_field "$update_meta" 3)
update_nullable=$(get_meta_field "$update_meta" 4)
update_unique=$(get_meta_field "$update_meta" 5)
update_fk=$(get_meta_field "$update_meta" 6)
update_ref_table=$(get_meta_field "$update_meta" 7)
update_ref_column=$(get_meta_field "$update_meta" 8)
update_has_check=$(get_meta_field "$update_meta" 12)
update_check_operator=$(get_meta_field "$update_meta" 13)
update_check_value=$(get_meta_field "$update_meta" 14)

read -p "Enter the new value: " new_value

if ! validate_value "$new_value" "$update_type" "$update_nullable" \
    "$update_has_check" "$update_check_operator" "$update_check_value"; then
    echo "The new value violates the column constraints."
    exit 1
fi

# --------------------------------------------------
# Prepare temporary files
# --------------------------------------------------

conditions_file="$DB_DIR/$db_name/.conditions_$$"
matched_file="$DB_DIR/$db_name/.matched_$$"
old_values_file="$DB_DIR/$db_name/.old_values_$$"
parent_tmp="$DB_DIR/$db_name/.parent_tmp_$$"
manifest_file="$DB_DIR/$db_name/.manifest_$$"

child_tmp=""
next_tmp=""

touch "$conditions_file" "$matched_file" "$old_values_file" "$manifest_file"

# --------------------------------------------------
# Get WHERE conditions
# --------------------------------------------------

read -p "How many WHERE conditions do you want? " condition_count

if [[ ! "$condition_count" =~ ^[1-9][0-9]*$ ]]; then
    fail "Invalid number of conditions."
fi

counter=1

while [[ $counter -le $condition_count ]]
do
    echo "Condition $counter"

    read -p "Enter column name: " where_column

    where_pos=$(get_column_position "$meta_path" "$where_column")

    if [[ "$where_pos" == "" ]]; then
        fail "WHERE column does not exist."
    fi

    where_meta=$(sed -n "${where_pos}p" "$meta_path")
    where_type=$(get_meta_field "$where_meta" 2)

    echo "Choose operator:"
    echo "1. ="
    echo "2. !="
    echo "3. >"
    echo "4. <"
    echo "5. >="
    echo "6. <="

    read -p "Choice: " choice

    case "$choice" in
        1) operator="=" ;;
        2) operator="!=" ;;
        3) operator=">" ;;
        4) operator="<" ;;
        5) operator=">=" ;;
        6) operator="<=" ;;
        *) fail "Invalid WHERE operator." ;;
    esac

    read -p "Enter comparison value: " where_value

    if [[ "$where_type" == "number" &&
          ! "$where_value" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
        fail "Invalid numeric WHERE value."
    fi

    echo "$where_pos|$where_type|$operator|$where_value" >> "$conditions_file"

    counter=$((counter + 1))
done

# --------------------------------------------------
# Find matching records
# --------------------------------------------------

line_number=0
match_count=0

while read line || [[ -n "$line" ]]
do
    line_number=$((line_number + 1))

    if record_matches "$line"; then
        echo "$line_number" >> "$matched_file"

        old_value=$(get_record_field "$line" "$update_pos")

        if [[ "$old_value" != "$new_value" ]]; then
            echo "$old_value" >> "$old_values_file"
        fi

        match_count=$((match_count + 1))
    fi

done < "$table_path"

if [[ "$match_count" -eq 0 ]]; then
    fail "No records matched the WHERE conditions."
fi

echo "Matching records: $match_count"

# --------------------------------------------------
# Stage parent table update
# --------------------------------------------------

awk -F'|' -v OFS='|' -v p="$update_pos" -v v="$new_value" '
    NR == FNR {
        matched[$1] = 1
        next
    }

    FNR in matched {
        $p = v
    }

    {
        print
    }
' "$matched_file" "$table_path" > "$parent_tmp"

if [[ ! -s "$old_values_file" ]]; then
    echo "$table_path|$parent_tmp|$table_path.backup_$$" >> "$manifest_file"
else
    echo "$table_path|$parent_tmp|$table_path.backup_$$" >> "$manifest_file"
fi

# --------------------------------------------------
# Check FK when updating an FK column
# --------------------------------------------------

if [[ "$update_fk" == "True" && "$new_value" != "" ]]; then

    if ! value_exists "$new_value" "$update_ref_table" "$update_ref_column"; then
        fail "The new foreign-key value does not exist in the referenced table."
    fi
fi

# --------------------------------------------------
# Prepare ON UPDATE actions in child tables
# --------------------------------------------------

if [[ -s "$old_values_file" ]]; then

    for child_meta in "$DB_DIR/$db_name"/*.meta
    do
        [[ -f "$child_meta" ]] || continue

        child_table="${child_meta%.meta}"

        # Self-referencing foreign keys are not supported here.
        if [[ "$child_table" == "$table_path" ]]; then
            continue
        fi

        child_changed=0
        child_tmp=""

        child_pos=0

        while read child_meta_line || [[ -n "$child_meta_line" ]]
        do
            child_pos=$((child_pos + 1))

            child_fk=$(get_meta_field "$child_meta_line" 6)
            child_ref_table=$(get_meta_field "$child_meta_line" 7)
            child_ref_column=$(get_meta_field "$child_meta_line" 8)
            child_action=$(get_meta_field "$child_meta_line" 10)
            child_nullable=$(get_meta_field "$child_meta_line" 4)

            if [[ "$child_fk" == "True" &&
                  "$child_ref_table" == "$table_name" &&
                  "$child_ref_column" == "$update_column" ]]; then

                child_data="$child_table"

                if [[ ! -f "$child_data" ]]; then
                    continue
                fi

                if [[ "$child_action" == "restrict" ]]; then

                    if awk -F'|' -v p="$child_pos" '
                        NR == FNR {
                            old[$0] = 1
                            next
                        }

                        $p in old {
                            found = 1
                        }

                        END {
                            exit !found
                        }
                    ' "$old_values_file" "$child_data"; then
                        fail "ON UPDATE RESTRICT: child records reference the old value."
                    fi

                elif [[ "$child_action" == "set null" ]]; then

                    if [[ "$child_nullable" != "True" ]]; then
                        fail "ON UPDATE SET NULL failed: child column does not allow NULL."
                    fi

                    if [[ "$child_tmp" == "" ]]; then
                        child_tmp="$child_table.update_tmp_$$"
                        cp "$child_data" "$child_tmp" || fail "Could not prepare child table."
                    fi

                    next_tmp="$child_table.next_tmp_$$"

                    awk -F'|' -v OFS='|' -v p="$child_pos" '
                        NR == FNR {
                            old[$0] = 1
                            next
                        }

                        $p in old {
                            $p = ""
                        }

                        {
                            print
                        }
                    ' "$old_values_file" "$child_tmp" > "$next_tmp" ||
                        fail "Could not prepare SET NULL changes."

                    mv "$next_tmp" "$child_tmp" ||
                        fail "Could not prepare SET NULL changes."

                    next_tmp=""
                    child_changed=1

                elif [[ "$child_action" == "cascade" ]]; then

                    if [[ "$child_tmp" == "" ]]; then
                        child_tmp="$child_table.update_tmp_$$"
                        cp "$child_data" "$child_tmp" || fail "Could not prepare child table."
                    fi

                    next_tmp="$child_table.next_tmp_$$"

                    awk -F'|' -v OFS='|' -v p="$child_pos" -v v="$new_value" '
                        NR == FNR {
                            old[$0] = 1
                            next
                        }

                        $p in old {
                            $p = v
                        }

                        {
                            print
                        }
                    ' "$old_values_file" "$child_tmp" > "$next_tmp" ||
                        fail "Could not prepare CASCADE changes."

                    mv "$next_tmp" "$child_tmp" ||
                        fail "Could not prepare CASCADE changes."

                    next_tmp=""
                    child_changed=1

                else
                    fail "Unknown ON UPDATE action in $child_meta."
                fi
            fi

        done < "$child_meta"

        # Validate the complete child table after all its FK changes.
        if [[ "$child_changed" -eq 1 ]]; then

            if ! validate_table "$(basename "$child_table")" \
                "$child_meta" "$child_tmp"; then
                fail "A child-table validation failed. No changes were saved."
            fi

            echo "$child_table|$child_tmp|$child_table.backup_$$" >> "$manifest_file"
            child_tmp=""
        fi

    done
fi

# --------------------------------------------------
# Validate complete parent table
# --------------------------------------------------

if ! validate_table "$table_name" "$meta_path" "$parent_tmp"; then
    fail "Parent-table validation failed. No changes were saved."
fi

# --------------------------------------------------
# Commit staged changes
# --------------------------------------------------

# First create backups for every table.
while read entry || [[ -n "$entry" ]]
do
    original=$(echo "$entry" | cut -d'|' -f1)
    backup=$(echo "$entry" | cut -d'|' -f3)

    cp "$original" "$backup" || fail "Could not create table backups."

done < "$manifest_file"

# Replace original files only after all validation succeeds.
commit_failed=0

while read entry || [[ -n "$entry" ]]
do
    original=$(echo "$entry" | cut -d'|' -f1)
    temporary=$(echo "$entry" | cut -d'|' -f2)

    if ! mv "$temporary" "$original"; then
        commit_failed=1
        break
    fi

done < "$manifest_file"

# Roll back if any replacement fails.
if [[ "$commit_failed" -eq 1 ]]; then

    while read entry || [[ -n "$entry" ]]
    do
        original=$(echo "$entry" | cut -d'|' -f1)
        backup=$(echo "$entry" | cut -d'|' -f3)

        if [[ -f "$backup" ]]; then
            cp "$backup" "$original"
        fi

    done < "$manifest_file"

    fail "Commit failed. Original table files were restored."
fi

# Remove backups.
while read entry || [[ -n "$entry" ]]
do
    backup=$(echo "$entry" | cut -d'|' -f3)
    rm -f "$backup"

done < "$manifest_file"

cleanup

echo "Update completed successfully."

