#!/usr/bin/bash

full_path="$(cd "$(dirname "$0")" && pwd )"/../DB/$db_name
source "$full_path/../../lib/update_table_functions.sh"

read -p "Enter the table name(# to cancel): " table_name
while true
do
 if [[ $table_name == "#" ]]
 then 
   echo "Cancelled"; return
 elif [[ ! $table_name =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
 then 
   read -p "Invalid table name Reenter the table name(# to cancel): " table_name
 elif [[ ! -f "$full_path/$table_name.meta" ]]
 then 
   read -p "this table is not exists Reenter the table name or (# to cancel): " table_name
 else break
fi

done
read -p "Do you sure you want update this table permentally? Press Y for yes or N for No :" is_sure
if [[ ! ($is_sure =~ ^[Yy]$ || $is_sure =~ ^[Yy][Ee][Ss]$) ]]
then return
fi
############################################################################
# make user choose what would he want?
select op in "Change_Column_Name" "Change_Column_Datatype" "Change_Column_Constrains" "Add_New_Column" "Delete_Column" "Exit"
do
case $REPLY in
1)Change_Column_Name ; break;;
2)Change_Column_Datatype; break;;
3)Update_Constraints;break;;
4)Add_New_Column;break;;
5)Delete_Column;break;;
6)break;;
*)echo "INvalid option";;
esac
done


####################################################


#-------------------------------------------------------------------------------------









