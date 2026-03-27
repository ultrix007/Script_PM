#! /bin/bash
##### Smart array #####
export INFOMGR_BYPASS_NONSA=1
#######################
PAMS_Release="v3.0.1404"                 ## PAMS Program version ( Version.Month.day )
ftp_enable="false"
Verbose=$1

export LANG=C
DATE=`date '+%Y%m%d'`
UPDATE=`date '+%Y/%m/%d %H:%M:%S'`
HOST=`hostname`
PATH=$PATH:/usr/local/bin:/usr/bin:/sbin:/bin:/usr/sbin
SAMS="true"

PAMS_LOG_DIR="/var/opt/pams"
REPORT_DIR="${PAMS_LOG_DIR}/data"
REPORT_TMP_DIR="${PAMS_LOG_DIR}/temp"
NET_TMP="${REPORT_TMP_DIR}/NET_TEMP"
REPORT_TMP="report.txt"
PERF_REPORT_TMP="perf_report.txt"
REPORT="LINUX_`hostname`_${DATE}"
CHECK_DIR="${PAMS_LOG_DIR}/check_dir"
rm -rf ${REPORT_TMP_DIR}/${REPORT_TMP}
rm -rf ${NET_TMP}
PAMS_tmp="${REPORT_TMP_DIR}/pams_temp.txt"

mkdir -p ${REPORT_TMP_DIR} 2> /dev/null
mkdir -p ${REPORT_DIR} 2> /dev/null
mkdir -p ${NET_TMP} 2> /dev/null



########################################################################################################
Verbose=$1                                   ## Display Var Setting
########################################################################################################
# FTP Function                                                                                         #
########################################################################################################

FTP() {

        /usr/bin/ftp -v -n << END_OF_FTP_SCRIPT

        open $fserver
        user $fuser $fpass
        asc
        prompt
        cd $fpath
        lcd ${REPORT_DIR}
        put ${REPORT}.fts
        quit

END_OF_FTP_SCRIPT
}


#--------------------------------------------------------------------
# Check execute option
#--------------------------------------------------------------------
DIS() {
        echo ""
        echo " Usage : mstlog.sh [-r|-h]"
        echo "         mstlog.sh [-o output file name] [-f ftp_server:user name:password | -F]"
        echo ""
        echo "    -h : Help"
        echo "    -r : Display pams version"
        echo "    -o : Output directory (absolute path)"
        echo "    -f : Transmit output file by FTP."
        echo "         FTP Server:User Name:Password"
        echo "    -F : Transmit output file by FTP (interactive mode)"
        echo ""
        exit
}

if [ $# -gt 0 ]; then

        for arg in $@; do

                case $arg in
                        -h)
                        DIS
                        ;;


                        -r)
                        echo ""
                        echo " PAMS_Version : $PAMS_Release"
                        echo ""
                        exit ;;

                        -o)
                        echo ""
                        outFILE=$(echo $0 $*|awk -F "-o" '{print $2}'|awk '{print $1}'|awk -F "/" '{print $NF}')
                        REPORT=`echo ${outFILE} | awk -F "\.fts$" {' print $1 '}`
                        REPORT_DIR=$(echo $0 $*|awk -F "-o" '{print $2}'|awk '{print $1}'|awk -F "/$outFILE" '{print $1}')
                        echo "${REPORT_DIR}/${outFILE}"
                        ;;

                        -f)
                        echo ""
                        ftp_enable=true

                        ftp_parm=$(echo $0 $*|awk -F "-f" '{print $2}'|awk '{print $1}'|sed 's/ //g' )
                        fserver=$(echo $ftp_parm|awk -F ":" '{print $1}')
                        fuser=$(echo $ftp_parm|awk -F ":" '{print $2}')
                        fpass=$(echo $ftp_parm|awk -F ":" '{print $3}')
                        fpath=$(echo $ftp_parm|awk -F ":" '{print $4}')

                        echo $fserver
                        echo $fuser
                        echo $fpass

                        ;;
                        -F)
                        echo ""
                        ftp_enable=true

                        echo -n "Enter your FTP server : "
                        read tt
                        fserver=$tt

                        echo -n "Enter your user name  : "
                        read tt
                        fuser=$tt

                        echo -n "Enter your password   : "
                        OLDSTTY=$(stty -g)
                        stty -echo
                        read tt
                        fpass=$tt
                        stty $OLDSTTY
                        echo ""

                        echo -n "Enter your the path   : "
                        read tt
                        fpath=$tt
                        echo "" ;;

                        -s)
                        SAMS="true"
                        ;;
                        -p)
                        perf_iterations=$(echo $0 $*|awk -F "-p" '{print $2}'|awk '{print $1}')
                        perf_iterations=`expr $perf_iterations \* 60`
                        #print $perf_iterations
                        ;;

                esac

        done

fi


####################################################################################################################################
OS_TEMP=`rpm -qa 2> /dev/null | grep -i release | egrep -vi "note|dvd" | egrep -i "sles|redhat|cent" | awk -F- {' print $1 '} |  tr [:lower:] [:upper:] 2> /dev/null`
SUPERDOME_CHECK=`/usr/sbin/dmidecode | grep -i "superdome flex" | wc -l`
if [ ${SUPERDOME_CHECK} -ge 1 ]; then
        SUPERDOME=1
else
        SUPERDOME=0

fi

TMP=0
TMP=`echo ${OS_TEMP} | egrep -i "sles|suse" | wc -l`
if [ ${TMP} -ge 1 ]; then
        OS_TEMP="SLES"
        OS_TEMP1=3
fi
TMP=`echo ${OS_TEMP} | egrep -i "rhel|redhat" | wc -l`
if [ ${TMP} -ge 1 ]; then
        OS_TEMP="REDHAT"
        OS_TEMP2=1
fi
TMP=`echo ${OS_TEMP} | egrep -i "cent|centos" | wc -l`
if [ ${TMP} -ge 1 ]; then
        OS_TEMP="CENTOS"
        OS_TEMP1=2
fi

if [ -f /usr/bin/dpkg ]; then
        TMP=`dpkg --list  2> /dev/null | grep -i ubuntu | wc -l`
        OS_TEMP="UBUNTU"
        OS_TEMP1=4
        UB=`lsb_release -a 2> /dev/null |grep Release  | awk {' print $2 '} |egrep -i "^12.*|14.*" | wc -l`
        if [ ${UB} -le 0 ]; then
                echo "PAMS Supported O/S Ubuntu 12.X , 14.X" > ${REPORT_TMP_DIR}/${REPORT_TMP}
                COMPLETED
                exit
        fi
fi
################################################################################################################################

PRINT() {
        # ${1} = START / END
        # ${2} = Seq. no
        # ${3} = Description
        echo "##-- |${DATE}|LINUX|${1}|${2}|${HOST}|${3}|${UPDATE}| --#"
}

############ Check the O/S free space (KByte) ############
TMP=`df -k /var/opt/pams | grep -v "Mounted on" | wc -l`
if [ ${TMP} -eq 2 ]; then
        C_SPACE=`df -k /var/opt/pams | grep -v "Mounted on" | awk {' print $3 '} | grep -v "^ *$"`
else
        C_SPACE=`df -k /var/opt/pams | grep -v "Mounted on" | awk {' print $4 '} | grep -v "^ *$"`
fi
R_G=1                                                                               # 1 GB
R_SPACE=`expr ${R_G} \* 1024 \* 1024`

## Performance Data ##
PERF_DATA() {
        rm -rf ${PAMS_LOG_DIR}/perf.log 2> /dev/null
        rm -rf ${CHECK_DIR}/perf_sub.sh 2> /dev/null
        echo "==========================================================="                               >> ${PAMS_LOG_DIR}/perf.log
        echo " Check already running sar"                                                                >> ${PAMS_LOG_DIR}/perf.log
        echo "==========================================================="                               >> ${PAMS_LOG_DIR}/perf.log

        chk_PERF_PROCESS=`ps auxfw | egrep -i "perf_sub.sh|sar -qBrdu" | grep -v grep`
        if [ "$chk_PERF_PROCESS" ]; then
                echo "Already running performance gathering process,"                                        >> ${PAMS_LOG_DIR}/perf.log
                echo "The process will be killed befor running new process "                                 >> ${PAMS_LOG_DIR}/perf.log
                echo ""                                                                                      >> ${PAMS_LOG_DIR}/perf.log
                echo "---------------------------------"                                                     >> ${PAMS_LOG_DIR}/perf.log
                echo "Current Status"                                                                        >> ${PAMS_LOG_DIR}/perf.log
                echo "---------------------------------"                                                     >> ${PAMS_LOG_DIR}/perf.log
                echo "# ps auxfw | egrep -i \"perf_sub.sh|sar -qBrdu\" | grep -v grep"                       >> ${PAMS_LOG_DIR}/perf.log
                ps auxfw | egrep -i "perf_sub.sh|sar -qBrdu" | grep -v grep                                  >> ${PAMS_LOG_DIR}/perf.log
                echo ""                                                                                      >> ${PAMS_LOG_DIR}/perf.log
                echo "---------------------------------"                                                     >> ${PAMS_LOG_DIR}/perf.log
                echo "Kill process"                                                                          >> ${PAMS_LOG_DIR}/perf.log
                echo "---------------------------------"                                                     >> ${PAMS_LOG_DIR}/perf.log
                ps auxfw | egrep -i "perf_sub.sh|sar -qBrdu" | grep -v grep |awk '{print "kill -9 "$2}'|sh -x >> ${PAMS_LOG_DIR}/perf.log 2>&1
                echo "killed process status with "$?                                                         >> ${PAMS_LOG_DIR}/perf.log
                echo ""                                                                                      >> ${PAMS_LOG_DIR}/perf.log

                echo "---------------------------------"                                                     >> ${PAMS_LOG_DIR}/perf.log
                echo "Result of kill process"                                                                >> ${PAMS_LOG_DIR}/perf.log
                echo "---------------------------------"                                                     >> ${PAMS_LOG_DIR}/perf.log
                echo "# ps auxfw | egrep -i \"perf_sub.sh|sar -qBrdu\" | grep -v grep"                       >> ${PAMS_LOG_DIR}/perf.log
                ps auxfw | egrep -i "perf_sub.sh|sar -qBrdu" | grep -v grep                                  >> ${PAMS_LOG_DIR}/perf.log
                echo ""                                                                                      >> ${PAMS_LOG_DIR}/perf.log
        fi


        echo "==========================================================="                               >> ${PAMS_LOG_DIR}/perf.log
        echo " Excute Sar"                                                                               >> ${PAMS_LOG_DIR}/perf.log
        echo "==========================================================="                               >> ${PAMS_LOG_DIR}/perf.log
        perf_REPORT=$(echo ${REPORT} | sed 's/LINUX_/PERF_LINUX_/g')

        if [ "$perf_iterations" ]; then
                echo "sar -qBrdu 60 $perf_iterations >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}"            >> ${PAMS_LOG_DIR}/perf.log

                rm -rf ${REPORT_TMP_DIR}/${PERF_REPORT_TMP} 2> /dev/null
                PRINT START "0001" "Performance Outfile Metadata"                   >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}
                echo "Performance"                                                  >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}
                PRINT ENDED "0001" "Performance Outfile Metadata"                   >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}

                for i in 0160 0291 0440 0113 0730 0760 0770 0753 0387 0390 1192; do
                        SEQ="${i}"
                        DES=`cat ${REPORT_TMP_DIR}/${SEQ}_DES.txt`
                        PRINT START ${SEQ} "${DES}"                                 >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}
                        echo "# `cat ${REPORT_TMP_DIR}/${SEQ}_command.txt`"         >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}
                        cat ${REPORT_TMP_DIR}/${SEQ}.txt                            >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}
                        PRINT ENDED ${SEQ} "${DES}"                                 >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}
                done

                PRINT START 7000 "Performance Data"                                                      >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}
                TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
                if [ ${TMP} -ge 1 ]; then
                        echo "export LANG=en_US.UTF-8"                                                           >> ${CHECK_DIR}/perf_sub.sh
                        echo "export LC_TINE=en_US.UTF-8"                                                        >> ${CHECK_DIR}/perf_sub.sh
                else
                        echo "export LC_TIME=en_US"                                                              >> ${CHECK_DIR}/perf_sub.sh
                fi
                echo "sar -qBrdu 60 $perf_iterations  >> ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}"           >> ${CHECK_DIR}/perf_sub.sh
                echo "echo \"##-- |${DATE}|LINUX|ENDED|7000|${HOST}|"Performance Data"|${UPDATE}| --#\" >>  ${REPORT_TMP_DIR}/${PERF_REPORT_TMP}" >>  ${CHECK_DIR}/perf_sub.sh

                echo "mv ${REPORT_TMP_DIR}/${PERF_REPORT_TMP} ${REPORT_DIR}/${perf_REPORT}.log 2> /dev/null" >> ${CHECK_DIR}/perf_sub.sh
                echo "mv ${REPORT_DIR}/${perf_REPORT}.log ${REPORT_DIR}/${perf_REPORT}.fts 2>/dev/null"  >> ${CHECK_DIR}/perf_sub.sh
                echo "gzip -f ${REPORT_DIR}/${perf_REPORT}.fts 2> /dev/null"                             >> ${CHECK_DIR}/perf_sub.sh
                echo "mv ${REPORT_DIR}/${perf_REPORT}.fts.gz ${REPORT_DIR}/${perf_REPORT}.fts 2> /dev/null" >> ${CHECK_DIR}/perf_sub.sh


                echo "# pkm append"                                                                      >> ${CHECK_DIR}/perf_sub.sh
                echo "export JAVA_HOME=/opt/java7"                                                       >> ${CHECK_DIR}/perf_sub.sh

                echo "export FTS_HOME=/opt/fts/hp-fts-agent"                                             >> ${CHECK_DIR}/perf_sub.sh

                echo "export CLASSPATH=\$FTS_HOME"                                                        >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$JAVA_HOME/jre/lib/rt.jar"                             >> ${CHECK_DIR}/perf_sub.sh

                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons-beanutils.jar"                   >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons-digester.jar"                    >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons-fileupload.jar"                  >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons-logging.jar"                     >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/DBPool_v4.8.3.jar"                       >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/jcalendar-1.3.2.jar"                     >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/jtds-1.2.2.jar"                          >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/log4j-1.2.14.jar"                        >> ${CHECK_DIR}/perf_sub.sh

                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons/commons-collections-3.2.1.jar"   >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons/commons-dbcp-1.3.jar"            >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons/commons-io-1.4.jar"              >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons/commons-pool-1.5.5.jar"          >> ${CHECK_DIR}/perf_sub.sh
                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/lib/commons/mail-1.4.jar"                    >> ${CHECK_DIR}/perf_sub.sh

                echo "export CLASSPATH=\$CLASSPATH:\$FTS_HOME/bin/hp-fts-agent-1.0.6.jar"                  >> ${CHECK_DIR}/perf_sub.sh

                echo "echo \$CLASSPATH"                                                                   >> ${CHECK_DIR}/perf_sub.sh

                echo "\$JAVA_HOME/bin/java -Dserver.base=\$FTS_HOME -classpath \$CLASSPATH -Xms32m -Xmx64m com.hp.solutions.fts.agent.ftsAgentTX"   >> ${CHECK_DIR}/perf_sub.sh

                nohup sh ${CHECK_DIR}/perf_sub.sh 2> /dev/null &
        fi

}





#################################### Multiple Command ######################################

############################################################################################
# Cluster Information
############################################################################################

rm -rf ${REPORT_TMP_DIR}/clu*.tmp


if [ -f /etc/cluster/cluster.conf ]; then
        PRINT START 0001 "Check the Redhat Cluster"     >> ${REPORT_TMP_DIR}/${REPORT_TMP}
        echo "config::security::ha"                     >> ${REPORT_TMP_DIR}/${REPORT_TMP}
        PRINT ENDED 0001 "Check the Redhat Cluster"     >> ${REPORT_TMP_DIR}/${REPORT_TMP}
else
        PRINT START 0001 "Check the Redhat Cluster"     >> ${REPORT_TMP_DIR}/${REPORT_TMP}
        echo "config::security"                         >> ${REPORT_TMP_DIR}/${REPORT_TMP}
        PRINT ENDED 0001 "Check the Redhat Cluster"     >> ${REPORT_TMP_DIR}/${REPORT_TMP}
fi


CLU_NAME=$(cat /etc/cluster/cluster.conf 2> /dev/null |grep "<cluster config_version"|awk -F "name=" '{print $2}'|sed 's/\"//g'|sed 's/>//g')


CLU_NODE_NAME=$(cat /etc/cluster/cluster.conf 2> /dev/null |grep "<clusternode name="| \
                    awk '{print $2}'| \
                    awk -F "=" '{node=node"::"$2} END {sub("^::","",node);print node}'|sed 's/\"//g')

clustat -l -x > ${REPORT_TMP_DIR}/clu.tmp

for svc in $(cat ${REPORT_TMP_DIR}/clu.tmp|awk -F "<group name=" '/<group name=/ {print $2}'|awk '{print $1}')
do
    SVC_NAME=$(cat ${REPORT_TMP_DIR}/clu.tmp|grep "<group name=$svc"|awk -F "group name=" '{print $2}'| \
                   awk '{print $1}'|sed 's/\"//g'|awk -F ":" '{print $2}')
    SVC_OWNER=$(cat ${REPORT_TMP_DIR}/clu.tmp|grep "<group name=$svc"|awk -F " owner=" '{print $2}'|awk '{print $1}'|sed 's/\"//g')

    HB_IP=$(cat /etc/hosts|grep $SVC_OWNER|awk '{print $1}')
    IP_TRUE=$(ifconfig -a|grep $HB_IP|awk '{print $2}')

    if [ "$IP_TRUE" ];
    then
       echo "::$SVC_NAME" >> ${REPORT_TMP_DIR}/clu_pkg.tmp

       cat /etc/cluster/cluster.conf|while read line
       do
         Flag_TMP=$(echo $line|grep ^"<service " |grep "$SVC_NAME")

         if [ "$Flag_TMP" ]
         then
            Flag_ON="ON"
         fi

         if [ "$Flag_ON" = "ON" ]
         then

            Flag_OFF=$(echo $line|grep ^"</service>")

            if [ "$Flag_OFF" ]
            then
               break;
            else
               echo $line|awk -F " ref=" '{if($1=="<ip") printf "::"$2}'|sed 's/>//g'|sed 's/\"//g' >> ${REPORT_TMP_DIR}/clu_vip.tmp
               echo $line|awk -F " ref=" '{if($1=="<fs") printf "::"$2}'|sed 's/>//g'|sed 's/\"//g' >> ${REPORT_TMP_DIR}/clu_fs.tmp
            fi
         fi
       done
    fi
done

CLU_SINGLE_PKG=$(cat ${REPORT_TMP_DIR}/clu_pkg.tmp 2> /dev/null|sed 's/^:://g')
CLU_VIR_IP=$(cat ${REPORT_TMP_DIR}/clu_vip.tmp 2> /dev/null|sed 's/^:://g')
CLU_FAILOVER_VG=$(cat ${REPORT_TMP_DIR}/clu_fs.tmp 2> /dev/null|sed 's/^:://g')
CLU_TYPE=$(rpm -qi cman|grep ^Version|awk -F ":" '{print $2}'|awk '{print "RHCS_"$1}'|sed 's/ //g')
CLU_MULTI_PKG=""
CLU_SHARED_VG=""

PRINT START 0003 "Check the Redhat Cluster"     >> ${REPORT_TMP_DIR}/${REPORT_TMP}
printf $CLU_NAME"|"$CLU_NODE_NAME"|"$CLU_SINGLE_PKG"|"$CLU_MULTI_PKG"|"$CLU_FAILOVER_VG"|"$CLU_SHARED_VG"|"$CLU_VIR_IP"|"$CLU_TYPE"\n"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
PRINT ENDED 0003 "Check the Redhat Cluster"     >> ${REPORT_TMP_DIR}/${REPORT_TMP}


RHCS() {
        rm -rf ${REPORT_TMP_DIR}/RHCS_tmp
        if [ -f /etc/cluster/cluster.conf ]; then
                PRINT START 8000 "Check the /etc/cluster/cluster.conf"
                cat /etc/cluster/cluster.conf  > ${REPORT_TMP_DIR}/RHCS_tmp 2>> ${REPORT_TMP_DIR}/RHCS_tmp
                cat  ${REPORT_TMP_DIR}/RHCS_tmp
                PRINT ENDED 8000 "Check the /etc/cluster/cluster.conf"

                PRINT START 8001 "Verify /etc/cluster/cluster.conf"
                ccs_config_validate > ${REPORT_TMP_DIR}/RHCS_tmp 2>> ${REPORT_TMP_DIR}/RHCS_tmp
                cat  ${REPORT_TMP_DIR}/RHCS_tmp
                PRINT ENDED 8001 "Verify /etc/cluster/cluster.conf"

                PRINT START 8002 "Check the Status of Cluster"
                clustat -l > ${REPORT_TMP_DIR}/RHCS_tmp 2>> ${REPORT_TMP_DIR}/RHCS_tmp
                cat  ${REPORT_TMP_DIR}/RHCS_tmp
                PRINT ENDED 8002 "Check the Status of Cluster"

                PRINT START 8003 "Check the Status of cman"
                service cman status > ${REPORT_TMP_DIR}/RHCS_tmp 2>> ${REPORT_TMP_DIR}/RHCS_tmp
                cat  ${REPORT_TMP_DIR}/RHCS_tmp
                PRINT ENDED 8003 "Check the Status of cman"

                PRINT START 8004 "Check the Status of rgmanager"
                service rgmanager status > ${REPORT_TMP_DIR}/RHCS_tmp 2>> ${REPORT_TMP_DIR}/RHCS_tmp
                cat  ${REPORT_TMP_DIR}/RHCS_tmp
                PRINT ENDED 8004 "Check the Status of rgmanager"


                PRINT START 8005 "Check the Services on RHCS"
                for i in `cat /etc/cluster/cluster.conf | sed -n '/resources/,/\/resources/p' | grep "script file" | awk -F"script file=" '{ print $2 }' | awk '{ print $1 }'`; do
                        rm -rf ${REPORT_TMP_DIR}/RHCS_tmp 2> /dev/null
                        echo "# ${i} status"
                        echo "${i} status" | sh > ${REPORT_TMP_DIR}/RHCS_tmp 2>>  ${REPORT_TMP_DIR}/RHCS_tmp
                        cat ${REPORT_TMP_DIR}/RHCS_tmp
                done
                PRINT ENDED 8005 "Check the Services on RHCS"


                PRINT START 8006 "Check the Cluster nodes"
                rm -rf  ${REPORT_TMP_DIR}/RHCS_tmp 2> /dev/null
                for i in `cat /etc/cluster/cluster.conf | grep "clusternode name=" | grep nodeid | awk -F"clusternode name=" '{ print $2 }' | awk '{ print $1 }'`; do
                        echo "# ping -c 2 ${i}" >> ${REPORT_TMP_DIR}/RHCS_tmp
                        PING_HOST=`echo ${i} | sed 's/"//g'`
                        ping -c 2 ${PING_HOST} >> ${REPORT_TMP_DIR}/RHCS_tmp 2>>  ${REPORT_TMP_DIR}/RHCS_tmp
                        echo "=======================" >> ${REPORT_TMP_DIR}/RHCS_tmp
                done
                cat ${REPORT_TMP_DIR}/RHCS_tmp
                rm -rf  ${REPORT_TMP_DIR}/RHCS_tmp 2> /dev/null
                PRINT ENDED 8006 "Check the Cluster nodes"

                PRINT START 8007 "Check the Bonding Status"
                ls -1 /proc/net/bonding | awk '{ print $1; system("cat /proc/net/bonding/"$1); print "\n"}'
                PRINT ENDED 8007 "Check the Bonding Status"



                LINE=`cat /etc/cluster/cluster.conf  | sed -n '/fencedevices/,/\/fencedevices/p' | grep "fencedevice agent" | wc -l`
                PRINT START 8008 "Check the Fencing Devices"
                for i in `seq 1 ${LINE}`; do
                        FENCE_TMP=`cat /etc/cluster/cluster.conf  | sed -n '/fencedevices/,/\/fencedevices/p' | grep "fencedevice agent" | awk NR==${i}`
                        FENCE_IP=`echo "${FENCE_TMP}" | awk -F"ipaddr=" '{ print $2 }' | awk '{ print $1 }' | sed 's/\/>//g'`
                        FENCE_ID=`echo "${FENCE_TMP}" | awk -F"login=" '{ print $2 }' | awk '{ print $1 }' | sed 's/\/>//g'`
                        FENCE_PW=`echo "${FENCE_TMP}" | awk -F"passwd=" '{ print $2 }' | awk '{ print $1 }' | sed 's/\/>//g'`
                        echo "# fence_ipmilan -a ${FENCE_IP} -l ${FENCE_ID} -p ${FENCE_PW} -P -o status"
                        fence_ipmilan -a ${FENCE_IP} -l ${FENCE_ID} -p ${FENCE_PW} -P -o status > ${REPORT_TMP_DIR}/RHCS_tmp 2>>  ${REPORT_TMP_DIR}/RHCS_tmp
                        cat  ${REPORT_TMP_DIR}/RHCS_tmp
                done
                PRINT ENDED 8008 "Check the Fencing Devices"

        else

                PRINT START 8000 "Check the /etc/cluster/cluster.conf"
                echo ""
                PRINT ENDED 8000 "Check the /etc/cluster/cluster.conf"

                PRINT START 8001 "Verify cluster.conf file"
                echo ""
                PRINT ENDED 8001 "Verify cluster.conf file"

                PRINT START 8002 "Check the Status of Cluster"
                echo ""
                PRINT ENDED 8002 "Check the Status of Cluster"

                PRINT START 8003 "Check the Status of cman"
                echo ""
                PRINT ENDED 8003 "Check the Status of cman"

                PRINT START 8004 "Check the Status of rgmanager"
                echo ""
                PRINT ENDED 8004 "Check the Status of rgmanager"


                PRINT START 8005 "Check the Service on RHCS"
                echo ""
                PRINT ENDED 8005 "Check the Service on RHCS"

                PRINT START 8006 "Check the Cluster nodes"
                echo ""
                PRINT ENDED 8006 "Check the Cluster nodes"

                PRINT START 8007 "Check the Bonding Status"
                echo ""
                PRINT ENDED 8007 "Check the Bonding Status"

                PRINT START 8008 "Check the Fencing Devices"
                echo ""
                PRINT ENDED 8008 "Check the Fencing Devices"
        fi
}







####################################################################################################################################
if [ ${OS_TEMP1} -eq 1 -o ${OS_TEMP1} -eq 2 ]; then
        if [ -f /etc/hostname ]; then
                echo "cat /etc/hostname"        > ${REPORT_TMP_DIR}/0031_command.txt
                cat /etc/hostname               > ${REPORT_TMP_DIR}/0031.txt 2> /dev/null
                echo $?                         > ${REPORT_TMP_DIR}/0031_result.txt
        else
                echo "cat /etc/sysconfig/network" > ${REPORT_TMP_DIR}/0031_command.txt
                cat /etc/sysconfig/network | grep HOSTNAME | awk -F"=" '{ print $2 }' | sed 's/"//g' 2> /dev/null > ${REPORT_TMP_DIR}/0031.txt 2> /dev/null
                echo $?     > ${REPORT_TMP_DIR}/0031_result.txt
        fi

elif [ ${OS_TEMP1} -eq 3 ]; then
        echo "cat /etc/HOSTNAME" > ${REPORT_TMP_DIR}/0032_command.txt
        cat /etc/HOSTNAME > ${REPORT_TMP_DIR}/0032.txt 2> /dev/null
        echo $?           > ${REPORT_TMP_DIR}/0032_result.txt

else
        echo "cat /etc/hostname" > ${REPORT_TMP_DIR}/0033_command.txt
        cat /etc/hostname > ${REPORT_TMP_DIR}/0033.txt 2> /dev/null
        echo $?           > ${REPORT_TMP_DIR}/0033_result.txt
fi

echo "rpm -qa | grep -i release | grep -v Notes | awk -F- '{' print \$1 }'"             > ${REPORT_TMP_DIR}/0051_command.txt

case ${OS_TEMP} in
        REDHAT)
                echo "RHEL" > ${REPORT_TMP_DIR}/0051.txt 2> /dev/null
                echo $?     > ${REPORT_TMP_DIR}/0051_result.txt
        ;;
        CENTOS)
                echo "CENT" > ${REPORT_TMP_DIR}/0051.txt 2> /dev/null
                echo $?     > ${REPORT_TMP_DIR}/0051_result.txt
        ;;
        SLES)
                echo "SUSE" > ${REPORT_TMP_DIR}/0051.txt 2> /dev/null
                echo $?     > ${REPORT_TMP_DIR}/0051_result.txt
        ;;
        UBUNTU)
                echo "cat /etc/lsb-release  | grep -i DISTRIB_ID | awk -F= {' print \$2 '}"    > ${REPORT_TMP_DIR}/0051_command.txt
                echo "UBUNTU" > ${REPORT_TMP_DIR}/0051.txt 2> /dev/null
                echo $?       > ${REPORT_TMP_DIR}/0051_result.txt
        ;;
esac

echo "getent passwd |grep '^[^:]\+::'"          > ${REPORT_TMP_DIR}/0071_command.txt
getent passwd |grep '^[^:]\+::'                 > ${REPORT_TMP_DIR}/0071.txt 2> /dev/null
echo $?                                         > ${REPORT_TMP_DIR}/0071_result.txt

echo "getent shadow |grep '^[^:]\+::'"          > ${REPORT_TMP_DIR}/0072_command.txt
getent shadow |grep '^[^:]\+::'                 > ${REPORT_TMP_DIR}/0072.txt 2> /dev/null
echo $?                                         > ${REPORT_TMP_DIR}/0072_result.txt

#echo "getent passwd|gawk -F: '{print "ls -al "$6}' |sh |grep .rhosts"  > ${REPORT_TMP_DIR}/0073_command.txt
#getent passwd|gawk -F: '{print "ls -al "$6}' |sh |grep .rhosts                 > ${REPORT_TMP_DIR}/0073.txt 2> /dev/null
#echo $?                                                                        > ${REPORT_TMP_DIR}/0073_result.txt

#echo "for i in \`cat /etc/passwd | awk -F":" \'{ print $1"::"$3 }'\` ; do NAME=\`echo ${i} | awk -F"::" '{ print $1 }'\`; USER_ID=\`echo ${i} | awk -F"::" '{ print $2 }'\`; LOCK=\`passwd -S \${NAME}| awk '{ print $2 }'\`;echo "\${NAME} \${USER_ID} \${LOCK}"; done"                > ${REPORT_TMP_DIR}/0076_command.txt




echo 'echo $TMOUT'                              > ${REPORT_TMP_DIR}/0081_command.txt
echo $TMOUT                                     > ${REPORT_TMP_DIR}/0081.txt 2> /dev/null
echo $?                                         > ${REPORT_TMP_DIR}/0081_result.txt

echo 'echo $HISTSIZE'                           > ${REPORT_TMP_DIR}/0082_command.txt
echo $HISTSIZE                                  > ${REPORT_TMP_DIR}/0082.txt 2> /dev/null
echo $?                                         > ${REPORT_TMP_DIR}/0082_result.txt


MEM_CHECK=`free -m | grep -i avai | wc -l`

if [ ${MEM_CHECK} -ge 1 ]; then
        free -m  > ${REPORT_TMP_DIR}/MEM_TMP
        USED_MEM=`cat ${REPORT_TMP_DIR}/MEM_TMP | grep -i "mem" | grep -vi swap | awk '{ print $3 }'`
        FREE_MEM=`cat ${REPORT_TMP_DIR}/MEM_TMP | grep -i "mem" | grep -vi swap | awk '{ print $4 }'`

else
        cat /proc/meminfo  | egrep -i "buffers|cached|memtotal|memfree" | grep -vi swap > ${REPORT_TMP_DIR}/MEM_TMP

        BUFFER_TMP=`cat ${REPORT_TMP_DIR}/MEM_TMP | grep -i buffers | awk '{ print $2 }'`
        BUFFER=`echo "scale=2;${BUFFER_TMP}/1024" | bc`

        CACHED_TMP=`cat ${REPORT_TMP_DIR}/MEM_TMP | grep -i cached | awk '{ print $2 }'`
        CACHED=`echo "scale=2;${CACHED_TMP}/1024" | bc`

        MEMTOTAL_TMP=`cat ${REPORT_TMP_DIR}/MEM_TMP | grep -i memtotal | awk '{ print $2 }'`
        MEMTOTAL=`echo "scale=2;${MEMTOTAL_TMP}/1024" | bc`

        MEMFREE_TMP=`cat ${REPORT_TMP_DIR}/MEM_TMP | grep -i memfree | awk '{ print $2 }'`
        MEMFREE=`echo "scale=2;${MEMFREE_TMP}/1024" | bc`

        USED_TMP=`echo "scale=2;${MEMTOTAL}-${MEMFREE}" | bc | awk -F"." '{ print $1 }'`
        TOTAL_MEM=`echo ${MEMTOTAL} | awk -F"." '{ print $1 }'`
        USED_MEM=`echo "scale=2;${USED_TMP}-${BUFFER}-${CACHED}" | bc | awk -F"." '{ print $1 }'`
        FREE_MEM=`echo "scale=2;${TOTAL_MEM}-${USED_MEM}" | bc | awk -F"." '{ print $1}'`
fi

echo "free -m or cat /proc/meminfo"                             > ${REPORT_TMP_DIR}/0111_command.txt
echo "-/+ buffers/cache:        $USED_MEM        $FREE_MEM"     > ${REPORT_TMP_DIR}/0111.txt 2> /dev/null
echo $?                                                         > ${REPORT_TMP_DIR}/0111_result.txt


echo "cat /proc/stat|grep btime|awk '{print \$2}'" > ${REPORT_TMP_DIR}/0171_command.txt
if [ ! -f ${CHECK_DIR}/last_bootup_time.txt ]; then
        cat /proc/stat|grep btime|awk '{print $2}' > ${CHECK_DIR}/last_bootup_time.txt
        boot_time=$(cat ${CHECK_DIR}/last_bootup_time.txt)
else
        boot_time=$(cat ${CHECK_DIR}/last_bootup_time.txt)
fi

curr_time=$(date "+%s")
curr_uptime=$(cat /proc/uptime|awk '{print $1}')
temp_time=$(echo $curr_time | awk -v uptime=$curr_uptime '{ printf "%d\n", $1-uptime }')

if [ $temp_time -gt $boot_time ]; then
        diff_time=$((($curr_time-$boot_time)/3600))
        curr_uptime=$(uptime -p)
        echo "This server has been rebooted"                                             > ${REPORT_TMP_DIR}/0171.txt
        echo "Expected time is $diff_time hour, but the current uptime is $curr_uptime" >> ${REPORT_TMP_DIR}/0171.txt
else
        echo "OK"                                                                        > ${REPORT_TMP_DIR}/0171.txt
fi
cat /proc/stat|grep btime | awk '{print $2}' > ${CHECK_DIR}/last_bootup_time.txt
echo $?                                                                                  > ${REPORT_TMP_DIR}/0171_result.txt


HOST=`hostname 2> /dev/null`
echo "ps -ef | cut -c39- | sort -nr | head -25 | awk '{ printf("%10s %s\n", \$1, \$2); }'"> ${REPORT_TMP_DIR}/0190_command.txt
ps -ef | cut -c39- | sort -nr | head -25 | awk '{ printf("%10s %s\n", $1, $2); }'       > ${REPORT_TMP_DIR}/0190.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0190_result.txt

echo "ps -e -o 'vsz pid ruser cpu time args' | sort -nr | head -25"                     > ${REPORT_TMP_DIR}/0200_command.txt
ps -e -o 'vsz pid ruser cpu time args' | sort -nr | head -25                            > ${REPORT_TMP_DIR}/0200.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0200_result.txt

echo "last | grep boot"                                                                 > ${REPORT_TMP_DIR}/0210_command.txt
last | grep boot                                                                        > ${REPORT_TMP_DIR}/0210.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0210_result.txt

# echo "alias"                                                                          > ${REPORT_TMP_DIR}/0220_command.txt
# su - -c alias                                                                         > ${REPORT_TMP_DIR}/0220.txt 2> /dev/null
# echo $?                                                                                       > ${REPORT_TMP_DIR}/0220_result.txt

if [ -f /etc/inittab ]; then
        echo 'egrep -v "^#|^ *$" /etc/inittab'                                          > ${REPORT_TMP_DIR}/0230_command.txt
        egrep -v "^#|^ *$" /etc/inittab                                                 > ${REPORT_TMP_DIR}/0230.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0230_result.txt
else
        echo 'egrep -v "^#|^ *$" /etc/inittab'                                          > ${REPORT_TMP_DIR}/0230_command.txt
        echo '/etc/inittab file does not exist'                                         > ${REPORT_TMP_DIR}/0230.txt
        echo $?                                                                         > ${REPORT_TMP_DIR}/0230_result.txt

fi

echo 'systemctl list-unit-files'                                                         > ${REPORT_TMP_DIR}/0231_command.txt
systemctl list-unit-files 2> /dev/null                                                   > ${REPORT_TMP_DIR}/0231.txt
echo $?                                                                                  > ${REPORT_TMP_DIR}/0231_result.txt

echo "systemctl status kdump"                                                           > ${REPORT_TMP_DIR}/0247_command.txt
systemctl status kdump 2> /dev/null                                                     > ${REPORT_TMP_DIR}/0247.txt
echo "0"                                                                                > ${REPORT_TMP_DIR}/0247_result.txt

echo "who -r"                                                                           > ${REPORT_TMP_DIR}/0250_command.txt
who -r | awk {' print $2 '} 2> /dev/null                                                > ${REPORT_TMP_DIR}/0250.txt
echo $?                                                                                 > ${REPORT_TMP_DIR}/0250_result.txt

echo "/usr/sbin/dmidecode | grep Product"                                               > ${REPORT_TMP_DIR}/0300_command.txt
/usr/sbin/dmidecode | grep Product                                                      > ${REPORT_TMP_DIR}/0300.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0300_result.txt



echo 'egrep -v "^#|^ *$" /opt/hp/hp-snmp-agents/cma.conf'                               > ${REPORT_TMP_DIR}/0330_command.txt
egrep -v "^#|^ *$" /opt/hp/hp-snmp-agents/cma.conf                                      > ${REPORT_TMP_DIR}/0330.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0330_result.txt

# echo 'egrep -v "^#|^ *$" /var/spool/compaq/cma.log'                                   > ${REPORT_TMP_DIR}/0340_command.txt
# egrep -v "^#|^ *$" /var/spool/compaq/cma.log                                          > ${REPORT_TMP_DIR}/0340.txt 2> /dev/null
# echo $?                                                                                       > ${REPORT_TMP_DIR}/0340_result.txt

echo 'egrep -v "^#|^ *$" /var/cpq/Component.log'                                        > ${REPORT_TMP_DIR}/0350_command.txt
egrep -v "^#|^ *$" /var/cpq/Component.log                                               > ${REPORT_TMP_DIR}/0350.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0350_result.txt

echo 'egrep -v "^#|^ *$" /etc/snmp/snmpd.conf'                                          > ${REPORT_TMP_DIR}/0360_command.txt
egrep -v "^#|^ *$" /etc/snmp/snmpd.conf                                                 > ${REPORT_TMP_DIR}/0360.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0360_result.txt


echo 'hpasmcli -s "show asr"'                                                           > ${REPORT_TMP_DIR}/0370_command.txt
hpasmcli -s "show asr"                                                                  > ${REPORT_TMP_DIR}/0370.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0370_result.txt

echo 'hpasmcli -s "show boot"'                                                          > ${REPORT_TMP_DIR}/0371_command.txt
hpasmcli -s "show boot"                                                                 > ${REPORT_TMP_DIR}/0371.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0371_result.txt

echo 'hpasmcli -s "show dimm"'                                                          > ${REPORT_TMP_DIR}/0372_command.txt
hpasmcli -s "show dimm"                                                                 > ${REPORT_TMP_DIR}/0372.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0372_result.txt

echo 'hpasmcli -s "show f1"'                                                            > ${REPORT_TMP_DIR}/0373_command.txt
hpasmcli -s "show f1"                                                                   > ${REPORT_TMP_DIR}/0373.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0373_result.txt

echo 'hpasmcli -s "show fans"'                                                          > ${REPORT_TMP_DIR}/0374_command.txt
hpasmcli -s "show fans"                                                                 > ${REPORT_TMP_DIR}/0374.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0374_result.txt

echo 'hpasmcli -s "show ht"'                                                            > ${REPORT_TMP_DIR}/0375_command.txt
hpasmcli -s "show ht"                                                                   > ${REPORT_TMP_DIR}/0375.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0375_result.txt

echo 'hpasmcli -s "show ipl"'                                                           > ${REPORT_TMP_DIR}/0376_command.txt
hpasmcli -s "show ipl"                                                                  > ${REPORT_TMP_DIR}/0376.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0376_result.txt

echo 'hpasmcli -s "show name"'                                                          > ${REPORT_TMP_DIR}/0377_command.txt
hpasmcli -s "show name"                                                                 > ${REPORT_TMP_DIR}/0377.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0377_result.txt

echo 'hpasmcli -s "show powersupply"'                                                   > ${REPORT_TMP_DIR}/0378_command.txt
hpasmcli -s "show powersupply"                                                          > ${REPORT_TMP_DIR}/0378.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0378_result.txt

echo 'hpasmcli -s "show pxe"'                                                           > ${REPORT_TMP_DIR}/0379_command.txt
hpasmcli -s "show pxe"                                                                  > ${REPORT_TMP_DIR}/0379.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0379_result.txt

echo 'hpasmcli -s "show serial bios"'                                                   > ${REPORT_TMP_DIR}/0380_command.txt
hpasmcli -s "show serial bios"                                                          > ${REPORT_TMP_DIR}/0380.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0380_result.txt

echo 'hpasmcli -s "show serial embedded"'                                               > ${REPORT_TMP_DIR}/0381_command.txt
hpasmcli -s "show serial embedded"                                                      > ${REPORT_TMP_DIR}/0381.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0381_result.txt

echo 'hpasmcli -s "show serial virtual"'                                                > ${REPORT_TMP_DIR}/0382_command.txt
hpasmcli -s "show serial virtual"                                                       > ${REPORT_TMP_DIR}/0382.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0382_result.txt

echo 'hpasmcli -s "show server"'                                                        > ${REPORT_TMP_DIR}/0383_command.txt
hpasmcli -s "show server"                                                               > ${REPORT_TMP_DIR}/0383.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0383_result.txt

echo 'hpasmcli -s "show temp"'                                                          > ${REPORT_TMP_DIR}/0384_command.txt
hpasmcli -s "show temp"                                                                 > ${REPORT_TMP_DIR}/0384.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0384_result.txt

echo 'hpasmcli -s "show uid"'                                                           > ${REPORT_TMP_DIR}/0385_command.txt
hpasmcli -s "show uid"                                                                  > ${REPORT_TMP_DIR}/0385.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0385_result.txt

echo 'hpasmcli -s "show wol"'                                                           > ${REPORT_TMP_DIR}/0386_command.txt
hpasmcli -s "show wol"                                                                  > ${REPORT_TMP_DIR}/0386.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0386_result.txt

echo 'hpasmcli -s "show iml"'                                                           > ${REPORT_TMP_DIR}/0387_command.txt
hpasmcli -s "show iml"                                                                  > ${REPORT_TMP_DIR}/0387.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0387_result.txt

TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "dpkg --list"                                                              > ${REPORT_TMP_DIR}/0541_command.txt 2> /dev/null
        dpkg --list 2> /dev/null                                                        > ${REPORT_TMP_DIR}/0541.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0541_result.txt

        echo "dpkg-query -W -f='\${Package}\t\${Maintainer}\n'"                         > ${REPORT_TMP_DIR}/0553_command.txt
        dpkg-query -W -f='${Package}\t${Maintainer}\n'                                  > ${REPORT_TMP_DIR}/0553.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0553_result.txt

        echo "dpkg-query -W -f='\${Package}|${Version}\n'"                              > ${REPORT_TMP_DIR}/0554_command.txt
        dpkg-query -W -f='${Package}|${Version}\n'                                      > ${REPORT_TMP_DIR}/0554.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0554_result.txt

        echo "dpkg -l"                                                                  > ${REPORT_TMP_DIR}/0552_command.txt
        /usr/bin/dpkg -l | /usr/bin/sort |grep -i ^ii| \
                                  awk  '{ printf $2" ("$3") "
                                          for (i=4;i<=NF;i++)
                                            {if(i == NF)
                                               { printf $i"\n" }
                                             else
                                               { printf $i" "}
                                             }
                                         }'                                             > ${REPORT_TMP_DIR}/0552.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0552_result.txt

else
        echo "rpm -qa | sort -d -f"                                                             > ${REPORT_TMP_DIR}/0540_command.txt
        rpm -qa | sort -d -f                                                                    > ${REPORT_TMP_DIR}/0540.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0540_result.txt

        echo "rpm -qa --queryformat '%-50{NAME} %{VENDOR}\n' | sort -d -f"                      > ${REPORT_TMP_DIR}/0550_command.txt
        rpm -qa --queryformat '%-50{NAME} %{VENDOR}\n' | sort -d -f                             > ${REPORT_TMP_DIR}/0550.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0550_result.txt

        echo "rpm -qa --queryformat '%{NAME}|%{VERSION}|%{RELEASE}|%{PLATFORM}|%{VENDOR}\n' | sort -d -f"       > ${REPORT_TMP_DIR}/0551_command.txt
        rpm -qa --queryformat '%{NAME}|%{VERSION}|%{RELEASE}|%{PLATFORM}|%{VENDOR}\n' |sort -d -f               > ${REPORT_TMP_DIR}/0551.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0551_result.txt

        echo "db_verify /var/lib/rpm/Packages"                                                  > ${REPORT_TMP_DIR}/0542_command.txt
        db_verify /var/lib/rpm/Packages                                                         > ${REPORT_TMP_DIR}/0542.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0542_result.txt
fi

echo "egrep -v '^#|^ *$' /etc/fstab | column -t"                                                > ${REPORT_TMP_DIR}/0570_command.txt
egrep -v "^#|^ *$" /etc/fstab | column -t                                                       > ${REPORT_TMP_DIR}/0570.txt 2> /dev/null
echo $?                                                                                         > ${REPORT_TMP_DIR}/0570_result.txt

echo "mount | grep ext | awk '{print \"FileSystem Disk : \"\$1;system(\"tune2fs -l \" \$1);print\"\\n\";}'" > ${REPORT_TMP_DIR}/0573_command.txt
mount | grep ext | awk '{print "FileSystem Disk : "$1;system("tune2fs -l " $1);print"\n";}'                 > ${REPORT_TMP_DIR}/0573.txt 2> /dev/null
echo $?                                                                                                     > ${REPORT_TMP_DIR}/0573_result.txt

echo "mount | awk '{if(\$5==\"xfs\"){system(\"xfs_info \" \$1);print\"\\n\";}}'"        > ${REPORT_TMP_DIR}/0574_command.txt
mount | awk '{if($5=="xfs"){system("xfs_info " $1);print"\n";}}'                        > ${REPORT_TMP_DIR}/0574.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0574_result.txt

echo "df -h | awk '{ if (NF == 1) F[1]=\$0; else if ( NF == 5 ) printf F[1]\$0\"\\n\"; else print \$0 }' | awk '{ print \$1\"|\"\$2\"|\"\$3\"|\"\$4\"|\"\$5\"|\"\$6}' | grep -v ^Filesystem"                                                    > ${REPORT_TMP_DIR}/0581_command.txt
df -h | awk '{ if (NF == 1) F[1]=$0; else if ( NF == 5 ) printf F[1]$0"\n"; else print $0 }' | awk '{ print $1"|"$2"|"$3"|"$4"|"$5"|"$6}' | grep -v ^Filestem           > ${REPORT_TMP_DIR}/0581.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0581_result.txt

echo "mount | egrep \"ext|xfs|btfs\" | awk '{ print \"ls -1 \"\$3\"/lost+found/ | wc -l\"}' | sh | uniq" > ${REPORT_TMP_DIR}/0583_command.txt
mount | egrep "ext|xfs|btfs" | awk '{ print "ls -1 "$3"/lost+found/ | wc -l"}' | sh | uniq               > ${REPORT_TMP_DIR}/0583.txt 2> /dev/null
echo $?                                                                                                  > ${REPORT_TMP_DIR}/0583_result.txt

echo 'egrep -v "^#|^ *$" /etc/exports'                                                  > ${REPORT_TMP_DIR}/0610_command.txt
egrep -v "^#|^ *$" /etc/exports                                                         > ${REPORT_TMP_DIR}/0610.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0610_result.txt

TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "dpkg --list | grep -i multipath"                                          > ${REPORT_TMP_DIR}/0621_command.txt
        dpkg --list | grep -i multipath 2> /dev/null                                    > ${REPORT_TMP_DIR}/0621.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0621_result.txt
else
        echo "rpm -qa | grep multipath"                                                 > ${REPORT_TMP_DIR}/0620_command.txt
        rpm -qa | grep multipath                                                        > ${REPORT_TMP_DIR}/0620.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0620_result.txt
fi


echo 'egrep -v "^#|^ *$" /etc/multipath.conf'                                           > ${REPORT_TMP_DIR}/0660_command.txt
egrep -v "^#|^ *$" /etc/multipath.conf                                                  > ${REPORT_TMP_DIR}/0660.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0660_result.txt

echo 'for MultiPath in $(/sbin/multipath -v1 -d -l); do ls -l /dev/mapper/${MultiPath}; done'   > ${REPORT_TMP_DIR}/0670_command.txt
for MultiPath in $(/sbin/multipath -v1 -d -l); do ls -l /dev/mapper/${MultiPath}; done  > ${REPORT_TMP_DIR}/0670.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0670_result.txt

echo 'cat /etc/lvm/lvm.conf |grep -v ^$|grep -v ^#|grep backup_dir| \
      sed 's/ //g'|sed 's/\"//g'|awk -F "=" '{print "ls -1 "$2}'|sh - 2> /dev/null'     > ${REPORT_TMP_DIR}/0702_command.txt
cat /etc/lvm/lvm.conf |grep -v ^$|grep -v ^#|grep backup_dir| \
      sed 's/ //g'|sed 's/\"//g'|awk -F "=" '{print "ls -1 "$2}'|sh - 2> /dev/null      > ${REPORT_TMP_DIR}/0702.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0702_result.txt


echo "lvs|awk '{if(NF==4) print \$0}'"                                  > ${REPORT_TMP_DIR}/0712_command.txt
lvs|awk '{if(NF==4) print $0}'                                          > ${REPORT_TMP_DIR}/0712.txt
echo $?                                                                                 > ${REPORT_TMP_DIR}/0712_result.txt


echo "cat /etc/lvm/lvm.conf |grep -v ^$|grep -v ^#|grep backup_dir|sed 's/ //g'|sed 's/\\\"//g'|awk -F \"=\" '{print \"ls -d \"\$2}'|sh -" > ${REPORT_TMP_DIR}/0721_command.txt
cat /etc/lvm/lvm.conf |grep -v ^$|grep -v ^#|grep backup_dir|sed 's/ //g'|sed 's/\"//g'|awk -F "=" '{print "ls -d "$2}'|sh -               > ${REPORT_TMP_DIR}/0721.txt
echo $?                                                                                 > ${REPORT_TMP_DIR}/0721_result.txt



##################### Primary IP ###
echo "ifconfig -a"                                                      > ${REPORT_TMP_DIR}/0731_command.txt
TMP_IP1=`egrep -v '^#|^ *$' /etc/hosts | awk {' print $1":"$2":" '} | grep -i "${HOST}:" | awk -F: {' print $1 '} 2> /dev/null`
TMP_NET=`route |grep -i default | awk {' print $8 '}`
if [ ${TMP_NET} ]; then
#       TMP_IP2=`ifconfig -a ${TMP_NET} | grep -i "inet addr" | awk {' print $2 '} | awk -F: {' print $2 '} 2> /dev/null`
        TMP_IP2=`ifconfig ${TMP_NET} | grep -i "inet"  | grep -i mask | awk '{ print $2 }' | sed -e 's/addr://g' 2> /dev/null`
fi
for i in `ifconfig -a | egrep -i "Ethernet|flag" | grep -vi txqueuelen | grep -vi LOOPBACK | sed -e 's/://g' | awk '{ print $1 }'`; do
#for i in `ifconfig -a | grep -i hw | awk {' print $1 '}`; do
#        TMP=`ifconfig ${i} | grep -i "inet addr" | awk {' print $2 '} | awk -F: {' print $2 '} 2> /dev/null`
        TMP=`ifconfig ${i} | grep -i inet | grep -vi "inet6" | awk '{ print $2 }' | sed -e 's/addr://g' 2> /dev/null`

        if [ ${TMP} ]; then
                TMP_IP3=${TMP}
                P_IP=3
                break
        fi
done

if [ ${TMP_IP1} ]; then
        P_IP=1
fi

if [ ${TMP_IP2} ]; then
        P_IP=2
fi

if [ ${P_IP} -eq 1 ]; then
        IP=${TMP_IP1}
elif [ ${P_IP} -eq 2 ]; then
        IP=${TMP_IP2}
else
        IP=${TMP_IP3}
fi
echo ${IP}                                                                              > ${REPORT_TMP_DIR}/0731.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0731_result.txt


echo "/sbin/ifconfig -a;date;sleep 30;/sbin/ifconfig -a;date"                           > ${REPORT_TMP_DIR}/0732_command.txt
#date;/sbin/ifconfig -a;sleep 30;echo "\n";date;/sbin/ifconfig -a                        > ${REPORT_TMP_DIR}/0732.txt
echo "first time"    > ${REPORT_TMP_DIR}/0732.txt
date                >> ${REPORT_TMP_DIR}/0732.txt
ifconfig -a         >> ${REPORT_TMP_DIR}/0732.txt
sleep 30
echo "second time"  >> ${REPORT_TMP_DIR}/0732.txt
date                >> ${REPORT_TMP_DIR}/0732.txt
ifconfig -a         >> ${REPORT_TMP_DIR}/0732.txt
echo $?                                                                                 > ${REPORT_TMP_DIR}/0732_result.txt

echo 'for i in `ls -1 /sys/class/net/ | grep -i -e eth -e bond`; do echo ${i}; ethtool ${i}; done'      > ${REPORT_TMP_DIR}/0750_command.txt
for i in `ls -1 /sys/class/net/ | grep -i -e eth -e bond`; do echo ${i}; ethtool ${i}; done     > ${REPORT_TMP_DIR}/0750.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0750_result.txt

###### Network information ######
ifconfig -a | egrep -i "Ethernet|flag" | grep -vi txqueuelen | grep -vi LOOPBACK | sed -e 's/://g' | awk '{ print $1 }' > ${NET_TMP}/NETinfo.txt
#ifconfig -a 2> /dev/null | grep -i HWaddr | grep -v bond | awk {' print $1 '} 2> /dev/null| awk {' print $1 '} > ${NET_TMP}/NETinfo.txt

if [ -f /sys/class/net/bonding_masters ]; then
        cat /sys/class/net/bonding_masters > ${NET_TMP}/BONDdev.txt
        for i in `cat ${NET_TMP}/BONDdev.txt`; do
                for j in `cat /proc/net/bonding/${i} | grep -i "Slave Interface" | awk -F: {' print $2 '}`; do
                        echo "${i}=${j}=" >> ${NET_TMP}/BONDslave_d.txt

                done
                for k in `cat /proc/net/bonding/${i} | grep -i "Permanent HW addr" | sed 's/addr:/=/g' | awk -F= {' print $2 '}`; do
                        echo ${k} >> ${NET_TMP}/BONDmac.txt
                done
        done
        paste ${NET_TMP}/BONDslave_d.txt ${NET_TMP}/BONDmac.txt > ${NET_TMP}/tmp.txt
        cat ${NET_TMP}/tmp.txt | awk {' print $1$2 '} > ${NET_TMP}/BONDslave.txt
fi


for i in `cat ${NET_TMP}/NETinfo.txt`; do
        TMP=`grep -i ${i} ${NET_TMP}/BONDslave_d.txt | wc -l`
        if [ ${TMP} -ge 1 ]; then
                TMP1=`grep -i ${i} ${NET_TMP}/BONDslave.txt |awk -F= {' print $1 '} | sort -u`
                TMP2=`grep -i ${i} ${NET_TMP}/BONDslave.txt |awk -F= {' print $3 '}`
                TMP3=`ethtool ${TMP1} | grep -i Link | grep -i detected | awk -F: {' print $2 '}`
                TMP4=`ethtool ${i} | grep -i Link | grep -i detected | awk -F: {' print $2 '}`
                TMP5=`ifconfig -a ${TMP1} | egrep -i "inet addr|inet" |grep -v inet6 | sed 's/inet addr/inetaddr/g' | sed 's/inet /inet:/g' | awk '{ print $1 }' | awk -F":" '{ print $2 }'`
#                TMP5=`ifconfig -a ${TMP1} | grep -i "inet addr" | sed 's/inet addr/inetaddr/g' | awk {' print $1 '} | awk -F: {' print $2 '}`
                TMP6=`echo ${TMP5} | wc -c`
                #if [ ${TMP6} -le 1 ]; then
                #        TMP5=${TMP2}
                #fi
                CHECK_BOND=`ls -1 /proc/net/bonding/ | grep "${i}$" | wc -l`
                if [ ${CHECK_BOND} -ge 1 ]; then
                        MAC_TMP=`ifconfig ${i} | grep "..:..:..:..:..:.." | grep txq | wc -l`
                        if [ ${MAC_TMP} -ge 1 ]; then
                                TMP2=`ifconfig ${i} | grep "..:..:..:..:..:.." | grep txq | awk '{ print $2 }'`
                        else
                                TMP2=`ifconfig ${i} | grep "..:..:..:..:..:.." |  awk '{ print $5 }'`
                        fi
                fi
                echo "${i}|bonding|${TMP1}|${TMP2}|${TMP3}|${TMP4}|${TMP5}" >> ${NET_TMP}/NETWORK_TMP.txt
        else
                TMP1=`ifconfig -a ${i} | grep -i "inet addr" | sed 's/inet addr/inetaddr/g' | awk {' print $1 '} | awk -F: {' print $2 '}`
                TMP2=`ip addr show ${i} | grep -i "link/ether" | awk {' print $2 '}`
                TMP3="Single"
                TMP4=`ethtool ${i} | grep -i Link | grep -i detected | awk -F: {' print $2 '}`
                TMP5=`ifconfig -a ${i} | grep -i "inet addr" | sed 's/inet addr/inetaddr/g' | awk {' print $1 '} | awk -F: {' print $2 '}`
                      #ifconfig -a ${i} | egrep -i "Ethernet|flag" | grep -vi txqueuelen | grep -vi LOOPBACK | sed -e 's/://g' | awk '{ print $1 }'
                TMP6=`echo ${TMP5} | wc -c`
                if [ ${TMP6} -le 1 ]; then
                        TMP5=${TMP2}
                fi
                echo "${i}|Single|${TMP1}|${TMP2}|${TMP3}|${TMP4}|${TMP5}" >>  ${NET_TMP}/NETWORK_TMP.txt

        fi
done

echo "ifconfig; ethtool; cat /proc/net/bonding/bondX"                           > ${REPORT_TMP_DIR}/0751_command.txt
cat ${NET_TMP}/NETWORK_TMP.txt | sed 's/ //g' | sed 's/ //g'                    > ${REPORT_TMP_DIR}/0751.txt 2> /dev/null
echo $?                                                                         > ${REPORT_TMP_DIR}/0751_result.txt

############## Network information2 ###############
cat ${NET_TMP}/NETWORK_TMP.txt | awk -F\| {' print $1"|"$2"|"$4 '} 2> /dev/null > ${NET_TMP}/NETWORK.txt
TMP=`ifconfig -a | grep -i bond | wc -l`

if [ ${TMP} -gt 0 ]; then
        for i in `ifconfig -a | grep -i bond | awk {' print $1 '}`; do
                TMP1=${i}
                TMP2=`ip addr show ${i} | grep -i "link/ether" | awk {' print $2 '}`
                echo "${TMP1}|bonding|${TMP2}" >> ${NET_TMP}/NETWORK.txt
        done
fi

LINE=`cat ${NET_TMP}/NETWORK.txt | wc -l`
for i in `seq 1 ${LINE}`; do
        TMP1=`cat ${NET_TMP}/NETWORK.txt | awk NR==${i} | awk -F\| {' print $1 '}`
        TMP2=`cat ${NET_TMP}/NETWORK.txt | awk NR==${i} | awk -F\| {' print $3 '}`
        TMP=`cat ${NET_TMP}/NETWORK.txt | awk NR==${i} | awk -F\| {' print $2 '}`
        if [ ${TMP} = "bonding" ]; then
                TMP_BOND=`echo ${TMP1} | grep -i bond | wc -l`
                if [ ${TMP_BOND} -eq 0 ]; then
                        TMP3=`cat ${NET_TMP}/BONDslave_d.txt | grep -i "${TMP1}=" | awk -F= {' print $1 '}`
                else
                        TMP3=`ifconfig -a ${TMP1} | grep -i "inet addr" | sed 's/inet addr/inetaddr/g' | awk {' print $1 '} | awk -F: {' print $2 '}`
                fi
        else
                TMP3=`ifconfig -a ${TMP1} | grep -i "inet addr" | sed 's/inet addr/inetaddr/g' | awk {' print $1 '} | awk -F: {' print $2 '}`
        fi
        TMP4=`ifconfig ${TMP1} | grep Bcast | awk -FMask: {' print $2 '}`
        TMP5=`route -n | grep ${TMP1} | grep G | awk {' print $2 '}`
        echo "${TMP1}:${TMP2}:${TMP3}:${TMP4}:${TMP5}" >> ${NET_TMP}/NETWORK2.txt
        echo "${TMP1}:::${TMP2}" >> ${NET_TMP}/NETWORK_FW.txt
done


##########################################################################


##########################################################################
IFCFG() {
        for i in `find /etc/sysconfig  | grep -i ifcfg | egrep -i "eth|bond" | sort`; do
                TMP=`basename ${i} | awk -F- {' print $2 '}`
                TMP1=`grep -i ^ipaddr ${i} | awk -F= {' print $2 '} | sed "s/'//g"`
                echo "${TMP}|${TMP1}"
        done
}
UBUNTU_IFCFG() {
        grep -f ${NET_TMP}/ubuntu.dev -i ${NET_TMP}/NETWORK2.txt | awk -F\| {' print $1"|"$3 '} | sort
}
UBUNTU_INTERFACE() {
        cat /etc/network/interfaces | grep -v auto | grep -v ^# > ${NET_TMP}/ubuntu.iface
        cat ${NET_TMP}/ubuntu.iface | grep -n iface | awk -F: {' print $1 '}a > ${NET_TMP}/ubuntu.iface.tmp
        LINE=`cat ${NET_TMP}/ubuntu.iface.tmp | wc -l`
        LINE2=`cat ${NET_TMP}/ubuntu.iface  | wc -l`
        for i in `seq 1 ${LINE}`; do
                S=`cat cat ${NET_TMP}/ubuntu.iface.tmp | awk NR==${i}`
                if [ ${i} -eq ${LINE} ]; then
                        D=${LINE2}
                else
                        TMP=`expr ${i} + 1`
                        TMP1=`cat ${NET_TMP}/ubuntu.iface.tmp | awk NR==${TMP}`
                        D=`expr ${TMP1} - 1`
                fi
                FIRST=`cat ${NET_TMP}/ubuntu.iface | awk NR==${S} | awk {' print $2 '}`
                echo "${FIRST}" >> ${NET_TMP}/ubuntu.dev
                echo "INTERFACE_NAME=${FIRST}"
                for j in `seq ${S} ${D}`; do
                        cat cat ${NET_TMP}/ubuntu.iface | awk NR==${j}
                done
        done
}

TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "check the /etc/network/interfaces files"                                  > ${REPORT_TMP_DIR}/0791_command.txt
        UBUNTU_INTERFACE 2> /dev/null                                                   > ${REPORT_TMP_DIR}/0791.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0791_result.txt

        echo "check the /etc/network/interfaces files"                                  > ${REPORT_TMP_DIR}/0792_command.txt
        UBUNTU_IFCFG 2> /dev/null                                                       > ${REPORT_TMP_DIR}/0792.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0792_result.txt

        echo "check the static route in /etc/network/interfaces File"                   > ${REPORT_TMP_DIR}/0793_command.txt
        grep route /etc/network/interfaces 2> /dev/null | grep -v ^#                    > ${REPORT_TMP_DIR}/0793.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0793_result.txt
else
        echo "check the ifcfg files"                                                    > ${REPORT_TMP_DIR}/0752_command.txt
        IFCFG | sort -u 2> /dev/null                                                    > ${REPORT_TMP_DIR}/0752.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/0752_result.txt

        echo 'for CfgFile in /etc/sysconfig/network-scripts/ifcfg-*; do printf "\nINTERFACE_NAME=$(basename ${CfgFile})\n"; cat ${CfgFile}; done' > ${REPORT_TMP_DIR}/0760_command.txt
        for CfgFile in /etc/sysconfig/network-scripts/ifcfg-*; do printf "\nINTERFACE_NAME=$(basename ${CfgFile})\n"; cat ${CfgFile}; done  > ${REPORT_TMP_DIR}/0760.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0760_result.txt

        echo 'for CfgFile in /etc/sysconfig/network/ifcfg-*; do printf "\nINTERFACE_NAME=$(basename ${CfgFile}):\n"; cat ${CfgFile}; done'  > ${REPORT_TMP_DIR}/0770_command.txt
        for CfgFile in /etc/sysconfig/network/ifcfg-*; do printf "\nINTERFACE_NAME=$(basename ${CfgFile}):\n"; cat ${CfgFile}; done  > ${REPORT_TMP_DIR}/0770.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0770_result.txt


        echo 'if grep -q "" /etc/sysconfig/network-scripts/route-* ; then for RouteCfgFile in /etc/sysconfig/network-scripts/route-*; do printf "\n\n$(basename ${RouteCfgFile}):\n\n"; cat ${RouteCfgFile}; done; fi'                                  > ${REPORT_TMP_DIR}/0780_command.txt
        if grep -q "" /etc/sysconfig/network-scripts/route-* ; then for RouteCfgFile in /etc/sysconfig/network-scripts/route-*; do printf "\n\n$(basename ${RouteCfgFile}):\n\n"; cat ${RouteCfgFile}; done; fi                                         > ${REPORT_TMP_DIR}/0780.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0780_result.txt


        echo 'if grep -q '' /etc/sysconfig/network/routes; then for RouteCfgFile in /etc/sysconfig/network/routes; do printf "\n\n$(basename ${RouteCfgFile}):\n\n"; cat ${RouteCfgFile}; done; fi'                                                     > ${REPORT_TMP_DIR}/0790_command.txt
        if grep -q '' /etc/sysconfig/network/routes; then for RouteCfgFile in /etc/sysconfig/network/routes; do printf "\n\n$(basename ${RouteCfgFile}):\n\n"; cat ${RouteCfgFile}; done; fi                                                            > ${REPORT_TMP_DIR}/0790.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/0790_result.txt
fi
echo "Check the Nameserver"                                                     > ${REPORT_TMP_DIR}/0753_command.txt
cat /etc/resolv.conf  | grep -v ^# | grep nameserver | awk '{system("p          ing -c 1 "$2); print "================";}' 2> /dev/null > ${REPORT_TMP_DIR}/0753.txt 2> /dev/null
echo $?                                                                         > ${REPORT_TMP_DIR}/0753_result.txt


echo 'egrep -v "^#|^ *$" /etc/hosts'                                                    > ${REPORT_TMP_DIR}/0900_command.txt
egrep -v "^#|^ *$" /etc/hosts                                                           > ${REPORT_TMP_DIR}/0900.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0900_result.txt

echo 'egrep -v "^#|^ *$" /etc/hosts.allow'                                              > ${REPORT_TMP_DIR}/0930_command.txt
egrep -v "^#|^ *$" /etc/hosts.allow                                                     > ${REPORT_TMP_DIR}/0930.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0930_result.txt

echo 'egrep -v "^#|^ *$" /etc/hosts.deny'                                               > ${REPORT_TMP_DIR}/0940_command.txt
egrep -v "^#|^ *$" /etc/hosts.deny                                                      > ${REPORT_TMP_DIR}/0940.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0940_result.txt

echo 'egrep -v "^#|^ *$" /etc/xinetd.d/*'                                               > ${REPORT_TMP_DIR}/0950_command.txt
egrep -v "^#|^ *$" /etc/xinetd.d/*                                                      > ${REPORT_TMP_DIR}/0950.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0950_result.txt

echo 'egrep -v "^#|^ *$" /etc/ntp.conf'                                                 > ${REPORT_TMP_DIR}/0980_command.txt
egrep -v "^#|^ *$" /etc/ntp.conf                                                        > ${REPORT_TMP_DIR}/0980.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0980_result.txt

echo 'egrep -v "^#|^ *$" /etc/shells'                                                   > ${REPORT_TMP_DIR}/0990_command.txt
egrep -v "^#|^ *$" /etc/shells                                                          > ${REPORT_TMP_DIR}/0990.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/0990_result.txt

echo 'egrep -v "^#|^ *$" /etc/snmp/snmpd.conf'                                          > ${REPORT_TMP_DIR}/1000_command.txt
egrep -v "^#|^ *$" /etc/snmp/snmpd.conf                                                 > ${REPORT_TMP_DIR}/1000.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1000_result.txt

TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo 'egrep -v "^#|^ *$" /boot/grub/grub.cfg'                                   > ${REPORT_TMP_DIR}/1011_command.txt
        egrep -v "^#|^ *$" /boot/grub/grub.cfg                                          > ${REPORT_TMP_DIR}/1011.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/1011_result.txt
else
        echo 'egrep -v "^#|^ *$" /boot/grub/menu.lst'                                   > ${REPORT_TMP_DIR}/1010_command.txt
        egrep -v "^#|^ *$" /boot/grub/menu.lst                                          > ${REPORT_TMP_DIR}/1010.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/1010_result.txt
fi

echo "ls -la /boot|awk -F'\n' '{ for(i=1; i<=NF; i++){if(index(\$1,\"l\")==!0){ var=substr(\$i,index(\$i,\">\")+2,length(\$i)); if(var!=\".\"&&var!=\"..\"){system(\"ls -la /boot/\" var)}}}}'"                                           > ${REPORT_TMP_DIR}/1023_command.txt
ls -la /boot|awk -F'\n' '{ for(i=1; i<=NF; i++){if(index($1,"l")==!0){ var=substr($i,index($i,">")+2,length($i)); if(var!="."&&var!=".."){system("ls -la /boot/" var)}}}}'                                                                > ${REPORT_TMP_DIR}/1023.txt 2>&1
echo $?                                                                         > ${REPORT_TMP_DIR}/1023_result.txt

echo 'egrep -v "^#|^ *$" /etc/sysconfig/kernel'                                         > ${REPORT_TMP_DIR}/1050_command.txt
egrep -v "^#|^ *$" /etc/sysconfig/kernel                                                > ${REPORT_TMP_DIR}/1050.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1050_result.txt

echo "sed -e '/^#/d;/^$/d;/^[[:space:]]*$/d' /etc/sysconfig/kernel"                     > ${REPORT_TMP_DIR}/1060_command.txt
sed -e '/^#/d;/^$/d;/^[[:space:]]*$/d' /etc/sysconfig/kernel                            > ${REPORT_TMP_DIR}/1060.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1060_result.txt


echo "/sbin/sysctl -a | sort -u"                                                        > ${REPORT_TMP_DIR}/1110_command.txt
/sbin/sysctl -a 2> /dev/null | sort -u                                                          > ${REPORT_TMP_DIR}/1110.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1110_result.txt





############### NIC Information ##########
rm -rf ${REPORT_TMP_DIR}/NIC_info.txt 2> /dev/null
rm -rf ${REPORT_TMP_DIR}/NIC_temp.txt 2> /dev/null
rm -rf ${REPORT_TMP_DIR}/NIC.txt 2> /dev/null
rm -rf ${REPORT_TMP_DIR}/NIC_Vendor.txt 2> /dev/null
rm -rf ${REPORT_TMP_DIR}/NIC_FW.txt 2> /dev/null

####NIC() {
####    for i in `ifconfig -a | grep ^eth | awk {' print $1 '}` ; do
####            ethtool -i ${i} > ${REPORT_TMP_DIR}/${i}_temp.txt
####            DRV_T=`cat ${REPORT_TMP_DIR}/${i}_temp.txt | grep driver |awk -F: {' print $2 '}`
####            DRVV_T=`modinfo ${DRV_T} | grep  ^version | awk -F: {' print $2 '}`
####            FRM_T=`cat ${REPORT_TMP_DIR}/${i}_temp.txt | grep firmware | awk -F: {' print $2 '}`
####            PCI=`cat ${REPORT_TMP_DIR}/${i}_temp.txt | grep -i bus | awk -F: {' print $3":"$4 '}`
####            VEN_T=`lspci | grep -i ${PCI} | awk -F: {' print $3 '}`
####            DRV=`echo ${DRV_T}`
####            VEN=`echo ${VEN_T}`
####            DRVV=`echo ${DRVV_T}`
####            FRM=`echo ${FRM_T}`
####            VEN=`echo ${VEN_T}`
####            echo "${FRM}:${DRVV}:${VEN}:${DRV}"
####    done
####}

NIC () {
        for i in `find /sys/devices/ -name "*net*" | grep pci | egrep -v "iscsi|netdev"`; do
                TMP=`echo ${i} | grep "net:" | wc -l`
                if [ ${TMP} -eq 1 ]; then
                        NET_DEV=`echo ${i} | awk -F"net:" '{ print $2 }'`

                else
                        NET_DEV=`ls -1 "${i}"`
                fi


                NET_MAC=`cat ${NET_TMP}/NETWORK_FW.txt | grep "${NET_DEV}:::" | awk -F":::" '{ print $2 }'`
                ethtool -i ${NET_DEV} > ${REPORT_TMP_DIR}/${NET_DEV}_temp.txt
                DRV_T=`cat ${REPORT_TMP_DIR}/${NET_DEV}_temp.txt | grep driver |awk -F: {' print $2 '}`
                DRVV_T=`modinfo ${DRV_T} | grep  ^version | awk -F: {' print $2 '}`
                FRM_T=`cat ${REPORT_TMP_DIR}/${NET_DEV}_temp.txt | grep firmware | awk -F: {' print $2 '}`
                if [ ${SUPERDOME} -ge 1 ]; then
                        PCI=`cat ${REPORT_TMP_DIR}/${NET_DEV}_temp.txt | grep -i bus | awk -F: {' print $2":"$3":"$4 '}`
                        VEN_T=`lspci | grep -i ${PCI} | awk -F: {' print $4 '}`
                else
                        PCI=`cat ${REPORT_TMP_DIR}/${NET_DEV}_temp.txt | grep -i bus | awk -F: {' print $3":"$4 '}`
                        VEN_T=`lspci | grep -i ${PCI} | awk -F: {' print $3 '}`
                fi
                #VEN_T=`lspci | grep -i ${PCI} | awk -F: {' print $3 '}`

                DRV=`echo ${DRV_T}`
                VEN=`echo ${VEN_T}`
                DRVV=`echo ${DRVV_T}`
                FRM=`echo ${FRM_T}`

                CHECK_TEMP=`echo ${1} | grep WEB | wc -l`
                if [ ${CHECK_TEMP} -ge 1 ]; then
                        CHECK_TEMP1=1
                else
                        CHECK_TEMP1=2

                fi

                if [ ${CHECK_TEMP1} -eq 1 ]; then
                        echo "${FRM}:${DRVV}:${VEN}:${DRV}"
                fi
                if [ ${CHECK_TEMP1} -eq 2 ]; then
                        FW_PCI=`echo ${PCI} | awk -F"." '{ print $1 }'`
                        echo "${FW_PCI}::HPE::NIC|${VEN}::${NET_MAC}|${FRM}::"
                fi
        done
}


NIC WEB > ${REPORT_TMP_DIR}/NIC_temp.txt
NIC FW > ${REPORT_TMP_DIR}/NIC_FW.txt

cat ${REPORT_TMP_DIR}/NIC_temp.txt | sort -u > ${REPORT_TMP_DIR}/NIC_Vendor.txt

LINE=`cat ${REPORT_TMP_DIR}/NIC_Vendor.txt | wc -l`

for i in `seq 1 ${LINE}`; do
        TMP_VEN=`cat ${REPORT_TMP_DIR}/NIC_Vendor.txt | awk NR==${i}`
        NIC_COUNT=`grep -i "${TMP_VEN}" ${REPORT_TMP_DIR}/NIC_temp.txt | wc -l`
        echo "${TMP_VEN}:${NIC_COUNT}" >> ${REPORT_TMP_DIR}/NIC.txt
done

LINE=`cat ${REPORT_TMP_DIR}/NIC.txt | wc -l`
for i in `seq 1 ${LINE}`; do
#       NIC_D=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $1 '}`
#       NIC_DV=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $2 '}`
#       NIC_F=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $3 '}`
#       NIC_V=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $4 '}`
        NIC_F=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $1 '}`
        NIC_DV=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $2 '}`
        NIC_V=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $3 '}`
        NIC_D=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $4 '}`
        COUNT=`cat ${REPORT_TMP_DIR}/NIC.txt | awk NR==${i} | awk -F: {' print $5 '}`
        echo "NIC_${i} | Driver_name | ${NIC_D}" >> ${REPORT_TMP_DIR}/NIC_info.txt
        echo "NIC_${i} | Driver_version | ${NIC_DV}" >> ${REPORT_TMP_DIR}/NIC_info.txt
        echo "NIC_${i} | Firmware | ${NIC_F} / ${COUNT}(ea)" >> ${REPORT_TMP_DIR}/NIC_info.txt
        echo "NIC_${i} | Vendor | ${NIC_V} / ${COUNT}(ea)" >> ${REPORT_TMP_DIR}/NIC_info.txt
done

############### HBA Information ##########
rm -rf  ${REPORT_TMP_DIR}/HBA2.txt 2> /dev/null
rm -rf  ${REPORT_TMP_DIR}/HBA_FW.txt 2> /dev/null
rm -rf  ${REPORT_TMP_DIR}/HBA_info.txt 2> /dev/null
rm -rf  ${REPORT_TMP_DIR}/HBA_tmp.txt 2> /dev/null
rm -rf  ${REPORT_TMP_DIR}/HBA.txt 2> /dev/null
rm -rf  ${REPORT_TMP_DIR}/HBA_Vendor.txt 2> /dev/null
touch ${REPORT_TMP_DIR}/HBA2.txt
touch ${REPORT_TMP_DIR}/HBA_FW.txt
SCSI=`lspci | egrep -i "sas|fib" | wc -l`
HBA_TMP_FILE="${REPORT_TMP_DIR}/HBA_TMP_FILE"

if [ ${SCSI} -gt 0 ]; then
        ####### HBA #######
        if [ -d /sys/class/fc_host ]; then
            lspci | grep -i fib > ${REPORT_TMP_DIR}/fib_pci.txt
            LINE=`cat ${REPORT_TMP_DIR}/fib_pci.txt | wc -l`
            for i in `seq 1 ${LINE}`; do
                HBA_V=`cat ${REPORT_TMP_DIR}/fib_pci.txt | awk NR==${i} | awk -F: {' print $NF '} | sed 's/^ //g'`
                HBA_PCI=`cat ${REPORT_TMP_DIR}/fib_pci.txt | awk NR==${i} | awk {' print $1 '}`
                HBA_D=`find /sys -name "*${HBA_PCI}*" | grep -i driver | awk -F/ {' print $6 '}`
                HBA_DV=`modinfo ${HBA_D} | grep -i ^version | awk {' print $2 '} | sed 's/:/_/g'`
#               HBA_TMP=`find /sys -name "*${HBA_PCI}*"  | grep -v bus`
                HBA_TMP=`find /sys -name "*host*" | grep -i "${HBA_PCI}" |head -n 1`
                            TMP=`echo ${HBA_TMP} | grep -o \/ | wc -l`
                            TMP=`expr ${TMP} + 1`
                            for i in `seq 1 ${TMP}`; do echo ${HBA_TMP} | awk -F\/ {' print $('$i') '} | grep -i "host." ; done > ${HBA_TMP_FILE}
                            TT=`cat ${HBA_TMP_FILE}`
                    HBA_FW_TMP=`find /sys -name "*fw_version*" | grep -F "/fw_version" | grep -i ${TT}`
                            if [ ! ${HBA_FW_TMP} ]; then
                    HBA_FW_TMP=`find /sys -name "fwrev" | grep -i ${TT}`
                            fi

                            if [ ! -z ${HBA_FW_TMP} ]; then
                                    HBA_FW=`cat ${HBA_FW_TMP}`
                    echo "${HBA_FW}:${HBA_DV}:${HBA_V}:${HBA_D}" >> ${REPORT_TMP_DIR}/HBA_tmp.txt

                                WWN=`cat /sys/class/fc_host/${TT}/*port_name* | awk -F0x {' print $2 '}`
                    echo "${WWN}|${HBA_D}|${HBA_DV}|${HBA_FW}|${HBA_V}|" >> ${REPORT_TMP_DIR}/HBA2.txt
                    #echo "${WWN}::::${HBA_D}::::${HBA_DV}::::${HBA_FW}::::${HBA_V}" >> ${REPORT_TMP_DIR}/HBA_FW.txt
                                FW_PCI=`echo ${HBA_PCI} | awk -F"." '{ print $1 }'`
                                echo "${FW_PCI}::HPE::HBA|${HBA_V}::${WWN}|${HBA_FW}::" >> ${REPORT_TMP_DIR}/HBA_FW.txt
                                fi
            done
        fi
        ###### SAS #######
        if [ -d /sys/class/sas_host ] ; then
            lspci | grep -i sas |grep -v "Adaptec Smart Storage" > ${REPORT_TMP_DIR}/sas_pci.txt
            LINE=`cat ${REPORT_TMP_DIR}/sas_pci.txt | wc -l`
            for i in `seq 1 ${LINE}`; do
                SAS_V=`cat ${REPORT_TMP_DIR}/sas_pci.txt | awk NR==${i} | awk -F: {' print $3 '}| sed 's/^ //g'`
                SAS_PCI=`cat ${REPORT_TMP_DIR}/sas_pci.txt | awk NR==${i} | awk {' print $1 '}`
                SAS_D=`find /sys -name "*${SAS_PCI}*" | grep -i driver | awk -F/ {' print $6 '}`
                SAS_DV=`modinfo ${SAS_D} | grep -i ^version | awk {' print $2 '}`
                #SAS_TMP=`find /sys -name "*${SAS_PCI}*"  | grep -v bus`
                SAS_TMP=`find /sys -name "*host*" | grep -i "${SAS_PCI}" |head -n 1`
                            TMP=`echo ${SAS_TMP} | grep -o \/ | wc -l`
                            TMP=`expr ${TMP} + 1`
                            for i in `seq 1 ${TMP}`; do echo ${SAS_TMP} | awk -F\/ {' print $('$i') '} | grep -i host. ; done > ${HBA_TMP_FILE}
                            TT=`cat ${HBA_TMP_FILE}`
                SAS_FW_TMP=`find /sys -name "*version_fw*" | grep -F "/version_fw" | grep -i ${TT}`
                            if [ ${SAS_FW_TMP} ]; then
                    SAS_FW=`cat ${SAS_FW_TMP}`
                            else
                    SAS_FW=""
                            fi
                #SAS_FW=`cat ${SAS_TMP}/host*/scsi*/version_fw`
                echo "${SAS_FW}:${SAS_DV}:${SAS_V}:${SAS_D}" >> ${REPORT_TMP_DIR}/HBA_tmp.txt
                            WWN=`cat /sys/class/scsi_host/${TT}/*address* | awk -F0x {' print $2 '}`
                echo "${WWN}|${SAS_D}|${SAS_DV}|${SAS_FW}|${SAS_V}|" >> ${REPORT_TMP_DIR}/HBA2.txt
                            FW_PCI=`echo ${SAS_PCI} | awk -F"." '{ print $1 }'`
                            echo "${FW_PCI}::HPE::HBA|${SAS_V}::${WWN}|${SAS_FW}::" >> ${REPORT_TMP_DIR}/HBA_FW.txt
            done
        fi

        cat ${REPORT_TMP_DIR}/HBA_tmp.txt 2> /dev/null | sort -u > ${REPORT_TMP_DIR}/HBA_Vendor.txt

        LINE=`cat ${REPORT_TMP_DIR}/HBA_Vendor.txt | wc -l`

        for i in `seq 1 ${LINE}`; do
                TMP_VEN=`cat ${REPORT_TMP_DIR}/HBA_Vendor.txt | awk NR==${i}`
                HBA_COUNT=`grep -iF "${TMP_VEN}" ${REPORT_TMP_DIR}/HBA_tmp.txt | wc -l`
                echo "${TMP_VEN}:${HBA_COUNT}" >> ${REPORT_TMP_DIR}/HBA.txt
        done

        LINE=`cat ${REPORT_TMP_DIR}/HBA.txt | wc -l`

        for i in `seq 1 ${LINE}`; do
                #HBA_D=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $1 '}`
                #HBA_DV=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $2 '}`
                #HBA_F=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $3 '}`
                #HBA_V=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $4 '}`
                HBA_F=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $1 '}`
                HBA_DV=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $2 '}`
                HBA_V=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $3 '}`
                HBA_D=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $4 '}`
                COUNT=`cat ${REPORT_TMP_DIR}/HBA.txt | awk NR==${i} | awk -F: {' print $5 '}`
                echo "HBA_${i} | Driver_name | ${HBA_D}" >> ${REPORT_TMP_DIR}/HBA_info.txt
                echo "HBA_${i} | Driver_version | ${HBA_DV}" >> ${REPORT_TMP_DIR}/HBA_info.txt
                echo "HBA_${i} | Firmware | ${HBA_F} / ${COUNT}(ea)" >> ${REPORT_TMP_DIR}/HBA_info.txt
                echo "HBA_${i} | Vendor | ${HBA_V} / ${COUNT}(ea)" >> ${REPORT_TMP_DIR}/HBA_info.txt
        done

fi

#######################################################################################

echo "ifconfig; lspci ; systool -v -c net; modinfo"                                     > ${REPORT_TMP_DIR}/1130_command.txt
cat ${REPORT_TMP_DIR}/NIC_info.txt                                                      > ${REPORT_TMP_DIR}/1130.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1130_result.txt

echo "ifconfig; lspci ; Sys File system"                                                > ${REPORT_TMP_DIR}/1131_command.txt
cat ${NET_TMP}/NETWORK2.txt                                                             > ${REPORT_TMP_DIR}/1131.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1131_result.txt

echo "systool -v -c scsi_host; modinfo; lspci"                                          > ${REPORT_TMP_DIR}/1140_command.txt
cat ${REPORT_TMP_DIR}/HBA_info.txt                                                      > ${REPORT_TMP_DIR}/1140.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1140_result.txt

echo "systool -v -c scsi_host; modinfo; lspci; Sys File system"                         > ${REPORT_TMP_DIR}/1141_command.txt
cat ${REPORT_TMP_DIR}/HBA2.txt                                                          > ${REPORT_TMP_DIR}/1141.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1141_result.txt


CCISS_TMP1=`lsmod | grep -i cciss|wc -l`
CCISS_TMP2=`lsmod | grep -i hpsa |wc -l`
CCISS_TMP3=`lsmod | grep -i smartpqi|wc -l`
CCISS_TMP4=`lsmod | grep -i megaraid|wc -l`
if [ ${CCISS_TMP1} -ge 1 ]; then
        echo "cat /proc/driver/cciss/cciss0  | grep -i firmware | awk -F: {' print \$2 '}"      > ${REPORT_TMP_DIR}/1150_command.txt
        cat /proc/driver/cciss/cciss0 2> /dev/null | grep -i firmware | awk -F: {' print $2 '}  > ${REPORT_TMP_DIR}/1150.txt 2> /dev/null
        echo $?                                                                                 > ${REPORT_TMP_DIR}/1150_result.txt
fi

if [ ${CCISS_TMP2} -ge 1 ]; then
        for i in `ls /sys/class/scsi_host`; do
                A=`cat /sys/class/scsi_host/${i}/proc_name`
                if [ ${A} = "hpsa" ]; then
                        echo "cat /sys/class/scsi_host/${i}/firmware_version"                   > ${REPORT_TMP_DIR}/1150_command.txt
                        cat /sys/class/scsi_host/${i}/firmware_revision 2> /dev/null            > ${REPORT_TMP_DIR}/1150.txt 2> /dev/null
                        echo $?                                                                 > ${REPORT_TMP_DIR}/1150_result.txt
                fi
        done
fi

if [ ${CCISS_TMP3} -ge 1 ]; then
        for i in `ls /sys/class/scsi_host`; do
                A=`cat /sys/class/scsi_host/${i}/proc_name`
                if [ ${A} = "smartpqi" ]; then
                        find /sys -name version | grep ${i}                                     > ${REPORT_TMP_DIR}/1150_command.txt
                        cat `find /sys -name version | grep ${i}` | grep -i firmware | awk -F":" '{ print $2 }' | sed 's/ //g'  > ${REPORT_TMP_DIR}/1150.txt 2> /dev/null
                        echo $?                                                                 > ${REPORT_TMP_DIR}/1150_result.txt
                fi
        done
fi

if [ ${CCISS_TMP4} -ge 1 ]; then
        echo "/opt/MegaRAID/storcli/storcli64 -AdpAllinfo -aALL"                                                        > ${REPORT_TMP_DIR}/1150_command.txt
        /opt/MegaRAID/storcli/storcli64 -AdpAllinfo -aALL | grep -i "fw ver" |awk -F ":" {'print $2'}|sed 's/ //g'      > ${REPORT_TMP_DIR}/1150.txt 2> /dev/null
        echo $?                                                                                                         > ${REPORT_TMP_DIR}/1150_result.txt
fi

if [ ${CCISS_TMP1} -eq 0 -a ${CCISS_TMP2} -eq 0 -a ${CCISS_TMP3} -eq 0 -a ${CCISS_TMP4} -eq 0 ]; then
    echo "ssacli ctrl all show config detail | sed -n '/^HPE Smart Array/,/^$/p' | awk -F \": \" '/Firmware Version/  {print \$2}'" > ${REPORT_TMP_DIR}/1150_command.txt
        ssacli ctrl all show config detail|sed -n '/^HPE Smart Array/,/^$/p' |awk -F ": " '/Firmware Version/  {print $2}' > ${REPORT_TMP_DIR}/1150.txt 2> /dev/null
        echo $?                                        > ${REPORT_TMP_DIR}/1150_result.txt
fi

echo "dmidecode | grep -i "Release Date" | awk -F: {' print \$2 '}"                     > ${REPORT_TMP_DIR}/1160_command.txt
dmidecode | grep -i "Release Date" | awk -F: {' print $2 '}                             > ${REPORT_TMP_DIR}/1160.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1160_result.txt
TMP=`cat ${REPORT_TMP_DIR}/1160.txt 2> /dev/null | wc -w`
if [ ${TMP} -lt 1 ]; then
        echo "Unknown"                                                                  > ${REPORT_TMP_DIR}/1160.txt 2> /dev/null
fi



echo "sar -r 1 5"                                                                       > ${REPORT_TMP_DIR}/1200_command.txt
if [ -f /etc/redhat-release ]; then
        sar -r 1 5                                                                      > ${REPORT_TMP_DIR}/1200.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/1200_result.txt
fi

echo "sar -S 1 5"                                                                       > ${REPORT_TMP_DIR}/1201_command.txt
if [ -f /etc/SuSE-release ]; then
        sar -r 1 5                                                                      > ${REPORT_TMP_DIR}/1201.txt 2> /dev/null
        echo $?                                                                         > ${REPORT_TMP_DIR}/1201_result.txt
fi



################## System Log ###############
TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "cat /var/log/messages* | grep -i -E 'error|critical|warning|fail|fault|fatal|down|offline|ems|serious|notice'"     > ${REPORT_TMP_DIR}/1220_command.txt
        echo "cat /var/log/syslog*"       > ${REPORT_TMP_DIR}/1223_command.txt
else
        echo "cat /var/log/messages* | grep -i -E 'error|critical|warning|fail|fault|fatal|down|offline|ems|serious|notice'"     > ${REPORT_TMP_DIR}/1220_command.txt
        echo "cat /var/log/messages*"     > ${REPORT_TMP_DIR}/1223_command.txt
fi

CHECK_TMP="${CHECK_DIR}/tmp"
CHECK_LOG="${CHECK_DIR}/check_log_list.txt"
CHECKED_LOG="${CHECK_DIR}/checked_file_list.txt"
LAST_LOG="${CHECK_DIR}/last_log.txt"
LAST_LINE="${CHECK_DIR}/last_line.txt"
LAST_DATE="${CHECK_DIR}/last_date.txt"
LOG_RESULT="${CHECK_TMP}/result.txt"
MON="${CHECK_TMP}/MON.txt"
mkdir -p ${CHECK_TMP} 2> /dev/null
rm -rf ${LOG_RESULT} 2> /dev/null
rm -rf ${CHECK_LOG} 2> /dev/null
rm -rf ${CHECK_TMP}/tmp_log.txt 2> /dev/null
rm -rf ${CHECK_TMP}/tmp_log_list.txt 2> /dev/null

TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        tail -n 1 /var/log/syslog > ${LAST_LOG}_tmp.txt
else
        tail -n 1 /var/log/messages > ${LAST_LOG}_tmp.txt
fi

TMPLOG=`cat ${LAST_LOG}_tmp.txt`
TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        cat /var/log/syslog | grep -n "${TMPLOG}" | awk -F: {' print $1 '} > ${LAST_LINE}_tmp.txt
else
        cat /var/log/messages | grep -n "${TMPLOG}" | awk -F: {' print $1 '} > ${LAST_LINE}_tmp.txt
fi


GREP() {
        cat ${1} | egrep -i "error|critical|warning|fail|fault|fatal|down|offline|ems|serious|notice|dead|read*only"
}

check_mon() {
        case ${1} in
                jan)
                        echo 100 > ${MON}
                        ;;
                feb)
                        echo 200 > ${MON}
                        ;;
                mar)
                        echo 300 > ${MON}
                        ;;
                apr)
                        echo 400 > ${MON}
                        ;;
                may)
                        echo 500 > ${MON}
                        ;;
                jun)
                        echo 600 > ${MON}
                        ;;
                jul)
                        echo 700 > ${MON}
                        ;;
                aug)
                        echo 800 > ${MON}
                        ;;
                sep)
                        echo 900 > ${MON}
                        ;;
                oct)
                        echo 1000 > ${MON}
                        ;;
                nov)
                        echo 1100 > ${MON}
                        ;;
                dec)
                        echo 1200 > ${MON}
                        ;;
        esac
}

##########################################################
if [ ${C_SPACE} -gt ${R_SPACE} ]; then
        TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
        if [ ${TMP} -ge 1 ]; then
                ls -1t /var/log/syslog* > ${CHECK_TMP}/log_list.txt
        else
                ls -1t /var/log/messages* > ${CHECK_TMP}/log_list.txt
        fi
        BZGZ=`cat ${CHECK_TMP}/log_list.txt | egrep -i "bz|gz" | wc -l`
        if [ ${BZGZ} -gt 0 ]; then
                if [ -f ${CHECKED_LOG} ]; then
                        cat ${CHECK_TMP}/log_list.txt > ${CHECK_TMP}/temp1
                        for i in `cat ${CHECKED_LOG}`; do
                                cat ${CHECK_TMP}/temp1 | grep -v "${i}$" > ${CHECK_TMP}/temp2
                                cat ${CHECK_TMP}/temp2 > ${CHECK_TMP}/temp1
                        done
                        cat ${CHECK_TMP}/temp1 | egrep -i "bz|gz" >> ${CHECKED_LOG}
                        cat ${CHECK_TMP}/temp1 | sort -r > ${CHECK_LOG}
                else
                        cat ${CHECK_TMP}/log_list.txt | egrep -i "bz|gz" >> ${CHECKED_LOG}
                        cat ${CHECK_TMP}/log_list.txt | sort -r > ${CHECK_LOG}
                fi
        else
                cat ${CHECK_TMP}/log_list.txt | sort -r > ${CHECK_LOG}
        fi


        if [ -f ${LAST_DATE} ]; then
                TMP_MON=`cat ${LAST_DATE} | awk -F: {' print $1 '}`
                BZGZ=`echo ${TMP_MON} | tr "[A-Z]" "[a-z]"`
                check_mon ${BZGZ}
        else
                TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
                if [ ${TMP} -ge 1 ]; then
                        tail -n 1 /var/log/syslog | awk {' print $1":"$2 '} > ${MON}
                else
                        tail -n 1 /var/log/messages | awk {' print $1":"$2 '} > ${MON}
                fi
                cat ${MON} > ${LAST_DATE}
        fi

        TYPE() {
                if [ `file ${1} 2> /dev/null | grep -i bzip | wc -l` -eq 1 ]; then
                        COMP="BZIP"
                elif [ `file ${1} 2> /dev/null | grep -i gzip | wc -l` -eq 1 ]; then
                        COMP="GZIP"
                elif [ `file ${1} 2> /dev/null | grep -i ascii | wc -l` -eq 1 ]; then
                        COMP="AS"
                else
                        COMP="NA"
                fi
        }

        log_type() {
                case ${1} in
                        BZIP)
                                bzip2 -cd ${2}
                                ;;
                        GZIP)
                                gzip -cd ${2}
                                ;;
                        AS)
                                cat ${2}
                        ;;
                esac
        }


        LINE=`cat ${CHECK_LOG} | wc -l`
        LOG_NAME=0
        if [ -f ${LAST_LOG} ]; then
                cat ${CHECK_LOG} > ${CHECK_TMP}/tmp_log_list.txt
                for i in `seq 1 ${LINE}`; do
                        LOG=`cat ${CHECK_LOG} | awk NR==${i}`
                        TYPE ${LOG}
                        LAST_LINE_TMP=`cat ${LAST_LINE}`
                        LAST_LOG_TMP=`cat ${LAST_LOG}`
                        TMP=`log_type ${COMP} ${LOG} | sed -n "${LAST_LINE_TMP},${LAST_LINE_TMP}p" 2> /dev/null`
                        END_LINE=`log_type ${COMP} ${LOG} | wc -l`
                        if [ "${TMP}" = "${LAST_LOG_TMP}" ]; then
                                break
                        else
                                LOG_NAME=`expr ${LOG_NAME} + 1`
                                TMP_LINE=`expr ${i} + 1`
                                cat ${CHECK_LOG} | sed -n "${TMP_LINE},${LINE}p" > ${CHECK_TMP}/tmp_log_list.txt
                        fi
                done
        fi

        if [ ! -f ${LAST_LOG} -o ${LOG_NAME} -eq ${LINE} ];then
                for i in `seq 1 ${LINE}`; do
                        LOG=`cat ${CHECK_LOG} | awk NR==${i}`
                        TYPE ${LOG}
                        log_type ${COMP} ${LOG} > ${CHECK_TMP}/tmp_log.txt
                        #cat ${CHECK_TMP}/tmp_log.txt | egrep -i "error|critical|warning|fail|fault|fatal|down|offline|ems|serious|notice|dead|read*only" >> ${LOG_RESULT}
                        GREP ${CHECK_TMP}/tmp_log.txt >> ${LOG_RESULT}
                done
                LOG_NAME=${LINE}
        fi

        if [ ${LOG_NAME} -lt ${LINE} ]; then
                cat ${CHECK_TMP}/tmp_log_list.txt > ${CHECK_LOG}
                LINE=`cat ${CHECK_LOG} | wc -l`
                LOG=`cat ${CHECK_LOG} | awk NR==1`
                TYPE ${LOG}
                log_type ${COMP} ${LOG} > ${CHECK_TMP}/tmp_log.txt
                LAST_LINE_TMP=`expr ${LAST_LINE_TMP} + 1`
                cat ${CHECK_TMP}/tmp_log.txt | sed -n "${LAST_LINE_TMP},${END_LINE}p" 2> /dev/null > ${CHECK_TMP}/tmp1.txt
                cat ${CHECK_TMP}/tmp1.txt > ${CHECK_TMP}/tmp_log.txt
                GREP ${CHECK_TMP}/tmp_log.txt >> ${LOG_RESULT}
                #cat ${CHECK_TMP}/tmp_log.txt | egrep -i "error|critical|warning|fail|fault|fatal|down|offline|ems|serious|notice|dead|read*only" >> ${LOG_RESULT}
                for i in `seq 2 ${LINE}`; do
                        LOG=`cat ${CHECK_LOG} | awk NR==${i}`
                        TYPE ${LOG}
                        log_type ${COMP} ${LOG} > ${CHECK_TMP}/tmp_log.txt
                        GREP ${CHECK_TMP}/tmp_log.txt >> ${LOG_RESULT}
                #       cat ${CHECK_TMP}/tmp_log.txt | egrep -i "error|critical|warning|fail|fault|fatal|down|offline|ems|serious|notice|dead|read*only" >> ${LOG_RESULT}
                done
        fi
       
        LOG_RESULT_SIZE=$(ls -l ${LOG_RESULT} | awk '{print $5}')
        if [ ${LOG_RESULT_SIZE} -gt 524288000 ]; then 
           echo "The log size is more than 500MB." > ${REPORT_TMP_DIR}/1220.txt 2> /dev/null
		else
           cat ${LOG_RESULT} > ${REPORT_TMP_DIR}/1220.txt 2> /dev/null
		fi 
        echo 0 > ${REPORT_TMP_DIR}/1220_result.txt 2> /dev/null
        
        if [ ${LOG_RESULT_SIZE} > 524288000 ]; then 
           echo "The log size is more than 500MB." > ${REPORT_TMP_DIR}/1223.txt 2> /dev/null
        else
           cat ${LOG_RESULT} > ${REPORT_TMP_DIR}/1223.txt 2> /dev/null	
        fi
        echo 0 > ${REPORT_TMP_DIR}/1223_result.txt 2> /dev/null

        rm -rf ${LOG_RESULT}
else
        echo "not enough free space on /var/opt/pams to check the syslog (Recommended free space : ${R_G}GByte)" > ${REPORT_TMP_DIR}/1220.txt 2> /dev/null
        echo "not enough free space on /var/opt/pams to check the syslog (Recommended free space : ${R_G}GByte)" > ${REPORT_TMP_DIR}/1223.txt 2> /dev/null
        echo 0 > ${REPORT_TMP_DIR}/1220_result.txt 2> /dev/null
        echo 0 > ${REPORT_TMP_DIR}/1223_result.txt 2> /dev/null
fi

cat ${LAST_LOG}_tmp.txt > ${LAST_LOG}
cat ${LAST_LINE}_tmp.txt > ${LAST_LINE}

echo 'for i in `find /var/log -type f | egrep -i "syslog|message|smb|xfer"`; do ls -al ${i}; done'              > ${REPORT_TMP_DIR}/1221_command.txt
for i in `find /var/log -type f | egrep -i "syslog|message|smb|xfer"`; do ls -al ${i}; done                     > ${REPORT_TMP_DIR}/1221.txt
echo $?                                                                                                         > ${REPORT_TMP_DIR}/1221_result.txt

if [ -e ${CHECK_DIR}/dmesg.new ];
then
      mv ${CHECK_DIR}/dmesg.new ${CHECK_DIR}/dmesg.old
      dmesg |grep -v "file system full"|sed '2d' > ${CHECK_DIR}/dmesg.new
else
      dmesg |grep -v "file system full"|sed '2d' > ${CHECK_DIR}/dmesg.old
      cat ${CHECK_DIR}/dmesg.old > ${CHECK_DIR}/dmesg.new
fi

echo "dmesg"                                                                                            > ${REPORT_TMP_DIR}/1222_command.txt
diff ${CHECK_DIR}/dmesg.old ${CHECK_DIR}/dmesg.new                                                      > ${REPORT_TMP_DIR}/1222.txt 2> /dev/null
echo 0                                                                                                  > ${REPORT_TMP_DIR}/1222_result.txt




################ Count CPU ###################
if [ -f /usr/bin/lscpu ]; then
        /usr/bin/lscpu > ${REPORT_TMP_DIR}/CPU_temp.txt
        CPU_V=`cat /proc/cpuinfo  | grep -i "model name" | awk -F: {' print $2 '} | sort -u | awk -F@ {' print $1 '} | sed 's/ //g' | sed 's/  //g' 2> /dev/null`
        CPU_HZ=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep -i "Hz" | grep -vi model | egrep -vi "min|max" | awk -F: {' print $2 '} | sed 's/ //g' | sed 's/  //g' | sort -u`
        HZ_LINE=`echo ${HZ_TMP} | awk {' print NF '}`
        for i in `seq 1 ${HZ_LINE}`; do echo ${HZ_TMP} | awk {' print $('$i') '} | grep -i ".hz" ; done > ${REPORT_TMP_DIR}/CPU_HZ
        HZ=`cat ${REPORT_TMP_DIR}/CPU_HZ`
        CPU_socket=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | egrep -i "CPU socket|Socket\(s\)" | awk -F: {' print $2 '} | sed 's/ //g' | sed 's/  //g'`
        CPU_L=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep -i "^CPU(s):" | awk -F: {' print $2 '} | sed 's/ //g' | sed 's/  //g'`
        CPU_core_per_socket=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep -i  "Core(s) per socket:" | awk -F: {' print $2 '} | sed 's/ //g' | sed 's/  //g'`
else
        cat /proc/cpuinfo > ${REPORT_TMP_DIR}/CPU_temp.txt

        CPU_V=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep -i "model name" | awk -F: {' print $2 '} | sort -u | awk -F@ {' print $1 '} | sed 's/ //g' | sed 's/  //g' 2> /dev/null`
        CPU_HZ=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep -i "Hz" | grep -v model | awk -F: {' print $2 '} | sed 's/ //g' | sed 's/  //g' | sort -u`
        HZ_TMP=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep -i Hz | grep -v model | awk -F: {' print $1 '} | sort -u 2> /dev/null`
        HZ_LINE=`echo ${HZ_TMP} | awk {' print NF '}`
        for i in `seq 1 ${HZ_LINE}`; do echo ${HZ_TMP} | awk {' print $('$i') '} | grep -i ".hz" ; done > ${REPORT_TMP_DIR}/CPU_HZ
        HZ=`cat ${REPORT_TMP_DIR}/CPU_HZ`
        CPU_socket=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep "physical id" | sort -n | uniq | wc -l | sed 's/ //g' | sed 's/  //g' 2> /dev/null`
        CPU_core_per_socket=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep "cpu cores" | uniq | awk -F: {' print $2 '} | sed 's/ //g' | sed 's/  //g' 2> /dev/null`
        CPU_L=`cat ${REPORT_TMP_DIR}/CPU_temp.txt | grep -i processor | sort -u | wc -l | sed 's/ //g' | sed 's/  //g' 2> /dev/null`
fi

echo "CPU Vendor : ${CPU_V}" > ${REPORT_TMP_DIR}/CPU.txt
echo "CPU ${HZ} : ${CPU_HZ}" >> ${REPORT_TMP_DIR}/CPU.txt
echo "CPU socket(s) : ${CPU_socket}" >> ${REPORT_TMP_DIR}/CPU.txt
echo "Core per socket : ${CPU_core_per_socket}" >> ${REPORT_TMP_DIR}/CPU.txt
echo "Logical CPU(s) : ${CPU_L}" >> ${REPORT_TMP_DIR}/CPU.txt
###################################################

echo "lscpu or cat /proc/cpuinfo"                                                       > ${REPORT_TMP_DIR}/1170_command.txt
cat ${REPORT_TMP_DIR}/CPU.txt                                                           > ${REPORT_TMP_DIR}/1170.txt 2> /dev/null
echo $?                                                                                 > ${REPORT_TMP_DIR}/1170_result.txt

#######################################################################################


echo "ifconfig | egrep -i 'packets|errors|flags'"           > ${REPORT_TMP_DIR}/1332_command.txt
ifconfig | egrep -i 'packets|errors|flags'                  > ${REPORT_TMP_DIR}/1332.txt 2> /dev/null
echo $?                                                     > ${REPORT_TMP_DIR}/1332_result.txt

#######################################################################################

rm -rf ${REPORT_TMP_DIR}/1340.txt
rm -rf ${REPORT_TMP_DIR}/1340.tmp
for i in `ls /sys/class/fc_host`; do
    PORT_STATE=`cat /sys/class/fc_host/${i}/port_state`
	PORT_NAME=`cat /sys/class/fc_host/${i}/port_name`
    echo "${i}|${PORT_NAME}|${PORT_STATE}"                 >> ${REPORT_TMP_DIR}/1340.tmp
done

echo "cat /sys/class/fc_host/host*/port_state"             > ${REPORT_TMP_DIR}/1340_command.txt
cat ${REPORT_TMP_DIR}/1340.tmp                             > ${REPORT_TMP_DIR}/1340.txt 2> /dev/null
echo $?                                                    > ${REPORT_TMP_DIR}/1340_result.txt

#######################################################################################

echo "qaucli -z | grep -i value"                           > ${REPORT_TMP_DIR}/1360_command.txt
qaucli -z | grep -i value                                  > ${REPORT_TMP_DIR}/1360.txt 2> /dev/null
echo $?                                                    > ${REPORT_TMP_DIR}/1360_result.txt


####################################################################################################
LICENSE_CHECK() {
        NOWDAY_S=`date "+%s"`
        Num=0

        ####### JEUS License Check ##########
        JEUS_USER_CHECK=`ps -ef | egrep "jeus|java" | egrep -v grep | awk '{print$1}' | head -1`
                if [ `echo $JEUS_USER_CHECK | wc -w` -eq 0 ]
                        then
                                JEUSEXPIRE="No"
                                echo "JEUS::NA"
                        else
                                JEUS_DATE=`su - $JEUS_USER_CHECK -c "jeusadmin -licenseinfo" | grep DUE-DAY | awk -F ":"  '{print $2}' | sed 's/ //g'`
                                if [ `echo $JEUS_DATE | wc -w` -eq 0 ]
                                        then
                                                JEUSEXPIRE="unlimited"
                                                echo "JEUS::$JEUSEXPIRE"
                                        else
                                                JEUS_DATE_S=`date -d "$JEUS_DATE" "+%s"`
                                                JEUS_NOW=`expr $JEUS_DATE_S - $NOWDAY_S`
                                                JEUSEXPIRE=`expr $JEUS_NOW / 86400`
                                                echo "JEUS::$JEUSEXPIRE"
                                fi
                fi
        #####################################

        ###### WebtoB License Check ##########
        WEB_USER_CHECK=`ps -ef | grep webtob | egrep -v "root|grep" | awk '{print$1}' | head -1`
                if [ `echo $WEB_USER_CHECK | wc -w` -eq 0 ]
                        then
                                WEBEXPIRE="No"
                                echo "WEBTOBE::NA"
                        else
                                WEB_DATE=`su - $WEB_USER_CHECK -c "wsadmin -C wi;" | grep "expiration date" | awk '{print$4}'`
                                if [ `echo $WEB_DATE | wc -w` -eq 0 ]
                                        then
                                                WEBEXPIRE="unlimited"
                                                echo "WEBTOBE::$WEBEXPIRE"
                                        else
                                                WEB_DATE_S=`date -d "$WEB_DATE" "+%s"`
                                                WEB_NOW=`expr $WEB_DATE_S - $NOWDAY_S`
                                                WEBEXPIRE=`expr $WEB_NOW / 86400`
                                                echo "WEBTOBE::$WEBEXPIRE"
                                fi
                fi
        #####################################

        ###### D'amo License Check ##########
        DAMO_USER_CHECK=/user/penta/ba_scp/lic/BA-SCP.cer
                if [ -f $DAMO_USER_CHECK ]
                        then
                                DAMO_DATE=`openssl x509 -in /user/penta/ba_scp/lic/BA-SCP.cer -noout -dates | grep notAfter | awk -F "=" '{print $2}'`
                                DAMO_DATE_S=`date -d "$DAMO_DATE" "+%s"`
                                DAMO_NOW=`expr $DAMO_DATE_S - $NOWDAY_S`
                                DAMOEXPIRE=`expr $DAMO_NOW / 86400`
                                Num=`expr $Num + 1`
                                echo "Damo::$DAMOEXPIRE"
                        else
                                DAMOEXPIRE="No"
                                echo "Damo::NA"
                        fi
        #####################################

        ###### RAON License Check ##########
        RAON_USER_CHECK=/user/raon/ksbiz2/license/ksbiz.license
                if [ -f $RAON_USER_CHECK ]
                        then
                        RAON_DATE=`grep EXPIRE $RAON_USER_CHECK | awk '{print$3}'`
                        if [ $RAON_DATE = 'unlimited' ]
                                then
                                        RAONEXPIRE="unlimited"
                                        echo "RAON::$RAONEXPIRE"
                                else
                                        RAON_DATE=`grep EXPIRE /user/raon/ksbiz2/license/ksbiz.license | awk '{print$3}'`
                                        RAON_DATE_S=`date -d "$RAON_DATE" "+%s"`
                                        RAON_NOW=`expr $RAON_DATE_S - $NOWDAY_S`
                                        RAONEXPIRE=`expr $RAON_NOW / 86400`
                                        Num=`expr $Num + 1`
                                        echo "RAON::$RAONEXPIRE"
                        fi
                        else
                                RAONEXPIRE="No"
                                echo "RAON::NA"

                fi
        #####################################
}


echo "check the software license"                          > ${REPORT_TMP_DIR}/1400.txt
LICENSE_CHECK                                              > ${REPORT_TMP_DIR}/1400.txt 2> /dev/null
echo 0                                                     > ${REPORT_TMP_DIR}/1400_result.txt


rm -rf ${REPORT_TMP_DIR}/1410.txt 2> /dev/null
echo "check the Application sources"                          > ${REPORT_TMP_DIR}/1410.txt

echo "====================================="                 >> ${REPORT_TMP_DIR}/1410.txt 2> /dev/null
cat /opt/fts/hp-fts-agent/conf/check_dir.txt                 >> ${REPORT_TMP_DIR}/1410.txt 2> /dev/null
echo "====================================="                 >> ${REPORT_TMP_DIR}/1410.txt 2> /dev/null

if [ -f /opt/fts/hp-fts-agent/conf/check_dir.txt ]; then
        LINE=`cat /opt/fts/hp-fts-agent/conf/check_dir.txt | grep -v "^ *$" | wc -l`
        for i in `seq 1 ${LINE}`; do
                CHECK_DIR=$(cat /opt/fts/hp-fts-agent/conf/check_dir.txt | awk NR==${i})
                if [ -d ${CHECK_DIR} ]; then
                        find ${CHECK_DIR} -type f | sed "s/^/cksum \'/g" | sed "s/$/\'/g" | sh | cut -d ' ' -f 1,3-10 | \
			awk '{ print $1"::"$2$3$4$5$6$7$8$9$10 }' >> ${REPORT_TMP_DIR}/1410.txt 2> /dev/null
			echo $? > ${REPORT_TMP_DIR}/1410_result.txt
                fi
        done
fi

COMMAND() {
### echo "Seq_No ? command_or_function ? Description" ? S or M(S is single command; M is multi command"
#echo "0001?cat ${REPORT_TMP_DIR}/0001.txt?"Cluster information"?M"
#echo "0003?cat ${REPORT_TMP_DIR}/0003.txt?"Check The RedHat Cluster"?M"
echo "0010?cat /proc/cpuinfo?"CPU information"?S"
echo "0011?/usr/bin/lscpu?"CPU information"?S"
echo "0020?uname -n ?"host name"?S"
echo "0021?uname -m ?"host name"?S"
echo "0030?uname -sr?"OS Kernel information"?S"
echo "0031?cat ${REPORT_TMP_DIR}/0031.txt?"Check the File to set hostname for Redhat"?M"
echo "0032?cat ${REPORT_TMP_DIR}/0032.txt?"Check the File to set hostname for SuSe"?M"
echo "0033?cat ${REPORT_TMP_DIR}/0033.txt?"Check the File to set hostname for Ubuntu"?M"
echo "0040?/usr/bin/lsb_release -a?"Linux standard base version Information"?S"
echo "0050?cat /etc/redhat-release?"OS Specific Release Information "?S"
echo "0051?cat ${REPORT_TMP_DIR}/0051.txt?"OS Specific Release Information "?M"
echo "0060?cat /etc/SuSE-release?"OS Specific Release Information "?S"
echo "0061?cat /etc/os-release?"OS Specific Release Information "?S"
echo "0062?cat /etc/passwd?"User information Information "?S"
echo "0070?ulimit -a?"system ulimit"?S"
echo "0071?cat ${REPORT_TMP_DIR}/0071.txt?"Check the password"?M"
echo "0072?cat ${REPORT_TMP_DIR}/0072.txt?"Check the Shadow"?M"
echo "0073?cat ${REPORT_TMP_DIR}/0073.txt?"Check the rhost File"?M"
echo "0074?cat /etc/hosts.equiv?"Check the host.equiv"?S"
TMP=`echo ${OS_TEMP} | egrep -i "redhat|centos" | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "0075?cat /etc/vsftpd/ftpusers?"Check the Ftp Authorization"?S"
else
        echo "0075?cat /etc/ftpusers?"Check the Ftp Authorization"?S"
fi
echo "0076?cat ${REPORT_TMP_DIR}/0076.txt?"User Expire Check"?M"
echo "0077?cat /etc/sysconfig/selinux?"Check the Selinux"?S"
echo "0080?getconf -a?"System Configuration Variables "?S"
echo "0081?cat ${REPORT_TMP_DIR}/0081.txt?"Check the Session Timeout"?M"
echo "0082?cat ${REPORT_TMP_DIR}/0082.txt?"Check the Size of Shell History"?M"
echo "0090?mpstat 1 5?"MP statics"?S"
echo "0100?iostat?"IO statics"?S"
echo "0110?free -tml?"Used Memory and Swap"?S"
#echo "0111?free -tm?"Used Memory and Swap"?S"
echo "0111?cat ${REPORT_TMP_DIR}/0111.txt?"Used Memory and Swap"?M"
echo "0112?swapon -s?"Used Memory and Swap"?S"
echo "0113?cat /proc/swaps?"Used Memory and Swap"?S"
echo "0120?cat /proc/meminfo?"Detail Memory usage"?S"
echo "0121?cat /sys/kernel/mm/transparent_hugepage/enabled?"Detail Memory usage"?S"
echo "0130?cat /proc/buddyinfo?"Zoned Buddy Allocator/Memory Fragmentation and Zones "?S"
echo "0140?cat /proc/slabinfo?"Kernel slabinfo Statistics "?S"
echo "0150?cat /proc/pagetypeinfo?"Additional page allocator information "?S"
echo "0160?vmstat 1 10?"VM statics"?S"
echo "0170?uptime?"uptime information"?S"
echo "0171?cat ${REPORT_TMP_DIR}/0171.txt?"O/S reboot information"?M"
echo "0180?pstree -p -a -l -G -A?"Active Process - Tree Overview "?S"
echo "0190?cat ${REPORT_TMP_DIR}/0190.txt?"Top load proess"?M"
echo "0200?cat ${REPORT_TMP_DIR}/0200.txt?"Top memory consuming process"?M"
echo "0210?cat ${REPORT_TMP_DIR}/0210.txt?"reboot imformation"?M"
echo "0220?cat ${REPORT_TMP_DIR}/0220.txt?"Alias inforamtion"?M"
echo "0230?cat ${REPORT_TMP_DIR}/0230.txt?"inittab information"?M"
echo "0240?chkconfig --list?"Services runlevel information"?S"
TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "0242?service kdump-tools status?"Check Kernel Dump"?S"
else
        echo "0241?service kdump status?"Check Kernel Dump"?S"
fi

echo "0231?cat ${REPORT_TMP_DIR}/0231.txt?"Services information"?M"

TMP=`echo ${OS_TEMP} | grep -i sles | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "0244?ls -la /var/crash?"Check Kernel Dump"?S"
        echo "0246?df -k /var/crash?"Check Kernel Dump"?S"
else
        echo "0243?ls -la /var/log/dump?"Check Kernel Dump"?S"
        echo "0245?df -k /var/log/dump?"Check Kernel Dump"?S"
fi

echo "0247?cat ${REPORT_TMP_DIR}/0247.txt?"Check Kernel Dump"?M"

echo "0250?cat ${REPORT_TMP_DIR}/0250.txt?"default runlevel"?M"
echo "0260?runlevel?"current runlevel"?S"
echo "0261?cat /etc/init/control-alt-delete.conf?"Check the ctrl+alt+delete"?S"
echo "0262?lsattr /etc/services?"Check the /etc/services"?S"
echo "0270?ipcs?"IPC status"?S"
echo "0280?ipcs -u?"IPC summary"?S"
echo "0290?ipcs -l?"IPC limits"?S"
echo "0291?ipcs -m?"shared memory segments"?S"
echo "0300?cat ${REPORT_TMP_DIR}/0300.txt?"HP Proliant Server model Information taken from dmidecode "?M"
echo "0310?hplog -t -f -p?"Current Thermal Sensor, Fan \& Power data "?S"
echo "0320?hplog -v?"Proliant Integrated Management Log "?S"
echo "0330?cat ${REPORT_TMP_DIR}/0330.txt?"/opt/hp/hp-snmp-agents/cma.conf file "?M"
# echo "0340?cat ${REPORT_TMP_DIR}/0340.txt?"/var/spool/compaq/cma.log Agents logfile "?M"
echo "0350?cat ${REPORT_TMP_DIR}/0350.txt?"Individual Components Installation Log file \(ROMBIOS/SA FW/iLO\) "?M"
echo "0360?cat ${REPORT_TMP_DIR}/0360.txt?"/etc/snmp/snmpd.conf file "?M"
echo "0370?cat ${REPORT_TMP_DIR}/0370.txt?"HP ASM CLI command line output \(asr\)"?M"
echo "0371?cat ${REPORT_TMP_DIR}/0371.txt?"HP ASM CLI command line output \(boot\)"?M"
echo "0372?cat ${REPORT_TMP_DIR}/0372.txt?"HP ASM CLI command line output \(dimm\)"?M"
echo "0373?cat ${REPORT_TMP_DIR}/0373.txt?"HP ASM CLI command line output \(f1\)"?M"
echo "0374?cat ${REPORT_TMP_DIR}/0374.txt?"HP ASM CLI command line output \(fans\)"?M"
echo "0375?cat ${REPORT_TMP_DIR}/0375.txt?"HP ASM CLI command line output \(ht\)"?M"
echo "0376?cat ${REPORT_TMP_DIR}/0376.txt?"HP ASM CLI command line output \(ipl\)"?M"
echo "0377?cat ${REPORT_TMP_DIR}/0377.txt?"HP ASM CLI command line output \(name\)"?M"
echo "0378?cat ${REPORT_TMP_DIR}/0378.txt?"HP ASM CLI command line output \(powersupply\)"?M"
echo "0379?cat ${REPORT_TMP_DIR}/0379.txt?"HP ASM CLI command line output \(pxe\)"?M"
echo "0380?cat ${REPORT_TMP_DIR}/0380.txt?"HP ASM CLI command line output \(bios\)"?M"
echo "0381?cat ${REPORT_TMP_DIR}/0381.txt?"HP ASM CLI command line output \(serial embedded\)"?M"
echo "0382?cat ${REPORT_TMP_DIR}/0382.txt?"HP ASM CLI command line output \(serial virtual\)"?M"
echo "0383?cat ${REPORT_TMP_DIR}/0383.txt?"HP ASM CLI command line output \(server\)"?M"
echo "0384?cat ${REPORT_TMP_DIR}/0384.txt?"HP ASM CLI command line output \(temp\)"?M"
echo "0385?cat ${REPORT_TMP_DIR}/0385.txt?"HP ASM CLI command line output \(uid\)"?M"
echo "0386?cat ${REPORT_TMP_DIR}/0386.txt?"HP ASM CLI command line output \(wol\)"?M"
echo "0387?cat ${REPORT_TMP_DIR}/0387.txt?"HP ASM CLI command line output \(iml\)"?M"
#if [ -f /usr/sbin/hpacucli ]; then
#       SLOT=`/usr/sbin/hpacucli controller all show 2> /dev/null  | grep -i smart | awk -FSlot {' print $2 '} | awk {' print $1 '} | grep -i ^[0-9]`
#       echo "0390?/usr/sbin/hpacucli controller all show?"HP SmartArray controllers Detected "?S"
#       echo "0391?/usr/sbin/hpacucli controller all show detail?"HP SmartArray controllers Detected "?S"
#       echo "0392?/usr/sbin/hpacucli controller all show config?"HP SmartArray controllers Detected with config "?S"
#       echo "0400?/usr/sbin/hpacucli controller all show status?"HP SmartArray controllers Detected with Status"?S"
#       echo "0410?/usr/sbin/hpacucli controller slot=${SLOT} physicaldrive all show?"Physical Drives on SmartArray Controller"?S"
#       echo "0420?/usr/sbin/hpacucli controller slot=${SLOT} logicaldrive all show?"Logical Drives on SmartArray controller"?S"
#else

if [ -f /usr/sbin/hpssacli -o -f /sbin/hpssacli ]; then
        if [ -f /usr/sbin/hpssacli ]; then
                SLOT=`/usr/sbin/hpssacli controller all show 2> /dev/null  | grep -i smart | awk -FSlot {' print $2 '} | awk {' print $1 '} | grep -i ^[0-9]`
                echo "0390?/usr/sbin/hpssacli controller all show?"HP SmartArray controllers Detected "?S"
                echo "0391?/usr/sbin/hpssacli controller all show detail?"HP SmartArray controllers Detected "?S"
                echo "0392?/usr/sbin/hpssacli controller all show config?"HP SmartArray controllers Detected with config "?S"
                echo "0400?/usr/sbin/hpssacli controller all show status?"HP SmartArray controllers Detected with Status"?S"
                echo "0410?/usr/sbin/hpssacli controller slot=${SLOT} physicaldrive all show?"Physical Drives on SmartArray Controller"?S"
                echo "0420?/usr/sbin/hpssacli controller slot=${SLOT} logicaldrive all show?"Logical Drives on SmartArray controller"?S"
        else
                SLOT=`/sbin/hpssacli controller all show 2> /dev/null  | grep -i smart | awk -FSlot {' print $2 '} | awk {' print $1 '} | grep -i ^[0-9]`
                echo "0390?/sbin/hpssacli controller all show?"HP SmartArray controllers Detected "?S"
                echo "0391?/sbin/hpssacli controller all show detail?"HP SmartArray controllers Detected "?S"
                echo "0392?/sbin/hpssacli controller all show config?"HP SmartArray controllers Detected with config "?S"
                echo "0400?/sbin/hpssacli controller all show status?"HP SmartArray controllers Detected with Status"?S"
                echo "0410?/sbin/hpssacli controller slot=${SLOT} physicaldrive all show?"Physical Drives on SmartArray Controller"?S"
                echo "0420?/sbin/hpssacli controller slot=${SLOT} logicaldrive all show?"Logical Drives on SmartArray controller"?S"
        fi
fi

if [ -f /usr/sbin/ssacli -o -f /sbin/ssacli ]; then
        if [ -f /usr/sbin/ssacli ]; then
                SLOT=`/usr/sbin/ssacli controller all show 2> /dev/null  | grep -i smart | awk -FSlot {' print $2 '} | awk {' print $1 '} | grep -i ^[0-9]`
                echo "0393?/usr/sbin/ssacli controller all show?"HP SmartArray controllers Detected "?S"
                echo "0394?/usr/sbin/ssacli controller all show detail?"HP SmartArray controllers Detected "?S"
                echo "0395?/usr/sbin/ssacli controller all show config?"HP SmartArray controllers Detected with config "?S"
                echo "0421?/usr/sbin/ssacli controller all show status?"HP SmartArray controllers Detected with Status"?S"
                echo "0422?/usr/sbin/ssacli controller slot=${SLOT} physicaldrive all show?"Physical Drives on SmartArray Controller"?S"
                echo "0423?/usr/sbin/ssacli controller slot=${SLOT} logicaldrive all show?"Logical Drives on SmartArray controller"?S"
        else
                SLOT=`/sbin/ssacli controller all show 2> /dev/null  | grep -i smart | awk -FSlot {' print $2 '} | awk {' print $1 '} | grep -i ^[0-9]`
                echo "0393?/sbin/ssacli controller all show?"HP SmartArray controllers Detected "?S"
                echo "0394?/sbin/ssacli controller all show detail?"HP SmartArray controllers Detected "?S"
                echo "0395?/sbin/ssacli controller all show config?"HP SmartArray controllers Detected with config "?S"
                echo "0421?/sbin/ssacli controller all show status?"HP SmartArray controllers Detected with Status"?S"
                echo "0422?/sbin/ssacli controller slot=${SLOT} physicaldrive all show?"Physical Drives on SmartArray Controller"?S"
                echo "0423?/sbin/ssacli controller slot=${SLOT} logicaldrive all show?"Logical Drives on SmartArray controller"?S"
        fi
fi

echo "0430?/sbin/fdisk -l?"Disk Partitions on Logical Drives "?S"
echo "0440?grep -i memtotal /proc/meminfo?"Physical Memory"?S"
echo "0450?/usr/sbin/dmidecode 2> /dev/null?"DMI table decoder"?S"
echo "0451?dmidecode -t processor 2> /dev/null?"CPU Information"?S"
echo "0460?/usr/bin/lshal?"List of devices"?S"
echo "0470?/sbin/lspci?"PCI devices"?S"
echo "0480?cat /proc/acpi/info?"ACPI information"?S"
echo "0490?cat /proc/ioports?"IO port information"?S"
echo "0500?cat /proc/interrupts?"Interrupts information"?S"
echo "0510?cat /proc/scsi/scsi?"SCSI device information"?S"
echo "0520?cat /proc/dma?"DMA device information"?S"
echo "0530?grep -v unknown /proc/tty/driver/serial?"Serialdevice information"?S"
echo "0540?cat ${REPORT_TMP_DIR}/0540.txt?"Packages intalled "?M"
echo "0541?cat ${REPORT_TMP_DIR}/0541.txt?"Packages intalled "?M"
echo "0542?cat ${REPORT_TMP_DIR}/0542.txt?"Verify RPM Database "?M"
echo "0550?cat ${REPORT_TMP_DIR}/0550.txt?"Packages intalled , name \& vendor only"?M"
echo "0551?cat ${REPORT_TMP_DIR}/0551.txt?"Information of installed RPM version"?M"
echo "0552?cat ${REPORT_TMP_DIR}/0552.txt?"Packages intalled "?M"
echo "0553?cat ${REPORT_TMP_DIR}/0553.txt?"Packages intalled "?M"
echo "0554?cat ${REPORT_TMP_DIR}/0554.txt?"Packages intalled "?M"
TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "0556?ls -la /usr/bin/dpkg?"Check the dpkg command"?S"
else
        echo "0555?ls -la /bin/rpm?"Check the rpm command"?S"
fi
#echo "0560?yum history?"Last actions performed"?S"
echo "0570?cat ${REPORT_TMP_DIR}/0570.txt?"Filesystem tab information"?M"
echo "0571?/bin/mount?"Check the Filesystem status"?S"
echo "0572?cat /proc/mounts?"Check the Filesystem status"?S"
echo "0573?cat ${REPORT_TMP_DIR}/0573.txt?"EXT Filesystem information"?M"
echo "0574?cat ${REPORT_TMP_DIR}/0574.txt?"XFS Filesystem information"?M"
echo "0580?df -k?"Filesystems and usage"?S"
echo "0581?cat ${REPORT_TMP_DIR}/0581.txt?"Filesystem Usage"?M"
echo "0582?df -k /tmp?"/tmp Filesystems and usage"?S"
echo "0583?cat ${REPORT_TMP_DIR}/0583.txt?"Check the lost+found"?M"
echo "0584?df -ki?"Filesystem inode table usage"?S"
echo "0590?fdisk -l?"Disk partition layout"?S"
echo "0600?sfdisk -d?"Disk partition to restore"?S"
echo "0601?lsattr /etc/passwd?"Check the /etc/passwd attribute"?S"
echo "0602?lsattr /etc/shadow?"Check the /etc/shadow attribute"?S"
echo "0603?lsattr /etc/group?"Check the /etc/group attribute"?S"
echo "0610?cat ${REPORT_TMP_DIR}/0610.txt?"NFS filesystem"?M"
echo "0611?cat /etc/exports?"Check the NFS Configuration"?S"
echo "0612?grep th /proc/net/rpc/nfsd?"Check the NFS Threads"?S"
echo "0620?cat ${REPORT_TMP_DIR}/0620.txt?"Multipath Package Version "?M"
echo "0621?cat ${REPORT_TMP_DIR}/0621.txt?"Multipath Package Version "?M"
echo "0630?chkconfig --list multipathd?"Multipath Service Status "?S"
echo "0640?/sbin/multipath -v2 -d -ll?"Multipath Devices Basic Information "?S"
echo "0650?/sbin/multipath -v3 -d -ll?"Multipath Devices Detail Information "?S"
echo "0660?cat ${REPORT_TMP_DIR}/0660.txt?"Multipath Configuration File "?M"
echo "0670?cat ${REPORT_TMP_DIR}/0670.txt?"Device Mapper Files "?M"
echo "0680?cat /var/lib/multipath/bindings?"Multipath Bindings"?S"
echo "0690?ls -al /dev/mapper/*?"Volumegroup device files"?S"
echo "0700?lvscan --version?"LVM global information"?S"
echo "0701?cat /etc/lvm/lvm.conf?"LVM global information"?S"
echo "0702?cat ${REPORT_TMP_DIR}/0702.txt?"LVM global information"?M"
echo "0710?vgdisplay -v?"volumegroup information"?S"
echo "0711?vgs?"volumegroup information"?S"
echo "0712?cat ${REPORT_TMP_DIR}/0712.txt?"Logical volume information"?M"
echo "0713?lvdisplay?"Logical volume information"?S"
echo "0720?pvdisplay?"Physical Devices used for LVM "?S"
echo "0721?cat ${REPORT_TMP_DIR}/0721.txt?"Check the LVM Backup Directory"?M"
echo "0730?/sbin/ifconfig?"LAN Interfaces Settings\(ifconfig\)"?S"
echo "0731?cat ${REPORT_TMP_DIR}/0731.txt?"Primary IP Address"?M"
echo "0732?cat ${REPORT_TMP_DIR}/0732.txt?"LAN Interfaces Settings\(ifconfig\)"?M"
echo "0740?ip addr?"LAN Interfaces Settings \(ip addr\) "?S"
echo "0750?cat ${REPORT_TMP_DIR}/0750.txt?"Ethernet Settings for Interface "?M"
echo "0751?cat ${REPORT_TMP_DIR}/0751.txt?"Network config "?M"
echo "0752?cat ${REPORT_TMP_DIR}/0752.txt?"ifcfg file"?M"
echo "0753?cat ${REPORT_TMP_DIR}/0753.txt?"Check the Nameserver"?M"
echo "0760?cat ${REPORT_TMP_DIR}/0760.txt?"LAN Configuration Files "?M"
echo "0770?cat ${REPORT_TMP_DIR}/0770.txt?"LAN Configuration Files "?M"
TMP=`ls -al /etc/sysconfig/network-scripts/route-* 2> /dev/null | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "0780?cat ${REPORT_TMP_DIR}/0780.txt?"Route Configuration Files "?M"
fi
TMP=`ls -al /etc/sysconfig/network/route 2> /dev/null | wc -l`
if [ ${TMP} -ge 1 ]; then
        echo "0790?cat ${REPORT_TMP_DIR}/0790.txt?"Route Configuration Files "?M"
fi
echo "0791?cat ${REPORT_TMP_DIR}/0791.txt?"LAN Configuration Files "?M"
echo "0792?cat ${REPORT_TMP_DIR}/0792.txt?"LAN Configuration Files "?M"
echo "0793?cat ${REPORT_TMP_DIR}/0793.txt?"Route Configuration Files "?M"
echo "0800?ip route?"Network Routing"?S"
echo "0810?netstat -r?"Routing tables"?S"
echo "0820?netstat -gi?"Interface"?S"
echo "0830?netstat -tlpn?"TCP daemons accepting connection"?S"
echo "0840?netstat -ulpn?"UDP Daemons accepting connection"?S"
echo "0850?netstat -s?"Summary statistics for each protocol"?S"
echo "0860?netstat -anp?"list of al sockets"?S"
#echo "0870?/usr/sbin/ss -planeto?"TCP Listening Sockets Statistics"?S"
echo "0880?/usr/sbin/ss -planeuo?"UDP Listening Sockets Statistics"?S"
echo "0890?cat /proc/net/bonding/bond*?"Bonded Interfaces"?S"
echo "0900?cat ${REPORT_TMP_DIR}/0900.txt?"/etc/hosts"?M"
echo "0901?ls -al /etc/nsswitch.conf?"/etc/nsswitch.conf"?S"
echo "0910?iptables -L -v --line-numbers?"Firewall: iptables rules and chains"?S"
echo "0920?iptables-save -c?"Firewall: iptables saved rules "?S"
echo "0930?cat ${REPORT_TMP_DIR}/0930.txt?"hosts.allow"?M"
echo "0940?cat ${REPORT_TMP_DIR}/0940.txt?"hosts.deny"?M"
echo "0950?cat ${REPORT_TMP_DIR}/0950.txt?"/etc/xinetd.d/ section "?M"
echo "0960?/usr/sbin/ntpq -p?"NTP Time Protocol Daemon "?S"
echo "0961?ps -ef | grep chronyd | grep -v grep?"chronyd Time Protocol Daemon "?S"
echo "0962?systemctl status chronyd?"chronyd Service Status "?S"
echo "0963?timedatectl status?"chronyd timedate Status "?S"
echo "0970?hwclock -r?"Time: HWClock "?S"
echo "0980?cat ${REPORT_TMP_DIR}/0980.txt?"ntp configuration file"?M"
echo "0990?cat ${REPORT_TMP_DIR}/0990.txt?"FTP Login Shells"?M"
echo "1000?cat ${REPORT_TMP_DIR}/1000.txt?"SNMP configuration file"?M"
echo "1010?cat ${REPORT_TMP_DIR}/1010.txt?"GRUB Boot Manager "?M"
echo "1011?cat ${REPORT_TMP_DIR}/1011.txt?"GRUB Boot Manager "?M"
echo "1012?ls -1 /boot/grub?"Check the Boot Manager "?S"
echo "1013?lsattr /boot/grub/grub.conf?"Check the Boot Manager ignor flag"?S"
echo "1014?lsattr /boot/grub/menu.lst?"Check the Boot Manager ignor flag"?S"
echo "1015?lsattr /boot/grub/grub.cfg?"Check the Boot Manager ignor flag"?S"
echo "1016?ls -al /boot/grub/grub.conf?"Check the Boot Manager ignor flag"?S"
echo "1017?ls -al /boot/grub/menu.lst?"Check the Boot Manager ignor flag"?S"
echo "1018?ls -al /boot/grub/grub.cfg?"Check the Boot Manager ignor flag"?S"
echo "1020?ls -l /boot?"Check the Files in /boot"?S"
echo "1021?ls -F /?"Check the Files in /"?S"
echo "1022?ls -1 /boot?"Check the Files in /boot"?S"
echo "1023?cat ${REPORT_TMP_DIR}/1023.txt?"Check the Symbolic link status in /boot "?M"
echo "1030?lsmod?"Loaded Kernel Modules"?S"
echo "1040?ls -alR /lib/modules?"Available Modules Trees "?S"
echo "1050?cat ${REPORT_TMP_DIR}/1050.txt?"Modules for the ramdisk "?M"
echo "1060?cat ${REPORT_TMP_DIR}/1060?"Missing Kernel Modules"?M"
echo "1070?who -b?"System boot information"?S"
echo "1080?getconf GNU_LIBC_VERSION?"libc Version \(getconf\) "?S"
echo "1090?rpm -qi glibc?"libc6 Version \(RPM\) "?S"
echo "1100?/sbin/ldconfig -vN?"Run-time link bindings "?S"
echo "1110?cat ${REPORT_TMP_DIR}/1110.txt?"configured kernel variables at run-time"?M"
echo "1111?cat /etc/sysctl.conf?"configured kernel variables in /etc/sysctl.conf"?S"
echo "1112?cat /proc/sys/vm/swappiness?"Check the Swappiness"?S"
if [ -f /sbin/hponcfg ]; then
        echo "1120?/sbin/hponcfg -g?"iLO Version "?S"
fi
if [ -f /usr/sbin/hponcfg ]; then
        echo "1120?/usr/sbin/hponcfg -g?"iLO Version "?S"
fi
echo "1130?cat ${REPORT_TMP_DIR}/1130.txt?"NIC information"?M"
echo "1131?cat ${REPORT_TMP_DIR}/1131.txt?"NIC information"?M"
echo "1140?cat ${REPORT_TMP_DIR}/1140.txt?"HBA information"?M"
echo "1141?cat ${REPORT_TMP_DIR}/1141.txt?"HBA information"?M"
echo "1150?cat ${REPORT_TMP_DIR}/1150.txt?"Smart Array controller Firmware version"?M"
echo "1160?cat ${REPORT_TMP_DIR}/1160.txt?"BIOS Firmware Version"?M"
echo "1170?cat ${REPORT_TMP_DIR}/1170.txt?"CPU information"?M"
echo "1180?sar 1 5?"CPU Utilization"?S"
echo "1190?sar -r 1 5?"Memory Utilization"?S"
echo "1191?sar -q 1 5?"System Load Average"?S"
echo "1192?sar -qu 1 5?"System Load Average"?S"
echo "1200?cat ${REPORT_TMP_DIR}/1200.txt?"Swap Utilization"?M"
echo "1201?cat ${REPORT_TMP_DIR}/1201.txt?"Swap Utilization"?M"
echo "1210?sar -d 1 5?"Disk Utilization"?S"
echo "1220?cat ${REPORT_TMP_DIR}/1220.txt?"Check the System Log"?M"
echo "1221?cat ${REPORT_TMP_DIR}/1221.txt?"Check the System Log Size"?M"
echo "1222?cat ${REPORT_TMP_DIR}/1222.txt?"Check the Dmesg"?M"
echo "1223?cat ${REPORT_TMP_DIR}/1223.txt?"Check the System Log"?M"
echo "1230?/usr/sbin/clustat -x?"Check the System Log"?S"
echo "1231?rpm -qi cman?"Check the System Log"?S"
echo "1232?cat /etc/cluster/cluster.conf ?"Check the System Log"?S"
echo "1300?/opt/MegaRAID/storcli/storcli64 /c0 show all?"Superdome Flex internal disk Check"?S"
echo "1301?ssacli ctrl all show config?"ProLiant DL Server internal disk Check"?S"
echo "1310?cat /sys/devices/system/clocksource/clocksource0/current_clocksource?"Clock Source Check"?S"
echo "1320?systemctl list-units --type=service --state=running?"Check the Running service list"?S"
echo "1330?cat /sys/class/net/bond*/operstate?"NIC Status Check"?S"
echo "1331?cat /proc/net/bonding/bond*?"NIC Status Check"?S"
echo "1332?cat ${REPORT_TMP_DIR}/1332.txt?"Network packet errors AND drop Check"?M"
echo "1340?cat ${REPORT_TMP_DIR}/1340.txt?"FC card port Check"?M"
echo "1350?cat /sys/class/fc_host/host*/statistics/invalid_crc_count?"FC card error Check"?S"
echo "1360?cat ${REPORT_TMP_DIR}/1360.txt?"TX light intensity Check"?M"
echo "1400?cat ${REPORT_TMP_DIR}/1400.txt?"Check the software license"?M"
echo "1410?cat ${REPORT_TMP_DIR}/1410.txt?"Check the Application Sources"?M"
}


COMPLETED() {
        REPORT_DATE=`date +%Y%m%d`
        sed '/^$/d' ${REPORT_TMP_DIR}/${REPORT_TMP} > ${REPORT_DIR}/${REPORT}.log 2> /dev/null
        mv ${REPORT_DIR}/${REPORT}.log ${REPORT_DIR}/${REPORT}.fts 2> /dev/null
        gzip -f ${REPORT_DIR}/${REPORT}.fts 2> /dev/null
        mv ${REPORT_DIR}/${REPORT}.fts.gz ${REPORT_DIR}/${REPORT}.fts 2> /dev/null
        echo "===================================================================================="
        echo " Output File    : ${REPORT_DIR}/${REPORT}.fts"
        echo " End Time       : `date '+%Y-%m-%d %H:%M:%S'`"
        echo "===================================================================================="
#       rm -rf ${REPORT_TMP_DIR} 2> /dev/null
}




COMMAND > ${PAMS_tmp}

LINE=`cat ${PAMS_tmp} | wc -l`

for i in `seq 1 ${LINE}`; do
        SEQ=`cat ${PAMS_tmp} | awk NR==${i} | awk -F? {' print $1 '}`
        if [ ! -f ${REPORT_TMP_DIR}/${SEQ}_result.txt ]; then
                echo 1 > ${REPORT_TMP_DIR}/${SEQ}_result.txt  2> /dev/null
                echo "N/A" > ${REPORT_TMP_DIR}/${SEQ}.txt  2> /dev/null
        fi
done

############################### Main ####################################
for i in `seq 1 ${LINE}`; do
        SEQ=`cat ${PAMS_tmp} | awk NR==${i} | awk -F? {' print $1 '}`
        run_command=`cat ${PAMS_tmp} | awk NR==${i} | awk -F? {' print $2 '}`
        #DES=`cat ${PAMS_tmp} | awk NR==${i} | awk -F? {' print $3 '}`
        cat ${PAMS_tmp} | awk NR==${i} | awk -F? {' print $3 '} > ${REPORT_TMP_DIR}/${SEQ}_DES.txt
        DES=`cat ${REPORT_TMP_DIR}/${SEQ}_DES.txt`
        COM=`cat ${PAMS_tmp} | awk NR==${i} | awk -F? {' print $4 '}`

        TMP=`echo ${run_command} | grep -o \; | wc -l`

        WORD=`expr ${TMP} + 1`


        if [ ${COM} = "S" ]; then
                ${run_command} > ${REPORT_TMP_DIR}/${SEQ}.txt  2> /dev/null
                echo ${run_command} >  ${REPORT_TMP_DIR}/${SEQ}_command.txt  2> /dev/null
                echo $? > ${REPORT_TMP_DIR}/${SEQ}_result.txt
                RESULRT=`cat ${REPORT_TMP_DIR}/${SEQ}_result.txt`

                if [ ${RESULRT} -eq 0 ]; then
                        PRINT START ${SEQ} "${DES}"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
                        echo "# ${run_command}" >> ${REPORT_TMP_DIR}/${REPORT_TMP}
                        cat ${REPORT_TMP_DIR}/${SEQ}.txt >> ${REPORT_TMP_DIR}/${REPORT_TMP}
                        PRINT ENDED ${SEQ} "${DES}"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
                fi

        else
                RE=`cat ${REPORT_TMP_DIR}/${SEQ}_result.txt`
                if [ ${RE} ]; then
                        if [ ${RE} -eq 0 ]; then
                                PRINT START ${SEQ} "${DES}"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
                                echo "# `cat ${REPORT_TMP_DIR}/${SEQ}_command.txt`" >> ${REPORT_TMP_DIR}/${REPORT_TMP}
######                          ${run_command}  >> ${REPORT_TMP_DIR}/${REPORT_TMP} 2> ${REPORT_TMP_DIR}/error_${DATE}.log
                                cat ${REPORT_TMP_DIR}/${SEQ}.txt >> ${REPORT_TMP_DIR}/${REPORT_TMP}
                                PRINT ENDED ${SEQ} "${DES}"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
                        fi
                fi
        fi

done
##########################################################################
PAMS_WEB() {
    ### CPU, Memory, swap, kernel ###
    CPU_PS=`cat ${REPORT_TMP_DIR}/1170.txt 2> /dev/null | grep -i socket | grep -v Core | awk -F: {' print $2 '}`
    CPU_LS=`cat ${REPORT_TMP_DIR}/1170.txt 2> /dev/null | grep -i logical | awk -F: {' print $2 '}`
    MEM=`free -m | grep -i mem | awk {' print $2 "MB" '}`
    SWAP=`free -m | tail -n 1 | awk {' print $2 "MB" '}`
    KERNEL=`uname -r`
    echo "SYSTEM|SYSTEM|${CPU_PS}::${CPU_LS}::${MEM}::${SWAP}::${KERNEL}"
    ### User ###
    egrep -v '^#|^ *$' /etc/passwd | awk -F: {' print "USER|"$1"_"$3"|"$1"::"$2"::"$3"::"$4"::"$5"::"$6"::"$7'}
    ### Group ###
    egrep -v '^#|^ *$' /etc/group | awk -F: {' print "GROUP|"$1"_"$3"|"$1"::"$2"::"$3"::"$4'}
    ### /etc/fstab ###
    egrep -v '^#|^ *$' /etc/fstab | awk {' print "FSTAB|"$2"|"$1"::"$2"::"$3"::"$4"::"$5"::"$6'}
    ### BIOS ###
    echo "BIOS|BIOS|`cat ${REPORT_TMP_DIR}/1160.txt 2> /dev/null |sed 's/ //g'`"
    ### ILO ###
    if [ -f /sbin/hponcfg ]; then
        ILO_F=`/sbin/hponcfg -g | grep -i Firm | awk -F"=" '{ print $2 }' | awk '{ print $1 }'`
        TMP_M=`/sbin/hponcfg -g | grep -i Firm  | awk -F"iLO" '{ print $2 }' | awk '{ print $1 }'`
        ILO_M=`echo "iLO${TMP_M}"`
    fi
    if [ -f /usr/sbin/hponcfg ]; then
        ILO_F=`/usr/sbin/hponcfg -g | grep -i Firm | awk -F"=" '{ print $2 }' | awk '{ print $1 }'`
        TMP_M=`/usr/sbin/hponcfg -g | grep -i Firm  | awk -F"iLO" '{ print $2 }' | awk '{ print $1 }'`
        ILO_M=`echo "iLO${TMP_M}"`
    else
        ILO_F=`dmidecode |grep -i revi | grep -i fir | awk -F":" '{ print $2 }' | sed 's/ //g'`

        for i in `lspci | grep -i Light | awk '{ print $1 }'`; do lspci -v -s "${i}" | grep -i subsys; done | sed 's/ //g' | grep -i ilo | tr '[a-z]' '[A-Z]' > ${REPORT_TMP_DIR}/ilo.tmp
        INIT_LINE=1
        VER=0
        for i in `cat ${REPORT_TMP_DIR}/ilo.tmp | awk -F"ILO" '{ print NF }'`; do
            ILO_V=`cat ${REPORT_TMP_DIR}/ilo.tmp | awk NR==${INIT_LINE}`
            for j in `seq 2 ${i}`; do
                TMP=`echo ${ILO_V} | awk -F"ILO" -v SEP=${j} '{ print $SEP }' | cut -c 1`
                if [ ${TMP} -ge ${VER} ]; then
                    VER=${TMP}
                fi
            done
            INIT_LINE=`expr ${INIT_LINE} + 1`
        done
        ILO_M=`echo "iLO${VER}"`
    fi
#    ILO_F=`cat ${REPORT_TMP_DIR}/1120.txt 2> /dev/null | grep -i firmware | awk -F= {' print $2 '} | awk {' print $1 '}`
#    ILO_M=`cat ${REPORT_TMP_DIR}/1120.txt 2> /dev/null | grep -i Firmware | awk -F= {' print $3 '} | awk {' print $1$2 '}`
    echo "ILO|ILO|${ILO_F}::${ILO_M}"
    ### Smart Array ###
    SMART_PCI=`lspci | egrep -i "megaraid" | awk '{ print $1 }'`
    SMART_TMP=`lspci | egrep -i "megaraid" | wc -l`

    if [ -f /usr/sbin/hpssacli ]; then
        SMART_M=`/usr/sbin/hpssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
    elif [ -f /sbin/hpssacli ]; then
        SMART_M=`/sbin/hpssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
    elif [ ${SMART_TMP} -ge 1 ]; then
        SMART_M=`lspci -v -s "${SMART_PCI}" | grep -i "bus controller" | awk -F "LSI Logic / " '{print $NF}' | sed 's/^ //g'`
    elif [ -f /sbin/ssacli ]; then
        SMART_M=`/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
        SMART_M_TMP=`echo $SMART_M | tr '[A-Z]' '[a-z]'`
        if [ "$SMART_M_TMP" == "array" ]; then
            SMART_M=`/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $4 }'`
        fi
    elif [ -f /usr/sbin/ssacli ]; then
        SMART_M=`/usr/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
        SMART_M_TMP=`echo $SMART_M | tr '[A-Z]' '[a-z]'`
        if [ "$SMART_M_TMP" == "array" ]; then
            SMART_M=`/usr/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $4 }'`
        fi
    else
        SMART_PCI=`lspci | egrep -i "smart|raid" | awk '{ print $1 }'`
        SMART_TMP=`lspci | egrep -i "smart|raid" | wc -l`

        if [ ${SMART_TMP} -eq 0 ]; then
            SMART_M=""
        else
            SMART_M=`lspci -v -s "${SMART_PCI}" | grep -i subs | awk -F ":" '{print $NF}' | sed 's/Hewlett-Packard Company Smart Array //g'| sed 's/^ //g'`
        fi
    fi
    SMART_F=`cat ${REPORT_TMP_DIR}/1150.txt 2> /dev/null | sed 's/ //g'`

    TMP=`lsmod | grep -i cciss | wc -l`
    if [ ${TMP} -ge 1 ]; then
       SMART_D=`modinfo cciss 2> /dev/null | grep -i " version " | awk -Fversion {' print $2 '} | sed 's/^ //g'`
    fi
    TMP=`lsmod | grep -i hpsa | wc -l`
    if [ ${TMP} -ge 1 ]; then
        SMART_D=`modinfo hpsa 2> /dev/null | grep -i " version " | awk -Fversion {' print $2 '} | sed 's/^ //g'`
    fi
    TMP=`lsmod | grep -i ^smartpqi | wc -l`
    if [ ${TMP} -ge 1 ]; then
        SMART_D=`modinfo smartpqi 2> /dev/null | grep -i " version " | awk -Fversion {' print $2 '} | sed 's/^ //g'`
    fi

    TMP=`lsmod | grep -i megaraid_sas | wc -l`
    if [ ${TMP} -ge 1 ]; then
        SMART_D=`modinfo megaraid_sas 2> /dev/null | grep -i "^version" | awk -F ":" {' print $2 '} | sed 's/ //g'`
    fi

    SMART_CHECK_TEMP=`echo ${SMART_F} | grep "N/A" | wc -l`
    if [ ${SMART_CHECK_TEMP} -ge 1 ]; then
        SMART_M=""
    fi
    echo "SMARTARRAY|SMARTARRAY|${SMART_F}::${SMART_D}::${SMART_M}"
    ### HBA ###
    LINE=`cat ${REPORT_TMP_DIR}/HBA_tmp.txt 2> /dev/null | wc -l`
    if [ ${LINE} -lt 10 ]; then
        for i in `seq 1 ${LINE}`; do
            echo "HBA|HBA0${i}|`cat ${REPORT_TMP_DIR}/HBA_tmp.txt  2> /dev/null | awk NR==${i} | awk -F: {' print $1"::"$2"::"$3"::"$4'}`"
        done
    else
        for i in `seq -w 1 ${LINE}`; do
            echo "HBA|HBA${i}|`cat ${REPORT_TMP_DIR}/HBA_tmp.txt 2> /dev/null| awk NR==${i} | awk -F: {' print $1"::"$2"::"$3"::"$4'}`"
        done
    fi
    ### NIC ###
    LINE=`cat ${REPORT_TMP_DIR}/NIC_temp.txt | wc -l`
    if [ ${LINE} -lt 10 ]; then
        for i in `seq 1 ${LINE}`; do
            echo "NIC|NIC0${i}|`cat ${REPORT_TMP_DIR}/NIC_temp.txt | awk NR==${i} | awk -F: {' print $1"::"$2"::"$3"::"$4'}`"
        done
    else
        for i in `seq -w 1 ${LINE}`; do
            echo "NIC|NIC${i}|`cat ${REPORT_TMP_DIR}/NIC_temp.txt | awk NR==${i} | awk -F: {' print $1"::"$2"::"$3"::"$4'}`"
        done
    fi
    ### Kernel Parameter ###
    cat /etc/sysctl.conf 2> /dev/null | egrep -v "^#|^ *$" | sed 's/ //g' 2> /dev/null > ${REPORT_TMP_DIR}/sysctl.tmp
    cat ${REPORT_TMP_DIR}/sysctl.tmp 2> /dev/null | awk -F= {' print $1 '} | sort -u > /dev/null > ${REPORT_TMP_DIR}/sysctl.name
    LINE=`cat ${REPORT_TMP_DIR}/sysctl.name | wc -l`
    if [ ${LINE} -gt 0 ]; then
        for i in `seq 1 ${LINE}`; do
            TMP=`cat ${REPORT_TMP_DIR}/sysctl.name | awk NR==${i}`
            TMP1=`grep "${TMP}=" ${REPORT_TMP_DIR}/sysctl.tmp | wc -l`

            if [ ${TMP1} -eq 1 ]; then
                echo `grep "${TMP}=" ${REPORT_TMP_DIR}/sysctl.tmp | awk -F= {' print "KERNEL|"$1"|"$1"::"$2 '} | sed 's/ //g'`
            else
                echo `grep "${TMP}=" ${REPORT_TMP_DIR}/sysctl.tmp | tail -n 1 | awk -F= {' print "KERNEL|"$1"|"$1"::"$2 '} | sed 's/ //g'`

            fi

        done
    fi
}

PAMS_FW() {
    MODEL=`dmidecode --type 1 |grep "Product Name:" | awk -F":" '{print $2 }' | sed 's/^ //g'`
    echo "BIOS|${MODEL}|${MODEL}|`cat ${REPORT_TMP_DIR}/1160.txt 2> /dev/null |sed 's/ //g'`"

        ### ILO ###
        if [ -f /sbin/hponcfg ]; then
            ILO_F=`/sbin/hponcfg -g | grep -i Firm | awk -F"=" '{ print $2 }' | awk '{ print $1 }'`
            TMP_M=`/sbin/hponcfg -g | grep -i Firm  | awk -F"iLO" '{ print $2 }' | awk '{ print $1 }'`
            ILO_M=`echo "iLO${TMP_M}"`
        fi
        if [ -f /usr/sbin/hponcfg ]; then
            ILO_F=`/usr/sbin/hponcfg -g | grep -i Firm | awk -F"=" '{ print $2 }' | awk '{ print $1 }'`
            TMP_M=`/usr/sbin/hponcfg -g | grep -i Firm  | awk -F"iLO" '{ print $2 }' | awk '{ print $1 }'`
            ILO_M=`echo "iLO${TMP_M}"`
        else
            ILO_F=`dmidecode |grep -i revi | grep -i fir | awk -F":" '{ print $2 }' | sed 's/ //g'`

            for i in `lspci | grep -i Light | awk '{ print $1 }'`; do lspci -v -s "${i}" | grep -i subsys; done | sed 's/ //g' | grep -i ilo | tr '[a-z]' '[A-Z]' > ${REPORT_TMP_DIR}/ilo.tmp
            INIT_LINE=1
            VER=0
            for i in `cat ${REPORT_TMP_DIR}/ilo.tmp | awk -F"ILO" '{ print NF }'`; do
                ILO_V=`cat ${REPORT_TMP_DIR}/ilo.tmp | awk NR==${INIT_LINE}`
                for j in `seq 2 ${i}`; do
                    TMP=`echo ${ILO_V} | awk -F"ILO" -v SEP=${j} '{ print $SEP }' | cut -c 1`
                    if [ ${TMP} -ge ${VER} ]; then
                        VER=${TMP}
                    fi
                done
                INIT_LINE=`expr ${INIT_LINE} + 1`
            done
            ILO_M=`echo "iLO${VER}"`
        fi
#       ILO_F=`cat ${REPORT_TMP_DIR}/1120.txt 2> /dev/null | grep -i firmware | awk -F= {' print $2 '} | awk {' print $1 '}`
#       ILO_M=`cat ${REPORT_TMP_DIR}/1120.txt 2> /dev/null | grep -i Firmware | awk -F= {' print $3 '} | awk {' print $1$2 '}`
        echo "ILO|${ILO_M}|${ILO_M}|${ILO_F}"

        ### Smart Array ###
        SMART_PCI=`lspci | egrep -i "megaraid" | awk '{ print $1 }'`
        SMART_TMP=`lspci | egrep -i "megaraid" | wc -l`

        if [ -f /usr/sbin/hpssacli ]; then
            SMART_M=`/usr/sbin/hpssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
        elif [ -f /sbin/hpssacli ]; then
            SMART_M=`/sbin/hpssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
        elif [ ${SMART_TMP} -ge 1 ]; then
            SMART_M=`lspci -v -s "${SMART_PCI}" | grep -i "bus controller" | awk -F "LSI Logic / " '{print $NF}' | sed 's/^ //g'`
        elif [ -f /sbin/ssacli ]; then
            SMART_M=`/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
            SMART_M_TMP=`echo $SMART_M | tr '[A-Z]' '[a-z]'`
            if [ "$SMART_M_TMP" == "array" ]; then
                SMART_M=`/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $4 }'`
            fi
        elif [ -f /usr/sbin/ssacli ]; then
            SMART_M=`/usr/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $3 }'`
            SMART_M_TMP=`echo $SMART_M | tr '[A-Z]' '[a-z]'`
            if [ "$SMART_M_TMP" == "array" ]; then
                SMART_M=`/usr/sbin/ssacli ctrl all show | grep -v "^ *$" | awk '{ print $4 }'`
            fi
        else
            SMART_PCI=`lspci | egrep -i "smart|raid" | awk '{ print $1 }'`
            SMART_TMP=`lspci | egrep -i "smart|raid" | wc -l`
            if [ ${SMART_TMP} -eq 0 ]; then
                SMART_M=""
            else
                SMART_M=`lspci -v -s "${SMART_PCI}" | grep -i subs | awk -F ":" '{print $NF}' | sed 's/Hewlett-Packard Company Smart Array //g'| sed 's/^ //g'`
            fi
        fi
        SMART_F=`cat ${REPORT_TMP_DIR}/1150.txt 2> /dev/null | sed 's/ //g'`

        TMP=`lsmod | grep -i cciss | wc -l`
        if [ ${TMP} -ge 1 ]; then
            SMART_D=`modinfo cciss 2> /dev/null | grep -i " version " | awk -F version {' print $2 '} | sed 's/^ //g'`
        fi
        TMP=`lsmod | grep -i hpsa | wc -l`
        if [ ${TMP} -ge 1 ]; then
            SMART_D=`modinfo hpsa 2> /dev/null | grep -i " version " | awk -F version {' print $2 '} | sed 's/^ //g'`
        fi
        SMART_CHECK_TEMP=`echo ${SMART_F} | grep "N/A" | wc -l`
        if [ ${SMART_CHECK_TEMP} -ge 1 ]; then
            SMART_M=""
        fi
        echo "SMARTARRAY|SMARTARRAY|${SMART_F}::${SMART_D}::${SMART_M}"

    #########################################################################################
    UNIQ () {
        rm -rf  ${REPORT_TMP_DIR}/${1}_FW.dat 2> /dev/null
        LINE=`cat ${REPORT_TMP_DIR}/${1}_FW.txt | wc -l`
        PCI="HPE"
        for i in `seq 1 ${LINE}`; do
            TMP=`cat ${REPORT_TMP_DIR}/${1}_FW.txt | awk NR==${i}`
            PCI_TMP=`echo ${TMP} | awk -F"::HPE::" '{ print $1 }'`
            if [ ${PCI_TMP} != ${PCI} ]; then
                echo ${TMP} | awk -F"::HPE::" '{ print $2 }' >> ${REPORT_TMP_DIR}/${1}_FW.dat
                PCI=${PCI_TMP}
            fi
        done
    }

    ### NIC ###
    UNIQ NIC
    cat ${REPORT_TMP_DIR}/NIC_FW.dat

    ### HBA ###
    UNIQ HBA
    cat ${REPORT_TMP_DIR}/HBA_FW.dat
}

##########################################################################
PAMS_WEB > ${REPORT_TMP_DIR}/9999.txt
PAMS_FW > ${REPORT_TMP_DIR}/9000.txt


RHCS >> ${REPORT_TMP_DIR}/${REPORT_TMP}

PRINT START 9000 "System Firmware Info"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
cat ${REPORT_TMP_DIR}/9000.txt >> ${REPORT_TMP_DIR}/${REPORT_TMP}
PRINT ENDED 9000 "System Firmware Info"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}


TMP=`echo ${OS_TEMP} | grep -i ubuntu | wc -l`
if [ ${TMP} -ge 1 ]; then
        dpkg-query -W -f='DATA|${Package}|${Version}|${Revision}::${Maintainer}\n' > ${REPORT_TMP_DIR}/9010.txt
else
        rpm -qa --queryformat 'DATA|%{NAME}|%{VERSION}|%{RELEASE}::%{VENDOR}\n' > ${REPORT_TMP_DIR}/9010.txt
fi
PRINT START 9010 "OS Pakcage Info"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
cat ${REPORT_TMP_DIR}/9010.txt >> ${REPORT_TMP_DIR}/${REPORT_TMP}
PRINT ENDED 9010 "OS Pakcage Info"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}

PRINT START 9999 "Server information"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
cat ${REPORT_TMP_DIR}/9999.txt >> ${REPORT_TMP_DIR}/${REPORT_TMP}
PRINT ENDED 9999 "Server information"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}

PERF_DATA



##########################################################################
## SAMS
##########################################################################
if [ $SAMS = "true" ];
then

printf "decoding sams\n"
uudecode << "@eof"
begin 755 sams_linux.sh
M(R$@+V)I;B]B87-H"@H*(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,*(R!$969I;F4@3U,@5'EP
M92`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@(",*
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,*"@H*:68@6R`M9B`O971C+U-U4T4M<F5L96%S92!=
M(#L*=&AE;@H*("`@("`@("!355-%/3$*("`@("`@("!355-%7U9%4CTD*&-A
M="`O971C+U-U4T4M<F5L96%S92!\9W)E<"!615)324].('QA=VL@)WMP<FEN
M="`D,WTG*0H*"B`@("`@("`@96QS90H*("`@("`@("!355-%/3`*"F9I"@H*
M(R,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2T*(R,@5VAA="!K:6YD(&]F($QI;G5X"B,C+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM"@HC(R!2961H870*"B]B:6XO9W)E<"`B4F5D(B`O971C+VES<W5E
M"FEF(%L@)#\@+65Q(#`@70IT:&5N"B`@($]37U1Y<&4])"@O8FEN+V5C:&\@
M(E)E9&AA="!,:6YU>"XN+BXB*0H@("!/4U]296QE87-E/20H+V)I;B]G<F5P
M(%)E9"`O971C+VES<W5E('P@+V)I;B]A=VL@)WL@<')I;G0@)#$B("(@)#(B
M("(D,R(@(B0T(B`B)#4B("(D-R(@(B0X('TG*0IE;'-E"B`@("]B:6XO96-H
M;R`B(@IF:0H*"@HC(R!355-%"@HO8FEN+V=R97`@(E-54T4B("]E=&,O:7-S
M=64*:68@(%L@)#\@+65Q(#`@70IT:&5N"B`@($]37U1Y<&4])"@O8FEN+V5C
M:&\@(E-54T4@3&EN=7@N+BXN(BD*("`@3U-?4F5L96%S93TD*"]B:6XO9W)E
M<"!355-%("]E=&,O:7-S=64@?"`O8FEN+V%W:R`G>R!P<FEN="`D,R(@(B`D
M-"(@(B0U(B`B)#8B("(D-R(@(B0X('TG*2`*96QS90H@("`O8FEN+V5C:&\@
M(B(*9FD*"@H*(R,@54)53E15"@HO8FEN+V=R97`@+6D@(E5B=6YT=2(@+V5T
M8R]I<W-U90II9B`@6R`D/R`M97$@,"!="G1H96X*("`@3U-?5'EP93TD*"]B
M:6XO96-H;R`B54)53E15($QI;G5X+BXN+EQN(BD*("`@3U-?4F5L96%S93TD
M*"]B:6XO9W)E<"`M:2!58G5N='4@+V5T8R]I<W-U92!\("]U<W(O8FEN+V%W
M:R`G>R!P<FEN="`D,2(@(B`D,B(@(B0S('TG*2`*96QS90H@("`O8FEN+V5C
M:&\@(B(*9FD*"@H*(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,*(R!3>7-T96T@26YV96YT;W)Y
M(&EN9F]R;6%T:6]N(&=A=&AE<FEN9R!&=6YC=&EO;B`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@(",*(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,*"F9U;F-T:6]N(&=E=$=%3D5204P@>PH*("`@("`@("!#
M4%5?3D\])"AD;6ED96-O9&4@+70@-"!\9W)E<"`M:2`B4')O8V5S<V]R($EN
M9F]R;6%T:6]N(B!\=V,@+6PI"B`@("`@("`@0U!57TY/7VQO9VEC86P])"AC
M870@+W!R;V,O8W!U:6YF;R!\9W)E<"!P<F]C97-S;W(@?'=C("UL*0H@("`@
M("`@($-055]#;&]C:STD*&-A="`O<')O8R]C<'5I;F9O('QG<F5P(")M;V1E
M;"!N86UE(GQH96%D("TQ('QA=VL@)WMP<FEN=&8@)$Y&?2<I"B`@("`@("`@
M365M;W)Y/20H9G)E92`M;2!\9W)E<"!-96T@?&%W:R`G>W!R:6YT9B`B)2XQ
M9B!<;B(L("0R+S$P,#!])RD@("`@("`@("`@("`@("`@("`@("`@("`@(",@
M365G82!B>71E"B`@("`@("`@4W=A<#TD*&9R964@+6T@?&=R97`@4W=A<"!\
M87=K("=[<')I;G1F("(E+C%F(%QN(BP@("0R+S$P,#!])RD@("`@("`@("`@
M("`@("`@("`@("`@("`@(",@365G82!B>71E"B`@("`@("`@25!?861D/20H
M9W)E<"`D*&AO<W1N86UE*2`O971C+VAO<W1S('QA=VL@)WMP<FEN="`D,7TG
M?&AE860@+3$I"B`@("`@("`@55!424U%/20H=7!T:6UE?&%W:R`G>W!R:6YT
M9B`D,WTG?'-E9"`G<R\L+R]G)RD*"@H*(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,*(R!3>7-T
M96T@26YF;W)M871I;VX@4W1E<`HC(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(PH*"@IP<FEN=&8@
M("(D>TA/4U1]?"!\)'M-3T1%3'U\)'M397)I86Q.3WU\(B!<"B`@("`@("`@
M("`^("1[=V]R:T1)4GTO0TA-7T]015)!5$E.1U-94U1%35]@:&]S=&YA;65@
M+F1A=`H*<')I;G1F("`B)'M/4U]296QE87-E?7PD>TME<FYE;%]697)]?"1[
M0U!57TY/?2!\)'M#4%5?3D]?;&]G:6-A;'T@?"1[0U!57T-L;V-K?7PB(%P*
M("`@("`@("`@(#X^("1[=V]R:T1)4GTO0TA-7T]015)!5$E.1U-94U1%35]@
M:&]S=&YA;65@+F1A=`H*"G!R:6YT9B`@(B1[365M;W)Y?2!'8GPD>U-W87!]
M($=B?"1[25!?861D?7P@?"!\('PB(%P*("`@("`@("`@(#X^("1[=V]R:T1)
M4GTO0TA-7T]015)!5$E.1U-94U1%35]@:&]S=&YA;65@+F1A=`H*<')I;G1F
M("`B)'M54%1)345]('PD>U!-7U-405)4?7Q/4T-/1$4P,#-\(%QN(B!<"B`@
M("`@("`@("`^/B`D>W=O<FM$25)]+T-(35]/4$52051)3D=365-414U?8&AO
M<W1N86UE8"YD870*"F5C:&\@(B(@(#XD>V]U=$1)4GTO)'MO=71&24Q%?0IP
M<FEN=&8@(E-!35-?3$E.55A?5F5R<VEO;B`Z("1304U37U)E;&5A<V4@7&XB
M(#X^("1[;W5T1$E2?2\D>V]U=$9)3$5]"F5C:&\@(B(@(#X^)'MO=71$25)]
M+R1[;W5T1DE,17T*"G!R:6YT9B`B(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,@7&XB(%P*("`@
M("`@/CX@)'MO=71$25)]+R1[;W5T1DE,17T*<')I;G1F("(C(R,@4WES=&5M
M($EN9F]R;6%T:6]N(%-T97`@7&XB(#X^("1[;W5T1$E2?2\D>V]U=$9)3$5]
M"G!R:6YT9B`B(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,@7&XB(%P*("`@("`@/CX@)'MO=71$
M25)]+R1[;W5T1DE,17T*<')I;G1F(")<;B(@/CX@)'MO=71$25)]+R1[;W5T
M1DE,17T*"F5C:&\@(D!`+2T@4U1!4E1?4UE35$5-7TE.1D\@+2U`0"`B(#X^
M("1[;W5T1$E2?2\D>V]U=$9)3$5]"@H@("`@(&-A="`D>W=O<FM$25)]+T-(
M35]/4$52051)3D=365-414U?8&AO<W1N86UE8"YD870@/CX@)'MO=71$25)]
M+R1[;W5T1DE,17T*"F5C:&\@(D!`+2T@14Y$141?4UE35$5-7TE.1D\@+2U`
M0"`B(#X^("1[;W5T1$E2?2\D>V]U=$9)3$5]"F5C:&\@(B(@(#X^)'MO=71$
M25)]+R1[;W5T1DE,17T*"@I]"@H*"@HC(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(PHC(#$P+C$N
M,2!54T527T%C8V]U;G0@+2!-86EN($9U;F-T:6]N"B,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM"B,@34%)3B!#;V1E('P@1G5N8W1I;VX@3F%M92`@
M?"!$97-C<FEP=&EO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@("`@,#`Q,"`@('P@55-%
M4E]!8V-O=6YT7S$@?"`Q,"XQ+C$N,2!C:&5C:R!F;W(@=6YN96-E<W-A<GD@
M86-C;W5N=`HC("`@(#`P,C`@("!\(%5315)?06-C;W5N=%\R('P@,3`N,2XQ
M+C(@8VAE8VL@9F]R(')O;W0@9W)O=7`*(R`@("`P,#,P("`@?"!54T527T%C
M8V]U;G1?,R!\(#$P+C$N,2XS(&-H96-K(&9O<B!'240@;F]T(&UA=&-H960@
M86-C;W5N=`HC("`@(#`P-#`@("!\(%5315)?06-C;W5N=%\T('P@,3`N,2XQ
M+C0@:6YF;W)M871I;VX@86)O=70@;&%S=&5D(&QO9VEN(&1A=&4@<&5R(&%C
M8V]U;G0@"B,@("`@,#`U,"`@('P@55-%4E]!8V-O=6YT7S4@?"`Q,"XQ+C$N
M-2!C:&5C:R!F;W(@;F]S:&5L;"!A8F]U="!N;RUL;V=I;B!A8V-O=6YT"B,@
M("`@,#`W,"`@('P@55-%4E]!8V-O=6YT7S8@?"`Q,"XQ+C$N-B!C:&5C:R!F
M;W(@=&EM96]U=`HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@H*9G5N8W1I;VX@55-%4E]!8V-O
M=6YT('L*"B,C($]U='!U="!&:6QE($AE861E<@IP<FEN=&8@(B,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(%QN(B!<"B`@("`@(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#
M;V1E+F]U=`IP<FEN=&8@(B,C(R!396-U<FET>2!!<W-E<W-M96YT(%)E<W5L
M="!3=&5P(%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*
M<')I;G1F("(C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R!<;B(@7`H@("`@("`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?0V]D92YO=70*<')I;G1F(")<;B(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27T-O9&4N;W5T"@HC(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C"B,@;6%I;B!C;V1E($'"MT$_PJX*(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(PH*<')I;G1F(")<;B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N
M;W5T"@H*96-H;R`B0$`M+2!35$%25%]304U37U)%4U5,5"`M+4!`(B`^/B`D
M>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*96-H;R`B(B`^/B`D>W=O
M<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"@IP<FEN=&8@(B,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(%QN(B!<"B`@("`@(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],
M;V<N;W5T"G!R:6YT9B`B(R,C(%-E8W5R:71Y($%S<V5S<VUE;G0@3&]G(%-T
M97`@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"G!R:6YT
M9B`B(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,@7&XB(%P*("`@("`@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*<')I;G1F(")<;B(@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*"B-E8VAO(")<;B(@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*"E5315)?06-C;W5N=%\Q("`C(R`Q,"XQ+C$N
M,0I54T527T%C8V]U;G1?,B`@(R,@,3`N,2XQ+C(*55-%4E]!8V-O=6YT7S,@
M(",C(#$P+C$N,2XS"E5315)?06-C;W5N=%\T("`C(R`Q,"XQ+C$N-`I54T52
M7T%C8V]U;G1?-2`@(R,@,3`N,2XQ+C4*55-%4E]!8V-O=6YT7S8@(",C(#$P
M+C$N,2XV"@H*?0H*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@,3`N,2XQ+C$@PKI//V$@
MPK!E(&;"L$$C+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC($1E<V-R:7!T:6]N(#H*(R!L<"P@
M=75C<"P@;G5U8W`L(&YE=W,L(&=A;65S(%5S97+"L,*A($1E86-T:79A=&EO
M;B#.O#]IPK1!;T$*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*"F9U;F-T:6]N(%5315)?06-C
M;W5N=%\Q('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ"@HC+V)I;B]C870@+V5T8R]P87-S=V0@?"!<"B,@("`@("`@
M("`@("`@87=K("U&("(Z(B`G>R!I9B@D,2`]/2`B;'`B('Q\("0Q(#T](")U
M=6-P(B!\?"`D,2`]/2`B;G5U8W`B*0HC("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@>R!P<FEN=&8@)#`@?0HC("`@("`@("`@("`@("`@("`@("`@
M("`@('TG(#X@)'MW;W)K1$E2?2]54T527T%C8V]U;G1?,2YT>'0*"F-A="`O
M971C+W!A<W-W9"!\(&5G<F5P(")L<'QU=6-P?&YU=6-P?&YE=W-\9V%M97,B
M(#X@)'MW;W)K1$E2?2]54T527T%C8V]U;G1?,2YT>'0*"@I!8V-O=6YT7S$]
M)"AC870@)'MW;W)K1$E2?2]54T527T%C8V]U;G1?,2YT>'1\=V,@+6PI"@HC
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R:6YT($QO
M9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"DU!
M24Y?0T]$13TB,#`Q,"(*"FEF("@H("(D06-C;W5N=%\Q(B`^/2`Q("DI.PIT
M:&5N"@H@("!%4E)/4E]#3T1%/2(Q(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%
M?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?
M0V]D92YO=70*"F5L<V4*"B`@($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B
M)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E]#;V1E+F]U=`H*9FD*"B,M+2TM(%5315)?06-C;W5N=%\Q
M("@P,#$P*2`M+2TM(PH*96-H;R`B0$`M+2!35$%25%\P,#$P7S`P,2`M+4!`
M(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^
M("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H@("`@("!C870@)'MW
M;W)K1$E2?2]54T527T%C8V]U;G1?,2YT>'0@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%1%\P,#$P7S`P,2`M+4!`(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H*"GT*"@H*(RTM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2T*(R`Q,"XQ+C$N,@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC($1E<V-R:7!T:6]N
M(#H*(R!#:&5C:R!F;W(@<F]O="!G<F]U<"!O;FQY(')O;W0@86-C;W5N=`H*
M"F9U;F-T:6]N(%5315)?06-C;W5N=%\R('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"@HO8FEN+V-A="`O971C+V=R
M;W5P('P@7`H@("`@("`@("`@("`@87=K("U&("(Z(B`G>R!I9B@D,2`]/2!R
M;V]T('Q\("0S(#T](#`I('!R:6YT("0P?2<@/B`D>W=O<FM$25)]+U5315)?
M06-C;W5N=%\R+G1X=`H*4U12/20H+V)I;B]C870@)'MW;W)K1$E2?2]54T52
M7T%C8V]U;G1?,BYT>'0@?"!A=VL@+48@(CHB("=[('!R:6YT("1.1GTG*0I)
M1E,]+`IF;W(@=7-E<DQ35"!I;B`D4U12"F1O"B`@("!I9B!;("1U<V5R3%-4
M("$](')O;W0@73L*("`@('1H96X*("`@("`@('!R:6YT9B`B)'5S97),4U0@
M7&XB"B`@("!F:0ID;VYE(#X^("1[=V]R:T1)4GTO55-%4E]!8V-O=6YT7S(N
M=&UP"DE&4STB("(*"@I!8V-O=6YT7S(])"AC870@)'MW;W)K1$E2?2]54T52
M7T%C8V]U;G1?,BYT;7!\=V,@+6PI"@H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BH*(R!0<FEN="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@I-04E.7T-/1$4](C`P,C`B"@II9B`H
M*"`B)$%C8V]U;G1?,B(@/CT@,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB
M,2(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!%
M4E)/4E]#3T1%/2(P(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]2
M7T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*
M"F9I"@HC+2TM+2!54T527T%C8V]U;G1?,B`H,#`R,"D@+2TM+2,*"F5C:&\@
M(D!`+2T@4U1!4E1?,#`R,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)2
M3U)?3&]G+F]U=`H*("`@("`@+V)I;B]C870@)'MW;W)K1$E2?2]54T527T%C
M8V]U;G1?,BYT>'0@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*
M"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H
M;R`B0$`M+2!%3D1%1%\P,#(P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!
M35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"@H*"GT*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@,3`N,2XQ+C,@
M17AH:6)I="!F;W(@1TE$(&YO(&%C8V]U;G0*(RTM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R!$
M97-C<FEP=&EO;B`Z"B,*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*"F9U;F-T:6]N(%5315)?
M06-C;W5N=%\S('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ"@H*+V)I;B]C870@+V5T8R]G<F]U<'P@7`H@("`@("`@
M("`@("`@87=K("U&("(Z(B`G>W!R:6YT("0Q(GPB)#-])WP@7`H@("`@("`@
M("`@("`@=VAI;&4@<F5A9`H@("`@("`@("`@("`@9&\*("`@("`@("`@("`@
M("`@("!,24Y%/21215!,60H@("`@("`@("`@("`@("`@($=.04U%/20H96-H
M;R`D3$E.17QA=VL@+48@(GPB("=[<')I;G0@)#%])RD*("`@("`@("`@("`@
M("`@("!'240])"AE8VAO("1,24Y%?&%W:R`M1B`B?"(@)WMP<FEN="`D,GTG
M*0H*("`@("`@("`@("`@("`@("!!8V-O=6YT7S,])"AC870@+V5T8R]P87-S
M=V1\87=K("U&("(Z(B`M=B!G:60])$=)1"`G>R!I9B@D-"`]/2!G:60I('!R
M:6YT("0P('TG?'=C("UL*0H*("`@("`@("`@("`@("`@("!I9B`H*"`D06-C
M;W5N=%\S(#T](#`@*2D["B`@("`@("`@("`@("`@("`@=&AE;@H@("`@("`@
M("`@("`@("`@("`@(&-A="`O971C+V=R;W5P?&%W:R`M1B`B.B(@+78@9VED
M/21'240@)WL@:68H)#,@/3T@9VED*2!P<FEN="`D,"!])R`@/CX@)'MW;W)K
M1$E2?2]54T527T%C8V]U;G1?,RYT>'0*("`@("`@("`@("`@("`@("!F:0H*
M("`@("`@("`@("`@("!D;VYE"@H*06-C;W5N=%\S/20H8V%T("1[=V]R:T1)
M4GTO55-%4E]!8V-O=6YT7S,N='AT?'=C("UL*0H*"B,J*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G(%-T97`*(RHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)3E]#3T1%/2(P,#,P
M(@H*:68@*"@@(B1!8V-O=6YT7S,B(#X](#$@*2D["G1H96X*"B`@($524D]2
M7T-/1$4](C$B"B`@('!R:6YT9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$
M17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*96QS
M90H*("`@15)23U)?0T]$13TB,"(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\
M)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O
M9&4N;W5T"@IF:0H*"B,M+2TM(%5315)?06-C;W5N=%\S("@P,#,P*2`M+2TM
M(PH*96-H;R`B0$`M+2!35$%25%\P,#,P7S`P,2`M+4!`(B`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"@H@("`@("`O8FEN+V-A="`D>W=O<FM$25)]
M+U5315)?06-C;W5N=%\S+G1X="`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?
M3&]G+F]U=`H*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G
M+F]U=`IE8VAO(")`0"TM($5.1$5$7S`P,S!?,#`Q("TM0$`B(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*"@H*?0H*"B,M+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@
M,3`N,2XQ+C0@8VAE8VL@86-C;W5N="!L87-T(&QO9VEN(&1A=&$*(RTM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,@<F5S=6QT(&]F(")L87-T;&]G
M(B!E>&-E<'0@;F]S:&5L;"`F('-H=71D;W<@)B!H86QT"B,M+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM"@IF=6YC=&EO;B!54T527T%C8V]U;G1?-"!["@HC*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@H*"FQA<W1L;V<@/B`D
M>W=O<FM$25)]+VQA<W1L;V<N=&UP"@IC870@)'MW;W)K1$E2?2]L87-T;&]G
M+G1M<'QW:&EL92!R96%D.PID;PH*("`@(&QA<W1L;V<])%)%4$Q9"B`@("!L
M87-T=7-E<CTD*&5C:&\@)&QA<W1L;V=\87=K("=[<')I;G0@)#%])WQS960@
M)W,O("\O9R<I"@H@("`@9F]R(&YO<VAE;&P@:6X@)"AC870@+V5T8R]P87-S
M=V0@?&5G<F5P("UE(&YO;&]G:6X@+64@9F%L<V4@+64@<VAU=&1O=VX@+64@
M:&%L="!\87=K("U&("(Z(B`G>W!R:6YT("0Q?2=\<V5D("=S+R`O+V<G*0H@
M("`@9&\*"@H@("`@("`@:68@6R`B)&YO<VAE;&PB(#T@(B1L87-T=7-E<B(@
M73L*("`@("`@('1H96X*("`@("`@("`@(&-H:STB;6%T8V@B"B`@("`@("!F
M:0H*("`@(&1O;F4*"B,@("`@96-H;R`B;&%S='5S97(Z("1L87-T=7-E<B(*
M"B`@("!I9B!;("(D8VAK(B`A/2`B;6%T8V@B(%T["B`@("!T:&5N"B`@("`@
M("!P<FEN=&8@(B1L87-T;&]G7&XB(#X^("1[=V]R:T1)4GTO55-%4E]!0T-/
M54Y47S0N='AT"B`@("!F:0H*("`@('5N<V5T(&-H:PH*9&]N90H*"B,J*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G(%-T
M97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)3E]#
M3T1%/2(P,#0P(@H*"D524D]27T-/1$4](C(B"G!R:6YT9B`B)'M-04E.7T-/
M1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E]#;V1E+F]U=`H*"@HC+2TM+2!54T527T%C8V]U;G1?-"`H,#`T,"D@+2TM
M+2,*"F5C:&\@(D!`+2T@4U1!4E1?,#`T,%\P,#$@+2U`0"(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`H*8V%T("1[=V]R:T1)4GTO55-%4E]!0T-/
M54Y47S0N='AT(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@IE
M8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(D!`+2T@14Y$141?,#`T,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)2
M3U)?3&]G+F]U=`H*"@I]"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R`Q,"XQ+C$N-2!%
M>&AI8FET('-H96QL(&9O<B!D969A=6QT("8@;F]T(&YE8V5S<V%R>2!A8V-O
M=6YT"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I;VX@.B!I;B!22$5,("(O
M<V)I;B]N;VQO9VEN(BP@:6X@4W5312`B+V)I;B]F86QS92(*(R!C:&5C:R!A
M8V-O=6YT"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@IF=6YC=&EO;B!54T527T%C8V]U;G1?
M-2!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R
M;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*@H*"FEF("@H("1355-%(#T](#`@*2D[("`@(",C(%)O=71I;F4@4F5D
M:&%T+`IT:&5N"@H@("!C870@+V5T8R]P87-S=V1\<V5D("=S+R`O+V<G?"!<
M"B`@("`@("`@("`@("`@("`@("!A=VL@+48@(CHB("<@)#$@/3T@(F)I;B(@
M("`@("`@('L@<')I;G0@)#`@?0H@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("0Q(#T](")D865M;VXB("`@("![('!R:6YT("0P('T*("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`D,2`]/2`B861M(B`@("`@("`@
M>R!P<FEN="`D,"!]"B`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M)#$@/3T@(FQP(B`@("`@("`@('L@<')I;G0@)#`@?0H@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("0Q(#T](")M86EL(B`@("`@("![('!R:6YT
M("0P('T*("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`D,2`]/2`B
M=75C<"(@("`@("`@>R!P<FEN="`D,"!]"B`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@)#$@/3T@(F]P97)A=&]R(B`@('L@<')I;G0@)#`@?0H@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("0Q(#T](")G86UE<R(@
M("`@("![('!R:6YT("0P('T*("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`D,2`]/2`B9V]P:&5R(B`@("`@>R!P<FEN="`D,"!]"B`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@)#$@/3T@(F9T<"(@("`@("`@('L@
M<')I;G0@)#`@?0H@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("0Q
M(#T](")N;V)O9'DB("`@("![('!R:6YT("0P('T*("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`D,2`]/2`B;G-C9"(@("`@("`@>R!P<FEN="`D
M,"!]"B`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@)#$@/3T@(G9C
M<V$B("`@("`@('L@<')I;G0@)#`@?0H@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("0Q(#T](")R<&,B("`@("`@("![('!R:6YT("0P('T*("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`D,2`]/2`B;6%I;&YU;&PB
M("`@>R!P<FEN="`D,"!]"B`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@)#$@/3T@(G-M;7-P(B`@("`@('L@<')I;G0@)#`@?0H@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("0Q(#T](")N='`B("`@("`@("![('!R
M:6YT("0P('T*("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`D,2`]
M/2`B<W-H9"(@("`@("`@>R!P<FEN="`D,"!]"B`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@)#$@/3T@(G)P8W5S97(B("`@('L@<')I;G0@)#`@
M?0H@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("0Q(#T](")N9G-N
M;V)O9'DB("![('!R:6YT("0P('T*("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`D,2`]/2`B>&9S(B`@("`@("`@>R!P<FEN="`D,"!]"B`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@)#$@/3T@(F%P86-H92(@("`@
M('L@<')I;G0@)#`@?2<@?"!<"B`@("`@("`@("`@("`@("`@("!A=VL@+48@
M(CHB("<@)$Y&("$]("(O8FEN+V9A;'-E(B`F)B`D3D8@(3T@(B]S8FEN+VYO
M;&]G:6XB("`@>R!P<FEN="`D,"!])R!<"B`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@/CX@)'MW;W)K1$E2?2]54T527T%C8V]U;G1?-2YT>'0*
M"F5L<V4*"B`@("`@("`@("`@("`@("`C(%)O=71I;F4@4W5310H*("`@8V%T
M("]E=&,O<&%S<W=D?'-E9"`G<R\@+R]G)WP@7`H@("`@("`@("`@("`@("`@
M("`@87=K("U&("(Z(B`G("0Q(#T](")G9&TB("`@("`@("![('!R:6YT("0P
M('T*("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`D,2`]/2`B:&%L
M9&%E;6]N(B`@>R!P<FEN="`D,"!]"B`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@)#$@/3T@(FUA:6PB("`@("`@('L@<')I;G0@)#`@?0H@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("0Q(#T](")M97-A9V5B=7,B
M("![('!R:6YT("0P('T*("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`D,2`]/2`B;G1P(B`@("`@("`@>R!P<FEN="`D,"!]"B`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@)#$@/3T@(G-S:&0B("`@("`@('L@<')I
M;G0@)#`@?0H@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("0Q(#T]
M(")U=6ED9"(@("`@("![('!R:6YT("0P('T*("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`D,2`]/2`B=W=W<G5N(B`@("`@>R!P<FEN="`D,"!]
M"B`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@)#$@/3T@(F9T<'-E
M8W5R92(@('L@<')I;G0@)#`@?0H@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("0Q(#T](")A<&%C:&4B("`@("![('!R:6YT("0P('TG('P@7`H@
M("`@("`@("`@("`@("`@("`@87=K("U&("(Z(B`G("1.1B`A/2`B+V)I;B]F
M86QS92(@)B8@)$Y&("$]("(O<V)I;B]N;VQO9VEN(B`@('L@<')I;G0@)#`@
M?2<@7`H@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@(#X^("1[=V]R
M:T1)4GTO55-%4E]!8V-O=6YT7S4N='AT"@H*9FD*"D%C8V]U;G1?-3TD*&-A
M="`D>W=O<FM$25)]+U5315)?06-C;W5N=%\U+G1X="`R/B`O9&5V+VYU;&Q\
M=V,@+6PI"@H*"@H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BH*(R!0<FEN="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*@I-04E.7T-/1$4](C`P-3`B"@II9B`H*"`B)$%C8V]U;G1?
M-2(@/CT@,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F
M("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!%4E)/4E]#3T1%/2(P
M(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F9I"@HC+2TM+2!5
M4T527T%C8V]U;G1?-2`H,#`U,"D@+2TM+2,*"F5C:&\@(D!`+2T@4U1!4E1?
M,#`U,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*
M("`@("`@+V)I;B]C870@)'MW;W)K1$E2?2]54T527T%C8V]U;G1?-2YT>'0@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"F5C:&\@(B(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%
M1%\P,#4P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G
M+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T
M"@H*"GT*"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R`Q,"XQ+C$N-B!#:&5C:R!F;W(@
M4V5S<VEO;B!T:6UE;W5T"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I;VX@
M.@HC(%-E<W-I;VX@5&EM96]U="P@8VAE8VL@9F]R(")434]55"(@,#P@/3PS
M,#`@<V5C;VYD<PHC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0H*9G5N8W1I;VX@55-%4E]!8V-O
M=6YT7S8@>PH*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*
M(R!0<F]C97-S:6YG(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BH*"F-H:U1-3U54/20H8V%T("]E=&,O<')O9FEL97QG<F5P(%1-
M3U54*0H*:68@6R`B)&-H:U1-3U54(B!="G1H96X*"B`@("!C:&M434]55%]V
M86QU93TD*&5C:&\@)&-H:U1-3U54?&%W:R`M1B`B/2(@)WMP<FEN="`D,GTG
M?'-E9"`G<R\@+R]G)RD*("`@(&EF("@H("1C:&M434]55%]V86QU92`]/2`P
M('Q\("1C:&M434]55%]V86QU92`^(#,P,"`I*3L*("`@('1H96X*("`@("`@
M('!R:6YT9B`B)&-H:U1-3U54(%QN(B`^/B`D>W=O<FM$25)]+U5315)?06-C
M;W5N=%\V+G1X=`H@("`@9FD*"F5L<V4*"B`@('!R:6YT9B`B($YO(&-O;F9I
M9W5R871I;VX@(E1-3U54(B!O<B!B96QO=R`S,#`H-4UI;BD@7&XB(#X^("1[
M=V]R:T1)4GTO55-%4E]!8V-O=6YT7S8N='AT"@IF:0H@("`@"@I!8V-O=6YT
M7S8])"AC870@)'MW;W)K1$E2?2]54T527T%C8V]U;G1?-BYT>'0@,CX@+V1E
M=B]N=6QL?'=C("UL*0H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BH*(R!0<FEN="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*@H*34%)3E]#3T1%/2(P,#8P(@H*:68@*"@@(B1!8V-O
M=6YT7S8B(#X](#$@*2D["G1H96X*"B`@($524D]27T-/1$4](C$B"B`@('!R
M:6YT9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*96QS90H*("`@15)23U)?0T]$
M13TB,"(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<
M;B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IF:0H*"B,M
M+2TM(%5315)?06-C;W5N=%\V("@P,#8P*2`M+2TM(PH*96-H;R`B0$`M+2!3
M5$%25%\P,#8P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?
M3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N
M;W5T"@H@("`@(&EF(%L@+64@)'MW;W)K1$E2?2]54T527T%C8V]U;G1?-BYT
M>'0@73L*("`@("!T:&5N"B`@("`@("`@+V)I;B]C870@)'MW;W)K1$E2?2]5
M4T527T%C8V]U;G1?-BYT>'0@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO
M9RYO=70*("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)2
M3U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`P-C!?,#`Q("TM0$`B(#X^
M("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*?0H*"B,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C"B,@,3`N,2XR(%5315(@075T:"`M($UA:6X@1G5N8W1I;VX*(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,*"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@34%)3B!#;V1E('P@1G5N8W1I
M;VX@3F%M92`@?"!$97-C<FEP=&EO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@("`@,#`X
M,"`@('P@55-%4E]!=71H7S$@("`@?"`Q,"XQ+C(N,2!O;FQY(')O;W0@54E$
M(&-H96-K(&9O<B`B,"(*(R`@("`P,#DP("`@?"!54T527T%U=&A?,B`@("!\
M(#$P+C$N,BXR(')O;W0@:&]M92!D:7)E8W1O<GD@:7,@;F]T("]H;VUE+W)O
M;W0*(R`@("`P,3`P("`@?"!54T527T%U=&A?,R`@("!\(#$P+C$N,BXS('-U
M(&-O;6UA;F0@;F]T(&%L;&]W(&9O<B!R;V]T"B,M+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*"@IF
M=6YC=&EO;B!54T527T%U=&@@>PH*"E5315)?075T:%\Q("`C(R`Q,"XQ+C(N
M,2`*55-%4E]!=71H7S(@(",C(#$P+C$N,BXR(`I54T527T%U=&A?,R`@(R,@
M,3`N,2XR+C,@"@H*?0H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R`Q,"XQ+C(N,2!R;V]T
M(%5)1"!C:&5C:R!F;W(@(C`B"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I
M;VX@.@HC(&-K96-K(&9O<B!O;FQY(')O;W0@=7-E<B!)1"!I<R`B,"(*(RTM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2T*"F9U;F-T:6]N(%5315)?075T:%\Q('L*"B,J*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')O8V5S<VEN9R!3=&5P
M"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"@HO8FEN+V-A
M="`O971C+W!A<W-W9'P@7`H@("`@("`@("!A=VL@+48@(CHB("=[(&EF*"0Q
M("$](")R;V]T(B`F)B`D,R`]/2`P*2!P<FEN="`D,"!])R`^/B`D>W=O<FM$
M25)]+U5315)?075T:%\Q+G1X=`H*"D%U=&A?,3TD*&-A="`D>W=O<FM$25)]
M+U5315)?075T:%\Q+G1X="`R/B`O9&5V+VYU;&Q\=V,@+6PI"@HC*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R:6YT($QO9R!3=&5P
M"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"DU!24Y?0T]$
M13TB,#`X,"(*"FEF("@H("(D075T:%\Q(B`^/2`Q("DI.PIT:&5N"@H@("!%
M4E)/4E]#3T1%/2(Q(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]2
M7T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*
M"F5L<V4*"B`@($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.7T-/
M1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E]#;V1E+F]U=`H*9FD*"B,M+2TM(%5315)?075T:%\Q("@P,#@P*2`M+2TM
M(PH*96-H;R`B0$`M+2!35$%25%\P,#@P7S`P,2`M+4!`(B`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"@H@("`@(&EF(%L@+64@)'MW;W)K1$E2?2]5
M4T527T%U=&A?,2YT>'0@73L*("`@("!T:&5N"B`@("`@("`@+V)I;B]C870@
M)'MW;W)K1$E2?2]54T527T%U=&A?,2YT>'0@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`P.#!?,#`Q
M("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*?0H*(RTM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2T*(R`Q,"XQ+C(N,B!R;V]T('5S97(@:&]M92!D:7)E8W1O
M<GD*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,@0VAE8VL@9F]R
M(')O;W0@=7-E<B!H;VUE(&1I<F5C=&]R>2!I<R`B+W)O;W0B"B,M+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM"@H*9G5N8W1I;VX@55-%4E]!=71H7S(@>PH*(RHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<F]C97-S:6YG(%-T97`*(RHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*"B]B:6XO8V%T("]E
M=&,O<&%S<W=D?'-E9"`G<R\@+R]G)R!\(%P*("`@("`@("`@87=K("U&("(Z
M(B`G>R!I9B@D,2`]/2`B<F]O="(@)B8@)#8@(3T@(B]R;V]T(BD@<')I;G0@
M)#`@?2<@/CX@)'MW;W)K1$E2?2]54T527T%U=&A?,BYT>'0*"@I!=71H7S(]
M)"AC870@)'MW;W)K1$E2?2]54T527T%U=&A?,BYT>'0@,CX@+V1E=B]N=6QL
M?'=C("UL*0H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*
M(R!0<FEN="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*@I-04E.7T-/1$4](C`P.3`B"@II9B`H*"`B)$%U=&A?,B(@/CT@
M,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!
M24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!%4E)/4E]#3T1%/2(P(@H@("!P
M<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O
M<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F9I"@H*(RTM+2T@55-%4E]!
M=71H7S(@*#`P.3`I("TM+2TC"@IE8VAO(")`0"TM(%-405)47S`P.3!?,#`Q
M("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"B`@("`@:68@
M6R`M92`D>W=O<FM$25)]+U5315)?075T:%\R+G1X="!=.PH@("`@('1H96X*
M("`@("`@("`O8FEN+V-A="`D>W=O<FM$25)]+U5315)?075T:%\R+G1X="`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H@("`@(&9I"@IE8VAO
M("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`
M+2T@14Y$141?,#`Y,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?
M3&]G+F]U=`H*"@I]"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R`Q,"XQ+C(N,R!C:&5C
M:R!F;W(@<W4@8V]M;6%N9"!R97-T<FEC="!T:&EN9W,*(RTM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2T*(R!$97-C<FEP=&EO;B`Z"B,@;VYL>2!R;V]T('5S97(@86YD('-O;64@
M<W!E8VEF:6,@86-C;W5N="!C86X@=7-E(")S=2(@8V]M;6%N9`HC+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+0H*9G5N8W1I;VX@55-%4E]!=71H7S,@>PH*(RHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<F]C97-S:6YG(%-T97`*(RHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*"D%U=&A?,U]S=&%T
M=7-?,3TD*&QS("UA;$P@+V)I;B]S=2!\9W)E<"`B+BXN+BXM+BTM+2(I"D%U
M=&A?,U]S=&%T=7-?,CTD*&-A="`O971C+W!A;2YD+W-U('P@9W)E<"`M=B`G
M=')U<W0G('P@9W)E<"`G<&%M7W=H965L+G-O)R!\(&=R97`@)W5S95]U:60G
M*0H*:68@6R`M;B`B)$%U=&A?,U]S=&%T=7-?,2(@72`F)B!;("UN("(D075T
M:%\S7W-T871U<U\R(B!=.PIT:&5N"B`@(&1U;6UY/6%A"F5L<V4*("`@;',@
M+6%L3"`O8FEN+W-U?&%W:R`G>W!R:6YT("(C,7PB)#!])R`@("`@(#X^("1[
M=V]R:T1)4GTO55-%4E]!=71H7S,N='AT"B`@(&-A="`O971C+W!A;2YD+W-U
M('QG<F5P("UV("=T<G5S="<@?"!G<F5P("=<<&%M7W=H965L+G-O)R!\(&=R
M97`@)W5S95]U:60G?&%W:R`G>W!R:6YT("(C,GP@(B`D,'TG(#X^("1[=V]R
M:T1)4GTO55-%4E]!=71H7S,N='AT"F9I"@I!=71H7S,])"AC870@)'MW;W)K
M1$E2?2]54T527T%U=&A?,RYT>'0@,CX@+V1E=B]N=6QL?'=C("UL*0H*(RHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<FEN="!,;V<@
M4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@I-04E.
M7T-/1$4](C`Q,#`B"@II9B`H*"`B)$%U=&A?,R(@/CT@,2`I*3L*=&AE;@H*
M("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%
M4E)/4E]#3T1%?5QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO
M=70*"F5L<V4*"B`@($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.
M7T-/1$5]?"1[15)23U)?0T]$17U<;B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27T-O9&4N;W5T"@IF:0H*(RTM+2T@55-%4E]!=71H7S,@*#`Q,#`I("TM
M+2TC"@IE8VAO(")`0"TM(%-405)47S`Q,#!?,#`Q("TM0$`B(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*"@H@("`@("`@:68@6R`M92`D>W=O<FM$
M25)]+U5315)?075T:%\S+G1X="!=.PH@("`@("`@=&AE;@H@("`@("`@("`@
M+V)I;B]C870@)'MW;W)K1$E2?2]54T527T%U=&A?,RYT>'1\87=K("U&(")\
M(B`G>R!I9B@D,2`]/2`B(S$B*2!P<FEN="`D,GTG(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O
M<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`Q
M,#!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T
M"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@IE
M8VAO(")`0"TM(%-405)47S`Q,#!?,#`R("TM0$`B(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*"@H*("`@("`@(&EF(%L@+64@)'MW;W)K1$E2?2]5
M4T527T%U=&A?,RYT>'0@73L*("`@("`@('1H96X*("`@("`@("`@("]B:6XO
M8V%T("1[=V]R:T1)4GTO55-%4E]!=71H7S,N='AT?&%W:R`M1B`B?"(@)WL@
M:68H)#$@/3T@(B,R(BD@<')I;G0@)#)])R`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`H@("`@("`@9FD*"F5C:&\@(B(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%1%\P,3`P7S`P
M,B`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO
M("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H*?0H*"@HC
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(PHC(#$P+C$N,R!54T527U!A<W-W;W)D"B,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC($U!24X@0V]D92!\($9U;F-T:6]N
M($YA;64@("`@?"!$97-C<FEP=&EO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@("`@,#$Q
M,"`@('P@55-%4E]087-S=V]R9%\Q("!\(#$P+C$N,RXQ("!C:&5C:R!F;W(@
M;6%X:6UU;2!D871E(&EN('!A<W-W;W)D"B,@("`@,#$S,"`@('P@55-%4E]0
M87-S=V]R9%\T("!\(#$P+C$N,RXT("!C:&5C:R!F;W(@;6EN:6UU;2!L96YG
M=&@@:6X@<&%S<W=O<F0*(R`@("`P,30P("`@?"!54T527U!A<W-W;W)D7S4@
M('P@,3`N,2XS+C4@(&-H:V5K(&9O<B!M87AI;75M('1R>2!N=6UB97(@=VAE
M;B!M:7-S(&5N=&5R960*(R`@("`P,34P("`@?"!54T527U!A<W-W;W)D7S<@
M('P@,3`N,2XS+C<@(&-K96-K(&9O<B!M:6YI;75N(&1A=&4@:6X@<&%S<W=O
M<F0*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM"@H*9G5N8W1I;VX@55-%4E]087-S=V]R9"!["@H*
M55-%4E]087-S=V]R9%\Q("`C(R`Q,"XQ+C,N,2`@"E5315)?4&%S<W=O<F1?
M-"`@(R,@,3`N,2XS+C0@"E5315)?4&%S<W=O<F1?-2`@(R,@,3`N,2XS+C4@
M"E5315)?4&%S<W=O<F1?-R`@(R,@,3`N,2XS+C<@"@I]"@HC+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+0HC(#$P+C$N,RXQ(&-H96-K(&9O<B!M87AI;75M(&1A=&4@:6X@<&%S
M<W=O<F0*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,M+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM"@IF=6YC=&EO;B!54T527U!A<W-W;W)D7S$@>PH*(RHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<F]C97-S:6YG(%-T97`*
M(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*:68@6R`@+64@
M+V5T8R]L;V=I;BYD969S(%T["G1H96X*"B`@(%!A<W-W;W)D7S$])"AC870@
M+V5T8R]L;V=I;BYD969S?&=R97`@7E!!4U-?34%87T1!65-\=V,@+6PI"@H@
M("!I9B`H*"`B)%!A<W-W;W)D7S$B(#X](#$@*2D["B`@('1H96X*"B`@("`@
M(%!A<W-W;W)D7S$])"AC870@+V5T8R]L;V=I;BYD969S('QG<F5P(%Y005-3
M7TU!6%]$05E3?&%W:R`M1B`B/2(@)WMP<FEN="`D,GTG*0H*("`@("`@:68@
M6R`B)%!A<W-W<F]D7S$B(%T@)B8@*"@@)%!A<W-W;W)D7S$@/B`V,"`I*3L*
M("`@("`@=&AE;@H@("`@("`@("`@8V%T("]E=&,O;&]G:6XN9&5F<R!\9W)E
M<"!>4$%34U]-05A?1$%94R`^/B`D>W=O<FM$25)]+U5315)?4&%S<W=O<F1?
M,2YT>'0*("`@("`@96QS90H@("`@("`@("`@<')I;G1F(")N;W0@9&5F:6YE
M(%!!4U-?34%87T1!65,@:6X@+V5T8R]L;V=I;BYD969S(B`^/B`D>W=O<FM$
M25)]+U5315)?4&%S<W=O<F1?,2YT>'0*("`@("`@9FD*"B`@(&5L<V4*"B`@
M("`@(&-A="`O971C+VQO9VEN+F1E9G,@?&=R97`@4$%34U]-05A?1$%94R`^
M/B`D>W=O<FM$25)]+U5315)?4&%S<W=O<F1?,2YT>'0*"B`@(&9I"@IE;'-E
M"@H@("`@('!R:6YT9B`B+V5T8R]L;V=I;BYD969S(&9I;&4@;F]T(&9O=6YD
M(B`^/B`D>W=O<FM$25)]+U5315)?4&%S<W=O<F1?,2YT>'0*"F9I"@I087-S
M=V]R9%\Q/20H8V%T("1[=V]R:T1)4GTO55-%4E]087-S=V]R9%\Q+G1X="`R
M/B`O9&5V+VYU;&Q\=V,@+6PI"@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*@HC(%!R:6YT($QO9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"DU!24Y?0T]$13TB,#$Q,"(*"FEF("@H("(D
M4&%S<W=O<F1?,2(@/CT@,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*
M("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!%4E)/
M4E]#3T1%/2(P(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/
M1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F9I
M"@H*(RTM+2T@55-%4E]087-S=V]R9%\Q("@P,3$P*2`M+2TM(PH*96-H;R`B
M0$`M+2!35$%25%\P,3$P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E],;V<N;W5T"@H*("`@("`@(&EF(%L@+64@)'MW;W)K1$E2?2]54T527U!A
M<W-W;W)D7S$N='AT(%T["B`@("`@("!T:&5N"B`@("`@("`@("`O8FEN+V-A
M="`D>W=O<FM$25)]+U5315)?4&%S<W=O<F1?,2YT>'0@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*("`@("`@(&9I"@IE8VAO("(B(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`+2T@14Y$141?
M,#$Q,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*
M"@H*?0H*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@,3`N,2XS+C0@("!C:&5C:R!F;W(@
M;6EN:6UU;2!L96YG=&@@:6X@<&%S<W=O<F0@"B,M+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@
M1&5S8W)I<'1I;VX*(R`O971C+VQO9VEN+F1E9G,@9FEL92`_4$%34U]-24Y?
M3"!I;B!G<F5A=&5R('1H96X@.`HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*"F9U;F-T:6]N(%53
M15)?4&%S<W=O<F1?-"!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*@H*:68@6R`M92`O971C+VQO9VEN+F1E9G,@73L*
M=&AE;@H*("`@(%!A<W-W;W)D7S8])"AC870@+V5T8R]L;V=I;BYD969S?&=R
M97`@7E!!4U-?34E.7TQ%3GQA=VL@+48@(CTB("=[<')I;G0@)#)])RD*"B`@
M("!I9B!;("(D4&%S<W=O<F1?-B(@72`F)B`H*"`D4&%S<W=O<F1?-B`^/2`X
M("DI.PH@("`@=&AE;@H@("`@("`@9'5M;7D]86$*("`@(&5L<V4*("`@("`@
M(&-A="`O971C+VQO9VEN+F1E9G-\9W)E<"!005-37TU)3E],14X@/CX@)'MW
M;W)K1$E2?2]54T527U!A<W-W;W)D7S8N='AT"B`@("!F:0H*96QS90H*("`@
M("!P<FEN=&8@(B]E=&,O;&]G:6XN9&5F<R!F:6QE(&YO="!F;W5N9"X@7&XB
M(#X^("1[=V]R:T1)4GTO55-%4E]087-S=V]R9%\V+G1X=`H*9FD*"E!A<W-W
M;W)D7S8])"AC870@)'MW;W)K1$E2?2]54T527U!A<W-W;W)D7S8N='AT(#(^
M("]D978O;G5L;'QW8R`M;"D*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)3E]#3T1%/2(P,3,P(@H*:68@*"@@(B10
M87-S=V]R9%\V(B`^/2`Q("DI.PIT:&5N"@H@("!%4E)/4E]#3T1%/2(Q(@H@
M("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D
M>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F5L<V4*"B`@($524D]2
M7T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$
M17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*9FD*
M"@HC+2TM+2!54T527U!A<W-W;W)D7S0@*#`Q,S`I("TM+2TC"@IE8VAO(")`
M0"TM(%-405)47S`Q,S!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*"@H@("`@("`@:68@6R`M92`D>W=O<FM$25)]+U5315)?4&%S
M<W=O<F1?-BYT>'0@73L*("`@("`@('1H96X*("`@("`@("`@("]B:6XO8V%T
M("1[=V]R:T1)4GTO55-%4E]087-S=V]R9%\V+G1X="`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`H@("`@("`@9FD*"F5C:&\@(B(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%1%\P
M,3,P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@I]
M"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2T*(R`Q,"XQ+C,N-2!C:&ME:R!F;W(@;6%X:6UU
M;2!T<GD@;G5M8F5R('=H96X@;6ES<R!E;G1E<F5D"B,M+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M"B,@1&5S8W)I<'1I;VX@.@HC($EN(&9I;&5S+"`O971C+W!A;2YD+W-Y<W1E
M;2UA=71H("`B875T:"!R97%U:7)E9"!P86U?=&%L;'DN<V\@;VYE<G(]9F%I
M;"!D96YY/34B"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@IF=6YC=&EO;B!54T527U!A<W-W
M;W)D7S4@>PH*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*
M(R!0<F]C97-S:6YG(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BH*"FEF(%L@+64@+V5T8R]P86TN9"]S>7-T96TM875T:"!=.PIT
M:&5N"@H@("`@4&%S<W=O<F1?-3TD*&-A="`O971C+W!A;2YD+W-Y<W1E;2UA
M=71H?&=R97`@7G!A;5]T86QL>2YS;WQA=VL@+48@(CTB("=[<')I;G0@)#)]
M)RD*"B`@("!I9B!;("(D4&%S<W=O<F1?-2(@72`F)B`H*"`D4&%S<W=O<F1?
M-2`]/2`U("DI.PH@("`@=&AE;@H@("`@("`@9'5M;7D]86$*("`@(&5L<V4*
M("`@("`@(&-A="`O971C+W!A;2YD+W-Y<W1E;2UA=71H?&=R97`@<&%M7W1A
M;&QY+G-O(#X^("1[=V]R:T1)4GTO55-%4E]087-S=V]R9%\U+G1X=`H@("`@
M9FD*"F5L<V4*"B`@("`@<')I;G1F("(O971C+W!A;2YD+W-Y<W1E;2UA=71H
M(&9I;&4@;F]T(&9O=6YD+EQN(B`^/B`D>W=O<FM$25)]+U5315)?4&%S<W=O
M<F1?-2YT>'0*"F9I"@I087-S=V]R9%\U/20H8V%T("1[=V]R:T1)4GTO55-%
M4E]087-S=V]R9%\U+G1X="`R/B`O9&5V+VYU;&Q\=V,@+6PI"@HC*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R:6YT($QO9R!3=&5P
M"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"DU!24Y?0T]$
M13TB,#$T,"(*"FEF("@H("(D4&%S<W=O<F1?-2(@/CT@,2`I*3L*=&AE;@H*
M("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%
M4E)/4E]#3T1%?5QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO
M=70*"F5L<V4*"B`@($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.
M7T-/1$5]?"1[15)23U)?0T]$17U<;B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27T-O9&4N;W5T"@IF:0H*"B,M+2TM(%5315)?4&%S<W=O<F1?-2`H,#$T
M,"D@+2TM+2,*"F5C:&\@(D!`+2T@4U1!4E1?,#$T,%\P,#$@+2U`0"`B(#X^
M("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H@("`@("`@:68@6R`M92`D
M>W=O<FM$25)]+U5315)?4&%S<W=O<F1?-2YT>'0@73L*("`@("`@('1H96X*
M("`@("`@("`@("]B:6XO8V%T("1[=V]R:T1)4GTO55-%4E]087-S=V]R9%\U
M+G1X="`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H@("`@("`@
M9FD*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*
M96-H;R`B0$`M+2!%3D1%1%\P,30P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-
M4U]%4E)/4E],;V<N;W5T"@H*"GT*"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC(#$P+C$N
M,RXW(&-H96-K(&9O<B!M:6YI;75M('!A<W-W;W)D('9A;&ED871I;VX*(RTM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,@8VME8VL@9F]R(")005-3
M7TU)3E]$05E3(B!I;B`O971C+VQO9VEN+F1E9G,@9FEL92!M;W)E('1H96X@
M,2!D87D*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(PIF=6YC=&EO
M;B!54T527U!A<W-W;W)D7S<@>PH*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BH*(R!0<F]C97-S:6YG(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*"FEF(%L@+64@+V5T8R]L;V=I;BYD969S
M(%T["G1H96X*"@H@("`@4&%S<W=O<F1?-STD*&-A="`O971C+VQO9VEN+F1E
M9G,@?&=R97`@+78@7B-\9W)E<"`M=B!>)'QG<F5P(%!!4U-?34E.7TQ%3GQA
M=VL@)WMP<FEN="`D,GTG*0H*("`@(&EF(%L@(B1087-S=V]R9%\W(B!="B`@
M("!T:&5N"B`@("`@("`@(&EF("@H("1087-S=V]R9%\W(#X](#$@*2D["B`@
M("`@("`@('1H96X*("`@("`@("`@("`@9'5M;7D]86$*("`@("`@("`@96QS
M90H@("`@("`@("`@("!C870@+V5T8R]L;V=I;BYD969S('QG<F5P(%!!4U-?
M34E.7TQ%3B!\9W)E<"`M=B!>(R`@/CX@)'MW;W)K1$E2?2]54T527U!A<W-W
M;W)D7S<N='AT"B`@("`@("`@(&9I"B`@("!E;'-E"B`@("`@("`@('!R:6YT
M9B`B4$%34U]-24Y?3$5.($ME>7=O<F0@;F]T(&9O=6YD+B!<;B(@/CX@)'MW
M;W)K1$E2?2]54T527U!A<W-W;W)D7S<N='AT"B`@("!F:0H*96QS90H*("`@
M("!P<FEN=&8@(B]E=&,O;&]G:6XN9&5F<R!F:6QE(&YO="!F;W5N9"X@7&XB
M(#X^("1[=V]R:T1)4GTO55-%4E]087-S=V]R9%\Q,"YT>'0*"F9I"@I087-S
M=V]R9%\W/20H8V%T("1[=V]R:T1)4GTO55-%4E]087-S=V]R9%\W+G1X="`R
M/B`O9&5V+VYU;&Q\=V,@+6PI"@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*@HC(%!R:6YT($QO9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"DU!24Y?0T]$13TB,#$U,"(*"FEF("@H("(D
M4&%S<W=O<F1?-R(@/CT@,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*
M("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!%4E)/
M4E]#3T1%/2(P(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/
M1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F9I
M"@H*(RTM+2T@55-%4E]087-S=V]R9%\W("@P,34P*2`M+2TM(PH*96-H;R`B
M0$`M+2!35$%25%\P,34P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E],;V<N;W5T"@H@("`@(&EF(%L@+64@)'MW;W)K1$E2?2]54T527U!A<W-W
M;W)D7S<N='AT(%T["B`@("`@=&AE;@H@("`@("`@('!R:6YT9B`B8VAE8VL@
M9F]R(&UI;FEM=6T@<&%S<W=O<F0@9&%T92!F;W(@+V5T8R]L;V=I;BYD969S
M(%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H@("`@("`@
M('!R:6YT9B`B/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3U<;B(@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*("`@("`@("!C870@
M)'MW;W)K1$E2?2]54T527U!A<W-W;W)D7S<N='AT(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@9FD*"F5C:&\@(B(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%1%\P,34P
M7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE
M8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@I]"@H*(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,*(R`Q,"XR+C$@04-#15-37TYE='=O<FL*(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,*"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@34%)3B!#;V1E('P@1G5N8W1I;VX@
M3F%M92`@("!\($1E<V-R:7!T:6]N"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R`@("`P,38P
M("`@?"!!0T-%4U-?3F5T=V]R:U\Q('P@,3`N,BXQ+C$@26YF;W)M871I;VX@
M86)O=70@(F-H:V-O;F9I9R`M+6QI<W0@(@HC("`@(#`Q-S`@("!\($%#0T53
M4U].971W;W)K7S(@?"`Q,"XR+C$N,B!);F9O<FUA=&EO;B!A8F]U="!L:6YS
M=&5N('!O<G0@)B!D865M;VX*(R`@("`P,3DP("`@?"!!0T-%4U-?3F5T=V]R
M:U\S('P@,3`N,BXQ+C,@8VAE8VL@9F]R(&5X:&EB:70@<F]O="!A8V-O=6YT
M('1E;&YE="!L;V=I;@HC("`@(#`R,#`@("!\($%#0T534U].971W;W)K7S0@
M?"`Q,"XR+C$N-"!C:&5C:R!F;W(@<G5L92!S970@:7!T86)L97,*(R`@("`P
M,C$P("`@?"!!0T-%4U-?3F5T=V]R:U\U('P@,3`N,BXQ+C4@8VME8VL@9F]R
M($Y7('!A<F%M971E<B!V86QU90HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@IF=6YC=&EO;B!!
M0T-%4U-?3F5T=V]R:R!["@I!0T-%4U-?3F5T=V]R:U\Q("`C(R`Q,"XR+C$N
M,0I!0T-%4U-?3F5T=V]R:U\R("`C(R`Q,"XR+C$N,@I!0T-%4U-?3F5T=V]R
M:U\S("`C(R`Q,"XR+C$N,PI!0T-%4U-?3F5T=V]R:U\T("`C(R`Q,"XR+C$N
M-`I!0T-%4U-?3F5T=V]R:U\U("`C(R`Q,"XR+C$N-0H*?0H*"@HC+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+0HC(#$P+C(N,2XQ(&-H96-K(&9O<B!X:6YE=&0@)B!S97)V:6-E
M(&1A96UO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC($1E<V-R:7!T:6]N(#H*(R!C:&MC
M;VYF:6<@+2UL:7-T"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@IF=6YC=&EO;B!!0T-%4U-?
M3F5T=V]R:U\Q('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ"B,@4')I;G0@3&]G(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BH*34%)3E]#3T1%/2(P,38P(@H*"D524D]27T-/1$4](C(B
M"G!R:6YT9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*8VAK8V]N9FEG("TM;&ES
M="!\9W)E<"!O;B!\9W)E<"`M=B`S.F]F9GQA=VL@)WMP<FEN="`D,"!])R`^
M("1[=V]R:T1)4GTO04-#15-37TYE='=O<FM?,2YT>'0*"@HC+2TM+2!!0T-%
M4U-?3F5T=V]R:U\Q("@P,38P*2`M+2TM(PH*96-H;R`B0$`M+2!35$%25%\P
M,38P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H*
M96-H;R`B4V5R=FEC92`@("`@("`@(')U;BUL979E;"`B(#X^("1[=V]R:T1)
M4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(BTM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`HC8VAK8V]N9FEG("TM;&ES="!\9W)E<"!O;B!\9W)E<"`M=B`S.F]F9B`@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*8V%T("1[=V]R:T1)
M4GTO04-#15-37TYE='=O<FM?,2YT>'0@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*96-H;R`B0$`M+2!%3D1%1%\P,38P7S`P,2`M+4!`(B`^/B`D
M>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H*?0H*"B,M+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M"B,@,3`N,BXQ+C(@8VAE8VL@3&EN<W1E('!O<G0@)B!D865M;VX*(RTM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,@;F5T<W1A="`M='5L<`HC+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+0H*9G5N8W1I;VX@04-#15-37TYE='=O<FM?,B!["@HC*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R:6YT($QO9R!3
M=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"DU!24Y?
M0T]$13TB,#$W,"(*"@I%4E)/4E]#3T1%/2(R(@IP<FEN=&8@(B1[34%)3E]#
M3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)2
M3U)?0V]D92YO=70*"@H*(RTM+2T@04-#15-37TYE='=O<FM?,B`H,#$W,"D@
M+2TM+2,*"F5C:&\@(D!`+2T@4U1!4E1?,#$W,%\P,#$@+2U`0"(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`H*96-H;R`B4$E$("`@("`@("!0<F]C
M97-S("`@("`@("`@("`@("!0;W)T*%-E<G9I8V4I(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IN971S=&%T("UT=6QP(#(^+V1E=B]N=6QL
M('QG<F5P('1C<"!\87=K("=[<')I;G0@)#<B("`B)#1])WQA=VL@+48@(B\B
M("=[<')I;G0@)#$@(B`B("0R?2=\87=K("=[<')I;G1F("(E+3$P<R`E+3(P
M<R`E+3(U<UQN(BPD,2PD,BPD,WTG(%P*("`@("`@("`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`H*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!
M35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`Q-S!?,#`Q("TM
M0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*?0H*"B,M+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM"B,@,3`N,BXQ+C,@8VAE8VL@9F]R(&5X:&EB:70@<F]O="!A
M8V-O=6YT('1E;&YE="!L;V=I;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC($1E<V-R:7!T
M:6]N(#H*(R!C:V5C:R!F;W(@(B]E=&,O<&%M+F0O;&]G:6XB(&]R("(O971C
M+W-E8W5R971T>2(*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(PH*
M9G5N8W1I;VX@04-#15-37TYE='=O<FM?,R!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@H*8VAK,3TD*&YE='-T870@
M+71U;'`@,CX@+V1E=B]N=6QL('QG<F5P($Q)4U1%3B!\9W)E<"`M=B!F86EL
M960@?&=R97`@=&5L;F5T('QW8R`M;"D*8VAK,CTD*&-A="`O971C+W!A;2YD
M+VQO9VEN('QG<F5P("UV(%XC('QG<F5P('!A;5]S96-U<F5T='DN<V\@?'=C
M("UL*0IC:&LS/20H8V%T("]E=&,O<V5C=7)E='1Y('QG<F5P("UV(%XC('QG
M<F5P('!T<R!\=V,@+6PI"@II9B`H*"1C:&LQ(#T](#$I*3L*=&AE;@H*("`@
M(&EF("@H("1C:&LR(#X],2`I*2!\?"`H*"`D8VAK,R`^/2`Q("DI.PH@("`@
M=&AE;@H*("`@("`@("!P<FEN=&8@(D-H96-K(&9I;&5S("]E=&,O<&%M+F0O
M;&]G:6X@)B`O971C+W-E8W5R971T>2!<;B(@/CX@)'MW;W)K1$E2?2]!0T-%
M4U-?3F5T=V]R:U\S+G1X=`H*("`@(&9I"@IE;'-E"@H@("`@<')I;G1F(")4
M:&ES('-Y<W1E;2!D;W-N)W0@=7-E('1E;&YE="!S97)V:6-E(%QN(B`^/B1[
M=V]R:T1)4GTO04-#15-37TYE='=O<FM?,RYT>'0*"F9I"@I.971W;W)K7S,]
M)"AC870@)'MW;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\S+G1X="`R/B`O9&5V
M+VYU;&P@?&=R97`@+78@=&5L;F5T('QW8R`M;"D*3F5T=V]R:U\S7S$])"AC
M870@)'MW;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\S+G1X="`R/B`O9&5V+VYU
M;&P@?&=R97`@+6D@(F1O<VXG="!U<V4@=&5L;F5T(B!\=V,@+6PI"@H*(RHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<FEN="!,;V<@
M4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC34%)
M3E]#3T1%/2(P,3DP(@H*:68@*"@@(B1.971W;W)K7S,B(#X](#$@*2D["G1H
M96X*"B`@($U!24Y?0T]$13TB,#$Y,"(*("`@15)23U)?0T]$13TB,2(*("`@
M<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!-04E.7T-/
M1$4](C`Q.3`B"B`@($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.
M7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E]#;V1E+F]U=`H*9FD*"FEF("@H("(D3F5T=V]R:U\S7S$B(#X](#$@
M*2D["G1H96X*"B`@($U!24Y?0T]$13TB,#$Y,2(*("`@15)23U)?0T]$13TB
M,"(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!-
M04E.7T-/1$4](C`Q.3$B"B`@($524D]27T-/1$4](C(B"B`@('!R:6YT9B`B
M)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E]#;V1E+F]U=`H*(&9I("`@"B`*"B,M+2TM($%#0T534U].
M971W;W)K7S,@*#`Q.3`I("TM+2TC"@IE8VAO(")`0"TM(%-405)47S`Q.3!?
M,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C
M:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"B`@("`@
M:68@6R`M92`D>W=O<FM$25)]+T%#0T534U].971W;W)K7S,N='AT(%T["B`@
M("`@=&AE;@H@("`@("`@(&-A="`D>W=O<FM$25)]+T%#0T534U].971W;W)K
M7S,N='AT(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@
M9FD*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*
M96-H;R`B0$`M+2!%3D1%1%\P,3DP7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-
M4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*"@H*96-H;R`B0$`M+2!35$%25%\P,3DQ7S`P,2`M+4!`
M(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^
M("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H@("`@(&EF(%L@+64@
M)'MW;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\S+G1X="!=.PH@("`@('1H96X*
M("`@("`@("!C870@)'MW;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\S+G1X="`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H@("`@(&9I"@IE8VAO
M("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`
M+2T@14Y$141?,#$Y,5\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?
M3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N
M;W5T"@H*?0H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R`Q,"XR+C$N-"!C:&5C:R!F;W(@
M:7!T86)L97,@)B!R=6QE"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I;VX@
M.@HC(&-K96-K(&9O<B!I<'1A8FQE<R`F($123U`@=&%B;&5S"B,M+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,*9G5N8W1I;VX@04-#15-37TYE='=O
M<FM?-"!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC
M(%!R;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*@H*8VAK,3TD*&-H:V-O;F9I9R`M+6QI<W0@?&=R97`@:7!T86)L
M97,@?&%W:R`G>R!I9B@D-2`]/2(S.F]N(B!\?"`D-R`]/2`B-3IO;B(I('!R
M:6YT("0P?2=\=V,@+6PI"F-H:S(])"AI<'1A8FQE<R`M3"!\9W)E<"!$4D]0
M('QW8R`M;"D*"FEF("@H)&-H:S$@/CT@,2DI("8F("@H("1C:&LR(#X],2`I
M*3L*=&AE;@H*("`@(&1U;6UY/6$*"F5L<V4*"B`@("!P<FEN=&8@(E1H97)E
M(&ES(&YO(')U;&4@<V5T(&9O<B!I<'1A8FQE<R!<;B(@/CX@)'MW;W)K1$E2
M?2]!0T-%4U-?3F5T=V]R:U\T+G1X=`H*9FD*"DYE='=O<FM?-#TD*&-A="`D
M>W=O<FM$25)]+T%#0T534U].971W;W)K7S0N='AT(#(^("]D978O;G5L;"!\
M=V,@+6PI"@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC
M(%!R:6YT($QO9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ"DU!24Y?0T]$13TB,#(P,"(*"FEF("@H("(D3F5T=V]R:U\T(B`^
M/2`Q("DI.PIT:&5N"@H@("!%4E)/4E]#3T1%/2(Q(@H@("!P<FEN=&8@(B1[
M34%)3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!
M35-?15)23U)?0V]D92YO=70*"@IE;'-E"@H@("!%4E)/4E]#3T1%/2(P(@H@
M("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D
M>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F9I"@HC+2TM+2!!0T-%
M4U-?3F5T=V]R:U\T("@P,C`P*2`M+2TM(PH*96-H;R`B0$`M+2!35$%25%\P
M,C`P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H@
M("`@(&EF(%L@+64@)'MW;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\T+G1X="!=
M.PH@("`@('1H96X*("`@("`@("!C870@)'MW;W)K1$E2?2]!0T-%4U-?3F5T
M=V]R:U\T+G1X="`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H@
M("`@(&9I"@IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N
M;W5T"F5C:&\@(D!`+2T@14Y$141?,#(P,%\P,#$@+2U`0"(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-
M4U]%4E)/4E],;V<N;W5T"@H*?0H*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@,3`N,BXQ
M+C4@8VAE8VL@9F]R(")I<%]F;W)W87)D(B!I<R!Z97)O"B,M+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM"B,@1&5S8W)I<'1I;VX@.@HC(&-K96-K(&9O<B!S>7-C=&P@+6$B(&]U
M='!U=`HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC"F9U;F-T:6]N
M($%#0T534U].971W;W)K7S4@>PH*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BH*(R!0<F]C97-S:6YG(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*"F-H:S$])"AS>7-C=&P@+6$@?&=R97`@
M:7!?9F]R=V%R9"!\87=K("=[:68@*"0S(#T](C`B*2!P<FEN="`D,'TG?'=C
M("UL*0H*:68@*"@D8VAK,2`^/2`Q*2D@.PIT:&5N"B`@"B`@("!D=6UM>3UA
M"@IE;'-E"@H@("`@<')I;G1F(")#:&5C:R!F;W(@(FEP7V9O<G=A<F0@/2`P
M(B!I;B`O971C+W-Y<V-T;"YC;VYF(&9I;&4@7&XB(#X^("1[=V]R:T1)4GTO
M04-#15-37TYE='=O<FM?-2YT>'0*"F9I"@I.971W;W)K7S4])"AC870@)'MW
M;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\U+G1X="`R/B`O9&5V+VYU;&P@?'=C
M("UL*0H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0
M<FEN="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*@I-04E.7T-/1$4](C`R,3`B"@II9B`H*"`B)$YE='=O<FM?-2(@/CT@
M,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!
M24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27T-O9&4N;W5T"@H*96QS90H*("`@15)23U)?0T]$13TB,"(*("`@
M<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IF:0H*"B,M+2TM($%#0T53
M4U].971W;W)K7S4@*#`R,3`I("TM+2TC"@IE8VAO(")`0"TM(%-405)47S`R
M,3!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T
M"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"B`@
M("`@:68@6R`M92`D>W=O<FM$25)]+T%#0T534U].971W;W)K7S4N='AT(%T[
M"B`@("`@=&AE;@H@("`@("`@(&-A="`D>W=O<FM$25)]+T%#0T534U].971W
M;W)K7S4N='AT(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B`@
M("`@9FD*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*96-H;R`B0$`M+2!%3D1%1%\P,C$P7S`P,2`M+4!`(B`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*"@I]"@H*(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,*(R`Q,"XR+C(@
M04-#15-37T]P97)A=&EN9PHC(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(PH*(RTM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+0HC($U!24X@0V]D92!\($9U;F-T:6]N($YA;64@("`@("`@?"!$97-C<FEP
M=&EO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM"B,@("`@,#(S,"`@('P@04-#15-37T]P97)A
M=&EN9U\R("!\,3`N,BXR+C(@8VAE8VL@9F]R(&9I;&4@<V5T(%5)1"`F('-E
M="!'240*(R`@("`P,C4P("`@?"!!0T-%4U-?3W!E<F%T:6YG7S0@('PQ,"XR
M+C(N-"!C:&5C:R!F;W(@:&]M92!D:7)E8W1O<GD@<&5R;6ES<VEO;@HC("`@
M(#`R-S`@("!\($%#0T534U]/<&5R871I;F=?-B`@?#$P+C(N,BXV(&-H96-K
M('!E<FUI<W-I;VX@9F]R(&5A8V@@86-C;W5N="=S(&5N=FER;VYM96YT(&9I
M;&5S"B,@("`@,#(Y,"`@('P@04-#15-37T]P97)A=&EN9U\X("!\,3`N,BXR
M+C@@97AH:6)I="`B<W-H(B!F;W(@<F]O="!A8V-O=6YT(&1I<F5C=&QY(`HC
M("`@(#`S,#`@("!\($%#0T534U]/<&5R871I;F=?.2`@?#$P+C(N,BXY('5M
M87-K(#`R,@HC("`@(#`S,3`@("!\($%#0T534U]/<&5R871I;F=?,3$@?#$P
M+C(N,BXQ,2!#:&5C:R!F;W(@9FEL92!P97)M:7-S:6]N"B,@("`@,#,T,"`@
M('P@04-#15-37T]P97)A=&EN9U\Q,B!\,3`N,BXR+C$R("]E=&,O:7-S=64@
M9FEL92`*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+0H*"@IF=6YC=&EO;B!!0T-%4U-?3W!E<F%T
M:6YG('L*"B-!0T-%4U-?3W!E<F%T:6YG7S(@("`C(R`Q,"XR+C(N,B`*04-#
M15-37T]P97)A=&EN9U\T("`@(R,@,3`N,BXR+C0@"D%#0T534U]/<&5R871I
M;F=?-B`@(",C(#$P+C(N,BXV(`I!0T-%4U-?3W!E<F%T:6YG7S@@("`C(R`Q
M,"XR+C(N."`*04-#15-37T]P97)A=&EN9U\Y("`@(R,@,3`N,BXR+CD@"D%#
M0T534U]/<&5R871I;F=?,3$@(",C(#$P+C(N,BXQ,2`*04-#15-37T]P97)A
M=&EN9U\Q,B`@(R,@,3`N,BXR+C$R(`H*"GT*"B,M+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@
M,3`N,BXR+C0@8VAE8VL@9F]R(&AO;64@9&ER96-T;W)Y('!E<FUI<W-I;VX*
M(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,@8VAE8VL@9F]R(&AO
M;64@9&ER96-T;W)Y(&5X:7-T86YC92!A;F0@;W1H97(@9W)O=7`@=W)I=&4@
M<&5R;6ES<VEO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0H*"F9U;F-T:6]N($%#0T534U]/
M<&5R871I;F=?-"!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*@H*8V%T("]E=&,O<&%S<W=D?&%W:R`M1B`B.B(@)WMP
M<FEN="`D-GTG?'-O<G1\<V]R="`M=7QW:&EL92!R96%D"F1O"@H@("`@($]P
M97)A=&EN9U\T/21215!,60H*("`@("!I9B!;("UE("(D3W!E<F%T:6YG7S0B
M(%T["B`@("`@=&AE;@H*("`@("`@("`@("]B:6XO;',@+61A;"`B)$]P97)A
M=&EN9U\T(GQG<F5P("(N+BXN+BXN+BTN(GQW8R`M;'P@7`H@("`@("`@("`@
M87=K("UV(&1I<CTB)$]P97)A=&EN9U\T(B`G>VEF("@D,2`]/2`P*2!P<FEN
M="`B+V)I;B]L<R`M9&%L(")D:7(@?2=\<V@@+2`@/CX@)'MW;W)K1$E2?2]!
M0T-%4U-?3W!E<F%T:6YG7S0N='AT"@H@("`@(&5L<V4*"B`@("`@("`@("!C
M870@+V5T8R]P87-S=V1\87=K("UV(&1I<CTB)$]P97)A=&EN9U\T(B`M1B`B
M.B(@)WL@:68H)#8@/3T@9&ER*2!P<FEN="`B(2%\(B0P?2<@/CX@)'MW;W)K
M1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S0N='AT"B,*("`@("!F:0H*9&]N90H*
M3W!E<F%T:6YG7S0])"AC870@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG
M7S0N='AT(#(^("]D978O;G5L;'QW8R`M;"D*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G(%-T97`*(RHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)3E]#3T1%/2(P,C4P(@II
M9B`H*"`B)$]P97)A=&EN9U\T(B`^/2`Q("DI.PIT:&5N"@H@("!%4E)/4E]#
M3T1%/2(Q(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5]
M7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*96QS90H*
M("`@15)23U)?0T]$13TB,"(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%
M4E)/4E]#3T1%?5QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO
M=70*"F9I"@H*(RTM+2T@04-#15-37T]P97)A=&EN9U\T("@P,C4P*2`M+2TM
M(PH*96-H;R`B0$`M+2!35$%25%\P,C4P7S`P,2`M+4!`("(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`H*"B`@("`@("!I9B!;("UE("1[=V]R:T1)
M4GTO04-#15-37T]P97)A=&EN9U\T+G1X="!=.PH@("`@("`@=&AE;@HC("`@
M("`@("`@('!R:6YT9B`B3&ES="!O9B!H;VUE(&1I<F5C=&]R>2!F;W(@;W1H
M97(@9W)O=7`@:&%S('=R:71E('!E<FUI<W-I;VX@7&XB(#X^("1[=V]R:T1)
M4GTO4T%-4U]%4E)/4E],;V<N;W5T"B,@("`@("`@("`@<')I;G1F("(]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/2!<;B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*("`@("`@("`@("]B:6XO8V%T("1[=V]R:T1)4GTO04-#15-37T]P97)A
M=&EN9U\T+G1X='QG<F5P("UV(%XA(2`^/B`D>W=O<FM$25)]+U-!35-?15)2
M3U)?3&]G+F]U=`H@("`@("`@9FD*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%1%\P,C4P7S`P,2`M
M+4!`("(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B
M(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*"F5C:&\@(D!`
M+2T@4U1!4E1?,#(U,%\P,#(@+2U`0"`B(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*"@H@("`@("`@:68@6R`M92`D>W=O<FM$25)]+T%#0T534U]/
M<&5R871I;F=?-"YT>'0@73L*("`@("`@('1H96X*(R`@("`@("`@("!P<FEN
M=&8@(DQI<W0@;V8@;F\@97AI<W1A;F-E(&AO;64@9&ER96-T;W)Y(%QN(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`HC("`@("`@("`@('!R
M:6YT9B`B/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"B`@("`@("`@("`O8FEN+V-A="`D>W=O<FM$25)]+T%#
M0T534U]/<&5R871I;F=?-"YT>'1\9W)E<"!>(2%\87=K("U&(")\(B`G>W!R
M:6YT("0R?2=\<V]R='QS;W)T("UU(%P*("`@("`@("`@("`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`H@("`@("`@9FD*"F5C:&\@(B(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%
M1%\P,C4P7S`P,B`M+4!`("(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO
M9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`H*"@I]"@H*"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC(#$P+C(N,BXV(&-H96-K('!E
M<FUI<W-I;VX@9F]R(&5A8V@@86-C;W5N="=S(&5N=FER;VYM96YT(&9I;&5S
M"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I;VX@.@HC("YB87-H7W!R;V9I
M;&4@+G-H<F,@("YK<VAR8R`N;&]G:6X@+F5X<F,@+G)H;W-T<R`N;F5T<F,@
M+F1T<')O9FEL92`N8F%S:%]H:7-T;W)Y"B,*(RTM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*"F9U
M;F-T:6]N($%#0T534U]/<&5R871I;F=?-B!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@H*8V%T("]E=&,O<&%S<W=D
M?&%W:R`M1B`B.B(@)WL@<')I;G0@)#8@?2=\<V]R='QS;W)T("UU?'=H:6QE
M(')E860["F1O"@H@("`@3W!E<F%T:6YG7S4])%)%4$Q9"@H@("`@(&EF(%L@
M+64@(B1/<&5R871I;F=?-2(@73L*("`@("!T:&5N"@H@("`@("`@("`@2493
M/2(L(@H@("`@("`@("`@4U12/2(N8F%S:%]P<F]F:6QE+"YS:')C+"YK<VAR
M8RPN;&]G:6XL+F5X<F,L+G)H;W-T<RPN;F5T<F,L+F1T<')O9FEL92PN8F%S
M:%]H:7-T;W)Y(@H@("`@("`@("`@9F]R(&9L:7-T(&EN("135%(*("`@("`@
M("`@(&1O"B`@("`@("`@("`@("`@:68@6R`M92`B)$]P97)A=&EN9U\U+R1F
M;&ES="(@73L*("`@("`@("`@("`@("!T:&5N"B`@("`@("`@("`@("`@("`@
M("]B:6XO;',@+6%L("(D3W!E<F%T:6YG7S4O)&9L:7-T(GQG<F5P("(N+BXM
M+BTM+BTM(GQW8R`M;'P@7`H@("`@("`@("`@("`@("`@("!A=VL@+78@9FEL
M93TB)$]P97)A=&EN9U\U+R1F;&ES="(@)WMI9B`H)#$@/3T@,"D@<')I;G0@
M(B]B:6XO;',@+6%L(")F:6QE?2=\<V@@+2!<"B`@("`@("`@("`@("`@("`@
M("`@("`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S4N='AT"B`@
M("`@("`@("`@("`@9FD*"B`@("`@("`@("!D;VYE"B`@("`@("`@("!)1E,]
M(B(*"B`@("`@9FD*"F1O;F4*"D]P97)A=&EN9U\U/20H8V%T("1[=V]R:T1)
M4GTO04-#15-37T]P97)A=&EN9U\U+G1X="`R/B`O9&5V+VYU;&Q\=V,@+6PI
M"@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R:6YT
M($QO9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M"DU!24Y?0T]$13TB,#(W,"(*"FEF("@H("(D3W!E<F%T:6YG7S4B(#X](#$@
M*2D["G1H96X*"B`@($524D]27T-/1$4](C$B"B`@('!R:6YT9B`B)'M-04E.
M7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E]#;V1E+F]U=`H*96QS90H*("`@15)23U)?0T]$13TB,"(*("`@<')I
M;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27T-O9&4N;W5T"@IF:0H*"B,M+2TM($%#0T534U]/
M<&5R871I;F=?-B`H,#(W,"D@+2TM+2,*"F5C:&\@(D!`+2T@4U1!4E1?,#(W
M,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*
M96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*"B`@
M("`@("!I9B!;("UE("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\U+G1X
M="!=.PH@("`@("`@=&AE;@H@("`@("`@("`@+V)I;B]C870@)'MW;W)K1$E2
M?2]!0T-%4U-?3W!E<F%T:6YG7S4N='AT?&=R97`@+78@7B$A(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.
M1$5$7S`R-S!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],
M;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*"@H*"GT*"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC(#$P+C(N,BXX("!E>&AI8FET
M(")S<V@B(&9O<B!R;V]T(&%C8V]U;G0@9&ER96-T;'D@"B,M+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM"B,@1&5S8W)I<'1I;VX@.@HC(&-H96-K(&9O<B`O971C+W-S:"]S<VAD
M7V-O;F9I9R`B4&5R;6ET4F]O=$QO9R(@:7,@>65S("8@;F]T(&-O;F9I9W)A
M=&EO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+0H*9G5N8W1I;VX@04-#15-37T]P97)A=&EN
M9U\X('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@
M4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ"@H*:68@6R`M92`O971C+W-S:"]S<VAD7V-O;F9I9R!=.PIT:&5N
M"@H*("`@($]P97)A=&EN9U\X/20H8V%T("]E=&,O<W-H+W-S:&1?8V]N9FEG
M?&=R97`@+78@7B,@?&=R97`@7E!E<FUI=%)O;W1,;V=I;GQA=VL@)WMP<FEN
M="`D3D9])RD*("`@($]P97)A=&EN9U\X7S$])"AC870@+V5T8R]S<V@O<W-H
M9%]C;VYF:6=\9W)E<"`M=B!>(R!\9W)E<"!>4&5R;6ET4F]O=$QO9VEN?"!W
M8R`M;"D*"B`@("!I9B`@*"@@(B1/<&5R871I;F=?.%\Q(B`]/2`P("DI.PH@
M("`@=&AE;@H*("`@("`@(&5C:&\@(E1H97)E(&ES(&YO(&-O;F9I9W5R871I
M;VX@(E!E<FUI=%)O;W1,;V=I;B(@:6X@+V5T8R]S<V@O<W-H9%]C;VYF:6<@
M9FEL92(@7`H@("`@("`@("`@("`^/B`D>W=O<FM$25)]+T%#0T534U]/<&5R
M871I;F=?."YT>'0*("`@(&5L<V4*"B`@("`@("`@:68@6R`B)$]P97)A=&EN
M9U\X(B`](")Y97,B(%T["B`@("`@("`@=&AE;@H*("`@("`@("`@("!C870@
M+V5T8R]S<V@O<W-H9%]C;VYF:6=\9W)E<"`M=B!>(WP@9W)E<"!097)M:712
M;V]T3&]G:6X@7`H@("`@("`@("`@("`@("`@("`^/B`D>W=O<FM$25)]+T%#
M0T534U]/<&5R871I;F=?."YT>'0*"B`@("`@("`@9FD*("`@(&9I"@IE;'-E
M"@H@("`@('!R:6YT9B`B+V5T8R]S<V@O<W-H9%]C;VYF:6<@(&9I;&4@;F]T
M(&9O=6YD+EQN(B`^/B`D>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?."YT
M>'0*"F9I"@H*3W!E<F%T:6YG7S@])"AC870@)'MW;W)K1$E2?2]!0T-%4U-?
M3W!E<F%T:6YG7S@N='AT(#(^("]D978O;G5L;'QW8R`M;"D*"B,J*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G(%-T97`*
M(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)3E]#3T1%
M/2(P,CDP(@H*:68@*"@@(B1/<&5R871I;F=?."(@/CT@,2`I*3L*=&AE;@H*
M("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%
M4E)/4E]#3T1%?5QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO
M=70*"F5L<V4*"B`@($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.
M7T-/1$5]?"1[15)23U)?0T]$17U<;B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27T-O9&4N;W5T"@IF:0H*"B,M+2TM($%#0T534U]/<&5R871I;F=?."`H
M,#(Y,"D@+2TM+2,*"F5C:&\@(D!`+2T@4U1!4E1?,#(Y,%\P,#$@+2U`0"(@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D
M>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*"B`@("`@("!I9B!;("UE
M("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\X+G1X="!=.PH@("`@("`@
M=&AE;@H@("`@("`@("`@+V)I;B]C870@)'MW;W)K1$E2?2]!0T-%4U-?3W!E
M<F%T:6YG7S@N='AT?&=R97`@+78@7B$A(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`R.3!?,#`Q
M("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*"GT*"@H*
M(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2T*(R`Q,"XR+C(N.2!#:&5C:R!F;W(@54U!4TL@=F%L
M=64@,#(R"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I;VX@.@HC("]E=&,O
M;&]G:6XN9&5F<PHC("]E=&,O<')O9FEL92!534%32PHC("YB87-H7W!R;V9I
M9F]R(&5A8V@@86-C;W5N=`HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0H*9G5N8W1I;VX@04-#
M15-37T]P97)A=&EN9U\Y('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"@II9B!;("UE("]E=&,O;&]G:6XN9&5F<R!=
M.R`*=&AE;@H*"B`@("!/<&5R871I;F=?.3TD*&-A="`O971C+VQO9VEN+F1E
M9G-\9W)E<"`M:2!>54U!4TM\='(@)UM!+5I=)R`G6V$M>ETG('QA=VL@+48@
M(G5M87-K(B`G>W!R:6YT("0R?2<I"@H@("`@:68@6R`B)$]P97)A=&EN9U\Y
M(B!=("8F("@H("1/<&5R871I;F=?.2`^/2`P,#(R("DI.PH@("`@=&AE;@H@
M("`@("`@9'5M;7D]86$*("`@(&5L<V4*("`@("`@(&-A="`O971C+VQO9VEN
M+F1E9G-\87=K("<O54U!4TLO('MP<FEN="`B,#`Q?"(D,'TG(#X^("1[=V]R
M:T1)4GTO04-#15-37T]P97)A=&EN9U\Y+G1X=`H@("`@9FD*"F5L<V4*"B`@
M("`@<')I;G1F("(P,#%\+V5T8R]L;V=I;BYD969S(&9I;&4@;F]T(&9O=6YD
M+B!<;B(@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7SDN='AT"@IF
M:0H*"B,C("]E=&,O<')O9FEL90II9B!;("UE("]E=&,O<')O9FEL92!=.R`*
M=&AE;@H*("`@(R!/<&5R871I;F=?.3TD*&-A="`O971C+W!R;V9I;&5\9W)E
M<"`M:2!>54U!4TM\('1R("=;02U:72<@)UMA+7I=)R!\<V5D("=S+R`O+V<G
M?"!T86EL("TQ('QA=VL@+48@(G5M87-K(B`G>W!R:6YT("0R?2<I"B`@("!/
M<&5R871I;F=?.3TD*&-A="`O971C+W!R;V9I;&5\<V5D("=S+R`O+V<G?&=R
M97`@+6D@7G5M87-K?'1A:6P@+3$@?&%W:R`M1B`B=6UA<VLB("=[<')I;G0@
M)#)])RD*"B`@("!I9B!;("(D3W!E<F%T:6YG7SDB(%T@)B8@*"@@)$]P97)A
M=&EN9U\Y(#X](#`R,B`I*3L*("`@('1H96X*("`@("`@(&1U;6UY/6%A"B`@
M("!E;'-E"B`@("`@("!C870@+V5T8R]P<F]F:6QE?&%W:R`G+W5M87-K+R![
M<')I;G0@(C`P,GPB)#!])R!\=&%I;"`M,2`@/CX@)'MW;W)K1$E2?2]!0T-%
M4U-?3W!E<F%T:6YG7SDN='AT"B`@("`@("`C96-H;R`D3W!E<F%T:6YG7SD@
M?&%W:R`G>W!R:6YT("(P,#)\(B0P?2<@/CX@)'MW;W)K1$E2?2]!0T-%4U-?
M3W!E<F%T:6YG7SDN='AT"B`@("!F:0H*96QS90H*("`@("!P<FEN=&8@(C`P
M,GPO971C+W!R;V9I;&4@9FEL92!N;W0@9F]U;F0N(%QN(B`^/B`D>W=O<FM$
M25)]+T%#0T534U]/<&5R871I;F=?.2YT>'0*"F9I"@H*(R,@96%C:"!U<V5R
M(&AO;64@9&ER96-T;W)Y"F-A="`O971C+W!A<W-W9'QA=VL@+48@(CHB("=[
M('!R:6YT("0V('TG?'-O<G1\<V]R="`M=7QW:&EL92!R96%D.PID;PH*("`@
M($]P97)A=&EN9U\Y/21215!,60H@("`@9FQI<W0](BYB87-H7W!R;V9I;&4B
M"@H@("`@:68@6R`M92`B)$]P97)A=&EN9U\Y+R1F;&ES="(@73L*("`@('1H
M96X*"B`@("`@("`@3W!E<F%T:6YG7SE?<W1A=7,])"AC870@(B1/<&5R871I
M;F=?.2\D9FQI<W0B?&=R97`@=6UA<VM\<V5D("=S+R`O+V<G?&=R97`@7G5M
M87-K?"!<"B`@("`@("`@("`@("`@("`@("`@("`@("`@("!A=VL@+48@(G5M
M87-K(B`G>W!R:6YT("0R?2<I"@H@("`@("`@(&EF(%L@(B1/<&5R871I;F=?
M.5]S=&%U<R(@72`F)B`H*"`B)$]P97)A=&EN9U\Y7W-T875S(B`\(#`R,B`I
M*3L*("`@("`@("!T:&5N"B`@("`@("`@("`@('!R:6YT9B`B,#`S?&-A="`D
M3W!E<F%T:6YG7SDO)&9L:7-T?&=R97`@=6UA<VL@7&XB("`^/B`D>W=O<FM$
M25)]+T%#0T534U]/<&5R871I;F=?.2YT>'0*("`@("`@("`@("`@8V%T("1/
M<&5R871I;F=?.2\D9FQI<W1\9W)E<"!U;6%S:WQA=VL@)WMP<FEN="`B,#`S
M?"(D,'TG("`^/B`D>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?.2YT>'0*
M("`@("`@("!F:0H*("`@(&9I"@H*9&]N90H*3W!E<F%T:6YG7SD])"AC870@
M)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7SDN='AT(#(^("]D978O;G5L
M;'QW8R`M;"D*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M"B,@4')I;G0@3&]G(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BH*34%)3E]#3T1%/2(P,S`P(@H*"FEF("@H("(D3W!E<F%T:6YG
M7SDB(#X](#$@*2D["G1H96X*"B`@($524D]27T-/1$4](C$B"B`@('!R:6YT
M9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)
M4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*96QS90H*("`@15)23U)?0T]$13TB
M,"(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IF:0H*"B,M+2TM
M($%#0T534U]/<&5R871I;F=?.2`H,#,P,"D@+2TM+2,*"F5C:&\@(D!`+2T@
M4U1!4E1?,#,P,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G
M+F]U=`H*"@H@("`@("`@:68@6R`M92`D>W=O<FM$25)]+T%#0T534U]/<&5R
M871I;F=?.2YT>'0@73L*("`@("`@('1H96X*("`@("`@("`@("]B:6XO8V%T
M("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Y+G1X='QG<F5P(%XP,#%\
M87=K("U&(")\(B`G>W!R:6YT("0R?2<@(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`S,#!?,#`Q
M("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@IE8VAO(")`
M0"TM(%-405)47S`S,#!?,#`R("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*"@H@("`@("`@:68@6R`M92`D>W=O<FM$25)]+T%#0T534U]/
M<&5R871I;F=?.2YT>'0@73L*("`@("`@('1H96X*("`@("`@("`@+V)I;B]C
M870@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7SDN='AT?&=R97`@7C`P
M,GQA=VL@+48@(GPB("=[<')I;G0@)#)])R`@(#X^("1[=V]R:T1)4GTO4T%-
M4U]%4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`S,#!?
M,#`R("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C
M:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@IE8VAO
M(")`0"TM(%-405)47S`S,#!?,#`S("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-
M4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*"@H@("`@("`@:68@6R`M92`D>W=O<FM$25)]+T%#0T53
M4U]/<&5R871I;F=?.2YT>'0@73L*("`@("`@('1H96X*("`@("`@("`@+V)I
M;B]C870@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7SDN='AT?&=R97`@
M7C`P,WQA=VL@+48@(GPB("=[<')I;G0@)#)])R`@(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O
M<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`S
M,#!?,#`S("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T
M"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*
M?0H*"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+0HC(#$P+C(N,BXQ,2`@0VAE8VL@9F]R(&9I
M;&4@<&5R;6ES<VEO;@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC($1E<V-R:7!T:6]N(#H*(R!C
M:&5C:R!B96QO=R!F:6QE)W,@<&5R;6ES<VEO;@HC"B,]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T*(R!#3T1%('P@5%E012!\($9I;&5.
M86UE("`@("`@("`@("`@("`@("`@('P@(%1G=%]097)M("!\("!49W1?17AP
M<B`@?"!.=6U?4&5R;2!\"B,]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T*(R`Y,S$Q('P@($8@("!\("]E=&,O:&]S=',@("`@("`@("`@
M("`@("`@('P@+7)W+7(M+7(M+2!\("TN+BTN+2TN+2T@?"`@("`V-#0@("!\
M"B,@.3,Q,B!\("!&("`@?"`O971C+V=R;W5P("`@("`@("`@("`@("`@("!\
M("UR=RUR+2UR+2T@?"`M+BXM+BTM+BTM('P@("`@-C0T("`@?`HC(#DS,3,@
M?"`@1B`@('P@+V5T8R]P87-S=V0@("`@("`@("`@("`@("`@?"`M<G<M<BTM
M<BTM('P@+2XN+2XM+2XM+2!\("`@(#8T-"`@('P*(R`Y,S$T('P@($8@("!\
M("]E=&,O:6YI='1A8B`@("`@("`@("`@("`@('P@+7)W+7(M+7(M+2!\("TN
M+BTN+2TN+2T@?"`@("`V-#0@("!\"B,@.3,Q-2!\("!&("`@?"`O971C+WAI
M;F5T9"YC;VYF("`@("`@("`@("!\("UR=RUR+2UR+2T@?"`M+BXM+BTM+BTM
M('P@("`@-C0T("`@?`HC(#DS,38@?"`@1"`@('P@+V5T8R]X:6YE=&0N9"`@
M("`@("`@("`@("`@?"!D<G=X<BUX<BUX('P@+BXN+BXM+BXM+B!\("`@(#<U
M-2`@('P*(R`Y,S$W('P@($T@("!\("]E=&,O>&EN971D+F0@("`@("`@("`@
M("`@('P@+7)W+7(M+7(M+2!\("TN+BTN+2TN+2T@?"`@("`V-#0@("!\"B,@
M.3,Q."!\("!&("`@?"`O971C+W!R;V9I;&4@("`@("`@("`@("`@("!\("UR
M=RUR+2UR+2T@?"`M+BXM+BTM+BTM('P@("`@-C0T("`@?`HC(#DS,3D@?"`@
M1B`@('P@+V5T8R]S96-U<F5T='D@("`@("`@("`@("`@?"`M<G<M<BTM<BTM
M('P@+2XN+2XM+2XM+2!\("`@(#8T-"`@('P*(R`Y,S(P('P@($8@("!\("]E
M=&,O<WES;&]G+F-O;F8@("`@("`@("`@('P@+7)W+7(M+7(M+2!\("TN+BTN
M+2TN+2T@?"`@("`V-#0@("!\"B,@.3,R,"!\("!&("`@?"`O971C+W-Y<VQO
M9RUN9R]S>7-L;V<M;F<N8V]N9B`@("A3=5-%('9E<BD*(R`Y,S(Q('P@($0@
M("!\("]H;VUE("`@("`@("`@("`@("`@("`@("`@('P@9')W>'(M>'(M>"!\
M("XN+BXN+2XN+2X@?"`@("`W-34@("!\"B,@.3,R,B!\("!$("`@?"`O971C
M+W)C+F0O:6YI=&0@("`@("`@("`@("!\(&1R=WAR+7AR+7@@?"`N+BXN+BTN
M+BTN('P@("`@-S4U("`@?`HC(#DS,C(@?"`@1"`@('P@+V5T8R]I;FET+F0*
M(R`Y,S(S('P@($8@("!\("]B;V]T+W9M;&EN=7H@("`@("`@("`@("`@('P@
M+7)W>'(M>'(M>"!\("TN+BXN+2XN+2X@?"`@("`W-34@("!\"B,@.3,R-"!\
M("!$("`@?"`O=&UP("`@("`@("`@("`@("`@("`@("`@("!\(&1R=WAR=WAR
M=W0@?"`N+BXN+BXN+BYT('P@("`Q-S<W("`@?`HC(#DS,C4@?"`@1B`@('P@
M+V5T8R]C<F]N=&%B("`@("`@("`@("`@("`@?"`M<G<M<BTM<BTM('P@+2XN
M+2XM+2XM+2!\("`@(#8T-"`@('P*(R`Y,S(V('P@($8@("!\("]E=&,O8W)O
M;BYD96YY("`@("`@("`@("`@('P@+7)W+7(M+7(M+2!\("TN+BTN+2TN+2T@
M?"`@("`V-#0@("!\"B,@.3,R-R!\("!$("`@?"`O=F%R+VQO9R`@("`@("`@
M("`@("`@("`@("!\(&1R=WAR+7AR+7@@?"`N+BXN+BTN+BTN('P@("`@-S4U
M("`@?`HC(#DS,C@@?"`@1B`@('P@+W9A<B]L;V<O8G1M<"`@("`@("`@("`@
M("`@?"`M<G<M+2TM+2TM('P@+2XN+2TM+2TM+2!\("`@(#8P,"`@('P*(R`Y
M,S(Y('P@($8@("!\("]V87(O;&]G+W=T;7`@("`@("`@("`@("`@('P@+7)W
M+7)W+7(M+2!\("TN+BTN+BTN+2T@?"`@("`V-C0@("!\"B,@.3,S,"!\("!&
M("`@?"`O=F%R+VQO9R]C<F]N("`@("`@("`@("`@("!\("UR=RTM+2TM+2T@
M?"`M+BXM+2TM+2TM('P@("`@-C`P("`@?`HC(#DS,S$@?"`@1B`@('P@+W9A
M<B]L;V<O;65S<V%G97,@("`@("`@("`@?"`M<G<M<BTM+2TM('P@+2XN+2XM
M+2TM+2!\("`@(#8T,"`@('P*(R`Y,S,R('P@($8@("!\("]V87(O;&]G+W-E
M8W5R92`@("`@("`@("`@('P@+7)W+2TM+2TM+2!\("TN+BTM+2TM+2T@?"`@
M("`V,#`@("!\"B,@.3,S,R!\("!&("`@?"`O971C+W-H861O=R`@("`@("`@
M("`@("`@("!\("UR=RUR+2TM+2T@?"`M+BXM+BTM+2TM('P@("`@-C0P("`@
M?`HC(#DS,S0@?"`@1B`@('P@+V5T8R]S97)V:6-E<R`@("`@("`@("`@("`@
M?"`M<G<M<BTM<BTM('P@+2XN+2XM+2XM+2!\("`@(#8T-"`@('P*(ST]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/0H*9G5N8W1I;VX@04-#
M15-37T]P97)A=&EN9U\Q,2!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@H*(R,@0W)E871E(&9I;&4@;&ES=`H*8V%S
M92`D4U5312!I;@H*("`P*2`@("`C4F]U=&EN92!2961H870*"G!R:6YT9B`B
M.3,Q,7Q&?"]E=&,O:&]S='-\+7)W+7(M+7(M+7PN+BXM+BTM+BTM?#8T-'Q<
M;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*<')I
M;G1F("(Y,S$R?$9\+V5T8R]G<F]U<'PM<G<M<BTM<BTM?"XN+BTN+2TN+2U\
M-C0T?%QN(B`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M
M<`IP<FEN=&8@(CDS,3-\1GPO971C+W!A<W-W9'PM<G<M<BTM<BTM?"XN+BTN
M+2TN+2U\-C0T?%QN(B`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG
M7S$Q+G1M<`IP<FEN=&8@(CDS,31\1GPO971C+VEN:71T86)\+7)W+7(M+7(M
M+7PN+BXM+BTM+BTM?#8T-'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P
M97)A=&EN9U\Q,2YT;7`*<')I;G1F("(Y,S$U?$9\+V5T8R]X:6YE=&0N8V]N
M9GPM<G<M<BTM<BTM?"XN+BTN+2TN+2U\-C0T?%QN(B`@/CX@)'MW;W)K1$E2
M?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP<FEN=&8@(CDS,39\1'PO971C
M+WAI;F5T9"YD?&1R=WAR+7AR+7A\+BXN+BXM+BXM+GPW-35\7&XB("`^/B`D
M>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B.3,Q
M-WQ-?"]E=&,O>&EN971D+F0O*GPM<G<M<BTM<BTM?"XN+BTN+2TN+2U\-C0T
M?%QN(B`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP
M<FEN=&8@(CDS,3A\1GPO971C+W!R;V9I;&5\+7)W+7(M+7(M+7PN+BXM+BTM
M+BTM?#8T-'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q
M,2YT;7`*<')I;G1F("(Y,S$Y?$9\+V5T8R]S96-U<F5T='E\+7)W+7(M+7(M
M+7PN+BXM+BTM+BTM?#8T-'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P
M97)A=&EN9U\Q,2YT;7`*<')I;G1F("(Y,S(P?$U\+V5T8R\J<WES;&]G+F-O
M;F9\+7)W+7(M+7(M+7PN+BXM+BTM+BTM?#8T-'Q<;B(@(#X^("1[=V]R:T1)
M4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*<')I;G1F("(Y,S(Q?$1\+VAO
M;65\9')W>'(M>'(M>'PN+BXN+BTN+BTN?#<U-7Q<;B(@(#X^("1[=V]R:T1)
M4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*<')I;G1F("(Y,S(R?$1\+V5T
M8R]R8RYD+VEN:70N9'QD<G=X<BUX<BUX?"XN+BXN+2XN+2Y\-S4U?%QN(B`@
M/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP<FEN=&8@
M(CDS,C-\37PO8F]O="]V;6QI;G5Z*GPM<G=X<BUX<BUX?"XN+BXN+2XN+2Y\
M-S4U?%QN(B`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M
M<`IP<FEN=&8@(CDS,C1\1'PO=&UP?&1R=WAR=WAR=W1\+BXN+BXN+BXN='PQ
M-S<W?%QN(B`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M
M<`IP<FEN=&8@(CDS,C5\1GPO971C+V-R;VYT86)\+7)W+7(M+7(M+7PN+BXM
M+BTM+BTM?#8T-'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN
M9U\Q,2YT;7`*<')I;G1F("(Y,S(V?$9\+V5T8R]C<F]N+F1E;GE\+7)W+7(M
M+7(M+7PN+BXM+BTM+BTM?#8T-'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-3
M7T]P97)A=&EN9U\Q,2YT;7`*<')I;G1F("(Y,S(W?$1\+W9A<B]L;V=\9')W
M>'(M>'(M>'PN+BXN+BTN+BTN?#<U-7Q<;B(@(#X^("1[=V]R:T1)4GTO04-#
M15-37T]P97)A=&EN9U\Q,2YT;7`*<')I;G1F("(Y,S(X?$9\+W9A<B]L;V<O
M8G1M<'PM<G<M+2TM+2TM?"XN+BTM+2TM+2U\-C`P?%QN(B`@/CX@)'MW;W)K
M1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP<FEN=&8@(CDS,CE\1GPO
M=F%R+VQO9R]W=&UP?"UR=RUR=RUR+2U\+BXN+2XN+2XM+7PV-C1\7&XB("`^
M/B`D>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B
M.3,S,'Q&?"]V87(O;&]G+V-R;VY\+7)W+2TM+2TM+7PN+BXM+2TM+2TM?#8P
M,'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*
M<')I;G1F("(Y,S,Q?$9\+W9A<B]L;V<O;65S<V%G97-\+7)W+7(M+2TM+7PN
M+BXM+BTM+2TM?#8T,'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A
M=&EN9U\Q,2YT;7`*<')I;G1F("(Y,S,R?$9\+W9A<B]L;V<O<V5C=7)E?"UR
M=RTM+2TM+2U\+BXN+2TM+2TM+7PV,#!\7&XB("`^/B`D>W=O<FM$25)]+T%#
M0T534U]/<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B.3,S,WQ&?"]E=&,O<VAA
M9&]W?"UR=RUR+2TM+2U\+BXN+2XM+2TM+7PV-#!\7&XB("`^/B`D>W=O<FM$
M25)]+T%#0T534U]/<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B.3,S-'Q&?"]E
M=&,O<V5R=FEC97-\+7)W+7(M+7(M+7PN+BXM+BTM+BTM?#8T-'Q<;B(@(#X^
M("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*"B`@.SL@("`@
M(R!%;F0@4F5D:&%T(&QI<W0*"@H@(#$I("`@(",@4F]U=&EN92!3=5-%"@H*
M<')I;G1F("(Y,S$Q?$9\+V5T8R]H;W-T<WPM<G<M<BTM<BTM?"XN+BTN+2TN
M+2U\-C0T?%QN(B`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q
M+G1M<`IP<FEN=&8@(CDS,3)\1GPO971C+V=R;W5P?"UR=RUR+2UR+2U\+BXN
M+2XM+2XM+7PV-#1\7&XB("`^/B`D>W=O<FM$25)]+T%#0T534U]/<&5R871I
M;F=?,3$N=&UP"G!R:6YT9B`B.3,Q,WQ&?"]E=&,O<&%S<W=D?"UR=RUR+2UR
M+2U\+BXN+2XM+2XM+7PV-#1\7&XB("`^/B`D>W=O<FM$25)]+T%#0T534U]/
M<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B.3,Q-'Q&?"]E=&,O:6YI='1A8GPM
M<G<M<BTM<BTM?"XN+BTN+2TN+2U\-C0T?%QN(B`@/CX@)'MW;W)K1$E2?2]!
M0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP<FEN=&8@(CDS,35\1GPO971C+WAI
M;F5T9"YC;VYF?"UR=RUR+2UR+2U\+BXN+2XM+2XM+7PV-#1\7&XB("`^/B`D
M>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B.3,Q
M-GQ$?"]E=&,O>&EN971D+F1\9')W>'(M>'(M>'PN+BXN+BTN+BTN?#<U-7Q<
M;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*<')I
M;G1F("(Y,S$W?$U\+V5T8R]X:6YE=&0N9"\J?"UR=RUR+2UR+2U\+BXN+2XM
M+2XM+7PV-#1\7&XB("`^/B`D>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?
M,3$N=&UP"G!R:6YT9B`B.3,Q.'Q&?"]E=&,O<')O9FEL97PM<G<M<BTM<BTM
M?"XN+BTN+2TN+2U\-C0T?%QN(B`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E
M<F%T:6YG7S$Q+G1M<`IP<FEN=&8@(CDS,3E\1GPO971C+W-E8W5R971T>7PM
M<G<M<BTM<BTM?"XN+BTN+2TN+2U\-C0T?%QN(B`@/CX@)'MW;W)K1$E2?2]!
M0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP<FEN=&8@(CDS,C!\1GPO971C+W-Y
M<V-O;F9I9R]S>7-L;V=\+7)W+7(M+7(M+7PN+BXM+BTM+BTM?#8T-'Q<;B(@
M(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*<')I;G1F
M("(Y,S(Q?$1\+VAO;65\9')W>'(M>'(M>'PN+BXN+BTN+BTN?#<U-7Q<;B(@
M(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*<')I;G1F
M("(Y,S(R?$1\+V5T8R]I;FET+F1\9')W>'(M>'(M>'PN+BXN+BTN+BTN?#<U
M-7Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*
M<')I;G1F("(Y,S(S?$U\+V)O;W0O=FUL:6YU>BI\+7)W>'(M>'(M>'PN+BXN
M+BTN+BTN?#<U-7Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN
M9U\Q,2YT;7`*<')I;G1F("(Y,S(T?$1\+W1M<'QD<G=X<G=X<G=T?"XN+BXN
M+BXN+G1\,3<W-WQ<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN
M9U\Q,2YT;7`*<')I;G1F("(Y,S(U?$9\+V5T8R]C<F]N=&%B?"UR=RUR+2UR
M+2U\+BXN+2XM+2XM+7PV-#1\7&XB("`^/B`D>W=O<FM$25)]+T%#0T534U]/
M<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B.3,R-GQ&?"]E=&,O8W)O;BYD96YY
M?"UR=RUR+2UR+2U\+BXN+2XM+2XM+7PV-#1\7&XB("`^/B`D>W=O<FM$25)]
M+T%#0T534U]/<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B.3,R-WQ$?"]V87(O
M;&]G?&1R=WAR+7AR+7A\+BXN+BXM+BXM+GPW-35\7&XB("`^/B`D>W=O<FM$
M25)]+T%#0T534U]/<&5R871I;F=?,3$N=&UP"B-P<FEN=&8@(CDS,CA\1GPO
M=F%R+VQO9R]B=&UP?"UR=RTM+2TM+2U\+BXN+2TM+2TM+7PV,#!\7&XB("`^
M/B`D>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?,3$N=&UP"G!R:6YT9B`B
M.3,R.7Q&?"]V87(O;&]G+W=T;7!\+7)W+7)W+7(M+7PN+BXM+BXM+BTM?#8V
M-'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7`*
M(W!R:6YT9B`B.3,S,'Q&?"]V87(O;&]G+V-R;VY\+7)W+2TM+2TM+7PN+BXM
M+2TM+2TM?#8P,'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN
M9U\Q,2YT;7`*<')I;G1F("(Y,S,Q?$9\+W9A<B]L;V<O;65S<V%G97-\+7)W
M+7(M+2TM+7PN+BXM+BTM+2TM?#8T,'Q<;B(@(#X^("1[=V]R:T1)4GTO04-#
M15-37T]P97)A=&EN9U\Q,2YT;7`*(W!R:6YT9B`B.3,S,GQ&?"]V87(O;&]G
M+W-E8W5R97PM<G<M+2TM+2TM?"XN+BTM+2TM+2U\-C`P?%QN(B`@/CX@)'MW
M;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP<FEN=&8@(CDS,S-\
M1GPO971C+W-H861O=WPM<G<M<BTM+2TM?"XN+BTN+2TM+2U\-C0P?%QN(B`@
M/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<`IP<FEN=&8@
M(CDS,S1\1GPO971C+W-E<G9I8V5S?"UR=RUR+2UR+2U\+BXN+2XM+2XM+7PV
M-#1\7&XB("`^/B`D>W=O<FM$25)]+T%#0T534U]/<&5R871I;F=?,3$N=&UP
M"@H@(#L[("`@(",@16YD(%-U4T4@;&ES=`H*97-A8PH*8V%T("1[=V]R:T1)
M4GTO04-#15-37T]P97)A=&EN9U\Q,2YT;7!\=VAI;&4@<F5A9#L*9&\*"B`@
M($]P97)A=&EN9U\Q,3TD4D503%D*("`@3W!E<F%T:6YG7S$Q7V-O9&4])"AE
M8VAO("1/<&5R871I;F=?,3%\87=K("U&(")\(B`G>W!R:6YT("0Q?2=\<V5D
M("=S+R`O+V<G*0H@("!/<&5R871I;F=?,3%?='EP93TD*&5C:&\@)$]P97)A
M=&EN9U\Q,7QA=VL@+48@(GPB("=[<')I;G0@)#)])WQS960@)W,O("\O9R<I
M"B`@($]P97)A=&EN9U\Q,5]F:6QE/20H96-H;R`D3W!E<F%T:6YG7S$Q?&%W
M:R`M1B`B?"(@)WMP<FEN="`D,WTG?'-E9"`G<R\@+R]G)RD*("`@3W!E<F%T
M:6YG7S$Q7V1I<U]P97)M/20H96-H;R`D3W!E<F%T:6YG7S$Q?&%W:R`M1B`B
M?"(@)WMP<FEN="`D-'TG*0H@("!/<&5R871I;F=?,3%?<&5R;3TD*&5C:&\@
M)$]P97)A=&EN9U\Q,7QA=VL@+48@(GPB("=[<')I;G0@)#5])RD*"B`@(&EF
M(%L@(B1/<&5R871I;F=?,3%?='EP92(@72`F)B!;("(D3W!E<F%T:6YG7S$Q
M7W1Y<&4B(#T@(D0B(%T["B`@('1H96X*"B`@("`@("`@3W!E<F%T:6YG7S$Q
M7V-H:STD*"]B:6XO;',@+61A;"`B)$]P97)A=&EN9U\Q,5]F:6QE(B`R/B`O
M9&5V+VYU;&P@?&=R97`@(B1/<&5R871I;F=?,3%?<&5R;2)\=V,@+6PI"@H@
M("`@("`@(&EF("@H("1/<&5R871I;F=?,3%?8VAK(#T](#`@*2D["B`@("`@
M("`@=&AE;@H*("`@("`@("`@("`@("]B:6XO;',@+61A;"`B)$]P97)A=&EN
M9U\Q,5]F:6QE(GP@,CX@+V1E=B]N=6QL("!<"B`@("`@("`@("`@("`@("`@
M("`@("!A=VL@+78@8V]D93TD*&5C:&\@(B1/<&5R871I;F=?,3%?8V]D92)\
M<V5D("=S+R`O+V<G*2`@7`H@("`@("`@("`@("`@("`@("`@("`@("`@("UV
M('1Y<&4])"AE8VAO("(D3W!E<F%T:6YG7S$Q7W1Y<&4B?'-E9"`G<R\@+R]G
M)RD@(%P*("`@("`@("`@("`@("`@("`@("`@("`@("`M=B!V9FEL93TD*&5C
M:&\@(B1/<&5R871I;F=?,3%?9FEL92)\<V5D("=S+R`O+V<G*2`@7`H@("`@
M("`@("`@("`@("`@("`@("`@("`@("UV('1G=%]P97)M/20H96-H;R`B)$]P
M97)A=&EN9U\Q,5]D:7-?<&5R;2)\<V5D("=S+R(B+R]G)RD@(%P*("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`G>R!P<FEN="!C;V1E(GPB='EP92)\
M(G9F:6QE(GPB=&=T7W!E<FTB?"(D,7TG("`^/B`D>W=O<FM$25)]+T%#0T53
M4U]/<&5R871I;F=?,3$N='AT"B`@("`@("`@96QS90H@("`@("`@(`H@("`@
M("`@("`@("`@+V)I;B]L<R`M9&%L("(D3W!E<F%T:6YG7S$Q7V9I;&4B?"`R
M/B`O9&5V+VYU;&P@(%P*("`@("`@("`@("`@("`@("`@("`@(&%W:R`M=B!C
M;V1E/20H96-H;R`B)$]P97)A=&EN9U\Q,5]C;V1E(GQS960@)W,O("\O9R<I
M("!<"B`@("`@("`@("`@("`@("`@("`@("`@("`@+78@='EP93TD*&5C:&\@
M(B1/<&5R871I;F=?,3%?='EP92)\<V5D("=S+R`O+V<G*2`@7`H@("`@("`@
M("`@("`@("`@("`@("`@("`@("UV('9F:6QE/20H96-H;R`B)$]P97)A=&EN
M9U\Q,5]F:6QE(GQS960@)W,O("\O9R<I("!<"B`@("`@("`@("`@("`@("`@
M("`@("`@("`@+78@=&=T7W!E<FT])"AE8VAO("(D3W!E<F%T:6YG7S$Q7V1I
M<U]P97)M(GQS960@)W,O(B(O+V<G*2`@7`H@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("=[('!R:6YT(&-O9&4B?")T>7!E(GPB=F9I;&4B?")T9W1?
M<&5R;2)\(B0Q?2<@(#X^("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q
M,5]/2RYT>'0@("`@("`@(`H@("`@("`@(`H@("`@("`@(&9I"@H*("`@96QI
M9B!;("(D3W!E<F%T:6YG7S$Q7W1Y<&4B(%T@)B8@6R`B)$]P97)A=&EN9U\Q
M,5]T>7!E(B`](")&(B!=.PH@("!T:&5N"@H@("`@("`@($]P97)A=&EN9U\Q
M,5]C:&L])"@O8FEN+VQS("UA;"`B)$]P97)A=&EN9U\Q,5]F:6QE(B`R/B`O
M9&5V+VYU;&P@?&=R97`@(B1/<&5R871I;F=?,3%?<&5R;2)\=V,@+6PI"@H@
M("`@("`@(&EF("@H("1/<&5R871I;F=?,3%?8VAK(#T](#`@*2D["B`@("`@
M("`@=&AE;@H*("`@("`@("`@("`@("]B:6XO;',@+6%L("(D3W!E<F%T:6YG
M7S$Q7V9I;&4B(#(^("]D978O;G5L;"!\(%P*("`@("`@("`@("`@("`@("`@
M("`@(&%W:R`M=B!C;V1E/20H96-H;R`B)$]P97)A=&EN9U\Q,5]C;V1E(GQS
M960@)W,O("\O9R<I("!<"B`@("`@("`@("`@("`@("`@("`@("`@("`@+78@
M='EP93TD*&5C:&\@(B1/<&5R871I;F=?,3%?='EP92)\<V5D("=S+R`O+V<G
M*2`@7`H@("`@("`@("`@("`@("`@("`@("`@("`@("UV('9F:6QE/20H96-H
M;R`B)$]P97)A=&EN9U\Q,5]F:6QE(GQS960@)W,O("\O9R<I("!<"B`@("`@
M("`@("`@("`@("`@("`@("`@("`@+78@=&=T7W!E<FT])"AE8VAO("(D3W!E
M<F%T:6YG7S$Q7V1I<U]P97)M(GQS960@)W,O(B(O+V<G*2`@7`H@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("=[('!R:6YT(&-O9&4B?")T>7!E(GPB
M=F9I;&4B?")T9W1?<&5R;2)\(B0Q?2<@(#X^("1[=V]R:T1)4GTO04-#15-3
M7T]P97)A=&EN9U\Q,2YT>'0*("`@("`@("`*("`@("`@("!E;'-E"@H@("`@
M("`@("`@("`@+V)I;B]L<R`M86P@(B1/<&5R871I;F=?,3%?9FEL92(@,CX@
M+V1E=B]N=6QL('P@7`H@("`@("`@("`@("`@("`@("`@("`@87=K("UV(&-O
M9&4])"AE8VAO("(D3W!E<F%T:6YG7S$Q7V-O9&4B?'-E9"`G<R\@+R]G)RD@
M(%P*("`@("`@("`@("`@("`@("`@("`@("`@("`M=B!T>7!E/20H96-H;R`B
M)$]P97)A=&EN9U\Q,5]T>7!E(GQS960@)W,O("\O9R<I("!<"B`@("`@("`@
M("`@("`@("`@("`@("`@("`@+78@=F9I;&4])"AE8VAO("(D3W!E<F%T:6YG
M7S$Q7V9I;&4B?'-E9"`G<R\@+R]G)RD@(%P*("`@("`@("`@("`@("`@("`@
M("`@("`@("`M=B!T9W1?<&5R;3TD*&5C:&\@(B1/<&5R871I;F=?,3%?9&ES
M7W!E<FTB?'-E9"`G<R\B(B\O9R<I("!<"B`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@)WL@<')I;G0@8V]D92)\(G1Y<&4B?")V9FEL92)\(G1G=%]P
M97)M(GPB)#%])R`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q
M7T]++G1X="`@("`@("`@"B`@("`@("`@"B`@("`@("`@9FD*"@H@("!E;&EF
M(%L@(B1/<&5R871I;F=?,3%?='EP92(@72`F)B!;("(D3W!E<F%T:6YG7S$Q
M7W1Y<&4B(#T@(DTB(%T["B`@('1H96X*"B`@("`@("`@+W5S<B]B:6XO9FEN
M9"`D3W!E<F%T:6YG7S$Q7V9I;&4@+65X96,@;',@+6P@>WT@7#L@,CX@+V1E
M=B]N=6QL(#X@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q7V9L:7-T
M+G1M<`H*"4E&4STB"@DB"@H@("`@("`@(&9O<B!V9FEL92!I;B`D*"!C870@
M)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q7V9L:7-T+G1M<'QG<F5P
M("UV(%YL('QA=VL@)WMP<FEN="`D3D9])RD*("`@("`@("!D;PH*("`@("`@
M("`@("!/<&5R871I;F=?,3%?8VAK/20H+W5S<B]B:6XO9FEN9"`D=F9I;&4@
M+65X96,@;',@+6P@>WT@7#L@,CX@+V1E=B]N=6QL('QG<F5P("(D3W!E<F%T
M:6YG7S$Q7W!E<FTB?'=C("UL*0H*("`@("`@("`@("!I9B`H*"`D3W!E<F%T
M:6YG7S$Q7V-H:R`]/2`P("DI.PH@("`@("`@("`@('1H96X*"B`@("`@("`@
M("`@("`@("`O8FEN+VQS("UA;"`B)'9F:6QE(GP@7`H@("`@("`@("`@("`@
M("`@("`@("`@("`@87=K("UV(&-O9&4])"AE8VAO("(D3W!E<F%T:6YG7S$Q
M7V-O9&4B?'-E9"`G<R\@+R]G)RD@(%P*("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`M=B!T>7!E/20H96-H;R`B)$]P97)A=&EN9U\Q,5]T>7!E(GQS
M960@)W,O("\O9R<I("!<"B`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M+78@=F9I;&4])"AE8VAO("(D=F9I;&4B?'-E9"`G<R\@+R]G)RD@(%P*("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`M=B!T9W1?<&5R;3TD*&5C:&\@
M(B1/<&5R871I;F=?,3%?9&ES7W!E<FTB?'-E9"`G<R\B(B\O9R<I("!<"B`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@)WL@<')I;G0@8V]D92)\
M(G1Y<&4B?")V9FEL92)\(G1G=%]P97)M(GPB)#%])R`^/B`D>W=O<FM$25)]
M+T%#0T534U]/<&5R871I;F=?,3$N='AT"B`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@"B`@("`@("`@("`@96QS90H*("`@("`@("`@("`@("`@
M("]B:6XO;',@+6%L("(D=F9I;&4B?"!<"B`@("`@("`@("`@("`@("`@("`@
M("`@("!A=VL@+78@8V]D93TD*&5C:&\@(B1/<&5R871I;F=?,3%?8V]D92)\
M<V5D("=S+R`O+V<G*2`@7`H@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("UV('1Y<&4])"AE8VAO("(D3W!E<F%T:6YG7S$Q7W1Y<&4B?'-E9"`G<R\@
M+R]G)RD@(%P*("`@("`@("`@("`@("`@("`@("`@("`@("`@("`M=B!V9FEL
M93TD*&5C:&\@(B1V9FEL92)\<V5D("=S+R`O+V<G*2`@7`H@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("UV('1G=%]P97)M/20H96-H;R`B)$]P97)A
M=&EN9U\Q,5]D:7-?<&5R;2)\<V5D("=S+R(B+R]G)RD@(%P*("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`G>R!P<FEN="!C;V1E(GPB='EP92)\
M(G9F:6QE(GPB=&=T7W!E<FTB?"(D,7TG(#X^("1[=V]R:T1)4GTO04-#15-3
M7T]P97)A=&EN9U\Q,5]/2RYT>'0*("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@(`H@("`@("`@("`@(&9I"@H@("`@("`@(&1O
M;F4*"@E)1E,](B`B"@H*("`@96QS90H*("`@("`@("!P<FEN=&8@(B1/<&5R
M871I;F=?,3%?9FEL92!F:6QE(&YO="!F;W5N9"X@7&XB(#X^("1[=V]R:T1)
M4GTO04-#15-37T]P97)A=&EN9U\Q,2YT>'0*"B`@(&9I"@ID;VYE"@H*3W!E
M<F%T:6YG7S$Q/20H8V%T("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q
M,2YT>'0@,CX@+V1E=B]N=6QL?'=C("UL*0H*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G(%-T97`*(RHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)3E]#3T1%/2(P,S$P(@H*
M:68@*"@@(B1/<&5R871I;F=?,3$B(#X](#$@*2D["G1H96X*"B`@($524D]2
M7T-/1$4](C$B"B`@('!R:6YT9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$
M17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*("`@
M8V%T("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q,2YT>'1\<V5D("=S
M+R`O+V<G?&%W:R`M1B`B?"(@)WMP<FEN=&8@)#%])WQS;W)T("UN?'-O<G0@
M+75\(%P*("`@("`@(&%W:R`G>W!R:6YT("0P(GPB,7TG(#X^("1[=V]R:T1)
M4GTO5$U07U-!35-?15)23U)?0V]D92YO=70*("`@8V%T("1[=V]R:T1)4GTO
M04-#15-37T]P97)A=&EN9U\Q,5]/2RYT>'1\<V5D("=S+R`O+V<G?&%W:R`M
M1B`B?"(@)WMP<FEN="`D,7TG?'-O<G0@+6Y\<V]R="`M=7QA=VL@)WMP<FEN
M="`D,")\(C!])R`^/B`D>W=O<FM$25)]+U1-4%]304U37T524D]27T-O9&4N
M;W5T("`@("`@(`H@("`@("`@"B`@(&-A="`D>W=O<FM$25)]+U1-4%]304U3
M7T524D]27T-O9&4N;W5T?'-O<G0@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7T-O9&4N;W5T"B`@(`IE;'-E"@H@("!%4E)/4E]#3T1%/2(P(@H@("!P<FEN
M=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5]7&XB(#X^("1[=V]R:T1)
M4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*("`@8V%T("1[=V]R:T1)4GTO04-#
M15-37T]P97)A=&EN9U\Q,2YT>'1\<V5D("=S+R`O+V<G?&%W:R`M1B`B?"(@
M)WMP<FEN=&8@)#%])WQS;W)T("UN?'-O<G0@+75\(%P*("`@("`@(&%W:R`G
M>W!R:6YT("0P(GPB,7TG(#X^("1[=V]R:T1)4GTO5$U07U-!35-?15)23U)?
M0V]D92YO=70*("`@8V%T("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN9U\Q
M,5]/2RYT>'1\<V5D("=S+R`O+V<G?&%W:R`M1B`B?"(@)WMP<FEN="`D,7TG
M?'-O<G0@+6Y\<V]R="`M=7QA=VL@)WMP<FEN="`D,")\(C!])R`^/B`D>W=O
M<FM$25)]+U1-4%]304U37T524D]27T-O9&4N;W5T("`@("`@(`H@("`@("`@
M"B`@(&-A="`D>W=O<FM$25)]+U1-4%]304U37T524D]27T-O9&4N;W5T?'-O
M<G0@/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IF:0H*"B,M
M+2TM($%#0T534U]/<&5R871I;F=?,3$@*#`S-#`Z.3,T,7XY,S8X*2`M+2TM
M(PH*"FEF(%L@+68@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1X
M="!=.PIT:&5N"@H@("`@8V%T("1[=V]R:T1)4GTO04-#15-37T]P97)A=&EN
M9U\Q,2YT>'1\<V5D("=S+R`O+V<G?&%W:R`M1B`B?"(@)WMP<FEN="`D,7TG
M?'-O<G0@+6Y\<V]R="`M=7QW:&EL92!R96%D.PH@("`@9&\*"B`@("`@("`@
M3W!E<F%T:6YG7S$Q/21215!,60H*("`@("`@("!E8VAO(")`0"TM(%-405)4
M7R(D3W!E<F%T:6YG7S$Q(E\P,#$M+2,C(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`H@("`@("`@(&5C:&\@(B(@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*"B`@("`@("`@("`@("`@=F9I;&4])"AC870@
M)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1M<'QS960@)W,O("\O
M9R=\(%P*("`@("`@("`@("`@("`@("`@("`@("`@("!A=VL@+78@8V]D93TD
M3W!E<F%T:6YG7S$Q("U&(")\(B`G>R!I9B@D,2`]/2!C;V1E*0H@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@('L@:68H)#(@/3T@(D8B*0H@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@>R!P<FEN="`D,R(@1FEL92(@?0H@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@96QS92!I9B@D,B`]/2`B1"(I"B`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("![('!R:6YT("0S(B!$:7)E8W1O<GDB('T*("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@(&5L<V4@:68H)#(@/3T@(DTB*0H@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@>R!P<FEN="`D,R(@06QL(&9I;&5S(&EN(&1I<F5C=&]R>2`B?0H@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("!]"B`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("!])RD*"B,@
M("`@("`@("`@("`@(&EF(%L@(B1W;W)K3$%.1R(@/2`B2V]R(B!=.R!T:&5N
M"B,@("`@("`@("`@("`@("`@("`@("!P<FEN=&8@)'9F:6QE("(@9FEL92!P
M97)M:7-S:6]N(%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`HC("`@("`@("`@("`@("!F:0H*"B`@("`@("`@("`@("`@96-H;R`B/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T@
M(B!<"B`@("`@("`@("`@("`@("`@("`@(#X^("1[=V]R:T1)4GTO4T%-4U]%
M4E)/4E],;V<N;W5T"B`@("`@("`@("`@("`@96-H;R`B($9I;&4@3F%M92`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@?"!487)G
M970@4&5R;2`@?"!#=7)R96YT(%!E<FT@("`@("`@("`@("(@7`H@("`@("`@
M("`@("`@("`@("`@("`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`H@("`@("`@("`@("`@(&5C:&\@(CT]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]("(@7`H@("`@("`@("`@("`@("`@
M("`@("`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*("`@("`@
M("`@("`@("!C870@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$Q+G1X
M='QS960@)W,O("\O9R=\(%P*("`@("`@("`@("`@("`@("`@87=K("UV(&-O
M9&4])$]P97)A=&EN9U\Q,2`M1B`B?"(@)PH@("`@("`@("`@("`@("`@("`@
M("`@("![(&EF*"0Q(#T](&-O9&4I('!R:6YT9B`B)2TU,',@?"`E+3$R<R!\
M("4M,3)S7&XB+"0S+"0T+"0U('TG(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E],;V<N;W5T"B,@("`@("`@("`@("`@("`@("`@("`@("![(&EF*"0Q(#T]
M(&-O9&4I('!R:6YT("(E+34P<R!\("4M,3)S('P@)2TQ,G-<;B(L)#,L)#0L
M)#4@?2<@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*(R`@("`@
M("`@("`@("`@("`@("`@("`@('L@:68H)#$@/3T@8V]D92D@<')I;G1F("(E
M+34P<R`@)2TQ,G,@("4M,3)S7&XB+"0S+"0T+"0U('TG(#X^("1[=V]R:T1)
M4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H*("`@("`@("!E8VAO("(B(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@("`@96-H;R`B0$`M
M+2!%3D1%1%\B)$]P97)A=&EN9U\Q,2)?,#`Q+2TC(R(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*("`@("`@("!E8VAO("(B(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H@("`@9&]N90H*9FD*"@H*"GT*
M"@H*"@H*"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC(#$P+C(N,BXQ,B!C:&5C:R!F;W(@
M<V5R=F5R(&EN9F]R;6%T:6]N(&EN("]E=&,O:7-S=64@9FEL90HC+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+0HC($1E<V-R:7!T:6]N(#H@8VAE8VL@9F]R(&UO<F4@=&AE;B`S
M(&QI;F4@)B!E>&AI8FET(&ME<FYE;"P@<F5L96%S92!I;F9O<FUA=&EO;@HC
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+0H*9G5N8W1I;VX@04-#15-37T]P97)A=&EN9U\Q,B![
M"@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R;V-E
M<W-I;F<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*@H*:68@6R`M92`O971C+VES<W5E(%T["G1H96X*"B`@("!/<&5R871I;F=?
M,3(])"AL<R`M86P@+V5T8R]I<W-U97QG<F5P("(N+BTN+2TN+2TB?'=C("UL
M*0H*("`@(&EF("@H("1/<&5R871I;F=?,3(@/CT@,2`I*3L*("`@('1H96X*
M("`@("`@("!D=6UM>3UA80H@("`@96QS90H@("`@("`@(&QS("UA;"`O971C
M+VES<W5E?&%W:R`G>W!R:6YT("(P,#%\(B0P?2<@(#X^("1[=V]R:T1)4GTO
M04-#15-37T]P97)A=&EN9U\Q,BYT>'0*("`@(&9I"@H@("`@3W!E<F%T:6YG
M7S$R7W-T871U<S$])"AC870@+V5T8R]I<W-U97QG<F5P("UI("UE(&ME<FYE
M;"`M92!R96QE87-E('QW8R`M;"D*("`@($]P97)A=&EN9U\Q,E]S=&%T=7,R
M/20H8V%T("]E=&,O:7-S=65\=V,@+6PI"@H@("`@:68@*"@@)$]P97)A=&EN
M9U\Q,E]S=&%T=7,Q(#X](#$@*2D@?'P@*"@@)$]P97)A=&EN9U\Q,E]S=&%T
M=7,R(#X](#,@*2D["B`@("!T:&5N"B`@("`@("`@8V%T("]E=&,O:7-S=65\
M87=K("=[<')I;G0@(C`P,GPB)#!])R`@/CX@)'MW;W)K1$E2?2]!0T-%4U-?
M3W!E<F%T:6YG7S$R+G1X=`H@("`@9FD*"@IE;'-E"@H@("`@('!R:6YT("(O
M971C+VES<W5E(&9I;&4@;F]T(&9O=6YD+B(@/CX@)'MW;W)K1$E2?2]!0T-%
M4U-?3W!E<F%T:6YG7S$R+G1X=`H*9FD*"@I/<&5R871I;F=?,3(])"AC870@
M)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$R+G1X="`R/B`O9&5V+VYU
M;&Q\=V,@+6PI"@H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BH*(R!0<FEN="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*@I-04E.7T-/1$4](C`S-#`B"@II9B`H*"`B)$]P97)A=&EN
M9U\Q,B(@/CT@,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*("`@<')I
M;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H@("!%4E)/4E]#3T1%
M/2(P(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$4@7&Y]
M(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F9I"@H*(RTM
M+2T@04-#15-37T]P97)A=&EN9U\Q,B`H,#,T,"D@+2TM+2,*"F5C:&\@(D!`
M+2T@4U1!4E1?,#,T,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?
M3&]G+F]U=`H*"B`@("`@("!I9B!;("UE("1[=V]R:T1)4GTO04-#15-37T]P
M97)A=&EN9U\Q,BYT>'0@73L*("`@("`@('1H96X*("`@("`@("`@+V)I;B]C
M870@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$R+G1X='QG<F5P(%XP
M,#%\87=K("U&(")\(B`G>W!R:6YT("0R?2<@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*("`@("`@(&9I"@IE8VAO("(B(#X^("1[=V]R:T1)
M4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`+2T@14Y$141?,#,T,%\P
M,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H
M;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*96-H;R`B
M0$`M+2!35$%25%\P,S0P7S`P,B`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E],;V<N;W5T"@H*("`@("`@(&EF(%L@+64@)'MW;W)K1$E2?2]!0T-%4U-?
M3W!E<F%T:6YG7S$R+G1X="!=.PH@("`@("`@=&AE;@H@("`@("`@("`@+V)I
M;B]C870@)'MW;W)K1$E2?2]!0T-%4U-?3W!E<F%T:6YG7S$R+G1X='QG<F5P
M(%XP,#)\87=K("U&(")\(B`G>W!R:6YT("0R?2<@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*("`@("`@(&9I"@IE8VAO("(B(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`+2T@14Y$141?,#,T
M,%\P,#(@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*
M96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*"@I]
M"@HC(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(PHC(#$P+C(N,R!!0T-%4U-?07!P;&EC871I;VX*
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R!-04E.($-O9&4@?"!&
M=6YC=&EO;B!.86UE("`@("`@("`@?"!$97-C<FEP=&EO;@HC+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM"B,@("`@,#,U,"`@('P@04-#15-37T%P<&QI8V%T:6]N7S(@('P@,3`N
M,BXS+C(@8VAE8VL@9F]R(")R(B!S97)I97,@<V5R=FEC90HC("`@(#`S-C`@
M("!\($%#0T534U]!<'!L:6-A=&EO;E\S("!\(#$P+C(N,RXS(&-K96-K(&9O
M<B`B871D(B!D96%M;VX*(R`@("`P,S<P("`@?"!!0T-%4U-?07!P;&EC871I
M;VY?-2`@?"`Q,"XR+C,N-2!C:V5C:R!F;W(@4TY-4"!D865M;VX@86YD(&1E
M9F%L=70@8V]M;75N:71Y(&YA;64*(R`@("`P,SDP("`@?"!!0T-%4U-?07!P
M;&EC871I;VY?-B`@?"`Q,"XR+C,N-B!C:V5C:R!F;W(@<G!C('-E<G9I8V4@
M:6X@+V5T8R]X:6YE=&0N9"\*(R`@("`P-#`P("`@?"!!0T-%4U-?07!P;&EC
M871I;VY?-R`@?"`Q,"XR+C,N-R!C:V5C:R!F;W(@3E10('-E<G9I8V4*(R`@
M("`P-#$P("`@?"!!0T-%4U-?07!P;&EC871I;VY?."`@?"`Q,"XR+C,N."!C
M:&5C:R!F;W(@87!A8VAE('-E<G9I8V4@9&5T86EL(&-O;G1E;G1S"B,@("`@
M,#0R,"`@('P@04-#15-37T%P<&QI8V%T:6]N7S@@('P@,3`N,BXS+CD@8VAE
M8VL@9F]R(&%P86-H92!S97)V:6-E(&1E=&%I;"!C;VYT96YT<PHC("`@(#`T
M-3`@("!\($%#0T534U]!<'!L:6-A=&EO;E\X("!\(#$P+C(N,RXQ,B!C:&5C
M:R!F;W(@87!A8VAE('-E<G9I8V4@9&5T86EL(&-O;G1E;G1S"B,M+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2T*"@IF=6YC=&EO;B!!0T-%4U-?07!P;&EC871I;VX@>PH*04-#15-3
M7T%P<&QI8V%T:6]N7S(@(",C(#$P+C(N,RXR(`I!0T-%4U-?07!P;&EC871I
M;VY?,R`@(R,@,3`N,BXS+C,@"D%#0T534U]!<'!L:6-A=&EO;E\U("`C(R`Q
M,"XR+C,N-2`*04-#15-37T%P<&QI8V%T:6]N7S8@(",C(#$P+C(N,RXV(`I!
M0T-%4U-?07!P;&EC871I;VY?-R`@(R,@,3`N,BXS+C<@"D%#0T534U]!<'!L
M:6-A=&EO;E\X("`C(R`Q,"XR+C,N."`*"GT*"@HC+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC
M(#$P+C(N,RXR(&-H96-K(&9O<B`B<B(@<V5R=FEC90HC+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+0HC($1E<V-R:7!T:6]N(#H*(R!C:&MC;VYF:6<@+2UL:7-T"B,M+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,*9G5N8W1I;VX@04-#15-37T%P<&QI
M8V%T:6]N7S(@>PH*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BH*(R!0<F]C97-S:6YG(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BH*"@IC:&MC;VYF:6<@+2UL:7-T('QG<F5P(&]N('QG<F5P
M("UV(#,Z;V9F?"!<"B`@("`@("`@("`@(&%W:R`G("]R8W`@+R`@('L@<')I
M;G0@)#`@?0H@("`@("`@("`@("`@("`@("`O<FQO9VEN+R![<')I;G0@)#!]
M"B`@("`@("`@("`@("`@("`@("]R96US:"\@('MP<FEN="`D,'T*("`@("`@
M("`@("`@("`@("`@+W)S:"\@("`@>W!R:6YT("0P?2<@/B`D>W=O<FM$25)]
M+T%#0T534U].971W;W)K7S$N='AT"@IC:&LQ/20H8V%T("1[=V]R:T1)4GTO
M04-#15-37TYE='=O<FM?,2YT>'0@,CX@+V1E=B]N=6QL?'=C("UL*0H*"B,J
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G
M(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)
M3E]#3T1%/2(P,S4P(@H*:68@*"@@(B1C:&LQ(B`^/2`Q("DI.PIT:&5N"@H@
M("!%4E)/4E]#3T1%/2(Q(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T52
M4D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO
M=70*"F5L<V4*"@H@("!%4E)/4E]#3T1%/2(P(@H@("!P<FEN=&8@(B1[34%)
M3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?0V]D92YO=70*"@IF:0H*"B,M+2TM($%#0T534U]!<'!L:6-A=&EO
M;E\R("@P,S4P*2`M+2TM(PH*96-H;R`B0$`M+2!35$%25%\P,S4P7S`P,2`M
M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B
M(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H@("`@(&EF(%L@
M+64@)'MW;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\Q+G1X="!=.PH@("`@('1H
M96X*("`@("`@("!C870@)'MW;W)K1$E2?2]!0T-%4U-?3F5T=V]R:U\Q+G1X
M="`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H@("`@(&9I"@IE
M8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(D!`+2T@14Y$141?,#,U,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)2
M3U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],
M;V<N;W5T"@H*?0H*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@,3`N,BXS+C,@8VAE8VL@
M9F]R(")A=&0B('-E<G9I8V4*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R!$97-C<FEP=&EO
M;B`Z"B,@8VAK8V]N9FEG("TM;&ES=`HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+0HC"F9U;F-T:6]N($%#0T534U]!<'!L:6-A=&EO;E\S('L*"B,J
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')O8V5S<VEN
M9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"@H*
M8VAK8V]N9FEG("TM;&ES="!\9W)E<"!>871D('P@7`H@("`@("`@("`@("!A
M=VL@("=[(&EF("@@)#4@/3T@(C,Z;VXB('Q\("0W(#T]("(U.F]N(B`I('!R
M:6YT("0P?2<@/B1[=V]R:T1)4GTO04-#15-37T%P<%\S+G1X=`H*8VAK,3TD
M*&-A="`D>W=O<FM$25)]+T%#0T534U]!<'!?,RYT>'0@,CX@+V1E=B]N=6QL
M?'=C("UL*0H*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M"B,@4')I;G0@3&]G(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BH*34%)3E]#3T1%/2(P,S8P(@H*"FEF("@H("(D8VAK,2(@/CT@
M,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!
M24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27T-O9&4N;W5T"@IE;'-E"@H*("`@15)23U)?0T]$13TB,"(*("`@
M<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@H*9FD*"@HC+2TM+2!!0T-%
M4U-?07!P;&EC871I;VY?,R`H,#,V,"D@+2TM+2,*"F5C:&\@(D!`+2T@4U1!
M4E1?,#,V,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO
M9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U
M=`H*("`@("!I9B!;("UE("1[=V]R:T1)4GTO04-#15-37T%P<%\S+G1X="!=
M.PH@("`@('1H96X*("`@("`@("!C870@)'MW;W)K1$E2?2]!0T-%4U-?07!P
M7S,N='AT(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@
M9FD*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*
M96-H;R`B0$`M+2!%3D1%1%\P,S8P7S`P,2`M+4!`(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-
M4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*"@I]"@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC(#$P+C(N,RXU($-H
M96-K(&9O<B!N;W0@=7-I;F<@1&5F875L="!33DU0(&-O;6UU:71Y(&YA;64*
M(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,@+V5T8R]S;FUP+W-N
M;7!D+F-O;F8*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*"F9U;F-T:6]N($%#0T534U]!<'!L
M:6-A=&EO;E\U('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ"@IC:&MC;VYF:6<@+2UL:7-T('QG<F5P('-N;7`@?"!<
M"B`@("`@("`@("`@(&%W:R`@)WL@:68@*"`D-2`]/2`B,SIO;B(@?'P@)#<@
M/3T@(C4Z;VXB("D@<')I;G0@)#!])R`^)'MW;W)K1$E2?2]!0T-%4U-?07!P
M7S0N='AT"@IC:&LQ/20H8V%T("1[=V]R:T1)4GTO04-#15-37T%P<%\T+G1X
M="`R/B`O9&5V+VYU;&Q\=V,@+6PI"@H*+V)I;B]C870@+V5T8R]S;FUP+W-N
M;7!D+F-O;F9\9W)E<"`M:2!P=6)L:6,@?&=R97`@+78@7B,@/B`D>W=O<FM$
M25)]+T%#0T534U]!<'!?-2YT>'0*"F-H:S(])"AC870@)'MW;W)K1$E2?2]!
M0T-%4U-?07!P7S4N='AT(#(^("]D978O;G5L;'QW8R`M;"D*"@H*(RHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<FEN="!,;V<@4W1E
M<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@I-04E.7T-/
M1$4](C`S-S`B"@II9B`H*"`B)&-H:S$B(#X](#$@*2D@)B8@*"@@(B1C:&LR
M(B`^/3$@*2D["G1H96X*"B`@($524D]27T-/1$4](C$B"B`@('!R:6YT9B`B
M)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E]#;V1E+F]U=`H*96QS90H*("`@15)23U)?0T]$13TB,"(*
M("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IF:0H*(RTM+2T@04-#
M15-37T%P<&QI8V%T:6]N7S4@*#`S-S`I("TM+2TC"@H*"F5C:&\@(D!`+2T@
M4U1!4E1?,#,W,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G
M+F]U=`H*"B`@("`@("!I9B!;("UE("1[=V]R:T1)4GTO04-#15-37T%P<%\T
M+G1X="!=.PH@("`@("`@=&AE;@H@("`@("`@("`@+V)I;B]C870@)'MW;W)K
M1$E2?2]!0T-%4U-?07!P7S0N='AT(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!
M35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`S-S!?,#`Q("TM
M0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@
M/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*96-H;R`B0$`M
M+2!35$%25%\P,S<P7S`P,B`M+4!`(B`^/B`D>W=O<FM$25)]+U-!35-?15)2
M3U)?3&]G+F]U=`IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],
M;V<N;W5T"@H*("`@("`@(&EF(%L@+64@)'MW;W)K1$E2?2]!0T-%4U-?07!P
M7S4N='AT(%T["B`@("`@("!T:&5N"B`@("`@("`@("`O8FEN+V-A="`D>W=O
M<FM$25)]+T%#0T534U]!<'!?-2YT>'0@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*("`@("`@(&9I"@IE8VAO("(B(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`+2T@14Y$141?,#,W,%\P,#(@
M+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B
M(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*"@I]"@H*"@HC
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+0HC(#$P+C(N,RXV(&-H96-K(&9O<B`B<G!C(B!S97)V
M:6-E"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I;VX@.@HC(&-K96-K(&9O
M<B!E86-H(&9I;&5S(&EN("(O971C+WAI;F5T9"YD+PHC+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+0HC"F9U;F-T:6]N($%#0T534U]!<'!L:6-A=&EO
M;E\V('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@
M4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ"@I)1E,](@HB"@IF;W(@<W9C(&EN("0H;',@+V5T8R]X:6YE=&0N
M9"\I"F1O"@H@("`@9FEL96YA;64](B]E=&,O>&EN971D+F0O(B1S=F,*("`@
M('-T871U<STD*&-A="`D9FEL96YA;65\9W)E<"`M=B!>)'QG<F5P("UV(%XC
M?&=R97`@<G!C?'=C("UL*0H*("`@(&EF("@H("(D<W1A='5S(B`^/2`Q("DI
M.PH@("`@=&AE;@H@("`@("`@(V5C:&\@(BTM+2TM+2TM+2TM+2TM+2TM+2(@
M("`@("`@("`@("`@("`@("`@("`@(#X^("1[=V]R:T1)4GTO04-#15-37T%P
M<%\V+G1X=`H@("`@("`@<')I;G1F("(D9FEL96YA;64@7&XB("`@("`@("`@
M("`@("`@("`@("`@("`@("`@(#X^("1[=V]R:T1)4GTO04-#15-37T%P<%\V
M+G1X=`H@("`@("`@8V%T("]E=&,O>&EN971D+F0O)'-V8WQG<F5P("UV(%XD
M?&=R97`@+78@7B-\9W)E<"!R<&,@,CX@+V1E=B]N=6QL("`@("`@("`@(#X^
M("1[=V]R:T1)4GTO04-#15-37T%P<%\V+G1X=`H@("`@9FD*"F1O;F4*"DE&
M4STB("(*"F-H:S$])"AC870@)'MW;W)K1$E2?2]!0T-%4U-?07!P7S8N='AT
M(#(^("]D978O;G5L;"!\=V,@+6PI"@HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*@HC(%!R:6YT($QO9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"DU!24Y?0T]$13TB,#,Y,"(*"FEF("@H
M("(D8VAK,2(@/CT@,2`I*3L*=&AE;@H*("`@15)23U)?0T]$13TB,2(*("`@
M<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@IE;'-E"@H*("`@15)23U)?
M0T]$13TB,"(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%
M?2!<;B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N;W5T"@H*9FD*
M"@HC+2TM+2!!0T-%4U-?07!P;&EC871I;VY?-B`H,#,Y,"D@+2TM+2,*"F5C
M:&\@(D!`+2T@4U1!4E1?,#,Y,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`H*("`@("!I9B!;("UE("1[=V]R:T1)4GTO04-#15-3
M7T%P<%\V+G1X="!=.PH@("`@('1H96X*("`@("`@("!C870@)'MW;W)K1$E2
M?2]!0T-%4U-?07!P7S8N='AT(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],
M;V<N;W5T"B`@("`@9FD*"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*96-H;R`B0$`M+2!%3D1%1%\P,SDP7S`P,2`M+4!`(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27TQO9RYO=70*"@I]"@H*"B,M+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M"B,@,3`N,BXS+C<@8VAE8VL@9F]R(")N='`B('-E<G9I8V4*(RTM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2T*(R!$97-C<FEP=&EO;B`Z"B,@8VAK8V]N9FEG("TM;&ES=`HC+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC"F9U;F-T:6]N($%#0T534U]!
M<'!L:6-A=&EO;E\W('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ"@H*8VAK8V]N9FEG("TM;&ES="!\9W)E<"!>;G1P
M('P@7`H@("`@("`@("`@("!A=VL@("=[(&EF("@@)#4@/3T@(C,Z;V9F(B!\
M?"`D-R`]/2`B-3IO9F8B("D@<')I;G0@)#!])R`^)'MW;W)K1$E2?2]!0T-%
M4U-?07!P7S<N='AT"@IC:&LQ/20H8V%T("1[=V]R:T1)4GTO04-#15-37T%P
M<%\W+G1X="`R/B`O9&5V+VYU;&Q\=V,@+6PI"@H*(RHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<FEN="!,;V<@4W1E<`HC*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@I-04E.7T-/1$4](C`T,#`B
M"@II9B`H*"`B)&-H:S$B(#X](#$@*2D["G1H96X*"B`@($524D]27T-/1$4]
M(C$B"B`@('!R:6YT9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB
M(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*96QS90H*"B`@
M($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.7T-/1$5]?"1[15)2
M3U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U
M=`H*"F9I"@H*(RTM+2T@04-#15-37T%P<&QI8V%T:6]N7S<@*#`T,#`I("TM
M+2TC"@IE8VAO(")`0"TM(%-405)47S`T,#!?,#`Q("TM0$`B(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*"B`@("`@:68@6R`M92`D>W=O<FM$25)]
M+T%#0T534U]!<'!?-RYT>'0@73L*("`@("!T:&5N"B`@("`@("`@8V%T("1[
M=V]R:T1)4GTO04-#15-37T%P<%\W+G1X="`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`H@("`@(&9I"@IE8VAO("(B(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`+2T@14Y$141?,#0P,%\P,#$@
M+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B
M(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^
M("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H*?0H*"@H*(RTM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2T*(R`Q,"XR+C,N.'XQ,B!C:&5C:R!F;W(@(FAT='!D(B!S97)V
M:6-E"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I;VX@.@HC(&-H:V-O;F9I
M9R`M+6QI<W0*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(PIF=6YC
M=&EO;B!!0T-%4U-?07!P;&EC871I;VY?."!["@HC*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@H*"B-C:&MC;VYF:6<@+2UL
M:7-T('QG<F5P(%YH='1P9"!\(%P*(R`@("`@("`@("`@87=K("`G>R!I9B`H
M("0U(#T]("(S.F]N(B!\?"`D-R`]/2`B-3IO;B(@*2!P<FEN="`D,'TG(#XD
M>W=O<FM$25)]+T%#0T534U]!<'!?."YT>'0*"D%P<&QI8V%T:6]N7S(P7V%P
M86-H95]H;VUE/20H<',@+65F?&=R97`@+6D@:'1T<&1\9W)E<"`M=B!G<F5P
M?&=R97`@+78@:'!S;6A\(%P*("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@(&%W:R`M1B`B+60B("=[<')I;G0@)#%])WQA=VL@)WMP
M<FEN="`D3D9])WP*("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@('-O<G0@+75\:&5A9"`M,7QA=VL@)WMP<FEN="`D,"(@+59\9W)E
M<"!(5%101%]23T]4(GTG?'-H("TI"@I!<'!L:6-A=&EO;E\R,%]A<&%C:&5?
M8V]N9CTD*&5C:&\@)$%P<&QI8V%T:6]N7S(P7V%P86-H95]H;VUE?'-E9"`G
M<R\B+R]G)WQA=VL@+48@(CTB("=[<')I;G0@)#(B+V-O;F8O:'1T<&0N8V]N
M9B(@?2<I"@HC96-H;R`D07!P;&EC871I;VY?,C!?87!A8VAE7V-O;F8*"G!S
M("UE9GQG<F5P(&AT='!D('QG<F5P("UV(&=R97`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`^("1[=V]R:T1)4GTO04-#15-37T%P<%\X+G1X=`H*
M"D%#0T534U]!<'!?.#TD*&-A="`D>W=O<FM$25)]+T%#0T534U]!<'!?."YT
M>'0@?'=C("UL*0H*:68@*"@@)$%#0T534U]!<'!?."`^/2`Q("DI(#L*"B`@
M=&AE;@H*("!C870@)$%P<&QI8V%T:6]N7S(P7V%P86-H95]C;VYF('QG<F5P
M($EN9&5X<WQG<F5P("UV(%XC("`@("`@(#X@)'MW;W)K1$E2?2]!0T-%4U-?
M07!P7SDN='AT"B`@8V%T("1!<'!L:6-A=&EO;E\R,%]A<&%C:&5?8V]N9B!\
M9W)E<"!>57-E<B!\87=K("=[<')I;G0@)#)])R`^("1[=V]R:T1)4GTO04-#
M15-37T%P<%\Q,"YT>'0*("!C870@)$%P<&QI8V%T:6]N7S(P7V%P86-H95]C
M;VYF('QG<F5P(%Y'<F]U<'QA=VL@)WMP<FEN="`D,GTG(#X@)'MW;W)K1$E2
M?2]!0T-%4U-?07!P7S$Q+G1X=`H@(&-A="`D07!P;&EC871I;VY?,C!?87!A
M8VAE7V-O;F8@?&=R97`@7E-E<G9E<E1O:V5N<R`@("`@("`@("`@/B`D>W=O
M<FM$25)]+T%#0T534U]!<'!?,3(N='AT"@IF:0H*"F-H:S$])"AC870@)'MW
M;W)K1$E2?2]!0T-%4U-?07!P7S@N='AT(#(^("]D978O;G5L;'QW8R`M;"D*
M8VAK,CTD*&-A="`D>W=O<FM$25)]+T%#0T534U]!<'!?.2YT>'0@,CX@+V1E
M=B]N=6QL?'=C("UL*0IC:&LS/20H8V%T("1[=V]R:T1)4GTO04-#15-37T%P
M<%\Q,"YT>'0@,CX@+V1E=B]N=6QL?'=C("UL*0IC:&LT/20H8V%T("1[=V]R
M:T1)4GTO04-#15-37T%P<%\Q,2YT>'0@,CX@+V1E=B]N=6QL?'=C("UL*0IC
M:&LU/20H8V%T("1[=V]R:T1)4GTO04-#15-37T%P<%\Q,BYT>'0@,CX@+V1E
M=B]N=6QL?'=C("UL*0H*"@HC07!P;&EC871I;VY?,C`])"AC870@(B1!<'!L
M:6-A=&EO;E\R,%]A<&%C:&5?8V]N9B)\9W)E<"`M=B!>)'QG<F5P("UV(%XC
M?&=R97`@7D1O8W5M96YT4F]O='P@7`HC("`@("`@("`@("`@("`@("`@("`@
M("`@("!A=VL@+48@(D1O8W5M96YT4F]O="`B("=[<')I;G0@)#)])WQS960@
M)W,O(B\O9R=\(%P*(R`@("`@("`@("`@("`@("`@("`@("`@("`@87=K("U&
M("(O(B`G>W!R:6YT("1.1GTG?'-E9"`G<R\@+R]G)RD*"B-E8VAO("1!<'!L
M:6-A=&EO;E\R,%]A<&%C:&5?8V]N9@H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BH*(R!0<FEN="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@I-04E.7T-/1$4](C`T,3`B"@II9B`H
M*"`B)&-H:S$B(#X](#$@*2D@)B8@*"@@(B1C:&LR(B`^/2`Q("DI.PIT:&5N
M"@H@("!%4E)/4E]#3T1%/2(Q(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD
M>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D
M92YO=70*"F5L<V4*"@H@("!%4E)/4E]#3T1%/2(P(@H@("!P<FEN=&8@(B1[
M34%)3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!
M35-?15)23U)?0V]D92YO=70*"@IF:0H*34%)3E]#3T1%/2(P-#(P(@H*:68@
M*"@@(B1C:&LQ(B`^/2`Q("DI.PIT:&5N"B`@(&EF("!;(&!C870@)'MW;W)K
M1$E2?2]!0T-%4U-?07!P7S$P+G1X='QS960@)W,O("\O9R=@("$](")A<&%C
M:&4B(%T@?'P@(%P*("`@("`@(%L@8&-A="`D>W=O<FM$25)]+T%#0T534U]!
M<'!?,3$N='AT?'-E9"`G<R\@+R]G)V`@(3T@(F%P86-H92(@73L*("`@=&AE
M;@H*("`@("`@15)23U)?0T]$13TB,2(*("`@("`@<')I;G1F("(D>TU!24Y?
M0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27T-O9&4N;W5T"@H@("!E;'-E"B`@("`@($524D]27T-/1$4](C`B"B`@
M("`@('!R:6YT9B`B)'M-04E.7T-/1$5]?"1[15)23U)?0T]$17T@7&XB(#X^
M("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H@("!F:0H*96QS90H*
M"B`@($524D]27T-/1$4](C`B"B`@('!R:6YT9B`B)'M-04E.7T-/1$5]?"1[
M15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E
M+F]U=`H*9FD*"@I-04E.7T-/1$4](C`T-3`B"@II9B`H*"`B)&-H:S$B(#X]
M(#$@*2D@)B8@*"@@(B1C:&LU(B`^/2`Q("DI.PIT:&5N"@H@("!%4E)/4E]#
M3T1%/2(Q(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5]
M(%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D92YO=70*"F5L<V4*
M"@H@("!%4E)/4E]#3T1%/2(P(@H@("!P<FEN=&8@(B1[34%)3E]#3T1%?7PD
M>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?0V]D
M92YO=70*"F9I"@HC+2TM+2!!0T-%4U-?07!P;&EC871I;VY?."`H,#0Q,'XP
M-#4P*2`M+2TM(PH*96-H;R`B0$`M+2!35$%25%\P-#$P7S`P,2`M+4!`(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO("(B(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@H@("`@(&EF(%L@+64@)'MW
M;W)K1$E2?2]!0T-%4U-?07!P7SDN='AT(%T["B`@("`@=&AE;@H@("`@("`@
M(&-A="`D>W=O<FM$25)]+T%#0T534U]!<'!?.2YT>'0@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*("`@("!F:0H*96-H;R`B(B`^/B`D>W=O
M<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`T
M,3!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T
M"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"F5C
M:&\@(D!`+2T@4U1!4E1?,#0R,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`H*("`@("!I9B!;("UE("1[=V]R:T1)4GTO04-#15-3
M7T%P<%\Q,"YT>'0@73L*("`@("!T:&5N"B`@("`@("`@8V%T("1[=V]R:T1)
M4GTO04-#15-37T%P<%\Q,"YT>'0@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*("`@("`@("!C870@)'MW;W)K1$E2?2]!0T-%4U-?07!P7S$Q
M+G1X="`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H@("`@(&9I
M"@IE8VAO("(B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C
M:&\@(D!`+2T@14Y$141?,#0R,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]3
M04U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`H*"B-E8VAO(")`0"TM(%-405)47S`T,S!?,#`Q("TM
M0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B-E8VAO("(B
M(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@HC("`@("!I9B!;
M("UE("1[=V]R:T1)4GTO04-#15-37T%P<%\Y+G1X="!=.PHC("`@("!T:&5N
M"B,@("`@("`@8V%T("1[=V]R:T1)4GTO04-#15-37T%P<%\W+G1X="`^/B`D
M>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`HC("`@("!F:0H*(V5C:&\@
M(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*(V5C:&\@(D!`
M+2T@14Y$141?,#0S,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T52
M4D]27TQO9RYO=70*(V5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7TQO9RYO=70*"B-E8VAO(")`0"TM(%-405)47S`T-#!?,#`Q("TM0$`B(#X^
M("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B-E8VAO("(B(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"@HC("`@("!I9B!;("UE("1[
M=V]R:T1)4GTO04-#15-37T%P<%\Y+G1X="!=.PHC("`@("!T:&5N"B,@("`@
M("`@8V%T("1[=V]R:T1)4GTO04-#15-37T%P<%\W+G1X="`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`HC("`@("!F:0H*(V5C:&\@(B(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*(V5C:&\@(D!`+2T@14Y$
M141?,#0T,%\P,#$@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO
M9RYO=70*(V5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*"F5C:&\@(D!`+2T@4U1!4E1?,#0U,%\P,#$@+2U`0"(@/CX@)'MW;W)K
M1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`H*("`@("!I9B!;("UE("1[=V]R:T1)4GTO
M04-#15-37T%P<%\Q,BYT>'0@73L*("`@("!T:&5N"B`@("`@("`@8V%T("1[
M=V]R:T1)4GTO04-#15-37T%P<%\Q,BYT>'0@/CX@)'MW;W)K1$E2?2]304U3
M7T524D]27TQO9RYO=70*("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`T-3!?,#`Q
M("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@
M(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@I]"@H*"B,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C"B,@,3$N,RXQ(%)%34]415]7;W)K"B,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+0HC($U!24X@0V]D92!\($9U;F-T:6]N($YA
M;64@("`@("`@("!\($1E<V-R:7!T:6]N"B,M+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R`@("`P
M-#@P("`@?"!214U/5$5?5V]R:U\Q("`@("`@("`@?"`Q,2XR+C$N,B!C:V5C
M:R!F;W(@;65S9R!V86QU92`B3B(*(R`@("`P-#DP("`@?"!214U/5$5?5V]R
M:U\R("`@("`@("`@?"`Q,2XS+C$N,2!C:&5C:R!F;W(@+G)H;W-T<R!F:6QE
M<RP@;F]T("`B*R(*(R`@("`P-3`P("`@?"!214U/5$5?5V]R:U\S("`@("`@
M("`@?"`Q,2XS+C$N,B!C:&5C:R!F;W(@+GAH;W-T(&9I;&5S+"!N;W0@("(K
M(@HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM"@IF=6YC=&EO;B!214U/5$5?5V]R:R!["@I214U/
M5$5?5V]R:U\Q("`C(R`Q,2XR+C$N,0I214U/5$5?5V]R:U\R("`C(R`Q,2XS
M+C$N,0I214U/5$5?5V]R:U\S("`C(R`Q,2XS+C$N,@H*"GT*"@HC+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+0HC(#$Q+C(N,BXQ(&-H96-K(&9O<B`B;65S9R(@=F%L=64@:7,@
M3D\@:6X@+V5T8R]P<F]F:6QE"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@1&5S8W)I<'1I
M;VX@.@HC(&-H96-K(&9O<B!M97-G("!C;VUM86YD(')E<W5L="`F("]E=&,O
M<')O9FEL92=S(&-O;G1E;G1S"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@IF=6YC=&EO;B!2
M14U/5$5?5V]R:U\Q('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ"@H*:68@6R`B)%)E;6]T95\Q(B!=("8F("@H("(D
M4F5M;W1E7S$B(#X](#$@*2D["G1H96X*"B`@(&1U;6UY/6%A"@IE;'-E"@H@
M("`O=7-R+V)I;B]M97-G?&%W:R`G>W!R:6YT("(P,#%\(B0P?2<@(#X^("1[
M=V]R:T1)4GTO04-#15-37U)E;6]T95\Q+G1X=`H*("`@:68@6R`M9B`O971C
M+W!R;V9I;&4@73L*("`@=&AE;@H*("`@("`@4F5M;W1E7S$])"AC870@+V5T
M8R]P<F]F:6QE?&=R97`@(FUE<V<@;B)\=V,@+6PI"@H@("`@("!I9B!;("(D
M4F5M;W1E7S$B(%T@)B8@*"@@(B1296UO=&5?,2(@/CT@,2`I*3L*("`@("`@
M=&AE;@H*("`@("`@("`@9'5M;7D]86$*"B`@("`@(&5L<V4*"B`@("`@("`@
M(&-A="`O971C+W!R;V9I;&5\9W)E<"`B;65S9R!N(GQA=VL@)WMP<FEN="`B
M,#`R?"(D,'TG(#X^("1[=V]R:T1)4GTO04-#15-37U)E;6]T95\Q+G1X=`H*
M("`@("`@9FD*"B`@(&5L<V4*"B`@("`@<')I;G0@(B]E=&,O<')O9FEL92!F
M:6QE(&YO="!F;W5N9"XB(#X^("1[=V]R:T1)4GTO04-#15-37U)E;6]T95\Q
M+G1X=`H*("`@9FD*9FD*"@H*4F5M;W1E7S$])"AC870@)'MW;W)K1$E2?2]!
M0T-%4U-?4F5M;W1E7S$N='AT(#(^("]D978O;G5L;'QW8R`M;"D*"B,J*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I;G0@3&]G(%-T
M97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*34%)3E]#
M3T1%/2(P-#@P(@H*:68@*"@@(B1296UO=&5?,2(@/CT@,2`I*3L*=&AE;@H*
M("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!24Y?0T]$17U\)'M%
M4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27T-O9&4N
M;W5T"@IE;'-E"@H@("!%4E)/4E]#3T1%/2(P(@H@("!P<FEN=&8@(B1[34%)
M3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?0V]D92YO=70*"F9I"@H*(RTM+2T@4D5-3U1%7U=O<FM?,2`H,#0X
M,"D@+2TM+2,*"F5C:&\@(D!`+2T@4U1!4E1?,#0X,%\P,#$@+2U`0"(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O
M<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*("`@("`@(&EF(%L@+64@)'MW
M;W)K1$E2?2]!0T-%4U-?4F5M;W1E7S$N='AT(%T["B`@("`@("!T:&5N"B`@
M("`@("`@("`O8FEN+V-A="`D>W=O<FM$25)]+T%#0T534U]296UO=&5?,2YT
M>'1\9W)E<"!>,#`Q?&%W:R`M1B`B?"(@)WMP<FEN="`D,GTG(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.
M1$5$7S`T.#!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],
M;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*"@IE8VAO(")`0"TM(%-405)47S`T.#!?,#`R("TM0$`B(#X^("1[=V]R
M:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*"@H@("`@("`@:68@6R`M92`D>W=O<FM$
M25)]+T%#0T534U]296UO=&5?,2YT>'0@73L*("`@("`@('1H96X*("`@("`@
M("`@("]B:6XO8V%T("1[=V]R:T1)4GTO04-#15-37U)E;6]T95\Q+G1X='QG
M<F5P(%XP,#)\87=K("U&(")\(B`G>W!R:6YT("0R?2<@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27TQO9RYO=70*("`@("`@(&9I"@IE8VAO("(B(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(D!`+2T@14Y$141?
M,#0X,%\P,#(@+2U`0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO
M=70*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*
M"@I]"@H*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@,3$N,RXQ+C$@8VAE8VL@9F]R("(N
M<FAO<W1S(B!I;B!A8V-O=6YT(&1I<F5C=&]R>0HC+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+0HC
M($1E<V-R:7!T:6]N(#H*(R!C:&5C:R!F;W(@(BLB(&EN("]E=&,O:&]S=',N
M97%U:78@)B`N<FAO<W1S"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@IF=6YC=&EO;B!214U/
M5$5?5V]R:U\R('L*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ"B,@4')O8V5S<VEN9R!3=&5P"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ"@II9B!;("UE("]E=&,O:&]S=',N97%U:78@73L*=&AE
M;@H*("`@(%=O<FM?,3TD*"]B:6XO8V%T("]E=&,O:&]S=',N97%U:79\9W)E
M<"`B*R)\=V,@+6PI"@H@("`@:68@6R`B)%=O<FM?,2(@72`F)B`H*"`D5V]R
M:U\Q(#X](#$@*2D["B`@("!T:&5N"B`@("`@("`@+V)I;B]C870@+V5T8R]H
M;W-T<RYE<75I=GQA=VL@)WMP<FEN="`B,#`Q?"(D,'TG(#X^("1[=V]R:T1)
M4GTO4D5-3U1%7U=O<FM?,2YT>'0*("`@(&9I"@IF:0H*:68@6R`M92`O971C
M+W!A<W-W9"!=.PIT:&5N"@H@("`@8V%T("]E=&,O<&%S<W=D?&%W:R`M1B`B
M.B(@)WMP<FEN="`D-GTG?'-O<G1\<V]R="`M=7QW:&EL92!R96%D"B`@("!D
M;PH*("`@("`@("`@5V]R:U\Q/21215!,60H*("`@("`@("`@:68@6R`M9B`B
M)%=O<FM?,2\N<FAO<W1S(B!=.PH@("`@("`@("!T:&5N"@H@("`@("`@("`@
M("`O8FEN+V-A="`B)%=O<FM?,2\N<FAO<W1S(GQG<F5P("(K(GQW8R`M;'P@
M7`H@("`@("`@("`@("!A=VL@+78@9FEL93TB)%=O<FM?,2\N<FAO<W1S(B`G
M>VEF("@D,2`^/2`Q*2!P<FEN="`B+V)I;B]C870@(F9I;&4B?&=R97`@*R)]
M)WP@7`H@("`@("`@("`@("`@("`@("`@<V@@+7QA=VL@+78@9FEL93TB)%=O
M<FM?,2\N<FAO<W1S(B`G>R!P<FEN="`B,#`R?")F:6QE"B`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M('!R:6YT("(P,#)\(B0P(EQN(B!])R`@/CX@)'MW;W)K1$E2?2]214U/5$5?
M5V]R:U\Q+G1X=`H*("`@("`@("`@9FD*"B`@("!D;VYE"@IE;'-E"@H@("`@
M('!R:6YT("(O971C+W!A<W-W9"!F:6QE(&YO="!F;W5N9"XB(#X^("1[=V]R
M:T1)4GTO4D5-3U1%7U=O<FM?,2YT>'0*"F9I"@H*5V]R:U\Q/20H8V%T("1[
M=V]R:T1)4GTO4D5-3U1%7U=O<FM?,2YT>'0@,CX@+V1E=B]N=6QL?'=C("UL
M*0H*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BH*(R!0<FEN
M="!,;V<@4W1E<`HC*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*@I-04E.7T-/1$4](C`T.3`B"@II9B`H*"`B)%=O<FM?,2(@/CT@,2`I*3L*
M=&AE;@H*("`@15)23U)?0T]$13TB,2(*("`@<')I;G1F("(D>TU!24Y?0T]$
M17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2?2]304U37T524D]2
M7T-O9&4N;W5T"@IE;'-E"@H@("!%4E)/4E]#3T1%/2(P(@H@("!P<FEN=&8@
M(B1[34%)3E]#3T1%?7PD>T524D]27T-/1$5](%QN(B`^/B`D>W=O<FM$25)]
M+U-!35-?15)23U)?0V]D92YO=70*"F9I"@H*(RTM+2T@4D5-3U1%7U=O<FM?
M,B`H,#0Y,"D@+2TM+2,*"F5C:&\@(D!`+2T@4U1!4E1?,#0Y,%\P,#$@+2U`
M0"(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^
M/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`H*"B`@("`@("!I9B!;
M("UE("1[=V]R:T1)4GTO4D5-3U1%7U=O<FM?,2YT>'0@73L*("`@("`@('1H
M96X*("`@("`@("`@("]B:6XO8V%T("1[=V]R:T1)4GTO4D5-3U1%7U=O<FM?
M,2YT>'1\9W)E<"!>,#`Q?&%W:R`M1B`B?"(@)WMP<FEN="`D,GTG(#X^("1[
M=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B
M(B`^/B`D>W=O<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM
M($5.1$5$7S`T.3!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E],;V<N;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO
M9RYO=70*"F5C:&\@(D!`+2T@4U1!4E1?,#0Y,%\P,#(@+2U`0"(@/CX@)'MW
M;W)K1$E2?2]304U37T524D]27TQO9RYO=70*96-H;R`B(B`^/B`D>W=O<FM$
M25)]+U-!35-?15)23U)?3&]G+F]U=`H*"B`@("`@("!I9B!;("UE("1[=V]R
M:T1)4GTO4D5-3U1%7U=O<FM?,2YT>'0@73L*("`@("`@('1H96X*("`@("`@
M("`@("]B:6XO8V%T("1[=V]R:T1)4GTO4D5-3U1%7U=O<FM?,2YT>'1\9W)E
M<"!>,#`R?&%W:R`M1B`B?"(@)WMP<FEN="`D,GTG(#X^("1[=V]R:T1)4GTO
M4T%-4U]%4E)/4E],;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O
M<FM$25)]+U-!35-?15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`T
M.3!?,#`R("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T
M"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*
M?0H*"B,M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM"B,@,3$N,RXQ+C(@8VAE8VL@(BLB(&EN("YX
M:&]S=`HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+0HC($1E<V-R:7!T:6]N(#H*(PHC+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+0H*9G5N8W1I;VX@4D5-3U1%7U=O<FM?,R!["@HC*BHJ*BHJ*BHJ
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@HC(%!R;V-E<W-I;F<@4W1E<`HC
M*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*@H*:68@6R`M92`O
M971C+W!A<W-W9"!=.PIT:&5N"@H@("`@8V%T("]E=&,O<&%S<W=D?&%W:R`M
M1B`B.B(@)WMP<FEN="`D-GTG?'-O<G1\<V]R="`M=7QW:&EL92!R96%D"B`@
M("!D;PH*("`@("`@("`@5V]R:U\R/21215!,60H*("`@("`@("`@2493/2(L
M(@H@("`@("`@("!&24Q%/2(N<')O9FEL92PN8W-H<F,L+FMS:')C+"YL;V=I
M;BPN8F%S:%]P<F]F:6QE+"YB87-H<F,L+F)A<VA?;&]G:6XL+GAI;FET<F,L
M+GAS97-S:6]N(@H*("`@("`@("`@9F]R('9F:6QE(&EN("1&24Q%"B`@("`@
M("`@(&1O"@H@("`@("`@("`@("!I9B!;("UF("(D5V]R:U\R+R1V9FEL92(@
M73L*("`@("`@("`@("`@=&AE;@H*("`@("`@("`@("`@("`@+V)I;B]C870@
M(B17;W)K7S(O)'9F:6QE(GQG<F5P(")X:&]S="`K(GQW8R`M;'P@7`H@("`@
M("`@("`@("`@("!A=VL@+78@9FEL93TB)%=O<FM?,B\D=F9I;&4B("=[:68@
M*"0Q(#X](#$I('!R:6YT("(O8FEN+V-A="`B9FEL97TG?"!<"B`@("`@("`@
M("`@("`@("`@("`@("!S:"`M?&=R97`@(GAH;W-T("LB?&%W:R`M=B!F:6QE
M/2(D5V]R:U\R+R1V9FEL92`B("=[('!R:6YT(&9I;&4*("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@<')I;G0@)#`B7&XB('TG("`^/B`D>W=O<FM$
M25)]+U)%34]415]7;W)K7S(N='AT"@H@("`@("`@("`@("!F:0H*("`@("`@
M("`@9&]N90H@("`@("`@("!)1E,](B`B"@H@("`@9&]N90H*96QS90H*("`@
M("!P<FEN="`B+V5T8R]P87-S=V0@9FEL92!N;W0@9F]U;F0N(B`^/B`D>W=O
M<FM$25)]+U)%34]415]7;W)K7S(N='AT"@IF:0H*"E=O<FM?,CTD*&-A="`D
M>W=O<FM$25)]+U)%34]415]7;W)K7S(N='AT(#(^("]D978O;G5L;'QW8R`M
M;"D*"B,J*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ"B,@4')I
M;G0@3&]G(%-T97`*(RHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ*BHJ
M*BH*34%)3E]#3T1%/2(P-3`P(@H*:68@*"@@(B17;W)K7S(B(#X](#$@*2D[
M"G1H96X*"B`@($524D]27T-/1$4](C$B"B`@('!R:6YT9B`B)'M-04E.7T-/
M1$5]?"1[15)23U)?0T]$17T@7&XB(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/
M4E]#;V1E+F]U=`H*96QS90H*("`@15)23U)?0T]$13TB,"(*("`@<')I;G1F
M("(D>TU!24Y?0T]$17U\)'M%4E)/4E]#3T1%?2!<;B(@/CX@)'MW;W)K1$E2
M?2]304U37T524D]27T-O9&4N;W5T"@IF:0H*(T5N9"!F:6QE(&]F(%-!35-?
M15)23U)?0V]D92YO=70*"B-E8VAO(")`0"TM($5.1%]304U37U)%4U5,5"`M
M+4!`(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E]#;V1E+F]U=`H*"B,M+2TM
M(%)%34]415]7;W)K7S,@*#`U,#`I("TM+2TC"@IE8VAO(")`0"TM(%-405)4
M7S`U,#!?,#`Q("TM0$`B(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N
M;W5T"F5C:&\@(B(@/CX@)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*
M"@H@("`@("`@:68@6R`M92`D>W=O<FM$25)]+U)%34]415]7;W)K7S(N='AT
M(%T["B`@("`@("!T:&5N"B`@("`@("`@("`O8FEN+V-A="`D>W=O<FM$25)]
M+U)%34]415]7;W)K7S(N='AT(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],
M;V<N;W5T"B`@("`@("!F:0H*96-H;R`B(B`^/B`D>W=O<FM$25)]+U-!35-?
M15)23U)?3&]G+F]U=`IE8VAO(")`0"TM($5.1$5$7S`U,#!?,#`Q("TM0$`B
M(#X^("1[=V]R:T1)4GTO4T%-4U]%4E)/4E],;V<N;W5T"F5C:&\@(B(@/CX@
M)'MW;W)K1$E2?2]304U37T524D]27TQO9RYO=70*"@H*?0H*"@H*9G5N8W1I
M;VX@3$]'7U-U;6UA<GD@>PH*"B,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C"B,@3&]G9FEL92!-
M97)G90HC(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(PH*"@H@("`@(&-A="`D>W=O<FM$25)]+U-!
M35-?15)23U)?0V]D92YO=70@/CX@)'MO=71$25)]+R1[;W5T1DE,17T*"F5C
M:&\@(B(@/CX@)'MO=71$25)]+R1[;W5T1DE,17T*96-H;R`B0$`M+2!%3D1%
M1%]035]215-53%0@+2U`0"(@/CX@)'MO=71$25)]+R1[;W5T1DE,17T*96-H
M;R`B(B`^/B`D>V]U=$1)4GTO)'MO=71&24Q%?0H*("`@("!C870@)'MW;W)K
M1$E2?2]304U37T524D]27TQO9RYO=70@/CX@)'MO=71$25)]+R1[;W5T1DE,
M17T*"F5C:&\@(B(@/CX@)'MO=71$25)]+R1[;W5T1DE,17T*96-H;R`B(B`^
M/B`D>V]U=$1)4GTO)'MO=71&24Q%?0H*"GT*"@HC(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(PHC
M($UA:6X*(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C(R,C
M(R,C(R,C(R,C(R,C(R,C(R,C(R,*"DQ!3D<]0R`@("`@("`@("`@("`@("`@
M("`@("`@("`@("`@("`@("`@(",C($QA;F=U86=E($5N=B!3971T:6YG"@H*
M(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@4VAE;&P@17AE8W5T92!%;G9I
M<F]M96YT(%9A<FEA8FQE(%-E='1I;F<*(RTM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM"E-!35-?4F5L96%S93TB,C`Q,S`U,34B("`@("`@("`@("`@("`@("`C
M(R!304U3(%!R;V=R86T@=F5R<VEO;B`H(%E965E-341$*0H*4$U?4U1!4E0]
M)"AD871E("(K)5DM)6TM)60@)4@Z)4TZ)5,B*2`@("`C(R!3=&%R="!4:6UE
M(&%S(&9O<FUA="`R,#$R+3`U+3`T(#$U.C0V.C0R"F%$051%/6!D871E("(K
M)5DE;25D(F`*5F5R8F]S93TD,2`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@(R,@1&ES<&QA>2!687(@4V5T=&EN9PIW;W)K1$E2/2]V87(O;W!T
M+W-A;7,O=&5M<"`@("`@("`@("`@("`@(",C(%1E;7`@9FEL92!$:7)E8W1O
M<GD*;W5T1$E2/2]V87(O;W!T+W-A;7,O9&%T82`@("`@("`@("`@("`@("`C
M(R!/=71P=70@9FEL92!$:7)E8W1O<GD*;W5T1DE,13TB:'!L<V%M<U]@:&]S
M=&YA;65@7R1A1$%412YL;V<B("`@("`C(R!/=71P=70@9FEL92!.86UE"E50
M1$%415]424U%/20H9&%T92`B*R59+R5M+R5D("5(.B5-.B53(BD@(",C($-H
M96-K($1A=&4@4V5T=&EN9PI(3U-4/20H:&]S=&YA;64I("`@("`@("`@("`@
M("`@("`@("`@("`@("`C(R!(;W-T;F%M92!3971T:6YG"E9%4E-)3TX])"AU
M;F%M92`M<BD@("`@("`@("`@("`@("`@("`@("`@(",C($]3(%9E<G-I;VX@
M4V5T=&EN9PI-3T1%3#TD*&1M:61E8V]D92`M="`Q('QG<F5P(")0<F]D=6-T
M($YA;64B('QA=VL@+48@(CHB("=[<')I;G1F("0R?2<I("`@("`@("`@(R,@
M36%C:&EN(&UO9&5L(%-E='1I;F<*4V5R:6%L3D\])"AD;6ED96-O9&4@+70@
M,2!\9W)E<"`M:2!S97)I86P@?&%W:R`M1B`B.B(@)WMP<FEN=&8@)#)])RD*
M3U-?3F%M93TD*&-A="`O971C+RIR96QE87-E('QH96%D("TQ*0I+97)N96Q?
M5F5R/20H=6YA;64@+7(I"E9%3D1/4CTD*&1M:61E8V]D92`M="`Q('QG<F5P
M(")-86YU9F%C='5R97(B('QA=VL@+48@(CHB("=[<')I;G0@)#)])WQS960@
M)W,O("\O9R<I"@H*841!5$4]8&1A=&4@(BLE625M)60B8`IA65E963U@9&%T
M92`B*R59(F`*"E1:/4M35"LQ-2`@("`@("`@("`@("`@("`@("`@("`@("`@
M("`@("`@(",C(%EE<W1E<F1A>0IY1$%413U@9&%T92`B*R5B("5D(F`*"E1:
M/4M35"TY("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@("`@(",C($-U
M<G)E;G0@1&%Y"F-$051%/6!D871E("(K)6(@)60B8`IC34].5$@]8&1A=&4@
M(BLE8B)@("`@("`@("`@("`@("`@("`@("`@("`C(R!#=7)R96YT($UO;G1Y
M"B`@(`HC+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2T*(R!3:&5L;"!%>&5C=71E
M($5N=FER;VUE;G0@1&ER96-T;W)Y(%-E='1I;F<*(RTM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM"@H*:68@6UL@+60@(B1W;W)K1$E2(B!=73L*=&AE;@H@("!R
M;2`D>W=O<FM$25)]+RH@(#(^("]D978O;G5L;`IE;'-E"B`@(&UK9&ER("UP
M("1W;W)K1$E2"B`@(&QS("UA;"`D>W=O<FM$25)](`IF:0H*"FEF(%M;("UD
M("(D;W5T1$E2(B!=73L*=&AE;@H*("`@;',@+6QT("1O=71$25(O:'!L<V%M
M<RH@/B`D>W=O<FM$25)]+V9I;&5?8VYT+G1X=`H@("!F:6QE7V-N=#TD*&-A
M="`D>W=O<FM$25)]+V9I;&5?8VYT+G1X='QW8R`M;"D*"B`@(&EF("@H("1F
M:6QE7V-N="`^(#$R("DI.PH@("!T:&5N"B`@("`@(&-A="`M;B`D>W=O<FM$
M25)]+V9I;&5?8VYT+G1X='P@7`H@("`@("`@("`@("`@87=K("=[('-U8B@O
M7B`O+"(B+"0Q*3L@9FEL93TD3D8*("`@("`@("`@("`@("`@("`@("!I9B`H
M)#$@/B`Q,BD@<')I;G1F(")R;2`M9B`B9FEL92!])WQS:"`M"B`@(&9I"@HC
M("`@<FT@)'MO=71$25)]+R1[;W5T1DE,17T@,CX@+V1E=B]N=6QL"@IE;'-E
M"B`@(&UK9&ER("UP("1O=71$25(*("`@;',@+6%L("1[;W5T1$E2?0IF:0H*
M"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"B,@0VAE8VL@97AE8W5T92!O
M<'1I;VX*(RTM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM"@II9B`H*"`D(R`^(#`@
M*2D["G1H96X*"B`@(&9O<B!A<F<@:6X@)$`*("`@9&\*"B`@("`@(&-A<V4@
M)&%R9R!I;@H@("`@("`@("`@("UH*0H@("`@("`@("`@("`@("!P<FEN=&8@
M(B!<;B(*("`@("`@("`@("`@("`@<')I;G1F("(@57-A9V4@.B!S86US7VQX
M(%LM<ET@7&XB"B`@("`@("`@("`@("`@('!R:6YT9B`B(%5S86=E(#H@<V%M
M<U]L>"!;+6\@;W5T<'5T(&9I;&4@;F%M95T@7&XB"B`@("`@("`@("`@("`@
M('!R:6YT9B`B("`@("`@("`@<V%M<U]L>"`@7&XB"B`@("`@("`@("`@("`@
M('!R:6YT9B`B(%QN(@H@("`@("`@("`@("`@("!P<FEN=&8@(B`@("`M<B`Z
M($1I<W!L87D@3&EN=7@@<V%M<R!V97)S:6]N(%QN(@H@("`@("`@("`@("`@
M("!P<FEN=&8@(B!<;B(*("`@("`@("`@("`@("`@<')I;G1F("(@("`@+6\@
M.B!/=71P=70@9FEL96YA;64@*&%B<V]L=71E('!A=&@I(@H@("`@("`@("`@
M("`@("!P<FEN=&8@(B!<;B(*("`@("`@("`@("`@("`@<')I;G1F("(@("`@
M("`@.B!%>&-U=&4@3&EN=7@@<V%M<R!<;B(*("`@("`@("`@("`@("`@<')I
M;G1F("(@7&XB"B`@("`@("`@("`@("`@(&5X:70@.SL*"B`@("`@("`@("`@
M+7(I"B`@("`@("`@("`@("`@('!R:6YT9B`B(%QN(@H@("`@("`@("`@("`@
M("!P<FEN=&8@(B!304U37U9E<G-I;VX@.B`D4T%-4U]296QE87-E(%QN(@H@
M("`@("`@("`@("`@("!P<FEN=&8@(B!<;B(*("`@("`@("`@("`@("`@97AI
M="`[.PH*("`@("`@("`@("`M;RD*("`@("`@("`@("`@("`@<')I;G1F("(@
M7&XB"B`@("`@("`@("`@("`@(&]U=$9)3$4])"AE8VAO("0P("0J?&%W:R`M
M1B`B+6\B("=[<')I;G0@)#)])WQA=VL@)WMP<FEN="`D,7TG?&%W:R`M1B`B
M+R(@)WMP<FEN="`D3D9])RD*("`@("`@("`@("`@("`@;W5T1$E2/20H96-H
M;R`D,"`D*GQA=VL@+48@(BUO(B`G>W!R:6YT("0R?2=\87=K("=[<')I;G0@
M)#%])WQA=VL@+48@(B1O=71&24Q%(B`G>W!R:6YT("0Q?2<I"B`@("`@("`@
M("`@("`@('!R:6YT9B`B(%QN(@H*("`@("`@("`@("`@("`@.SL*"@H@("`@
M("!E<V%C"@H@("!D;VYE"@IF:0H*"@H*(RTM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM"B,@9V%T:&5R:6YG('-U8B!F=6YC=&EO;B!C86QL"B,M+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM+2TM
M+2TM+2TM+2TM+2TM+0IC;&5A<@H*4$U?4U1!4E0])"AD871E("(K)5DM)6TM
M)60@)4@Z)4TZ)5,B*0H*8VQE87(*<')I;G1F("(]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T@7&XB"G!R:6YT9B`B($A0(%-E8W5R
M:71Y($%C8V5S<VUE;G0@)B!-86YA9V5M96YT(%-E<G9I8V4@("1304U37U)E
M;&5A<V4@7&XB"G!R:6YT9B`B/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T](%QN(@IP<FEN=&8@(B!3=&%R="!4:6UE(#H@)%!-7U-4
M05)4(@IP<FEN=&8@(EQN7&XB"@H*(R,@9V%T:&5R:6YG(&=E;F5R86P@:6YF
M;W)M871I;VX*9&%T92`B*R5(.B5-.B53(B`^("1W;W)K1$E2+U!-7U-T87)T
M+G1X=`IP<FEN=&8@(B!3=&%R="!S>7-T96T@26YF;W)M871I;VX@+BXN+BXN
M+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN("`H,2\Y
M*2!<;B(*"B`@("!G971'14Y%4D%,"@HC0VAE8VM?4G5N;FEN9U]4:6UE"F1A
M=&4@(BLE2#HE33HE4R(@/B`D=V]R:T1)4B]035]3=&%R="YT>'0*96-H;R`B
M(@H*"B,C(&=A=&AE<FEN9R!U<V5R(&%C8V]U;G0@:6YF;W)M871I;VX*9&%T
M92`B*R5(.B5-.B53(B`^("1W;W)K1$E2+U!-7U-T87)T+G1X=`IP<FEN=&8@
M(B!3=&%R="!5<V5R($%C8V]U;G0@06YA;'ES:7,@+BXN+BXN+BXN+BXN+BXN
M+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN("`H,B\Y*2!<;B(*96-H;R`B
M(@H*("`@(%5315)?06-C;W5N=`H*(T-H96-K7U)U;FYI;F=?5&EM90ID871E
M("(K)4@Z)4TZ)5,B(#X@)'=O<FM$25(O4$U?4W1A<G0N='AT"@H*(R,@9V%T
M:&5R:6YG('5S97(@875T:&]R:71Y(&EN9F]R;6%T:6]N"F1A=&4@(BLE2#HE
M33HE4R(@/B`D=V]R:T1)4B]035]3=&%R="YT>'0*<')I;G1F("(@4W1A<G0@
M57-E<B!!=71H;W)I='D@06YA;'ES:7,@+BXN+BXN+BXN+BXN+BXN+BXN+BXN
M+BXN+BXN+BXN+BXN+BXN+BXN+BX@*#,O.2D@7&XB"F5C:&\@(B(*"B`@("!5
M4T527T%U=&@*"@HC(R!G871H97)I;F<@=7-E<B!A=71H;W)I='D@:6YF;W)M
M871I;VX*9&%T92`B*R5(.B5-.B53(B`^("1W;W)K1$E2+U!-7U-T87)T+G1X
M=`IP<FEN=&8@(B!3=&%R="!5<V5R(%!A<W-W;W)D($%N86QY<VES("XN+BXN
M+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+B`H-"\Y*2!<
M;B(*96-H;R`B(@H*("`@(%5315)?4&%S<W=O<F0*"@HC(R!G871H97)I;F<@
M=7-E<B!A=71H;W)I='D@:6YF;W)M871I;VX*9&%T92`B*R5(.B5-.B53(B`^
M("1W;W)K1$E2+U!-7U-T87)T+G1X=`IP<FEN=&8@(B!3=&%R="!!8V-E<W,@
M3F5T=V]R:R!!;F%L>7-I<R`N+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN
M+BXN+BXN+BXN+BXN+B`H-2\Y*2!<;B(*96-H;R`B(@H*("`@($%#0T534U].
M971W;W)K(`H*"B,C(&=A=&AE<FEN9R!U<V5R(&%U=&AO<FET>2!I;F9O<FUA
M=&EO;@ID871E("(K)4@Z)4TZ)5,B(#X@)'=O<FM$25(O4$U?4W1A<G0N='AT
M"G!R:6YT9B`B(%-T87)T($%C8V5S<R!/<&5R871I;VX@06YA;'ES:7,@+BXN
M+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN("@V+SDI(%QN
M(@IE8VAO("(B"@H@("`@04-#15-37T]P97)A=&EN9PH*"B,C(&=A=&AE<FEN
M9R!U<V5R(&%U=&AO<FET>2!I;F9O<FUA=&EO;@ID871E("(K)4@Z)4TZ)5,B
M(#X@)'=O<FM$25(O4$U?4W1A<G0N='AT"G!R:6YT9B`B(%-T87)T($%C8V5S
M<R!!<'!L:6-A=&EO;B!!;F%L>7-I<R`N+BXN+BXN+BXN+BXN+BXN+BXN+BXN
M+BXN+BXN+BXN+BXN+BXN("@W+SDI(%QN(@IE8VAO("(B"@H@("`@04-#15-3
M7T%P<&QI8V%T:6]N"@H*(R,@9V%T:&5R:6YG('5S97(@875T:&]R:71Y(&EN
M9F]R;6%T:6]N"F1A=&4@(BLE2#HE33HE4R(@/B`D=V]R:T1)4B]035]3=&%R
M="YT>'0*<')I;G1F("(@4W1A<G0@4F5M;W1E(%=O<FL@06YA;'ES:7,@+BXN
M+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BX@*#@O
M.2D@7&XB"F5C:&\@(B(*"B`@("!214U/5$5?5V]R:PH*(R,@9V%T:&5R:6YG
M('5S97(@875T:&]R:71Y(&EN9F]R;6%T:6]N"F1A=&4@(BLE2#HE33HE4R(@
M/B`D=V]R:T1)4B]035]3=&%R="YT>'0*<')I;G1F("(@4W1A<G0@3$]'(%-U
M;6UA<GD@06YA;'ES:7,@+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN+BXN
M+BXN+BXN+BXN+BXN+BX@*#DO.2D@7&XB"F5C:&\@(B(*"B`@("!,3T=?4W5M
M;6%R>0H*"@I035]%3D0])"AD871E("(K)5DM)6TM)60@)4@Z)4TZ)5,B*0H*
M<')I;G1F("`@("(]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]/3T]
M/3T]/3T@7&XB"G!R:6YT9B`@("`B($]U=$9I;&4@("`@.B`D>V]U=$1)4GTO
M)'MO=71&24Q%?2!<;B(*<')I;G1F("`@("(@16YD(%1I;64@("`Z("1035]%
93D0@7&XB"G!R:6YT9B`@("`B7&XB"@H*"@``
`
end
@eof

chmod 755 sams_linux.sh

printf "Excuting sams..\n"
sh ./sams_linux.sh -o ${REPORT_TMP_DIR}/8800.txt > sams_linux_runtime.log 2>&1

PRINT START 8800 "Server information"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
cat ${REPORT_TMP_DIR}/8800.txt >> ${REPORT_TMP_DIR}/${REPORT_TMP}
PRINT ENDED 8800 "Server information"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}

PRINT START 8801 "Server information"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}
cat ./sams_linux_runtime.log >> ${REPORT_TMP_DIR}/${REPORT_TMP}
PRINT ENDED 8801 "Server information"  >> ${REPORT_TMP_DIR}/${REPORT_TMP}

printf "Completed sams..\n"

## remove result file
#rm ${REPORT_TMP_DIR}/8800.txt

fi


COMPLETED

if [ "$ftp_enable" = "true" ]; then
   FTP
fi

#rm -rf ${REPORT_TMP_DIR} 2> /dev/null

