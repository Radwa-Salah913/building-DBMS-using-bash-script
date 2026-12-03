#!/usr/bin/bash
## functions
###########################################################################
function check_column_name(){

while true
do
   if [[ $col_name == '#' ]]
   then 
      echo Finished
      break
   fi
   ((flag=0)) # search if this name is already used before.
   all_cols_name=$( cut -d : -f 1 $table_meta_file) 
   for i in $all_cols_name
   do
     if [[ $col_name == $i ]]; then 
     ((flag=1)) 
     fi
   done
   
   # check for input of user is valid or not   
   if [[ ! $col_name =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
   then
	     echo "Invalid_name"
	     echo "Don't enter empty string"
	     echo "Enter name start with alpgabatic or underscore"
	     read -p "ReEnter the Column name or(# to finish) :" col_name
   elif [[ $flag -eq 1  ]]; then  
	   echo "This column is already exists."
	   read -p "ReEnter the Column name or(# to finish) :" col_name
	      
  else break
  fi
done

}
#---------------------------------------------------------------------
function composite_key(){
  table_path="$(cd "$( dirname "$0" )" && pwd)/../DB/$db_name/$table_name"
  all_fks=$(cut -d : -f 3 "$table_path.meta") 
  ((flag=0))
  for i in $all_fks 
  do
	if [[ $i == 'True' ]] 
	then 
		((flag=1))
		 break
	fi
 done
 if [[ $flag -eq 1 ]] 
 then
	read -p "There is Primary key already in table . Do you want to make them composite key ? Press Y if YES ot N for Not. " ck
	if [[ $ck =~ ^[Yy]$ || $ck =~ ^[Yy][Ee][Ss]$ ]] 
	then  
		awk -F: -v OFS=: '$3=="True"{$5="False"} 1' "$table_path.meta" > "$table_path.meta.tmp" \
		&& mv "$table_path.meta.tmp" "$table_path.meta"
		meta+=":True:False:False"
		return 1
	else return 0
	fi
else meta+=":True:False:True"; return 1
fi
  
}
#----------------------------------------------------------------------------
function check_referenec_table(){
read -p "Enter the name of table that referenec to or (# to cancel) " table_fk
while true
do   
	table_path="$(cd "$( dirname "$0" )" && pwd)/../DB/$db_name/$table_fk.meta"
	if [[ $table_fk == '#' ]] 
	then
		  meta+=":False::::"
		  return 1
	elif [[ -f $table_path ]] 
	then 
		check_referenec_column
		return $?	
	else 
	read -p "this table is not exists ReEnter the table name correctly or (# to cancel) :" table_fk
	fi  
done
}
#--------------------------------------------------------------------------
function check_referenec_column(){
read -p "Enter the name of column in the table that referenec to  " col_fk
while true
do
        
	table_path="$(cd "$( dirname "$0" )" && pwd)/../DB/$db_name/$table_fk"
	if [[ $col_fk == '#' ]] 
	then
	  meta+=":False::::"
	  return 1
	 fi 
	  
	all_columns=$(cut -d : -f 1 "$table_path.meta") 
	((flag=0))
	for i in $all_columns 
	do
		if [[ $i == "$col_fk" ]]; then 
		((flag=1))
		 break
		fi
	done
	if [[ $flag -eq 1 ]] 
	then 
		meta+=":True:$table_fk:$col_fk" 
		break
	else read -p "this column is not exists ReEnter the column name correctly or (# to cancel) :" col_fk
	fi 
done
return 0
}

#--------------------------------------------------
function delete_options(){
delete_op=""
echo " what should happen when the referenced row is deleted? "
echo " CASCADE: If a row in the parent table is deleted, all rows that depend on it in this table are deleted automatically."
echo " SET NULL: If a row in the parent table is deleted, the rows that depend on it stay, but this column is cleared (set to empty)."
echo " RESTRICT: If rows in this table still depend on a parent row, deleting that parent row is blocked and shows an error."
select option in "CASCADE" "SET NULL" "RESTRICT"
 do
 case $REPLY in
 1) delete_op="cascade"; break;;
 2) delete_op="set null";  break;;
 3) delete_op="restrict"; break;;
 *) echo "Invalid Option";; 
 esac
 done
meta+=":$delete_op"
}

#-------------------------------------
function update_options(){
update_op=""
echo " what should happen when the referenced row is updated? "
echo " CASCADE: If a row in the parent table is updated, all rows that depend on it in this table are updated automatically."
echo " SET NULL: If a row in the parent table is updated, the rows that depend on it stay, but this column is cleared (set to empty)."
echo " RESTRICT: If rows in this table still depend on a parent row, updating that parent row is blocked and shows an error."
select option in "CASCADE" "SET NULL" "RESTRICT"
 do
 case $REPLY in
 1) update_op="cascade"; break;;
 2) update_op="set null"; break;;
 3) update_op="restrict"; break;;
 *) echo "Invalid Option" ;;
 esac
 done
 meta+=":$update_op"
}
#------------------------------------------------------
function check_on_default_value(){
if [[ "$Dtype" == "number" ]]; then
while true
do
  if [[ ! $df_value =~ ^[0-9]*$ ]]; then
    read -p "Invalid Value Please Reenter the correct value. :" df_value
  else meta+=":$df_value"; break  
  fi
done
else meta+=":$df_value"
fi
}
#--------------------------------------------
function check_on_value_of_condition(){
while true
do 
  if [[ ! $value =~ ^[0-9]*$ ]]; then
     read -p "Invalid value Please Reenter the correct value :" value 
  else meta+=":True:$operator:$value"; break
  fi
done
}
#---------------------------------------------









































