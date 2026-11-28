
#!/bin/bash

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DB_DIR="$PROJECT_DIR/DB"

read -p "Enter the database you want to insert columns in: " db_name

if [[ -d "$DB_DIR/$db_name" ]]; then

    read -p "Enter the table you want to insert the column in: " table_name

    if [[ -f "$DB_DIR/$db_name/$table_name" ]]; then

        read -p "Enter the values you want to insert: " values

        # Will add validation here later
        # data typs and pk duplication

        echo "$values" >> "$DB_DIR/$db_name/$table_name"

        echo "Record inserted successfully."

    else
        echo "Table doesn't exist. Check your tables again."
    fi

else
    echo "Database doesn't exist. Create one, then insert your values."
fi

