#!/usr/bin/bash

full_path="$(cd "$(dirname "$0")" && pwd )"/../DB/$db_name

all_data_files=$(ls "$full_path" | grep -v '\.meta$')
echo $all_data_files
