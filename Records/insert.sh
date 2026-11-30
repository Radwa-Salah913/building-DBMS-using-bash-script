#!/bin/bash

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DB_DIR="$PROJECT_DIR/DB"

# --------------------------------
# 1. Database and table
# --------------------------------

read -p "Enter the database you want to insert values in: " db_name

if [[ -d "$DB_DIR/$db_name" ]]; then

    read -p "Enter the table you want to insert values in: " table_name

    table_path="$DB_DIR/$db_name/$table_name"
    meta_path="$table_path.meta"

    if [[ -f "$table_path" ]]; then

        if [[ -f "$meta_path" ]]; then

            # --------------------------------
            # 2. Count columns and PK columns
            # --------------------------------

            column_count=0
            pk_count=0

           while read -r line || [[ -n "$line" ]]
            do
                column_name=$(echo "$line" | cut -d':' -f1)
                is_PK=$(echo "$line" | cut -d':' -f3)

                if [[ "$column_name" != "" ]]; then
                    column_count=$((column_count + 1))

                    if [[ "$is_PK" == "True" ]]; then
                        pk_count=$((pk_count + 1))
                    fi
                fi

            done < "$meta_path"

            if [[ "$column_count" -eq 0 ]]; then
                echo "Metadata is empty. Define the columns first."
                exit 1
            fi

            # --------------------------------
            # 3. Enter values
            # --------------------------------

            read -p "Enter values separated by | (or q to cancel): " values

            while true
            do
                if [[ "$values" == "q" ]]; then
                    echo "Cancelled."
                    exit 0

                elif [[ "$values" == "" ]]; then
                    echo "Record cannot be empty."
                    read -p "Re-enter values (or q to cancel): " values

                else
                    break
                fi
            done

            # --------------------------------
            # 4. Check number of values
            # --------------------------------

            while true
            do
                value_count=$(echo "$values" | awk -F'|' '{print NF}')

                if [[ "$value_count" -ne "$column_count" ]]; then
                    echo "Invalid number of values."
                    echo "Expected: $column_count"
                    echo "Entered: $value_count"

                    read -p "Re-enter values (or q to cancel): " values

                    if [[ "$values" == "q" ]]; then
                        echo "Cancelled."
                        exit 0
                    fi

                else
                    break
                fi
            done

            # --------------------------------
            # 5. Validate each column
            # --------------------------------

            column_number=1
            new_record=""

            while [[ "$column_number" -le "$column_count" ]]
            do

                metadata_line=$(sed -n "${column_number}p" "$meta_path")

                column_name=$(echo "$metadata_line" | cut -d':' -f1)
                data_type=$(echo "$metadata_line" | cut -d':' -f2)
                is_PK=$(echo "$metadata_line" | cut -d':' -f3)
                is_nullable=$(echo "$metadata_line" | cut -d':' -f4)
                is_unique=$(echo "$metadata_line" | cut -d':' -f5)
                is_FK=$(echo "$metadata_line" | cut -d':' -f6)
                reference_table_name=$(echo "$metadata_line" | cut -d':' -f7)
                reference_column_name=$(echo "$metadata_line" | cut -d':' -f8)
                has_default_value=$(echo "$metadata_line" | cut -d':' -f11)
                check=$(echo "$metadata_line" | cut -d':' -f12)
                operator=$(echo "$metadata_line" | cut -d':' -f13)
                check_value=$(echo "$metadata_line" | cut -d':' -f14)

                value=$(echo "$values" | cut -d'|' -f"$column_number")

                # --------------------------------
                # 5.1 Apply default value
                # --------------------------------

                if [[ "$value" == "" ]]; then

                    if [[ "$has_default_value" != "" ]]; then
                        value="$has_default_value"

                    elif [[ "$is_nullable" == "True" ]]; then
                        value="NULL"

                    else
                        echo "Error: $column_name cannot be empty."
                        exit 1
                    fi
                fi

                # --------------------------------
                # 5.2 Check NULL
                # --------------------------------

                if [[ "$value" == "NULL" ]]; then

                    if [[ "$is_PK" == "True" ]]; then
                        echo "Error: Primary key $column_name cannot be NULL."
                        exit 1

                    elif [[ "$is_nullable" != "True" ]]; then
                        echo "Error: $column_name does not allow NULL."
                        exit 1
                    fi

                else

                    # --------------------------------
                    # 5.3 Check data type
                    # --------------------------------

                    if [[ "$data_type" == "number" ]]; then

                        if [[ ! "$value" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
                            echo "Error: $column_name must be a number."
                            exit 1
                        fi

                    elif [[ "$data_type" == "string" ]]; then

                        first_character=$(echo "$value" | cut -c1)

                        if [[ ! "$first_character" =~ ^[a-zA-Z_]$ ]]; then
                            echo "Error: $column_name must start with a letter or underscore."
                            exit 1
                        fi

                    else
                        echo "Unknown data type for $column_name."
                        echo "Supported types: number, string."
                        exit 1
                    fi

                    # --------------------------------
                    # 5.4 UNIQUE duplicate check
                    # --------------------------------

                    if [[ "$is_unique" == "True" && "$is_PK" != "True" ]]; then

                        while read -r record
                        do
                            if [[ "$record" != "" ]]; then

                                old_value=$(echo "$record" | cut -d'|' -f"$column_number")

                                if [[ "$old_value" == "$value" ]]; then
                                    echo "Error: Duplicate value in $column_name."
                                    exit 1
                                fi

                            fi

                        done < "$table_path"

                    fi

                    # --------------------------------
                    # 5.5 Foreign key check
                    # --------------------------------

                    if [[ "$is_FK" == "True" ]]; then

                        reference_table_path="$DB_DIR/$db_name/$reference_table_name"
                        reference_meta_path="$reference_table_path.meta"

                        if [[ ! -f "$reference_table_path" || ! -f "$reference_meta_path" ]]; then
                            echo "Error: Referenced table does not exist."
                            exit 1
                        fi

                        reference_column_number=0
                        current_number=1

     while read -r reference_line || [[ -n "$reference_line" ]]
                        do
                            reference_column=$(echo "$reference_line" | cut -d':' -f1)

                            if [[ "$reference_column" == "$reference_column_name" ]]; then
                                reference_column_number=$current_number
                                break
                            fi

                            current_number=$((current_number + 1))

                        done < "$reference_meta_path"

                        if [[ "$reference_column_number" -eq 0 ]]; then
                            echo "Error: Referenced column does not exist."
                            exit 1
                        fi

                        reference_found=False

                        while read -r reference_record
                        do
                            reference_value=$(echo "$reference_record" | cut -d'|' -f"$reference_column_number")

                            if [[ "$reference_value" == "$value" ]]; then
                                reference_found=True
                                break
                            fi

                        done < "$reference_table_path"

                        if [[ "$reference_found" == "False" ]]; then
                            echo "Error: Foreign key value does not exist."
                            exit 1
                        fi

                    fi

                    # --------------------------------
                    # 5.6 CHECK constraint
                    # --------------------------------

                    if [[ "$check" == "True" ]]; then

                        if [[ "$data_type" == "number" ]]; then

                            if [[ ! "$check_value" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
                                echo "Invalid numeric CHECK value for $column_name."
                                exit 1
                            fi

                            case "$operator" in

                                ">")
                                    result=$(awk -v value="$value" -v check_value="$check_value" 'BEGIN { if (value > check_value) print 1; else print 0 }')
                                    ;;

                                "<")
                                    result=$(awk -v value="$value" -v check_value="$check_value" 'BEGIN { if (value < check_value) print 1; else print 0 }')
                                    ;;

                                ">=")
                                    result=$(awk -v value="$value" -v check_value="$check_value" 'BEGIN { if (value >= check_value) print 1; else print 0 }')
                                    ;;

                                "<=")
                                    result=$(awk -v value="$value" -v check_value="$check_value" 'BEGIN { if (value <= check_value) print 1; else print 0 }')
                                    ;;

                                "=")
                                    result=$(awk -v value="$value" -v check_value="$check_value" 'BEGIN { if (value == check_value) print 1; else print 0 }')
                                    ;;

                                "!=")
                                    result=$(awk -v value="$value" -v check_value="$check_value" 'BEGIN { if (value != check_value) print 1; else print 0 }')
                                    ;;

                                *)
                                    echo "Invalid CHECK operator."
                                    exit 1
                                    ;;

                            esac

                            if [[ "$result" -eq 0 ]]; then
                                echo "CHECK constraint failed for $column_name."
                                exit 1
                            fi

                        else

                            case "$operator" in

                                "=")
                                    if [[ "$value" != "$check_value" ]]; then
                                        echo "CHECK constraint failed for $column_name."
                                        exit 1
                                    fi
                                    ;;

                                "!=")
                                    if [[ "$value" == "$check_value" ]]; then
                                        echo "CHECK constraint failed for $column_name."
                                        exit 1
                                    fi
                                    ;;

                                *)
                                    echo "String CHECK supports only = and !=."
                                    exit 1
                                    ;;

                            esac

                        fi

                    fi

                fi

                # --------------------------------
                # 5.7 Build record
                # --------------------------------

                if [[ "$column_number" -eq 1 ]]; then
                    new_record="$value"
                else
                    new_record="$new_record|$value"
                fi

                column_number=$((column_number + 1))

            done

            # --------------------------------
            # 6. Composite Primary Key validation
            # --------------------------------

            if [[ "$pk_count" -gt 0 ]]; then

                while read -r existing_record
                do

                    if [[ "$existing_record" != "" ]]; then

                        pk_match=True
                        pk_column_number=1

                        while [[ "$pk_column_number" -le "$column_count" ]]
                        do

                            metadata_line=$(sed -n "${pk_column_number}p" "$meta_path")
                            is_PK=$(echo "$metadata_line" | cut -d':' -f3)

                            if [[ "$is_PK" == "True" ]]; then

                                new_pk_value=$(echo "$new_record" | cut -d'|' -f"$pk_column_number")
                                old_pk_value=$(echo "$existing_record" | cut -d'|' -f"$pk_column_number")

                                if [[ "$new_pk_value" != "$old_pk_value" ]]; then
                                    pk_match=False
                                    break
                                fi

                            fi

                            pk_column_number=$((pk_column_number + 1))

                        done

                        if [[ "$pk_match" == "True" ]]; then
                            echo "Error: Duplicate Primary Key combination."
                            exit 1
                        fi

                    fi

                done < "$table_path"

            fi

            # --------------------------------
            # 7. Insert record
            # --------------------------------

            echo "$new_record" >> "$table_path"

            echo "Record inserted successfully."

        else
            echo "Metadata file does not exist."
        fi

    else
        echo "Table does not exist."
    fi

else
    echo "Database does not exist."
fi
