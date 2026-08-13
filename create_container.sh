#!/bin/bash


#grep -w "CentOS.*release 7" /etc/centos-release>>/dev/null ; os_version_check=$?
Linux_distro=`cat /etc/os-release | grep -iw "NAME" | cut -d "\"" -f2 | awk '{print $1}'|tr [:upper:] [:lower:]`

cont_name=$1
ram=$2
vlanid=$3
keyvalue=$4
	
def_interface=$(ip -o -4 route show to default | awk '{print $5}')
SRIOV=$(systemctl is-enabled sriov_vf.service 2>&1)

. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name/$CONTAINER_DETAILS_FILE_NAME

if [[ "$SRIOV" == "enabled" ]]; then
     interface_name="bond0"
elif [[ $def_interface == br0 ]];then
        interface_name="br0"
        bridge_if="br0"
	if [[ $vlanid -ne 0 ]];then
	  interface_name="br$vlanid"
	fi
else
        interface_name="bond0"
        bridge_if="bond0"
	if [[ $vlanid -ne 0 ]];then
	  interface_name="bond0.$vlanid"
	fi
fi

if [ -z "${cont_name// }" ]; then
		existing_cont=`ls -d $BASE_CONTAINER_DETAILS_FILES_LOCATION/Container-* |cut -d"-" -f2|sort -nr|wc -l`
		current_count=`expr $existing_cont + 1` # [[ $existing_cont ++ ]]
		cont_name="Container-"$current_count
		root_part=`fdisk -l|grep -w cont${current_count}--root|awk '{print $2}'|tr -d :|grep -v disk*`
		if [  -z "${root_part// }" ]; then	
                hdd_disk=`fdisk -l|grep -w cont${current_count} |awk '{print $2}'|tr -d :|grep -v disk*`
		else
		hdd_disk=`fdisk -l|grep -w cont${current_count}--root |awk '{print $2}'|tr -d :|grep -v disk*`
		fi
	else
		if [ -d $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name ] ; then
               		mac_add=`cat $cFile |grep -iw MacAddress|cut -d "=" -f2`     
               	fi
		disk_number=`cut -d "-" -f 2 <<< "$cont_name"`
		root_part=`fdisk -l|grep -w cont${disk_number}--root|awk '{print $2}'|tr -d :|grep -v disk*`
		if [  -z "${root_part// }" ]; then
                hdd_disk=`fdisk -l|grep -w cont${disk_number} |awk '{print $2}'|tr -d :|grep -v disk*`
		else
		hdd_disk=`fdisk -l|grep -w cont${disk_number}--root |awk '{print $2}'|tr -d :|grep -v disk*`
		fi
	fi

ch_root_dir="/$cont_name"
container_if=""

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

if [[ "$SRIOV" != "enabled" ]]; then
   grep -w -q "SRIOV" $cFile
   if [ $? -eq 0 ]; then
      logContainerandSas $cont_name "SR-IOV service not enabled but $cFile contains SR-IOV interface information. Container creation aborted."
      exit 1;
   fi
elif [[ "$SRIOV" == "enabled" ]]; then
     systemctl is-active sriov_vf.service -q
     if [ $? -ne 0 ]; then
         logContainerandSas $cont_name "SR-IOV service is enabled but not active. Container creation aborted."
         exit 1;
     fi
     /root/container/util/cont_sriov.sh $cont_name sriov_check
     if [ $? -ne 0 ]; then
         logContainerandSas $cont_name "SRIOV check failed. Container creation aborted."
         exit 1;
     fi

fi

