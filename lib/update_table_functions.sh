#!/usr/bin/bash
function Ckeck_Column(){
read -rp "Enter the column name >" old_column_name
while true
do
  old_column_name=${old_column_name,,}
  if [[ $old_column_name == '#' ]]; then
  echo "Cancelled"; return 1
  fi
  
  existing_columns=$(cut -d ':' -f 1 "$full_path/$table_name.meta" )
  ((flag=0))
  for i in $existing_columns
  do
    if [[ $i == $old_column_name ]]; then
     ((flag=1)); break
    fi
  done
  
  if [[ ! $old_column_name =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then 
   read -rp "Invalid column name Reenter the column name(# to cancel): " old_column_name
  elif [[ $flag -eq 0 ]]; then
   read -rp "this column is not exists Reenter the column name or (# to cancel): " old_column_name 
 else return 0
 fi



done
}

#--------------------------------------------------------
function Change_Column_Name(){
Ckeck_Column || return 0

local data="$full_path/$table_name"
local meta="$full_path/$table_name.meta"

read -rp "Enter the New column Name >" new_column_name

while true
do
   new_column_name=${new_column_name,,}
   existing_columns=$(cut -d : -f 1 "$full_path/$table_name.meta" )
  ((flag=0))
  for i in $existing_columns
  do
    if [[ $i == $new_column_name ]]; then
     ((flag=1)); break
    fi
  done
  
  
  if [[ $new_column_name == '#' ]]; then
   echo "Cancelled"; return 0
  
  elif [[ ! $new_column_name =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then 
   read -rp "Invalid column name Reenter the column name(# to cancel): " new_column_name
   
  elif [[ $flag -eq 1 ]]; then
   read -rp "this column is already exists Reenter the New column name or (# to cancel): " new_column_name 

  elif  is_reserved "$new_column_name" ; then
   read -rp "this name is reserved ReENter the NEW column name (# to cancel):" new_column_name 
          
 else break
 fi

done
# change meta data
awk -v oc=$old_column_name -v nc=$new_column_name '
  BEGIN{ FS=":" ; OFS=":" }
  {
   if ( $1 == oc ){
     $1=nc}
   print
  }
' "$meta" > "$meta.temp" && mv "$meta.temp" "$meta"

# change the first row in data file.
awk -v oc="$old_column_name" -v nc="$new_column_name" '
   BEGIN { FS="|" ; OFS="|" }
   {     if (NR == 1) {
         for (i = 1; i <= NF; i++)
            if ($i == oc) $i = nc
      }
    print 
    }
' "$data" > "$data.temp" && mv "$data.temp" "$data"

# check if this column is a FK in another table.
for m in "$full_path"/*.meta; do
awk  -v t="$table_name" -v oc="$old_column_name" -v nc="$new_column_name" '
  BEGIN{ FS=":" ; OFS=":" }
  {
   if( $7 == t && $8 == oc ){
    $8 = nc }
    print 
  }
' "$m" > "$m.temp" && mv "$m.temp" "$m"
done

echo "Done the column changed :)"
}

#----------------------------------------------------------------
function Change_Column_Datatype(){
Ckeck_Column || return 0
new_Datatype=""
echo "Select the new DataType :" 
select op in "Number" "String" "Exit"
do
case $REPLY in 
1)new_Datatype="number";break;;
2)new_Datatype="string"; break;;
3)return 0 ;;
*)echo "INvalid Option";;
esac
done
#check if there is data already exist
lines=$(wc -l < "$full_path/$table_name")

if (( lines > 1 )); then
    echo  " table '$table_name' already has data. You can't change a column's datatype."
else
  

awk -v oc="$old_column_name" -v nd="$new_Datatype" '
  BEGIN{ FS=":" ; OFS=":" }
  {
   if ( $1 == oc ){
     $2=nd}
     print
   
  }
' "$full_path/$table_name.meta" > "$full_path/$table_name.meta.temp" && mv "$full_path/$table_name.meta.temp" "$full_path/$table_name.meta"

echo "Done the column changed :)"

fi
}
#-------------------------------------------------------
function Delete_Column(){
Ckeck_Column || return 0

local data="$full_path/$table_name"
local meta="$full_path/$table_name.meta"

#check if there is fk related to this column.
((f=0))
for meta_file in "$full_path"/*.meta
do
f=$(awk -v oc="$old_column_name" -v t="$table_name" '
  BEGIN { FS=":"  }
  {
  if ( $7 == t && $8 == oc )
    print $1
  }

' $meta_file)

if [[ -n $f ]]; then
((f=1))
break
fi
done

if [[ $f -eq 1 ]]; then
echo "Can't Drop this column it is reference for another column in another table."
return 0
fi
# delete from file data.
col_num=$(cut -d ':' -f 1 "$meta" | grep -nx "$old_column_name" | cut -d: -f1)
cut -d '|' --complement -f"$col_num" "$data" > "$data.temp" && mv "$data.temp" "$data"

# delete from meta data file.
awk -v oc="$old_column_name" '
  BEGIN{ FS=":" ; OFS=":" }
  {
   if ( $1 != oc )
     print $0
   
  }
' "$meta" > "$meta.temp" && mv "$meta.temp" "$meta"

echo "Done the column Deleted :)"
}

#---------------------------------------------------
function Add_New_Column(){
source "$full_path/../../lib/functions.sh"

table_meta_file="$full_path/$table_name.meta"
add_column

}


#----------------------------------------------------------------
function Update_Constraints(){
Ckeck_Column || return 0

source "$full_path/../../lib/functions.sh"

local data="$full_path/$table_name"
local meta_file="$full_path/$table_name.meta"

col_num=$(cut -d : -f 1 "$meta_file" | grep -nx "$old_column_name" | cut -d : -f 1) # get the position of the column in the data file.


Dtype=$(awk -v oc="$old_column_name" ' BEGIN {FS=":" } {if($1 == oc) {print $2} }' "$meta_file") # get the current Datatype
is_pk=$(awk -v oc="$old_column_name" ' BEGIN {FS=":" } {if($1 == oc) {print $3} }' "$meta_file") # get the current PK flag

echo "Select which constrain you want to change :"
select op in "accept Nulls" "Unique" "Default value" "Foreign key" "Check Condition" "Primary key" "Exit"
do
  if [[ $is_pk == "True" && $REPLY =~ ^[1-4]$ ]]; then
    echo "This column is primary key, you can't change its constraints."
    continue
  fi

  case $REPLY in
  1)
    read -rp "Do you want this column accept nulls ? press Y for YES or N for NO " ans
    if [[ $ans =~ ^[Yy]$ || $ans =~ ^[Yy][Ee][Ss]$ ]]; then
      is_null="True"
    else
      is_null="False"
      
      # check that there is no empty values in the data and user choose to make column not null.
      empty=$(awk -F'|' -v n="$col_num" 'NR>1 && $n=="" {c++} END{print c+0}' "$data")
      if [[ $empty -gt 0 && $is_null == "False" ]]; then
        echo "This column has empty values, can't make it not null."
        continue
      fi
    fi
    awk -v oc="$old_column_name" -v nv="$is_null" '
      BEGIN{ FS=":" ; OFS=":" }
      {
        if ( $1 == oc ){
          $4 = nv }
        print
      }
    ' "$meta_file" > "$meta_file.temp" && mv "$meta_file.temp" "$meta_file"
    break;;
 #---------------------------------------------------------------------
  2)
    read -rp "Do you want this column unique values ? press Y for YES or N for NO " ans
    if [[ $ans =~ ^[Yy]$ || $ans =~ ^[Yy][Ee][Ss]$ ]]; then
      new_value="True"
    else new_value="False"
    fi
    # check that there is no duplicate values in the data.
    dup=$(awk -v n="$col_num" '
    BEGIN{ FS="|" }
    {
    if(NR>1 && seen[$n]++ ){c++} 
    }
    END{print c+0}
    ' "$data") 
    if [[ $dup -gt 0 && $new_value == "True" ]]; then
        echo "This column has duplicate values, can't make it unique."
        continue
     fi
    awk -v oc="$old_column_name" -v nv="$new_value" '
      BEGIN{ FS=":" ; OFS=":" }
      {
        if ( $1 == oc ){
          $5 = nv }
        print
      }
    ' "$meta_file" > "$meta_file.temp" && mv "$meta_file.temp" "$meta_file"
    break;;
  #----------------------------------------------------------------------
  3)
    read -rp "Enter the default value (empty to remove it) >" df_value
    if [[ $Dtype == "number" ]]; then
      while [[ ! $df_value =~ ^[0-9]*$ ]]
      do
        read -rp "Invalid Value Please Reenter the correct value. :" df_value
      done
    fi
    awk -v oc="$old_column_name" -v nv="$df_value" '
      BEGIN{ FS=":" ; OFS=":" }
      {
        if ( $1 == oc ){
          $11 = nv }
        print
      }
    ' "$meta_file" > "$meta_file.temp" && mv "$meta_file.temp" "$meta_file"
    break;;
  #-------------------------------------------------------------------------
  4)
    read -rp "this column is a forign key ? press Y for YES or N for NO " fk
    if [[ $fk =~ ^[Yy]$ || $fk =~ ^[Yy][Ee][Ss]$ ]]; then
      meta=""
      if check_referenec_table
      then
        delete_options
        update_options
      fi
      new_fk="${meta:1}"     # remove the first ':'
    else
      new_fk="False::::"
    fi
    awk -v oc="$old_column_name" -v fk="$new_fk" '
      BEGIN{ FS=":" ; OFS=":" }
      {
        if ( $1 == oc ){
          split(fk, a, ":")
          for (i = 1; i <= 5; i++) $(5+i) = a[i]
        }
        print
      }
    ' "$meta_file" > "$meta_file.temp" && mv "$meta_file.temp" "$meta_file"
    break;;
  
  #------------------------------------------------------------------------------
  5)
    read -rp "Do you want to add a condition ? press Y for YES or N to remove the old one " ans
    if [[ $ans =~ ^[Yy]$ || $ans =~ ^[Yy][Ee][Ss]$ ]]; then
      if [[ $Dtype != "number" ]]; then
        echo "The condition works with number columns only."
        continue
      fi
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
      read -rp "enter the value : " value
      while [[ ! $value =~ ^[0-9]+$ ]]
      do
        read -rp "Invalid value Please Reenter the correct value :" value
      done

      # check that the old data accept the new condition.
      bad=$(awk -v n="$col_num" -v op="$operator" -v val="$value" '
         BEGIN { FS="|"}
         {
         if(NR>1 && $n != "") {
        
          if(op == "=" && $n == val) ;
          else if(op == ">" && $n > val) ;
          else if(op == "<"&& $n < val) ;
          else if(op == "!=" && $n != val) ;
          else if(op == ">=" && $n >= val) ;
          else if(op == "<=" && $n <= val) ;
          else c++
          }
        }
        END{print c+0}
        ' "$data")
        
      if [[ $bad -gt 0 ]]; then
        echo "Some rows in the table not accept this condition."
        continue
      fi
      chk_flag="True"
    else
      chk_flag="False"; operator=""; value=""
    fi
    awk -v oc="$old_column_name" -v cf="$chk_flag" -v op="$operator" -v val="$value" '
      BEGIN{ FS=":" ; OFS=":" }
      {
        if ( $1 == oc ){
          $12 = cf ; $13 = op ; $14 = val }
        print
      }
    ' "$meta_file" > "$meta_file.temp" && mv "$meta_file.temp" "$meta_file"
    break;;
   #-----------------------------------------------------------------
   6)
    if [[ "$is_pk" == "True" ]]; then
      echo "Column '$old_column_name' is already primary key."
      break
    fi

    # PK can't have empty values.
    empty=$(awk -F'|' -v n="$col_num" 'NR>1 && $n=="" {c++} END{print c+0}' "$data")
    if [[ $empty -gt 0 ]]; then
      echo "This column has empty values, can't make it primary key."
      continue
    fi
    # ok can't have duplicates values.
    dup=$(awk -F'|' -v n="$col_num" 'NR>1 && seen[$n]++ {c++} END{print c+0}' "$data")
    if [[ $dup -gt 0 ]]; then
          echo "This column has duplicate values, can't make it primary key."
	 continue
    fi

    # positions of the old PK columns in the table (empty if there is no PK).
    pk_cols=$(awk -F: '$3=="True"{print NR}' "$meta_file")
    if [[ ! -z $pk_cols ]]; then # true if file is empty ---> this mean it will be composite key.
      
      # composite key: the combination of old PK columns + this column must be unique.
      all_cols="$pk_cols $col_num"
      dup=$(awk -F'|' -v cols="$all_cols" '
        BEGIN{ n = split(cols, c, " ") }
        NR>1 {
          k = ""
          for (i = 1; i <= n; i++) k = k SUBSEP $(c[i])
          if (seen[k]++) d++
        }
        END{print d+0}' "$data")
      if [[ $dup -gt 0 ]]; then
        echo "Some rows are repeated with the composite key, can't make it."
        continue
      fi
    fi

    # the data is valid, now ask the user (composite_key changes th e meta file).
    meta=""
    composite_key
    fn=$?
    if [[ $fn -eq 0 ]]; then
      echo "Cancelled"
      continue
    fi
    new_pk="${meta:1}"      # True:False:False (composite) or True:False:True (first PK)

    # write the new PK in the column line, and clear FK and default.
    awk -v oc="$old_column_name" -v pk="$new_pk" '
      BEGIN{ FS=":" ; OFS=":" }
      {
        if ( $1 == oc ){
          split(pk, a, ":")
          $3 = a[1] ; $4 = a[2] ; $5 = a[3]
          $6 = "False" ; $7 = "" ; $8 = "" ; $9 = "" ; $10 = ""
          $11 = ""
        }
        print
      }
    ' "$meta_file" > "$meta_file.temp" && mv "$meta_file.temp" "$meta_file"
    break;;
    
    
   #------------------------------------------------------------- 
  7) echo "Cancelled"; return 0;;
  *) echo "Invalid Option";;
  esac
  
done

echo "Done the constraint updated :)"

}




