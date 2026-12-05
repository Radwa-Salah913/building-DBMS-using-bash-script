# building-DBMS-using-bash-script
# Bash-Based Database Management System (DBMS)

## Project Description

This project is a simple Database Management System (DBMS) implemented using Bash scripting. It provides a command-line interface that allows users to create and manage databases and tables, perform CRUD operations, and apply database constraints.

The system stores table records in text files and uses metadata files to define each table's columns, data types, and constraints.

## Features

- **Database Management:** Create, list, connect to, and drop databases.
- **Table Management:** Create, list, update, and drop tables.
- **CRUD Operations:**
  - Insert records into tables.
  - Select records and retrieve specific columns.
  - Update existing records.
  - Delete records.
- **Data Constraints:**
  - Primary Key (PK), including composite primary keys.
  - Unique constraints.
  - Not Null constraints.
  - Foreign Key (FK) constraints.
  - Default values.
  - Check constraints.
- **Referential Integrity:** Support for foreign key actions such as CASCADE, RESTRICT, and SET NULL, where configured.

## Project Structure

```text
building-DBMS-using-bash-script/
│
├── Database/
│   ├── create_db.sh
│   ├── list_db.sh
│   ├── connect_db.sh
│   └── drop_db.sh
│
├── DB/
│   └── Stores the created databases, tables, and their data
│
├── lib/
│   ├── config.sh
│   ├── functions.sh
│   └── update_table_functions.sh
│
├── Records/
│   ├── insert.sh
│   ├── select.sh
│   ├── update.sh
│   └── delete.sh
│
├── tables/
│   ├── create_table.sh
│   ├── list_table.sh
│   ├── update_table.sh
│   └── drop_table.sh
│
├── main.sh
└── README.md
```

## File Descriptions

### 1. Database/

Contains scripts responsible for database-level operations.

| File | Description |
|---|---|
| `create_db.sh` | Creates a new database. |
| `list_db.sh` | Displays the available databases. |
| `connect_db.sh` | Connects to a selected database and opens its operations menu. |
| `drop_db.sh` | Deletes an existing database. |

### 2. DB/

Stores the databases created by the user. Each database contains its table data files and corresponding metadata files.

### 3. lib/

Contains shared configuration and helper functions used by different scripts.

| File | Description |
|---|---|
| `config.sh` | Defines shared project configuration, including the database storage directory and current database name. |
| `functions.sh` | Contains common helper functions used throughout the project. |
| `update_table_functions.sh` | Contains helper functions used by the table update operation. |

### 4. Records/

Contains scripts for performing CRUD operations on table records.

| File | Description |
|---|---|
| `insert.sh` | Inserts new records while validating the defined constraints. |
| `select.sh` | Retrieves records, supports selecting specific columns, and filters results using conditions. |
| `update.sh` | Updates existing records while checking applicable constraints and relationships. |
| `delete.sh` | Deletes records while handling applicable foreign key constraints and referential actions. |

### 5. tables/

Contains scripts responsible for table-level operations.

| File | Description |
|---|---|
| `create_table.sh` | Creates tables and defines their columns and constraints. |
| `list_table.sh` | Lists the tables available in the connected database. |
| `update_table.sh` | Modifies an existing table's structure. |
| `drop_table.sh` | Deletes an existing table. |

### 6. main.sh

The main entry point of the application. It loads the shared configuration and functions, then displays the main menu through which users can manage databases and access their operations.

## GUI Version

The project also has a separate branch containing the Graphical User Interface (GUI) implementation.

- **`main` branch:** Contains the command-line interface (CLI) implementation.
- **`DBMS-with-GUI` branch:** Contains the GUI version of the project.

To access the GUI version, switch to the following branch:

```bash
git switch DBMS-with-GUI
```

---

**Note:** The `main` branch contains the CLI implementation, while the `DBMS-with-GUI` branch contains the GUI implementation.
