#!/usr/bin/bash

full_path=$DB_DIR/$db_name

all_data_files=$(ls "$full_path" | grep -v '\.meta$')
echo $all_data_files
