#!/usr/bin/bash

full_path="$DB_DIR/$db_name"
read -rp "Enter the table name(# to cancel): " table_name
while true
do
table_name=${table_name,,}
 if [[ "$table_name" == "#" ]]
 then 
   echo "Cancelled"; return
 elif [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
 then 
   read -rp "Invalid table name Reenter the table name(# to cancel): " table_name
 elif [[ ! -f "$full_path/$table_name.meta" ]]
 then 
   read -rp "this table is not exists Reenter the table name or (# to cancel): " table_name
 elif is_reserved "$table_name" ; then
      read -rp "Invalid table name ReENter the table name(or # to cancel) " table_name   
 else break
fi

done
read -rp "Are you sure you want to delete this table permentally? Press Y for yes or N for No :" is_sure
if [[ ! ($is_sure =~ ^[Yy]$ || $is_sure =~ ^[Yy][Ee][Ss]$) ]]
then return
fi
###########################################################
# check if this table is parent and restrict to delete from child.
for meta_file in "$full_path"/*.meta
do

awk -v t="$table_name" '
  BEGIN { FS=":"; restrict_flag=0 }
  {
  if ( $7 == t && $9 == "restrict" )
    restrict_flag=1  
  }
  END {
   if ( restrict_flag == 1 )
      exit 0
   else 
      exit 1
  }
' "$meta_file"

if [[ $? -eq 0 ]]; then
	echo "this table is restrictd to delete bec. it connected with another table."
	return
fi
done

#################################################
## check if this table is parent and child is cascade or set_null.
for meta_file in "$full_path"/*.meta
do

fks=$(awk -v t="$table_name" '
  BEGIN { FS=":"  }
  {
  if ( $7 == t )
    print NR ":" $9  
  }

' $meta_file)

data_file="${meta_file%.meta}"

while IFS=: read -r col option
do
[[ -z $col ]] && continue

if [[ $option == "cascade" ]]
then
  awk -v c="$col" '
  BEGIN { FS="|" ; OFS="|" }
  { if ( $c == "") 
       print $0
  }
' "$data_file" > "$data_file.temp" && mv "$data_file.temp"  "$data_file" || rm -f "$data_file.temp"

elif [[ $option == "set null" ]]
then
  awk -v c="$col" '
  BEGIN { FS="|" ; OFS="|" }
  {    $c = "" 
       print $0
  }
' "$data_file" > "$data_file.temp" && mv "$data_file.temp"  "$data_file" || rm -f "$data_file.temp"
fi

# update meta_file of child that have reference to my table.
# remove it's fk and the references
awk -v n="$col" '	
BEGIN { FS=":" ; OFS=":" }
{
  if (NR == n){
         $6="False"
	  $7 = ""
	  $8 = ""
	  $9 = ""
	  $10 = ""
  }
  print $0
}
' "$meta_file" > "$meta_file.temp" && mv "$meta_file.temp" "$meta_file" || rm -f "$meta_file.temp"
done <<< "$fks"

done

####################################  delete the table itself
rm -f "$full_path/$table_name" "$full_path/$table_name.meta"
echo "Done Table deleted :)"


























