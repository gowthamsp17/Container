#!/bin/bash
#container start script

cont_name=$1
ram=$2
cpu=$3
cntype=$4
vlanid=$5
totalCpuSplitCount=$6
sharedDistribOf25PercentCount=$7  # How many 25%S presented in ContainerHost Usage Type will be denoted as sharedDistribOf25PercentCount. eg: 50%s % 50%d --> here totally 50%s of shared so based on 25%s we can say count should be 2.
      
cpu_group_no=$8
swap=$9
is_datasafe=${10}
keyvalue=${11}
ramUnit="G"
domain="internal-zac"



. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name/$CONTAINER_DETAILS_FILE_NAME

if  [[ $cpu -eq 0 ]]; then
    cn_cpu_type="shared"
else
   cn_cpu_type="pinned"
fi


log()
{   
	logger -p local2.info -t \($USER\) $0 [$$] "$@"
		echo ". . . $@ . . ."
}   

contLog()
{
        echo "$(date "+%d/%b/%Y %T"): ""$2" >> /home/sas/zcontainerslog/$1.log
}

logContainerandSas()
{
        contLog $1 "$2"
        log "$2"
}

checkstatus()
{
                #params $1 exit_status, $2 comand,$3 error message
                exit_status=$1
                if [ $exit_status -ne 0 ]; then
                        log "$3 command $2 failed with status $exit_status"
                        exit 1;
                fi
}

if [[ -z $totalCpuSplitCount || -z $cpu_group_no || $cpu_group_no -lt 0 || $cpu_group_no -gt 4 ]]; then
  log "Invalid input given.so container creation aborted."
  exit 1;
fi

logContainerandSas "$cont_name" "==========================================================================="
log "Parameters received: $1 $2 $3 $4 $5 $6 $7 $8 $9 ${10}"
if [[ $cpu -ne 0 ]] ; then
    logContainerandSas $cont_name "Initiating to start $cont_name with RAM - $ram GB , CPU - $cpu , VLANID - $vlanid ,CPUTYPE - $totalCpuSplitCount , CPUGROUP - $cpu_group_no ,SHARED_GROUP_COUNT -$sharedDistribOf25PercentCount , SWAP - $swap , Datasafe - $is_datasafe"
else
    logContainerandSas $cont_name "Initiating to start $cont_name with RAM - $ram GB , CPU - Pinning Disabled , VLANID - $vlanid ,CPUTYPE - $totalCpuSplitCount , CPUGROUP - $cpu_group_no,SHARED_GROUP_COUNT -$sharedDistribOf25PercentCount , SWAP - $swap , Datasafe - $is_datasafe"
fi

