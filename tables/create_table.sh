#!/usr/bin/bash
###############################################################################################
# functions
###################################################################################################
script_path="$(cd "$( dirname "$0" )" && pwd)"
root_path="$script_path/../DB/$db_name"

source "$root_path/../../lib/functions.sh"  # call the all functions.

################################################################# validate table name
read -p "Enter the table name or (# to cancle) :" table_name
while true
do
   if [[ $table_name == '#' ]]
   then 
      echo Cancelled
      return 0
   fi
   
   table_meta_file="$root_path/$table_name.meta"
   table_data_file="$root_path/$table_name"
   # check for input of user is valid or not   
   if [[ ! $table_name =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
   then
	     echo "Invalid_name"
	     echo "Don't enter empty string"
	     echo "Enter name start with alpgabatic or underscore"
	     read -p "ReEnter the Table name (or # to cancel) :" table_name
   # check if db is existed or not.  
   elif [[ -f "$table_meta_file" ]]
   then 
	   echo "This Table already exists."
	   read -p "ReEnter the table name (or # to cancel) :" table_name	     
	     
   else 
           break
   fi
	     
done

#################################################### prepare meta file
: > "$table_meta_file" # create the file if not exist or make file empty if it is exist
: > "$table_data_file" # create data file
##########################################################
add_column # call function that add new column














