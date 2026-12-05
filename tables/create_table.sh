#!/usr/bin/bash
###############################################################################################
# functions
###################################################################################################

root_path="$DB_DIR/$db_name"

source "$root_path/../../lib/functions.sh"  # call the all functions.

################################################################# validate table name
read -rp "Enter the table name or (# to cancle) :" table_name
while true
do
   table_name=${table_name,,}
   if [[ "$table_name" == "#" ]]
   then 
      echo Cancelled
      return 0
   fi
   
   table_meta_file="$DB_DIR/$db_name/$table_name.meta"
   table_data_file="$DB_DIR/$db_name/$table_name"
   # check for input of user is valid or not   
   if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
   then
	     echo "Invalid_name"
	     echo "Don't enter empty string"
	     echo "Enter name start with alpgabatic or underscore"
	     read -rp "ReEnter the Table name (or # to cancel) :" table_name
   # check if db is existed or not.  
   elif [[ -f "$table_meta_file" ]]
   then 
	   echo "This Table already exists."
	   read -rp "ReEnter the table name (or # to cancel) :" table_name	
   elif [[ is_reserved "$table_name" ]]; then
          read -rp "this name is reserved ReENter the table name(or # to cancel) " table_name         
	     
   else 
           break
   fi
	     
done

#################################################### prepare meta file
: > "$table_meta_file" # create the file if not exist or make file empty if it is exist
: > "$table_data_file" # create data file
##########################################################
add_column # call function that add new column














