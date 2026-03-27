#!/bin/bash

source Print.sh

Swap_Info() {
	
    local SIZE_SUM=0
    local USED_SUM=0

    while read DEV TYPE SIZE USED; do
        SIZE_GB=$(awk "BEGIN {printf \"%.2f\n\", $SIZE/1024/1024}")
        USED_GB=$(awk "BEGIN {printf \"%.2f\n\", $USED/1024/1024}")        
#		echo "${TYPE} ${DEV} ${SIZE} ${SIZE_GB}"GB
		echo "${TYPE} ${DEV} ${SIZE_GB}GB ${USED_GB}"GB
        SIZE_SUM=$(awk "BEGIN {printf \"%.2f\n\", $SIZE_GB + $SIZE_SUM}")
        USED_SUM=$(awk "BEGIN {printf \"%.2f\n\", $USED_GB + $USED_SUM}")        
	done < <(sudo swapon -s | sed 1d | grep -E "partition|file" | awk '{print $1" "$2" "$3" "$4}')

	echo "Total : ${SIZE_SUM}GB, Used : ${USED_SUM}GB, Used(%) : $(awk "BEGIN {printf \"%.2f\n\", ($USED_SUM / $SIZE_SUM) * 100}")%"

}

Print "${NC}" "$(Swap_Info)"
Write_File "${OUTPUT_FILE}" "$(Swap_Info)"