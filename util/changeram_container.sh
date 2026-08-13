#!/bin/bash
#Using this script ,we will change the ram size for containers
cont_name=$1
ram=$2
cpu=$3
keyvalue=$4

domain="internal-zac"
systemd_file_name="/usr/lib/systemd/system/"$cont_name".service"
. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name/$CONTAINER_DETAILS_FILE_NAME

current_mem_bytes=`cat $systemd_file_name |grep -Ei 'MemoryLimit|MemoryMax' |cut -d'=' -f2`
current_mem_num=`cat $systemd_file_name |grep -i create_container.sh  |cut -d' ' -f5 |cut -d"'" -f1`
contname_num=`echo "$cont_name" | cut -d "-" -f2`
current_mem_kb=$((current_mem_bytes / 1000 ))

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}

ramcheckAndCreateContainer()
{
        totalMem=`grep -i MemTotal /proc/meminfo|tr -d '[[ MemTotal:space:kB ]]'`
        freeMem=`grep -i MemAvailable /proc/meminfo|tr -d '[[ MemAvailable:space:kB ]]'`
        contMemKB=$(( ram * 1000 * 1000 ))
        canStart=$((freeMem - (1000 * 1000)  - contMemKB))
        ramInBytes=$(( ram * 1000 * 1000 * 1000 ))
        totalRamUsed=0 #total ram used by existing containers
        for i in `grep -Ei 'MemoryLimit|MemoryMax' /usr/lib/systemd/system/Container-* |cut -d "=" -f2`;do totalRamUsed=$((totalRamUsed+$i)); done
        log "Ram used in G $totalRamUsed : $totalMem : $freeMem : $contMemKB"
        totalRamUsed=$((totalRamUsed / 1000 ))
        log "Ram used in KB" $totalRamUsed
        memAvbl=$((totalMem - totalRamUsed - (1000 * 1000) ))
        log  $memAvbl
	finalavail_mem=$((memAvbl + current_mem_kb ))
	
        if [[ $canStart -gt 0 && $finalavail_mem -gt $contMemKB ]];then
                log "We have enough memory to start container $finalavail_mem "
        else
                log "Not enough memory(RAM) available. So not able to change the RAM Size"
                exit 20
        fi


}

changesystemd_unit()
{
	current_mem_bytes=`cat $systemd_file_name |grep -Ei 'MemoryLimit|MemoryMax' |cut -d'=' -f2`
	current_mem_num=`cat $systemd_file_name |grep -i create_container.sh  |cut -d' ' -f5 |cut -d"'" -f1`
	contname_num=`echo "$cont_name" | cut -d "-" -f2`

	sed -i -e "s/$current_mem_bytes/$ramInBytes/" $systemd_file_name
	if [ $? -eq 0 ];then
		log "systemd ram byte  got updated "
	else
		log "systemd ram byte not updated "
		exit 1
	fi
	if [[ $contname_num -ne $current_mem_num ]];then
	
		sed -i -e "/create_container/  s/$current_mem_num/$ram/" $systemd_file_name
	if [ $? -eq 0 ];then
                log "systemd ram size  got updated "
        else
                log "systemd ram size not updated "
                exit 1
        fi
	else
	      sed -i -e "/create_container/  s/$current_mem_num/$ram/2" $systemd_file_name
		if [ $? -eq 0 ];then
                log "systemd ram size  got updated "
        else
                log "systemd ram size not updated "
                exit 1
        fi
fi
	
	systemctl daemon-reload
	if [ $? -eq 0 ] ; then
                 log "systemd daemon reloaded sucessfully"
        else
                  log "systemd daemon not reloaded"
                   fi
	
}

stop_container()
{
	
	systemctl stop $cont_name
	if [ $? -eq 0 ] ; then
                                log "$cont_name stopped sucessfully"
                        else
                                log "The Container $cont_name is not running"
                        fi
	
}
start_container()
{
	systemctl start $cont_name
	if [ $? -eq 0 ] ; then
                                log "$cont_name started sucessfully"
                        else
                                log "$cont_name is not started"
                        fi

}

data_add() 
{
        container_name="$cont_name"




        cont_mac=`cat $cFile |grep -iw MacAddress|cut -d "=" -f2`
        cont_ip=`cat $cFile |grep -iw IpAddress|cut -d "=" -f2`
        host_ip=`hostname -I`
        disk_number=`cut -d "-" -f 2 <<< "$container_name"`
        cont_disksize=`lsblk -b|grep -w cont${disk_number}|sort -u |awk '{print $4}'|awk '{n += $1}; END {printf "%.0f\n",n}'`

        no_space_cont_mac="$(echo -e "${cont_mac}" | tr -d '[[:space:]]')"
        no_space_cont_ip="$(echo -e "${cont_ip}" | tr -d '[[:space:]]')"
        no_space_host_ip="$(echo -e "${host_ip}" | tr -d '[[:space:]]')"
        no_space_cont_disksize="$(echo -e "${cont_disksize}" | tr -d '[[:space:]]')"

        ukey=$1
        domain_name=$2

        if [[ $cpu -eq 0 ]] ;then
            cpu=`nproc`
        fi


        log "Container Name in ZAC is $container_name"  > /dev/null
        rpm -qa | grep wget > /dev/null
        is_package_installed=$?
        wget -qO- --no-check-certificate --no-proxy --post-data "node.ramSize=$ram&node.label=$container_name&node.serverIp=$no_space_cont_ip&node.physicalServerIp=$no_space_host_ip&node.hddSize=$no_space_cont_disksize&otkey=$ukey&node.cpuCore=$cpu" https://$domain_name/container/generate/add  &> /dev/null
        exit_status=$?
        if [ $exit_status -eq 0 ];then
                log "Data insertion into ZAC success" > /dev/null
        else

                if [ $is_package_installed -ne 0 ] ; then
                        log "Insertion into ZAC failed because wget package was not available" > /dev/null
                fi
           log "Data insertion into ZAC failed. Container aborting" > /dev/null
        fi
}
                             

main()
{
	stop_container
	ramcheckAndCreateContainer
	changesystemd_unit
	start_container
	data_add $keyvalue $domain	
}
main	