base_interface()
{
default_interface=$(ip -o -4 route show to default | awk '{print $5}')
SRIOV=$(systemctl is-enabled sriov_vf.service 2>&1)
if [[ "$SRIOV" == "enabled" ]]; then
      systemctl is-active sriov_vf.service -q
      if [ $? -ne 0 ]; then
          logContainerandSas $cont_name "SR-IOV service is enabled but not active."
          exit 1;
      fi
      /root/container/util/cont_sriov.sh $cont_name sriov_check
      if [ $? -ne 0 ]; then
          logContainerandSas $cont_name "SRIOV check failed. Container creation aborted."
          exit 1;
      fi
      interface_name="bond0"
      logContainerandSas $cont_name "Trying to start Container with SRIOV interfaces."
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
	     log "$bridge_interface or $bond_interface already availble."
	     if [[ $default_interface == br0 ]];then
		  interface_name="br$vlanid"
	     else
		   interface_name="bond0.$vlanid"
	fi
	else 	    
	     bash /root/container/util/vlan_creation.sh $cont_name $vlanid
  	     vlan_exitstatus=$?
                if [ $vlan_exitstatus -ne 0 ]; then
                        log "VLAN interface creation failed , Container creation aborted."
                        exit 1;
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
Linux_distro=`cat /etc/os-release | grep -iw "NAME" | cut -d "\"" -f2 | awk '{print $1}'|tr [:upper:] [:lower:]`
Linux_version=`cat /etc/os-release | grep -iw "VERSION" | cut -d "\"" -f2 | awk '{print $1}'`

if [ -z $Linux_distro ] ||  ([ $Linux_distro != "centos" ] && [ $Linux_distro != "debian" ]) ;then
   logContainerandSas "$cont_name" "Linux distro rule violated. Container creation aborted."
   exit 1;
fi


#grep -w "CentOS.*release 7" /etc/centos-release>>/dev/null ; os_version_check=$?
uname -r | grep -w macvlan_fix.x86_64 >>/dev/null ; kernel_version_check=$?


precheckofcnhost()
{

	if [ "$EUID" -ne 0 ] ; then
		logContainerandSas $cont_name "You must be a root user to start a container. Container creation aborted."
	exit 1;
	fi
	
	if [ ! -f /root/container/create_container.sh ] ; then						
		logContainerandSas $cont_name "Container scripts must be placed only in /root/container directory. Container creation aborted."
		exit 1;
	fi

	#if [ $os_version_check -ne 0 ] ; then
	#	logContainerandSas $cont_name "OS version rule violated. Container creation aborted."
	 #       exit 1;
#	fi

	if [ -z "${interface_name// }" ] ; then
	        logContainerandSas $cont_name "Interface name empty. Container creation aborted."
	        exit 1;
	fi

	ifconfig | grep -w $interface_name >> /dev/null
	if [ $? -ne 0 ] ; then
		logContainerandSas $cont_name "Interface $interface_name missing. Container creation aborted."
		exit 1;
	fi

	if [ -z "${ram// }" ] ; then 
		logContainerandSas $cont_name "RAM value missing or improper RAM value. Container creation aborted."
		exit 1;
	fi
	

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
	log memAvbl $memAvbl
	if [[ $canStart -gt 0 && $memAvbl -gt $contMemKB ]];then
		log "Can start container $memAvbl"
	else
		log "Not enough memory(RAM) available. Aborting container creation"
		exit 20
	fi	

	
}

function getTotalMemory()
{
    totalMemInGb=`awk '/MemTotal/ { printf "%d \n", $2 / 1024 / 1024 }' /proc/meminfo`
    if [[ $totalMemInGb -le 96 ]] ; then
             totalMemInGb=$(expr $totalMemInGb \* 96 / 100 )
    else
             totalMemInGb=$(expr $totalMemInGb \* 98 / 100 )
    fi
    if ! [[ $totalMemInGb =~ ^[0-9]+$ ]] ; then
           log "Unable to fetch total memory. totalMemInGb: $totalMemInGb"
           exit 20
    fi
}

function getTotalSwap()
{
    totalSwapInGb=`awk '/SwapTotal/ { printf "%d \n", $2 / 1024 / 1024 }' /proc/meminfo`
    totalSwapInGb=$(expr $totalSwapInGb \* 98 / 100 )
    if ! [[ $totalSwapInGb =~ ^[0-9]+$ ]] ; then
           log "Unable to fetch total swap. totalSwapInGb: $totalSwapInGb"
           exit 20
    fi
}

ramcheckAndStartContainer(){
        #totalMemInGb=$(getTotalMemory)
        getTotalMemory
        freeMemInGb=`awk '/MemAvailable/ { printf "%d \n", $2 / 1024 / 1024 }' /proc/meminfo`
        contMemInGb=$ram
        canStart=$((freeMemInGb - 1  - contMemInGb))
        totalRamUsed=0 #total ram used by existing containers
        for i in `grep -Ei 'MemoryLimit|MemoryMax' /usr/lib/systemd/system/Container-* |cut -d "=" -f2|sed 's/[^0-9]*//g'`;do totalRamUsed=$((totalRamUsed+$i)); done
        log "Ram used in GB $totalRamUsed ,Total Ram:  $totalMemInGb , Free Available Ram : $freeMemInGb, Container Ram : $contMemInGb"
        log "Total Ram used in GB" $totalRamUsed
        memAvbl=$((totalMemInGb - totalRamUsed))
        log "memAvbl in GB $memAvbl"
        if [[ $canStart -gt 0 && $memAvbl -gt $contMemInGb ]];then
                log "Can start container $memAvbl"
        else
                log "Not enough memory(RAM) available. Aborting container creation"
                exit 20
        fi


}

swapcheckAndStartContainer(){
       if [[ "$Lxcfs_version" == "\"6.0.2\"" || "$Lxcfs_version" == "\"6.0.5\"" ]] ; then
            getTotalSwap
            freeSwapInGb=`awk '/SwapFree/ { printf "%d \n", $2 / 1024 / 1024 }' /proc/meminfo`
            contSwapInGb=0
            if [[ $swap -lt 0 ]] ;  then
                log "For Debian 12 and later hosts, swap is enabled by default. Hence setting the swap value to 1."
                swap=1
            fi
            if [[ $swap -eq 1 ]]; then
               if [[ $ram -le 4 ]]; then
                   contSwapInGb=1
               else
                   contSwapInGb=2
               fi
            fi
            canStart=$((freeSwapInGb - 1  - contSwapInGb))
            totalSwapUsed=0
            for i in `grep -i MemorySwapMax /usr/lib/systemd/system/Container-* |cut -d "=" -f2|sed 's/[^0-9]*//g'`;do totalSwapUsed=$((totalSwapUsed+$i)); done
            log "Swap used in GB $totalSwapUsed, Total Swap: $totalSwapInGb, Free Swap : $freeSwapInGb, Container Swap: $contSwapInGb"
            swapAvbl=$((totalSwapInGb - totalSwapUsed))
            log "swapAvbl in GB $swapAvbl"
            if [[ $canStart -gt 0 && $swapAvbl -gt $contSwapInGb ]];then
                     log "Enough swap available - $swapAvbl"
            else
                     log "Not enough swap memory available. Aborting container creation"
                     exit 20
            fi
       elif [[ "$swap" -eq -1  ]]; then
            log "swap used is default host swap"
       elif [[ "$swap" -eq 0 || "$swap" -eq 1 ]]; then
            log "Dedicated swap is not supported"
            swap=-1
       fi
}

ContainerStatusCheck(){

    if [ ! -z "${cont_name// }" ]; then
          ps -ef |grep -iw "$cont_name" |grep -iEv "grep"|grep -iw "container.sh" |egrep -v "grep|allns" 2>/dev/null
            if [ $? -eq 0 ]; then
                    logContainerandSas $cont_name "Already $cont_name exists and hence will not be created again"
                    logContainerandSas $cont_name "State of the Container $cont_name = running"
                     exit;
                else
                        if [ -f /usr/lib/systemd/system/$cont_name.service ];then
                                logContainerandSas $cont_name "Already $cont_name exists and hence will not be created again"
                                logContainerandSas $cont_name  "State of the Container $cont_name = Stopped"
                                exit 1;
                        else
                            log "$cont_name is not availble,going to start the $cont_name"
                            file_name="$cont_name".service
                        fi
                fi
    else
	
	contlist=`ls -al /usr/lib/systemd/system/Container-* |awk '{print $9}' |cut -d "/" -f6 |cut -d "-" -f2 |cut -d "." -f1|sort -n`
        array=(`echo 0 $contlist`)
        for (( i = 0 ; i < $((${#array[@]}-1)) ; i++ )); do
        if [ $((${array[$i]}+1)) -ne ${array[$(($i + 1))]} ] ;then
        destroyed_container_name="Container-$((${array[$i]}+1))"
        cont_name="$destroyed_container_name"
        break
        fi
        done
        if [ -z "${destroyed_container_name// }" ]; then
             log "There is no destroyed/deleted Containers,so creating fresh Container name"
           if [ -z "${cont_name// }" ]; then
                existing_cont=`ls -al /usr/lib/systemd/system/Container-* |wc -l`
                current_count=`expr $existing_cont + 1`
                cont_name="Container-"$current_count
        fi
                file_name="$cont_name".service
        else
                log "$destroyed_container_name got destroyed,so starting with same container name ($destroyed_container_name)"
                file_name="$cont_name".service
        fi
   fi
}
check_fs_format(){
  disk_name=$1
  FS_TYPE=$2
  if [ -z $disk_name  ] ; then
     logContainerandSas "$cont_name" "unable to find disk for $cont_name."
     exit 1;
  fi
  if [ -z $FS_TYPE ] || [ $FS_TYPE != "ext4" ] ; then
     logContainerandSas "$cont_name" "/dev/mapper/$disk_name not formatted. format and try again."
     exit 1;
  fi
}

diskcheck(){
        disk_number=`cut -d "-" -f 2 <<< "$cont_name"`
        disksVsFStypes=`lsblk -f |sed 's/├//g; s/─//g; s/└//g; s/│//g' | grep -iw cont${disk_number} | awk 'BEGIN{OFS=":"} {print $1,$2}'`
        if [[ -z $disksVsFStypes ]] ; then
            logContainerandSas "$cont_name" "No available disk for $cont_name."
            exit 1;
        fi
        for diskVsfs in $disksVsFStypes
        do
        disk_name=`echo $diskVsfs | cut -d ":" -f1`
        fs_type=`echo $diskVsfs | cut -d ":" -f2`
        check_fs_format $disk_name $fs_type
        done
}

remove_ip_from_cFile_if_exits(){
        if [ -f "$cFile" ]; then
             cont_ip=`cat $cFile |grep -iw IpAddress|cut -d "=" -f2`
             if [ -n "$cont_ip" ]; then
                chattr -R -i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont
                sed -i 's/^IpAddress.*/IpAddress=/' "$cFile"
                sed_status=$?
                if [ $sed_status -ne 0 ];then
                     log "Unable to remove IpAddress from container_details file."
                     exit 1
                else 
                     log "Removed IpAddress $cont_ip from container_details file."
                fi
                chattr -R +i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont
             fi
        fi
}

createSystemdUnit(){
echo "[Unit]
Description=$cont_name ($cntype) ($cn_cpu_type-$cpu_group_no)
After=syslog.target network.target lxcfs.service

[Service]
CPUAffinity=$CPUAFF
MemoryLimit=$contMemInGb$ramUnit
Type=forking
MountFlags=private
LimitNOFILE=32678" > $file_name
echo "ExecStart=/bin/bash -c '/root/container/create_container.sh $1 $2 $3'" >> $file_name
echo "ExecStop= /bin/bash -c '/root/container/util/stop_container.sh $1'" >> $file_name
echo "TimeoutSec=3min 

[Install]
WantedBy=multi-user.target
" >> $file_name

if [[ "$Lxcfs_version" == "\"6.0.2\"" || "$Lxcfs_version" == "\"6.0.5\"" ]] ; then
     sed -i '/^After=/s/\<lxcfs.service\>//g' $file_name
     exit_status=$?
     checkstatus $exit_status "sed -i '/^After=/s/\<lxcfs.service\>//g' $file_name" "sed cmd failed."

     sed -i 's/MemoryLimit/MemoryMax/g' $file_name
     exit_status=$?
     checkstatus $exit_status "sed -i 's/MemoryLimit/MemoryMax/g' $file_name" "sed cmd failed."

     if [[ $swap -eq 0 ]]; then
        sed -i '/^MemoryMax/a MemorySwapMax=0G' $file_name
        exit_status=$?
        checkstatus $exit_status "sed -i '/^MemoryMax/a MemorySwapMax=0G' $file_name" "sed cmd failed."

     elif [[ $swap -eq 1 ]]; then
         if [[ $ram -le 4 ]]; then
             sed -i '/^MemoryMax/a MemorySwapMax=1G' $file_name
             exit_status=$?
             checkstatus $exit_status "sed -i '/^MemoryMax/a MemorySwapMax=1G' $file_name" "sed cmd failed."
         else
             sed -i '/^MemoryMax/a MemorySwapMax=2G' $file_name
             exit_status=$?
             checkstatus $exit_status "sed -i '/^MemoryMax/a MemorySwapMax=2G' $file_name" "sed cmd failed."
         fi
     fi
    
     if [[ "$Linux_distro" == "debian" && "$Linux_version" -ge 13 ]]; then
          sed -i 's/^CPUAffinity=/AllowedCPUs=/' $file_name
          exit_status=$?
          checkstatus $exit_status "sed -i 's/^CPUAffinity=/AllowedCPUs=/' $file_name" "sed cmd failed."
     fi
fi


cp $file_name /usr/lib/systemd/system/
rm -f $file_name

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
        
        log "Container Name in ZAC is $container_name"  > /dev/null
        if [[ $Linux_distro == "centos" ]] ;then
            rpm -qa | grep wget > /dev/null
            is_package_installed=$?
        elif [[ $Linux_distro == "debian" ]] ;then
             dpkg -s wget >/dev/null   2>&1
             is_package_installed=$?
        fi
        wget -qO- --no-check-certificate --no-proxy --post-data "node.ramSize=$ram&node.label=$container_name&node.serverIp=$no_space_cont_ip&node.physicalServerIp=$no_space_host_ip&node.hddSize=$no_space_cont_disksize&otkey=$ukey&node.cpuCore=$cpu&node.cpuPinned=$cpuPinned&node.cpuGroup=$cpu_group_no&node.swapEnabled=$swap" https://$domain_name/container/generate/add  &> /dev/null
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
host_install()
{
        if [ -f /root/container/util/cnhost.sh ] ; then
                bash /root/container/util/cnhost.sh $Linux_distro $Linux_version
                host_exitstatus=$?
                if [ $host_exitstatus -ne 0 ]; then
                        log "Container host pkgs/folders not created . Container creation aborted."
                        exit 1;
                else
                        log "Container host pkgs/folders created Sucessfully"
                fi
        else
                log "Container host prepration script not availble,Container creation aborted."
		exit 1;
        fi
}

get_lxcfs_version()
{
        Lxcfs_version=$(/usr/local/zoho/bin/lxcfs --version 2>&1)
        if [[ $? -ne 0 ]]; then
            log "Unable to fetch lxcfs version"
            exit 1;
        fi
}

if [ ! -d /var/lib/lxcfs ]; then
        host_install
else
        log "Container host needed pkgs/folders already created"
fi

get_lxcfs_version

overlay_image_creation()
{
	if [ ! -d /home/container ]; then
		if [ -f /root/container/util/overlay_image_creation.sh ] ; then
		bash /root/container/util/overlay_image_creation.sh $Linux_distro
		overlay_exitstatus=$?
		if [ $overlay_exitstatus -ne 0 ]; then
                        log "Container overlay base image not created . Container creation aborted."
			rm -rf /home/container
                        exit 1;
                else
                        log "Container overlay base image  created Sucessfully"
                fi
        else
                log "Container overlay image prepration script not availble,Container creation aborted."
                exit 1;
        fi
	else
		log " Container overlay base image already availble"
	fi
}

if [[ $cntype == overlay ]];then
	logContainerandSas $cont_name "Container type : Overlay"
	overlay_image_creation
else
	logContainerandSas $cont_name "Container type : non-overlay"
fi

if [[ $ram -ne 0 ]] ; then
diskcheck
base_interface
precheckofcnhost
ContainerStatusCheck
#ramcheckAndCreateContainer
ramcheckAndStartContainer
swapcheckAndStartContainer
. /root/container/cpu_mapping.sh
cpu_mappings $cont_name $cpu $totalCpuSplitCount $cpu_group_no $cn_cpu_type $sharedDistribOf25PercentCount
createSystemdUnit "$cont_name" "$ram" "$vlanid"   # creating systemd unit file to be started as systemd service
#systemd-run --scope  -p MemoryLimit=${ram}G /root/container/create_container.sh $1 $2 $3
remove_ip_from_cFile_if_exits
systemctl enable $file_name
 if [[ $is_datasafe -eq 1 ]] ; then
    touch /tmp/$cont_name-datasafe
    if [ $? -eq 0 ] ; then
        log "Successfully touched datasafe file for $cont_name"
    else
        log "Unable to create datasafe file for $cont_name"
        exit 1;
    fi
 fi

systemctl start $file_name
create_container_exit_status=$?


if [[ $is_datasafe -eq 1 ]] ; then
    rm -rf  /tmp/$cont_name-datasafe
    if [ $? -eq 0 ] ; then
        log "Successfully removed datasafe file for $cont_name"
    else
        log "Unable to remove datasafe file for $cont_name"
        exit 1;
    fi
 fi


        if [ $create_container_exit_status -eq 0 ];then
        log "Created."
	data_add $keyvalue $domain
        else
        log "Error during create container,check /var/log/sas.log"
        exit $create_container_exit_status
        fi

else
log "Improper or no RAM value"
fi





