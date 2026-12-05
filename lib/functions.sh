#!/usr/bin/bash
## functions
###########################################################################
# ask_choice replaces "select ... in": a bash "select" menu is written to the
# terminal, so it can't be shown in the GUI. This one only uses echo and read,
# so it works in both the terminal and the GUI.
#   usage: ask_choice "prompt" "option 1" "option 2" ...
#   the number the user chose is left in $REPLY
function ask_choice(){
local prompt="$1"
shift
local option_count=$#
local option
local number

while true
do
  number=1
  for option in "$@"
  do
    echo "$number) $option"
    number=$((number + 1))
  done

  read -rp "$prompt" REPLY || exit 1

  if [[ "$REPLY" =~ ^[1-9][0-9]*$ && "$REPLY" -le "$option_count" ]]; then
     return 0
  fi

  echo "Invalid Option"
done
}
#---------------------------------------------------------------------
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
	     read -rp "ReEnter the Column name or(# to finish) :" col_name
   elif [[ $flag -eq 1  ]]; then  
	   echo "This column is already exists."
	   read -rp "ReEnter the Column name or(# to finish) :" col_name
	      
  else break
  fi
done

}
#---------------------------------------------------------------------
function composite_key(){
  table_path="$DB_DIR/$db_name/$table_name"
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
	read -rp "There is Primary key already in table . Do you want to make them composite key ? Press Y if YES ot N for Not. " ck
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
read -rp "Enter the name of table that referenec to or (# to cancel) " table_fk
while true
do   
	table_path="$DB_DIR/$db_name/$table_fk.meta"
	if [[ $table_fk == '#' ]] 
	then
		  meta+=":False::::"
		  return 1
	elif [[ -f $table_path ]] 
	then 
		check_referenec_column
		return $?	
	else 
	read -rp "this table is not exists ReEnter the table name correctly or (# to cancel) :" table_fk
	fi  
done
}
#--------------------------------------------------------------------------
function check_referenec_column(){
read -rp "Enter the name of column in the table that referenec to  " col_fk
while true
do
        
	table_path="$DB_DIR/$db_name/$table_fk"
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
	else read -rp "this column is not exists ReEnter the column name correctly or (# to cancel) :" col_fk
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
ask_choice "Your choice > " "CASCADE" "SET NULL" "RESTRICT"
case $REPLY in
 1) delete_op="cascade";;
 2) delete_op="set null";;
 3) delete_op="restrict";;
esac
meta+=":$delete_op"
}

#-------------------------------------
function update_options(){
update_op=""
echo " what should happen when the referenced row is updated? "
echo " CASCADE: If a row in the parent table is updated, all rows that depend on it in this table are updated automatically."
echo " SET NULL: If a row in the parent table is updated, the rows that depend on it stay, but this column is cleared (set to empty)."
echo " RESTRICT: If rows in this table still depend on a parent row, updating that parent row is blocked and shows an error."
ask_choice "Your choice > " "CASCADE" "SET NULL" "RESTRICT"
case $REPLY in
 1) update_op="cascade";;
 2) update_op="set null";;
 3) update_op="restrict";;
esac
meta+=":$update_op"
}
#------------------------------------------------------
# same rules as insert.sh: numbers may be negative or decimal,
# strings start with a letter or underscore and can't contain : or |
number_regex='^-?[0-9]+([.][0-9]+)?$'
string_regex='^[a-zA-Z_][^:|]*$'

function check_on_default_value(){
while true
do
  if [[ "$Dtype" == "number" && ! $df_value =~ $number_regex ]]; then
    read -rp "Invalid Value Please Reenter the correct value. :" df_value
  elif [[ "$Dtype" == "string" && ! $df_value =~ $string_regex ]]; then
    read -rp "Invalid Value Please Reenter the correct value. :" df_value
  else meta+=":$df_value"; break
  fi
done
}
#--------------------------------------------
function check_on_value_of_condition(){
while true
do 
  if [[ "$Dtype" == "number" && ! $value =~ $number_regex ]]; then
     read -rp "Invalid value Please Reenter the correct value :" value 
  elif [[ "$Dtype" == "string" && ! $value =~ $string_regex ]]; then
     read -rp "Invalid value Please Reenter the correct value :" value 
  else meta+=":True:$operator:$value"; break
  fi
done
}
#---------------------------------------------

##########################################################################
#########################################################################
#########################################################################

