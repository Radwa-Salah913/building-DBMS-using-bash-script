#!/usr/bin/bash


root_path="$DB_DIR"

((i=1))
echo "Avaliable Databases : "
for name in $( ls $root_path )
do
   echo $i')' $name
   ((i+=1))
done
