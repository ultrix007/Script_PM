#!/bin/bash

source Print.sh

Swap_Info() {
	
    for i in $(swapon -s | sed 1d | grep -E "partition|file" | awk '{print $3}'); do 
		((SUM=SUM+i)); 
	done

#	((SWAP_GB=SUM/1024/1024))

#	echo "$SWAP_GB"G
    echo "$((SWAP_GB=SUM/1024/1024))"GB
}

Print "${NC}" "$(Swap_Info)"
Write_File "${OUTPUT_FILE}" "$(Swap_Info)"