#!/bin/bash

# 색상 정의
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m' # No Color

readonly OUTPUT_FILE="output.txt"

# 구분선 출력 함수
# 사용법 : print_line [COLOR] [CHAR] [LENGTH]
Print_Line() {
    local COLOR="${1:-$BLUE}"
    local CHAR="${2:-=}"
    local LENGTH="${3:-40}"

    echo -en "${COLOR}"; perl -e "print '${CHAR}' x ${LENGTH}"; echo -e "${NC}"
}

# 파일 출력 함수
# 사용법 :
Write_File() {
    local FILE="${1:-$OUTPUT_FILE}"
    local MSG="${2}"
#    echo "${OUTPUT_FILE} ${MSG}"
    echo -e "${MSG}" >> "${FILE}"
}

Print() {
    local COLOR="$1"
    local MESSAGE="$2"
    echo -en "${COLOR}"; echo -n "${MESSAGE}"; echo -e "${NC}"
}

#Print_Line "${BLUE}"
#Print "${GREEN}" "System Information"
#Print_Line "${RED}"
#Write_File "${OUTPUT_FILE}" "test"