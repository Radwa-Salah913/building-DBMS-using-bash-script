#!/usr/bin/bash

read -p "Enter the Database name or (q to cancel) : " db_name

while true
do
   if [[ $db_name == 'q' ]]
   then 
      echo Cancelled
      exit 0
   fi
   # check if db is existed or not.  
   if [[ ! -d ../DB/$db_name ]]
   then 
	   echo "This Databse is not exist."
	   read -p "ReEnter the Databse name (or q to cancel): " db_name	     
	     
   else 
           break
   fi
	     
done

# Prepare the full path of DB.
script_path="$(cd "$( dirname "$0" )" && pwd)"
root_path="$script_path/../DB"
db_path=$root_path/$db_name

# make sure from user he want to remove db.
read -p $'Are you sure You want to delete '"db_name"$' database?\nPress Y if Yes or N for No :> '  rm_flag 

if [[ $rm_flag =~ ^[Yy]$ || $rm_flag =~ ^[Yy][Ee][Ss]$ ]]
then  
    rm -r $db_path
    # check if command done or not.
    if [[ $? == 0 ]]  
    then echo "Deleted Suceesfully."
    else
        echo "Failed to Delete."
    fi
else
   echo Cancelled
   exit 0
fi    
    