usage()
{

	if [ "$EUID" -ne 0 ] ; then
		logContainerandSas "$cont_name" "You must be a root user to start a container. Container creation aborted."
	exit 1;
	fi
	
	if [ ! -f /root/container/create_container.sh ] ; then						
		logContainerandSas "$cont_name" "Container scripts must be placed only in /root/container directory. Container creation aborted."
		exit 1;
	fi

	#if [ $os_version_check -ne 0 ] ; then
#		logContainerandSas "$cont_name" "OS version rule violated. Container creation aborted."
#	        exit 1;
#	fi
        if [ -z $Linux_distro ] ||  ([ $Linux_distro != "centos" ] && [ $Linux_distro != "debian" ]) ;then
           logContainerandSas "$cont_name" "Linux distro rule violated. Container creation aborted."
           exit 1;
        fi

	
	if [ -z "${interface_name// }" ] ; then
	        logContainerandSas "$cont_name" "Interface name empty. Container creation aborted."
	        exit 1;
	fi

	ifconfig | grep -w $interface_name >> /dev/null
	if [ $? -ne 0 ] ; then
		logContainerandSas "$cont_name" "Interface $interface_name missing. Container creation aborted."
		exit 1;
	fi

	fdisk -l | grep -w $hdd_disk >> /dev/null
	if [ $? -ne 0 ] ; then
		logContainerandSas "$cont_name" "Disk $hdd_disk missing. Container creation aborted."
		exit 1;
	fi

	if [ -z "${ram// }" ] ; then 
		logContainerandSas "$cont_name" "RAM value missing or improper RAM value. Container creation aborted."
		exit 1;
	fi
	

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

validate()
{
		if [ -d $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name ] && [ -f $cFile ]; then
			log "Already a container with same name present. Trying to restart.." > /dev/null
                        chattr -R -i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name
                        if [ $? -eq 0 ]; then
                           log "Successfully removed the immutable attribute (i) from $cFile."
                        else
                           log "Unable to remove the immutable attribute (i) from $cFile. Container creation aborted."
                           exit 1;
                        fi
			run_cont_pid=`cat $cFile |grep -iw pid|cut -d "=" -f2`
			ip_add_cont=`cat $cFile |grep -iw IpAddress|cut -d "=" -f2`
			mac_add_cont=`cat $cFile |grep -iw MacAddress|cut -d "=" -f2`
		
			if [ x$run_cont_pid == x ]; then
				log "Only Container's directory is present." > /dev/null
			else
		                ps -ef |grep -iw "$cont_name" |grep -iEv "grep"|grep -iw "container.sh" |egrep -v "grep|allns" 2>/dev/null
				exit_status=$?
					if [ $exit_status -eq 0 ] ; then
						log "Container is already running , so not started again"
						nsenter -i -m -n -p -u -t $run_cont_pid ip addr |grep -iw $ip_add_cont > /dev/null
						exit_status=$?
							if [ $exit_status -eq 0 ] ; then
								log "Container IP is $ip_add_cont" > /dev/null
							fi
						log "Exiting"
						exit 201
					else 
						sed -i "s/\<$run_cont_pid\>//g" $cFile
					        if [ $? -eq 0 ] ; then
						    log "previous container PID $run_cont_pid removed from $cFile"
						else
	                                                   log "previous container PID not removed"
                                                           exit 1;
						fi
					fi
			fi
		else
			mkdir -p $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name
                        if [ $? -eq 0 ]; then
                            log "cFile directory $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name created successfully."
                        else
                            log "Unable to create cFile directory $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name. Container creation failed."
                            exit 1;
                        fi
		fi
                if [ -d $ch_root_dir ]; then
                        log "chroot directory $ch_root_dir already present."
                else
                       mkdir -p $ch_root_dir
                       if [ $? -eq 0 ]; then
                            log "chroot directory $ch_root_dir created successfully."
                       else
                            log "Unable to create chroot directory $ch_root_dir. Container creation failed."
                            exit 1;
                       fi
                fi         
}

create_macvlan()
{
	chld_pid=$1
	host_if=$2
	container_if="cont`echo $cont_name |cut -d"-" -f2`" #params $1-container pid $2-host if name where to assign macvlan address.
		
	log "Creating macvlan. PID: $chld_pid Host Interface: $host_if  Container Interface:$container_if"  > /dev/null       
		if [ "x$mac_add" == "x" ]; then
			ip link add link $host_if $container_if type macvlan mode bridge
			exit_status=$?
			checkstatus $exit_status "ip link add link $host_if $container_if type macvlan" ""
			logContainerandSas "$cont_name" "Added MACVLAN without any MAC input" 
			mac_add=`ip link show |grep -A 2 $container_if |sed -n 2p|awk '{print $2}'`
			log "MAC got for $container_if. The MAC Address is $mac_add " > /dev/null
		else
			ip link add link $host_if $container_if address $mac_add type macvlan mode bridge
			exit_status=$?
			checkstatus $exit_status "ip link add link $host_if $container_if type macvlan mode bridge" ""
			logContainerandSas "$cont_name" "Added MACVLAN with MAC address $mac_add"  > /dev/null
		fi

	ip link set $container_if netns /proc/$chld_pid/ns/net
	exit_status=$?
	checkstatus $exit_status "ip link set dev $veth_host_name addr $mac" "Not able to set MACVLAN to ns."
}
create_macvtap()
{
        chld_pid=$1
        host_if=$2
        container_if="cont`echo $cont_name |cut -d"-" -f2`" #params $1-container pid $2-host if name where to assign macvtap address.

        log "Creating macvtap. PID: $chld_pid Host Interface: $host_if  Container Interface:$container_if"  > /dev/null
                if [ "x$mac_add" == "x" ]; then
                        ip link add link $host_if name $container_if type macvtap mode bridge
                        exit_status=$?
                        checkstatus $exit_status "ip link add link $host_if name $container_if type macvtap" ""
                        logContainerandSas "$cont_name" "Added MACVTAP without any MAC input"
                        mac_add=`ip link show |grep -A 2 $container_if |sed -n 2p|awk '{print $2}'`
                        log "MAC got for $container_if. The MAC Address is $mac_add " > /dev/null
                else
                        ip link add link $host_if name $container_if address $mac_add type macvtap mode bridge
                        exit_status=$?
                        checkstatus $exit_status "ip link add link $host_if name $container_if type macvtap mode bridge" ""
                        logContainerandSas "$cont_name" "Added MACVTAP with MAC address $mac_add"  > /dev/null
                fi

        ip link set $container_if netns /proc/$chld_pid/ns/net
        exit_status=$?
        checkstatus $exit_status "ip link set dev $veth_host_name addr $mac" "Not able to set MACVTAP to ns."
}

create_vethpair(){
	chld_pid=$1
	veth_host_name="$cont_name"0
	veth_guest_name="$cont_name"1
#log $veth_host_name $veth_guest_name. #replace br0 with proper bridge device.
	/sbin/ifconfig | grep "$bridge_if"
	status=`echo $?`
	log "Status " $status
	if [ $status -ne 0 ]; then
		log "Bridge Interface br0 not present. Create br0 using brctl"
		exit 1
	fi
## Check for br0
## check error conditions for each cmd exec
	if [ "x$mac_add" == "x" ]; then

		ip link add $veth_host_name type veth peer name $veth_guest_name 
		exit_status=$?
		checkstatus $exit_status "ip link add $veth_host_name type veth peer name $veth_guest_name address $mac_add"

		log "Added MACVLAN without any MAC input" 
		mac_add=`ip link show |grep -A 2 $veth_guest_name |sed -n 2p|awk '{print $2}'`
		log "MAC got for $container_if. The MAC Address is $mac_add " > /dev/null
	else
		ip link add $veth_host_name type veth peer name $veth_guest_name  address $mac_add
		exit_status=$?
		checkstatus $exit_status "ip link add $host_if $container_if type macvlan mode bridge" ""
		log "Added MACVLAN with MAC address $mac_add"  > /dev/null
	fi
	log "$veth_host_name $veth_guest_name added"
	container_if=$veth_guest_name
	ip link set $veth_guest_name netns /proc/$chld_pid/ns/net
	exit_status=$?
	checkstatus $exit_status "ip link set $veth_guest_name netns /proc/$chld_pid/ns/net failed"
	log "$veth_guest_name moved to ns"
	brctl addif $bridge_if $veth_host_name
	exit_status=$?
	checkstatus $exit_status " brctl addif $bridge_if $veth_host_name"
	ip link set $veth_host_name up
}


log_container_details() 
{
	if grep "$1"  $cFile;then
		sed -i "/pid/c $1=$2" $cFile
		echo "Container started with new PID $2 and overwrited in $cFile"
	else
	echo $cont_name created > $cFile
	echo "$1=$2" >> $cFile
	fi
}

prepare_and_move_vfs()
{
    phy_interface=$1
    vf_no=$2
    vf_name=$3
    to_name=$4

    ip link set dev $phy_interface vf $vf_no vlan $vlanid trust on
    exit_status=$?
    checkstatus $exit_status "ip link set dev $phy_interface vf $vf_no vlan $vlanid trust on" ""
    log "Virtual function $vf_no of $phy_interface is set with vlan id $vlanid and trust on."

    ip link set $vf_name netns /proc/$ch_pid/ns/net
    exit_status=$?
    checkstatus $exit_status "ip link set $vf_name netns /proc/$ch_pid/ns/net" ""
    log "Virtual function $vf_name moved to $cont_name namespace."

    nsenter -i -m -n -p -u -t $ch_pid ip link set $vf_name name $to_name
    exit_status=$?
    checkstatus $exit_status "nsenter -i -m -n -p -u -t $ch_pid ip link set $vf_name name $to_name" ""
    log "Virtual function $vf_name name changed to $to_name inside $cont_name namespace. "

}

create_sriov()
{
    vf_details=$(grep -w "SRIOV" $cFile | cut -d'-' -f2)
    if [[ "$vf_details" == "enabled" ]]; then
       /root/container/util/cont_sriov.sh $cont_name validate_vfs
       if [ $? -ne 0 ]; then
          log "Failed during validation of allocated virtual function for $cont_name. Container creation aborted."
          exit 1;
       fi
    else
       /root/container/util/cont_sriov.sh $cont_name allocate_vfs
       if [ $? -ne 0 ]; then
          log "Failed during allocation of virtual function for $cont_name. Container creation aborted."
          exit 1;
       fi
    fi
    read phy_interface1 vf_no0 vf_eth0 <<< $(awk -F'-' '/interface1/ {print $2}' $cFile )
    if [[ -z "$phy_interface1" || -z "$vf_no0" || -z "$vf_eth0" ]]; then
        log "Unable to get details for vf_eth0 of SRIOV container from container_details.txt. Container creation aborted."
        exit 1;
    fi
    read phy_interface2 vf_no1 vf_eth1 <<< $(awk -F'-' '/interface2/ {print $2}' $cFile )
    if [[ -z "$phy_interface2" || -z "$vf_no1" || -z "$vf_eth1" ]]; then
        log "Unable to get details for vf_eth1 of SRIOV container from container_details.txt. Container creation aborted."
         exit 1;
    fi

    log "SR-IOV interface1 $phy_interface1 $vf_no0 $vf_eth0"
    log "SR-IOV interface2 $phy_interface2 $vf_no1 $vf_eth1"
   
    prepare_and_move_vfs $phy_interface1 $vf_no0 $vf_eth0 vf_eth0
    prepare_and_move_vfs $phy_interface2 $vf_no1 $vf_eth1 vf_eth1    

    if [[ ! -z $mac_add ]]; then
      nsenter -i -m -n -p -u -t $ch_pid ip link set dev vf_eth0 address $mac_add
      exit_status=$?
      checkstatus $exit_status "nsenter -i -m -n -p -u -t $ch_pid ip link set dev vf_eth0 address $mac_add" ""
      logContainerandSas "$cont_name" "$mac_add is mac address of bond0 inside $cont_name"
    else
       mac_add=$(nsenter -i -m -n -p -u -t $ch_pid ip link show |grep -A 2 "vf_eth0" |sed -n 2p|awk '{print $2}')
       exit_status=$?
       checkstatus $exit_status "nsenter -i -m -n -p -u -t $ch_pid ip link show |grep -A 2 "vf_eth0" |sed -n 2p|awk '{print $2}'" ""
       logContainerandSas "$cont_name" "Got mac address $mac_add for $cont_name vf_eth0, which will be the mac address for bond0 inside container."
     fi

    nsenter -i -m -n -p -u -t $ch_pid bash -x /root/container/util/cont_bond0.sh
    exit_status=$?
    checkstatus $exit_status "nsenter -i -m -n -p -u -t $ch_pid bash -x /root/container/util/cont_bond0.sh" ""

    container_if="bond0"
}

get_lxcfs_version()
{
        Lxcfs_version=$(/usr/local/zoho/bin/lxcfs --version 2>&1)
        if [[ $? -ne 0 ]]; then
            log "Unable to fetch lxcfs version"
            exit 1;
        fi
}

run_lxcfs(){
   if [[ ! -d /run/lxcfs/lxcfs-$cont_name ]]; then
      mkdir -p /run/lxcfs/lxcfs-$cont_name
      exit_status=$?
      checkstatus $exit_status "mkdir -p /run/lxcfs/lxcfs-$cont_name" "mkdir failed."
      log "/run/lxcfs/lxcfs-$cont_name directory created successfully"
   fi
   if [[ ! -d /var/lib/lxcfs/lxcfs-$cont_name ]]; then
      mkdir -p /var/lib/lxcfs/lxcfs-$cont_name
      exit_status=$?
      checkstatus $exit_status "/var/lib/lxcfs/lxcfs-$cont_name" "mkdir failed."
      log "/var/lib/lxcfs/lxcfs-$cont_name directory created sucessfully"
   fi
   /usr/local/zoho/bin/lxcfs -f -l --enable-pidfd -p /run/lxcfs/lxcfs-$cont_name/lxcfs.pid /var/lib/lxcfs/lxcfs-$cont_name --runtime-dir=/run/lxcfs/lxcfs-$cont_name > /dev/null 2>&1 &
   exit_status=$?
   checkstatus $exit_status "lxcfs" "Cannot start per-instance lxcfs."
   log "Running Lxcfs in background"
}

main(){

	log "Starting container =========================="`date`"==============================="

		usage $@
		validate $@
		curr_date=`date +%s`
		log "Date  $curr_date"  > /dev/null
		log "Creating container $cont_name" > /dev/null
	        get_lxcfs_version
                if [[ "$Lxcfs_version" == "\"6.0.2\"" || "$Lxcfs_version" == "\"6.0.5\"" ]] ; then
                     log "Host has Lxcfs Version - $Lxcfs_version , starting container with per instance lxcfs"
                     run_lxcfs
                     sleep 3
                     /root/container/cgroup_namespace/allns bash /root/container/container.sh $cont_name $curr_date &
                     exit_status=$?
                     checkstatus $exit_status "allns" "Creating namespaces failed"
                     log "Cgroup Namespace enabled"
                elif [[ "$Lxcfs_version" == "3.0.0" ]] ; then
                     log "Host has Lxcfs Version - $Lxcfs_version , starting container with lxcfs service"
                     /root/container/allns bash /root/container/container.sh $cont_name $curr_date &
                     exit_status=$?
                     checkstatus $exit_status "allns" "Creating namespaces failed"
                     log "Cgroup Namespace not enabled"
                else
                    log "Unknown Lxcfs version $Lxcfs_version. Container creation aborted."
                    exit 1;
                fi

                sleep 2 # really necessary ?
	
		ch_pid=`ps aux |grep -i "container.sh $cont_name $curr_date" |egrep -v "grep|allns"|tr -s " " " " |cut -d" " -f2`
		log_container_details "pid" $ch_pid
		log "PID of container is $ch_pid"  > /dev/null
                if [[ "$SRIOV" == "enabled" ]]; then
                   create_sriov
                   if [ $? -ne 0 ]; then
                      log "Unable to move SR-IOV virtual functions into container. Container creation aborted."
                      exit 1;
                   fi
		elif [[ $def_interface == br0 ]];then
		log "Container Host has br0 interface. So our Host Interface is $interface_name"
		  create_macvlan "$ch_pid" "$interface_name"
		else
	        log "Container Host has macvtap0 interface. So our Host Interface is $interface_name"
		  create_macvtap "$ch_pid" "$interface_name"
		fi
		#create_vethpair "$ch_pid"

		mount --make-rprivate /
		log "Going to execute create_image.sh"  > /dev/null

		nsenter -i -m -n -p -u -t $ch_pid bash /root/container/create_image.sh $cont_name $container_if $hdd_disk $ch_root_dir $mac_add $ram $Linux_distro $Lxcfs_version 
		exit_status=$?
		if [ $exit_status -ne 0 ]; then
			log "create_image.sh failed. Container aborting."
			exit 1
		fi
	
		log "`cat $cFile`" 
		logContainerandSas "$cont_name" "Sucessfully created $cont_name"
		log "Started container =========================="`date`"==============================="
}

main
exit
