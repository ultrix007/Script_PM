#!/bin/bash

# Script Information
#
#
#

# VERSION=0.1a

# Define Function
Print() {
	# $1 : ITEM
	# $2 : ITEM Value
	# $3 : Description
	if [ $# -eq 3 ]; then
		echo "$1,$2,$3"
	else
		echo "$1,$2"
	fi
}

Swap_Info() {
	for i in $(swapon -s | sed 1d | grep -E "partition|file" | awk '{print $3}'); 
	do 
		((SUM=SUM+i)); 
	done

	((SWAP_GB=SUM/1024/1024))

	echo "$SWAP_GB"G
}

Chk_Filesystem() {

	if [ $# -eq 0 ]; then 
		CHECK_VAL=0
	else
		CHECK_VAL=$1
	fi

	MAX=1

	if [ "$CHECK_VAL" -ne 0 ]; then
		while read -r fs usage
		do
			if [ "$usage" -ge "$CHECK_VAL" ]; then
				((MAX=MAX+1))
			fi
		done < <(df -h | grep -E -v "tmpfs|Filesystem" | awk '{print $6" "$5}' | sed -e 's/%//g')
	fi

	CNT=$(df -h | grep -c -E -v "tmpfs|Filesystem")
		
	echo -n '"'

	if [ "$CHECK_VAL" -eq 0 ]; then
	while read -r fs usage
	do
		((TMP_CNT=TMP_CNT+1))

		echo "[Debug] usage : $usage, check_val : $check_val"
		if [ "$usage" -ge "$CHECK_VAL" ]; then

			if [ "$TMP_CNT" -eq "$CNT" ]; then
				echo -n "[$TMP_CNT] $fs : ${usage}%"
			else
				echo "[$TMP_CNT] $fs : ${usage}%"
			fi

		fi
	done < <(df -h | grep -E -v "tmpfs|Filesystem" | awk '{print $6" "$5}' | sed -e 's/%//g')

	echo '"'
	fi

	TMP_CNT=1

	if [ "$CHECK_VAL" -ne 0 ]; then
		while read -r fs usage
  		do
			((TMP_CNT=TMP_CNT+1))

			if [ "$usage" -ge "$CHECK_VAL" ]; then
				if [ "$TMP_CNT" -eq "$MAX" ]; then
					echo -n "[$TMP_CNT] $fs : ${usage}%"
				else
					echo "[$TMP_CNT] $fs : ${usage}%"
				fi
			fi

		done < <(df -h | grep -E -v "tmpfs|Filesystem" | awk '{print $6" "$5}' | sed -e 's/%//g')
		echo '"'
	fi

}


Chk_SystemInformation() {
	# Check System Information
	# 1. CPU
	# 2. Memory
	# 3. Network
	# 4. OS
	# 5. NTP
	# 6. Kdump
	# 7. Filesystem

SCRIPT_NAME=$(basename "$0")
HOSTNAME=$(hostname)
CHECK_DATE=$(date +"%Y-%m-%d %H:%M:%S" | xargs)
BOOT_TIME=$(who -b | awk -F'system boot' '{print $2}' | xargs)
UPTIME=$(uptime | awk -F',' '{print $1}' | awk -F'up' '{print $2}' | xargs)

SYSTEM_MANUFACTURER=$(sudo sudo dmidecode -s system-manufacturer | xargs)
SYSTEM_PRODUCT_NAME=$(sudo dmidecode -s system-product-name | xargs)
SYSTEM_VERSION=$(sudo dmidecode -s system-version | xargs)

CPU_MODEL=$(lscpu | grep "Model name" | awk -F':' '{print $2}' | xargs)
CPU_CLOCK=$(lscpu | grep "CPU MHz" | awk -F':' '{print $2}' | xargs)
TOTAL_CORE=$(lscpu | grep -w "CPU(s)" | grep -v "-" | awk -F':' '{print $2}' | xargs)
CPU_SOCKET=$(lscpu | grep "Socket(s)" | awk -F':' '{print $2}' | xargs)
CORE_PER_SOCKET=$(lscpu | grep "Core(s) per socket" | awk -F':' '{print $2}' | xargs)
THREAD_PER_CORE=$(lscpu | grep "Thread(s) per core" | awk -F':' '{print $2}' | xargs)
ONLINE_CORE=$(lscpu | grep -i on-line | awk -F':' '{print $2}' | xargs)

MEM_INFO=$(lsmem | grep "Total online memory" | awk -F':' '{print $2}' | xargs)
SWAP_INFO=$(Swap_Info)

OS_INFO=$(hostnamectl | grep "Operating System" | awk -F':' '{print $2}' | xargs)
KERNEL_VERSION=$(uname -r)

IP_ADDR=$(ip a | grep -w inet | grep -v "127.0.0.1" | awk '{print $2}' | awk -F'/' '{print $1}')

NTP_ACTIVE_SERVER=$(chronyc sources | grep -E '^\^\*' | awk '{print $2}' | xargs)
NTP_TIME_DIFF=$(chronyc tracking | grep -i "system time" | awk '{print $4}' | xargs)

KDUMP_STATUS=$(systemctl status kdump | grep -E -i "Loaded|Active" | grep -v kexec | awk '{print $2}' | xargs)

FS_THRESHOLD=5

echo "------------------------------------------"

Print "Script Name" "$SCRIPT_NAME"
Print "Script Version" "$VERSION"

echo "------------------------------------------"

Print "Hostname" "$HOSTNAME"
Print "Product Manufacturer" "$SYSTEM_MANUFACTURER" "System Manufacturer Name"
Print "Product Name" "$SYSTEM_PRODUCT_NAME" "System Product Name"
echo

Print "CPU Model" "$CPU_MODEL"
Print "Clock Speed" "$CPU_CLOCK"
Print "Total Core(s)" "$TOTAL_CORE"
echo

Print "CPU Socket" "$CPU_SOCKET"
Print "Core/Socket" "$CORE_PER_SOCKET"
Print "Thread/Core" "$THREAD_PER_CORE"
echo

Print "Memory" "$MEM_INFO"
Print "Swap" "$SWAP_INFO"
Print "IP Address" "$IP_ADDR"
echo

Print "OS Information" "$OS_INFO"
Print "Kernel Version" "$KERNEL_VERSION"
Print "Check Date" "$CHECK_DATE" "PM Date"
echo

echo "------------------------------------------"
Print "Last Boot Date" "$BOOT_TIME"
Print "Uptime" "$UPTIME"
Print "NTP Sync" "$NTP_ACTIVE_SERVER"
Print "NTP Time Diff" "$NTP_TIME_DIFF"
echo

echo "------------------------------------------"
Print "Total Core(s)" "$TOTAL_CORE"
Print "Online Core(s)" "$ONLINE_CORE"
echo

echo "------------------------------------------"
Print "Memory Size" "$MEM_INFO"
Print "SWAP Size" "$SWAP_INFO"
echo


echo "------------------------------------------"
Print "Kdump Status" "$KDUMP_STATUS"
echo

echo "------------------------------------------"
}

Chk_SystemInformation

CHK_FILESYSTEM="$(Chk_Filesystem)"
Print "Filesystem Check" "$CHK_FILESYSTEM"
echo
CHK_FILESYSTEM="$(Chk_Filesystem $FS_THRESHOLD)"
Print "Filesystem Check(>$FS_THRESHOLD)" "$CHK_FILESYSTEM"

