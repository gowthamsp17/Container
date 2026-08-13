#!/bin/bash
#Using this script ,we will change the ram size for containers

domain="internal-zac"
chlog="/tmp/chlogs"
. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$2/$CONTAINER_DETAILS_FILE_NAME

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
#                echo ". . . $@ . . ."
}
logContainerandSas()
{
        contLog $1 "$2"
        log "$2"
}
addToOutput(){
      OUTPUT="$OUTPUT'$1' : '$2', "

}

returnOutput(){
        echo "{${OUTPUT%,*}}"
}
error_exit() {
        log "$1" 1>&2
        addToOutput exiterror  "$1"
        returnOutput
         exit ;
}

ram_precheck(){
   if [ "$1" == "$2" ] ; then
    error_exit "Container RAM already in $1 .so RAM change aborted"
  fi

}

clear_ip()
{
   chattr -R -i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont
   sed -i 's/^IpAddress.*/IpAddress=/' "$cFile" 2>/dev/null
   sed_status=$?
   if [ $sed_status -ne 0 ];then
           error_exit "Unable to remove IpAddress from container_details file."

   else
           log "Removed IpAddress from container_details file."
   fi
}

change_ram()
{

	cont_name=$1
	ram=$2

	systemd_file_name="/usr/lib/systemd/system/"$cont_name".service"
        current_mem_Gb=`awk -F '=' '/MemoryLimit|MemoryMax/ { printf "%d \n", $2 }' $systemd_file_name`
        ram_precheck $ram  $current_mem_Gb
        #current_mem_bytes=`cat $systemd_file_name |grep -i MemoryLimit |cut -d'=' -f2`
        current_mem_num=`cat $systemd_file_name |grep -i create_container.sh  |cut -d' ' -f5 |cut -d"'" -f1`
        contname_num=`echo "$cont_name" | cut -d "-" -f2`
        #current_mem_kb=$((current_mem_bytes / 1000 ))

	stop_container
        #ramcheckAndCreateContainer
        ramcheckAndStartContainer
        changesystemd_unit_ram
        start_container
	if [ $? -eq 0  ] ;then
	  addToOutput Success "Memory updated.Container started successfully"
	else
	    error_exit "Memory updation failed ,Container not started.Please check"
	fi
	returnOutput
}
change_vlan()
{
        cont_name=$1
        vlanid=$2

	systemd_file_name="/usr/lib/systemd/system/"$cont_name".service"

        stop_container
        vlan_interface_creation
	precheck
        changesystemd_unit_vlan
        clear_ip
        start_container
        if [ $? -eq 0  ] ;then
	cont_ip=`cat $cFile |grep -iw IpAddress|cut -d "=" -f2`
	no_space_cont_ip="$(echo -e "${cont_ip}" | tr -d '[[:space:]]')"
          addToOutput Success "VLAN changed.Container started successfully." 
          addToOutput NEW_IP "$no_space_cont_ip"
	  
        else
            error_exit "VLAN-ID updation failed ,Container not started.Please check"
        fi
        returnOutput

}

change_ram_vlan()
{
	cont_name=$1
        ram=$2
        vlanid=$4
	
	systemd_file_name="/usr/lib/systemd/system/"$cont_name".service"
	
	stop_container
	#ramcheckAndCreateContainer
        ramcheckAndStartContainer
        changesystemd_unit_ram
	vlan_interface_creation
	precheck
        changesystemd_unit_vlan
        start_container
       # data_add $keyvalue $domain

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
        log "Ram used in G $totalRamUsed : $totalMem : $freeMem : $contMemKB" >> $chlog 2>&1
        totalRamUsed=$((totalRamUsed / 1000 ))
        log "Ram used in KB" $totalRamUsed >> $chlog 2>&1
        memAvbl=$((totalMem - totalRamUsed - (1000 * 1000) ))
        log  $memAvbl >> $chlog 2>&1
	finalavail_mem=$((memAvbl + current_mem_kb ))
	
        if [[ $canStart -gt 0 && $finalavail_mem -gt $contMemKB ]];then
                log "We have enough memory to start container $finalavail_mem " >> $chlog 2>&1
        else
                error_exit "Not enough memory(RAM) available. So not able to change the RAM Size"
        fi


}
ramcheckAndStartContainer(){
       totalMemInGb=`awk '/MemTotal/ { printf "%d \n", $2 / 1024 / 1024 }' /proc/meminfo`
       freeMemInGb=`awk '/MemAvailable/ { printf "%d \n", $2 / 1024 / 1024 }' /proc/meminfo`
       contMemInGb=$ram
       canStart=$((freeMemInGb - 1  - contMemInGb))
        totalRamUsed=0 #total ram used by existing containers
        for i in `grep -Ei 'MemoryLimit|MemoryMax' /usr/lib/systemd/system/Container-* |cut -d "=" -f2|sed 's/[^0-9]*//g'`;do totalRamUsed=$((totalRamUsed+$i)); done
        log "Ram used in G $totalRamUsed : $totalMemInGb : $freeMemInGb : $contMemInGb" >> $chlog 2>&1
        #totalRamUsed=$((totalRamUsed / 1000 ))
        log "Total Ram used in GB" $totalRamUsed
        memAvbl=$((totalMemInGb - totalRamUsed - 1 ))
        log  $memAvbl >> $chlog 2>&1
        finalavail_mem_in_gb=$((memAvbl + current_mem_Gb ))
        if [[ $canStart -gt 0 && $finalavail_mem_in_gb -gt $contMemInGb ]];then
                log "We have enough memory to start container $finalavail_mem_in_gb " >> $chlog 2>&1
        else
                error_exit "Not enough memory(RAM) available. So not able to change the RAM Size"
        fi
}

