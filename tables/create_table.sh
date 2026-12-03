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
while true
do
meta=""
if [[ -s "$table_meta_file" ]]; then # -s return true if file_size>0 then mean it contain a data.
read -p "Enter the next Column name or (# to finish) :" col_name 
else read -p "Enter Column name or (# to finish) :" col_name 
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
  PS3="Your choice >"
  select Dtype in "Number" "String" 
  do
     case $REPLY in
     1)meta+=":number"; Dtype="number"; break;;
     2)meta+=":string"; Dtype="string"; break;;
     *) echo "Invalid Option" ;;
     esac
  done
  ################## PK/not-null/unique constrains
  
 read -p "Do you want to make this column Primary key? press Y for YES or N for NO " pk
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
     read -p "Do you want to make this column accept nulls ? press Y for YES or N for NO " nll
      if [[ $nll =~ ^[Yy]$ || $nll =~ ^[Yy][Ee][Ss]$ ]] 
	 then  meta+=":True"
	 else meta+=":False"
      fi 
     read -p "Do you want to make this column unique values ? press Y for YES or N for NO " uq
      if [[ $uq =~ ^[Yy]$ || $uq =~ ^[Yy][Ee][Ss]$ ]] 
	 then  meta+=":True"
	 else meta+=":False"
      fi 
 
 fi
 
 ############## Foreign key and it's reference
 if [[ ! ( $pk =~ ^[Yy]$ || $pk =~ ^[Yy][Ee][Ss]$ ) ]]; then
	read -p "this column is a forign key ? press Y for YES or N for NO " fk
	if [[ $fk =~ ^[Yy]$ || $fk =~ ^[Yy][Ee][Ss]$ ]] 
	 then 
		 if check_referenec_table
		 then
		 delete_options
		 update_options
		 else meta+="::"
		 fi
	 else 
	 meta+=":False::::"
	fi  
else meta+=":False::::"	
fi
############### Default constarin
 if [[ ! ( $pk =~ ^[Yy]$ || $pk =~ ^[Yy][Ee][Ss]$ ) ]]; then 
	read -p "Do you want make default value for the column ? press Y for YES or N for NO " df 
	if [[ $df =~ ^[Yy]$ || $df =~ ^[Yy][Ee][Ss]$ ]] 
	 then 
	     read -p "Enter the default value >" df_value
	     check_on_default_value
	 else meta+=":"
	fi 
else meta+=":"	
fi
	
############ check constarin (opeartor and value)
read -p "Do you want to add a condition want to validate through insert values ? press Y for YES or N for NO " chk
 if [[ $chk =~ ^[Yy]$ || $chk =~ ^[Yy][Ee][Ss]$ ]] # if yes then we will take operator and value to compaire.
 then
   operator=""
   PS3="Choose an operator >"
   select option in "=" ">" "<" "!=" ">=" "<="
   do
   case $REPLY in
    1)operator="="; break;;
    2)operator=">"; break;;
    3)operator="<"; break;;
    4)operator="!="; break;;
    5)operator=">="; break;;
    6)operator="<="; break;;
    *) echo "Invalid Oprtion" ;;
    esac
   done

   read -p "enter the value : " value 
   check_on_value_of_condition
   
else
  meta+=":False::"
 fi

#####################################################################
#append to file 
echo "$meta" >> "$table_meta_file"
done

cut -d ':' -f 1 "$table_meta_file" | paste -sd ':' > "$table_data_file"












