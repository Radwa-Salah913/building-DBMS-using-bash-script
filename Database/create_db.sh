#!/usr/bin/bash

# take the name of databse from user.
read -rp "Enter the Databse name (or q to cancel) : " db_name

while true
do
   db_name=${db_name,,}
   if [[ $db_name == 'q' ]]
   then 
      echo Cancelled
      exit 0
   fi
   # check for input of user is valid or not   
   if [[ ! $db_name =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
   then
	     echo "Invalid_name"
	     echo "Don't enter empty string"
	     echo "Enter name start with alpgabatic or digits or underscore"
	     read -rp "ReEnter the Databse name (or q to cancel): " db_name
   # check if db is existed or not.  
   elif [[ -d ../DB/$db_name ]]
   then 
	   echo "This Databse already exit."
	   read -rp "ReEnter the Databse name (or q to cancel): " db_name	     
	     
 elif is_reserved "$db_name" ; then
   read -rp "this name is reserved ReEnter the Database Name" db_name	     
   else 
           break
   fi
	     
done

# make the path of directory of databases static --> bec. if you want run the script from differrnt paths.

root_path="$DB_DIR"
db_path=$root_path/$db_name

mkdir "$db_path"
# check if db create successfully or not.
if [[ $?==0 ]]
then 
   echo Database $db_name create successfully.
else 
   echo Failed to create $db_name database. # may be disk become full.
   
fi   
  


