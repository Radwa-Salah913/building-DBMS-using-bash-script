
#!/bin/bash

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DB_DIR="$PROJECT_DIR/DB"

read -p "Enter the database you want to select from: " db_name

if [[ -d "$DB_DIR/$db_name" ]]; then

    read -p "Enter the table you want to select from: " table_name

    if [[ -f "$DB_DIR/$db_name/$table_name" ]]; then

        read -p "Enter the column names you want to select: " columns

        read -p "How many rows do you want to select? " row_count

        # Will add validation here later
            # the columns positions 

        echo "Selected records:"
        head -n "$row_count" "$DB_DIR/$db_name/$table_name"

        echo "Records displayed successfully."

    else
        echo "Table doesn't exist. Check your tables again."
    fi

else
    echo "Database doesn't exist."
fi

