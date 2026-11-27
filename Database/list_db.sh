#!/usr/bin/bash

script_path="$(cd "$( dirname "$0" )" && pwd)"
root_path="$script_path/../DB"

((i=1))
echo "Avaliable Databases : "
for name in $( ls $root_path )
do
   echo $i')' $name
   ((i+=1))
done