function add_column(){

while true
do

meta=""
if [[ -s "$table_meta_file" ]]; then # -s return true if file_size>0 then mean it contain a data.
read -rp "Enter the next Column name or (# to finish) :" col_name 
else read -rp "Enter Column name or (# to finish) :" col_name 
fi

check_column_name 

if [[ $col_name == '#' ]] # no longer accept more columns.
   then 
      break
   fi
meta="$col_name"
######################### Data Type
  Dtype=""
  echo "Select the Datatype from the following list :"
  ask_choice "Your choice > " "Number" "String"
  case $REPLY in
     1)meta+=":number"; Dtype="number";;
     2)meta+=":string"; Dtype="string";;
  esac
  ################## PK/not-null/unique constrains
  
 read -rp "Do you want to make this column Primary key? press Y for YES or N for NO " pk
 if [[ $pk =~ ^[Yy]$ || $pk =~ ^[Yy][Ee][Ss]$ ]] # if it's PK then is not-null and unique and not a FK and not have default value.
 then 
   composite_key
   fn=$?
   if [[ $fn = 0 ]]; then
    pk="n"
   fi
 fi
 if [[ ! ( $pk =~ ^[Yy]$ || $pk =~ ^[Yy][Ee][Ss]$ ) ]]; then 
     meta+=":False"
     read -rp "Do you want to make this column accept nulls ? press Y for YES or N for NO " nll
      if [[ $nll =~ ^[Yy]$ || $nll =~ ^[Yy][Ee][Ss]$ ]] 
	 then  meta+=":True"
	 else meta+=":False"
      fi 
     read -rp "Do you want to make this column unique values ? press Y for YES or N for NO " uq
      if [[ $uq =~ ^[Yy]$ || $uq =~ ^[Yy][Ee][Ss]$ ]] 
	 then  meta+=":True"
	 else meta+=":False"
      fi 
 
 fi
 ############## Foreign key and it's reference
 if [[ ! ( $pk =~ ^[Yy]$ || $pk =~ ^[Yy][Ee][Ss]$ ) ]]; then
	read -rp "this column is a forign key ? press Y for YES or N for NO " fk
	if [[ $fk =~ ^[Yy]$ || $fk =~ ^[Yy][Ee][Ss]$ ]] 
	 then 
		 if check_referenec_table
		 then
		 delete_options
		 update_options
		 fi
		 # when the user cancels, check_referenec_table already added ":False::::"
	 else 
	 meta+=":False::::"
	fi  
else meta+=":False::::"	
fi
############### Default constarin
 if [[ ! ( $pk =~ ^[Yy]$ || $pk =~ ^[Yy][Ee][Ss]$ ) ]]; then 
	read -rp "Do you want make default value for the column ? press Y for YES or N for NO " df 
	if [[ $df =~ ^[Yy]$ || $df =~ ^[Yy][Ee][Ss]$ ]] 
	 then 
	     read -rp "Enter the default value >" df_value
	     check_on_default_value
	 else meta+=":"
	fi 
else meta+=":"	
fi
	
############ check constarin (opeartor and value)
read -rp "Do you want to add a condition want to validate through insert values ? press Y for YES or N for NO " chk
 if [[ $chk =~ ^[Yy]$ || $chk =~ ^[Yy][Ee][Ss]$ ]] # if yes then we will take operator and value to compaire.
 then
   operator=""

   if [[ "$Dtype" == "number" ]]; then
      ask_choice "Choose an operator > " "=" ">" "<" "!=" ">=" "<="
      case $REPLY in
       1)operator="=";;
       2)operator=">";;
       3)operator="<";;
       4)operator="!=";;
       5)operator=">=";;
       6)operator="<=";;
      esac
   else
      # insert.sh only supports = and != for string columns
      ask_choice "Choose an operator > " "=" "!="
      case $REPLY in
       1)operator="=";;
       2)operator="!=";;
      esac
   fi

   read -rp "enter the value : " value 
   check_on_value_of_condition
   
else
  meta+=":False::"
 fi

#append to file 
echo "$meta" >> "$table_meta_file"

# The first line of the data file is the header (column names joined by |).
# A new table has an empty data file, so build the header from the meta file;
# a table that already has a header just gets the new column appended to it.
local data_file="$root_path/$table_name"
if [[ ! -s "$data_file" ]]; then
  cut -d : -f 1 "$table_meta_file" | paste -sd '|' - > "$data_file"
else
awk  -v col="$col_name" '
BEGIN{ FS="|" ; OFS="|" }
{
if( NR==1 ){ print $0, col; next }   
else { print $0, "" }         
  
}
' "$data_file" > "$data_file.tmp" && mv "$data_file.tmp" "$data_file"
fi

done
}
