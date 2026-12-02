#!/usr/bin/bash

script_path="$(cd "$( dirname "$0" )" && pwd)"
root_path="$script_path/.."

read -p "Which Database you want to connect or (q to Cancel) :" db_name
while true
do
   if [[ $db_name == 'q' ]]
   then 
      echo Cancelled
      exit 0
   fi
   # check if db is existed or not.  
   if [[ ! -d "$root_path/DB/$db_name" ]]
   then 
	   echo "This Databse is not exist."
	   read -p "ReEnter the Databse name (or q to cancel) :" db_name	     
	     
   else 
           break
   fi
	     
done


base_path=$root_path/"tables" 

# list avaliable options for user.
echo "Choose from the following list what are you want:"
PS3="##> "
select option in "List existing tables." "Create New Table." "Drop existing table." "Modify Existing table." "Exit."
do
  case $REPLY in
   1) source $base_path/list_table.sh; break;;
   2) source $base_path/create_table.sh; break;;
   3) source $base_path/drop_table.sh; break;;
   4) source $base_path/modify_table.sh; break;;
   5) break;;
   *) echo "Invalid Option.";;
  esac
done