vlan_interface_creation()
{

	default_interface=$(ip -o -4 route show to default | awk '{print $5}')
        SRIOV=$(grep -w "SRIOV" $cFile 2>/dev/null | cut -d'-' -f2)
        if [[ $SRIOV == "enabled" ]];then
            interface_name="bond0"
            log "No need to create a vlan interface for SRIOV."         	
        elif [[ $vlanid -eq 0 ]];then
      	   if [[ $default_interface == br0 ]];then
        	interface_name="br0"
        	bridge_if="br0"
      	   else
        	interface_name="bond0"
        	bridge_if="bond0"
        fi
	else
	bond_interface=`ifconfig |awk '{ print $1 }'| grep -w bond0.$vlanid | cut -d: -f1`
        bridge_interface=`ifconfig |awk '{ print $1 }'| grep -w br$vlanid | cut -d: -f1`

        if [ ! -z "$bridge_interface" ] || [ ! -z "$bond_interface" ]; then
             log "$bridge_interface or $bond_interface already availble." >> $chlog 2>&1
             if [[ $default_interface == br0 ]];then
                  interface_name="br$vlanid"
	     else
                   interface_name="bond0.$vlanid"
        fi
        else
             bash /root/container/util/vlan_creation.sh $cont_name $vlanid >> $chlog 2>&1
             vlan_exitstatus=$?
                if [ $vlan_exitstatus -ne 0 ]; then
                        error_exit "VLAN interface creation failed , Container creation aborted."
                else
                        log "VLAN interface created  Sucessfully for VLANID:$vlanid"
                        if [[ $default_interface == br0 ]];then
                           interface_name="br$vlanid"
			else
                           interface_name="bond0.$vlanid"
                        fi
                fi
        fi
fi
}
	
precheck()
{
	 ifconfig | grep -w $interface_name >> /dev/null
        if [ $? -ne 0 ] ; then
                error_exit "Interface $interface_name missing. Container creation aborted."
        fi
}
changesystemd_unit_vlan()
{
	 sed -i -e "/create_container.sh/ s/[^[:blank:]]\{1,\}$/$vlanid\'/" $systemd_file_name >> $chlog 2>&1
          if [ $? -eq 0 ];then
                log "systemd VLAN_ID  $vlanid got updated "
        else
                error_exit "systemd VLAN_ID $vlanid not updated "
        fi
	sys_reload
}
changesystemd_unit_ram()
{
	current_mem_in_gb=`cat $systemd_file_name |grep -Ei 'MemoryLimit|MemoryMax' |cut -d'=' -f2`
	current_mem_num=`cat $systemd_file_name |grep -i create_container.sh  |cut -d' ' -f5 |cut -d"'" -f1`
	contname_num=`echo "$cont_name" | cut -d "-" -f2`

	sed -i -e "s/$current_mem_in_gb/$ram\G/" $systemd_file_name >> $chlog 2>&1

	if [ $? -eq 0 ];then
		log "systemd ram byte  got updated "
	else
		error_exit "systemd ram byte not updated "
	fi
	
	sed -i -e "/create_container/ s/\([^ ]\+ [^ ]\+ [^ ]\+ [^ ]\+ \)\([^ ]\+\)\(.*\)/\1$ram\3/"  $systemd_file_name >> $chlog 2>&1
	if [ $? -eq 0 ];then
                log "systemd exec start ram size updated sucessfully."
        else
                error_exit "systemd exec start ram size  not updated "
        fi
	sys_reload
}
sys_reload()
{	
	systemctl daemon-reload >> $chlog 2>&1
	if [ $? -eq 0 ] ; then
                 log "systemd daemon reloaded sucessfully"
        else
                  error_exit "systemd daemon not reloaded"
                   fi
	
}
stop_container()
{
	
	systemctl stop $cont_name >> $chlog 2>&1
	if [ $? -eq 0 ] ; then
                                log "$cont_name stopped sucessfully"
                        else
                                error_exit "The Container $cont_name is not running"
                        fi
	
}
start_container()
{
	systemctl start $cont_name >> $chlog 2>&1
	if [ $? -eq 0 ] ; then
                                log "$cont_name started sucessfully"
                        else
                                error_exit "$cont_name is not started"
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
                             

case "$1" in
	change_ram)
	change_ram $2 $3 
  ;;
	change_vlan)
	change_vlan $2 $3 
  ;;
*)
esac
