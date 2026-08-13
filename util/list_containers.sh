


mi_list_container(){
   for i in $list
   do
        pid=`grep -iw pid $i/container_details.txt |cut -d"=" -f2 2>/dev/null`
#        ps -aux |grep -iw $pid |grep -iEv "grep"|grep -i container > /dev/null
        container_name=`echo $i|cut -d"/" -f5`
        if [  -f /proc/$pid/cmdline ] ; then
        cat /proc/$pid/cmdline | grep "$container_name" 2>/dev/null   1>/dev/null
        if [ $? -ne 0 ]; then
                continue;
        fi
        else
          continue;
        fi
        ip_addr=`grep -iw IpAddress $i/container_details.txt |cut -d"=" -f2`
        echo -e $container_name "\t" $pid "\t\t" $ip_addr
   done
   exit 0;
}
list_container(){
  for i in $list
  do
	pid=`grep -iw pid $i/container_details.txt |cut -d"=" -f2 2>/dev/null`
        container_name=`echo $i|cut -d"/" -f5`
	#ps -aux |grep -iw $pid |grep -iEv "grep"|grep -i container > /dev/null

        if [  -f /proc/$pid/cmdline ] ; then
          cat /proc/$pid/cmdline | grep "$container_name" 2>/dev/null   1>/dev/null
          if [ $? -eq 0 ]; then
                curr_status="Running"
          else
             if [ -f /usr/lib/systemd/system/$container_name.service ];then
                        curr_status="Stopped"
             else
                        curr_status="Deleted"
             fi
          fi
        else
           if [ -f /usr/lib/systemd/system/$container_name.service ];then
                        curr_status="Stopped"
            else
                        curr_status="Deleted"
           fi
        fi

#	if [ $? -eq 0 ]; then
#		curr_status="Running"
#	else	
#		if [ -f /usr/lib/systemd/system/${i}.service ];then 
#			curr_status="Stopped"
#		else 
#			curr_status="Deleted"
#		fi
#	fi
	ip_addr=`grep -iw IpAddress $i/container_details.txt |cut -d"=" -f2`
	mac_addr=`grep -iw MacAddress $i/container_details.txt |cut -d"=" -f2`
	disk_number=`cut -d "-" -f 2 <<< "$container_name"`
        hdd_disk_size=`lsblk -b|grep -w cont${disk_number}|sort -u |awk '{print $4}'|awk '{n += $1}; END {printf "%.0f\n",n}'`

        SRIOV=$(grep -w "SRIOV" $i/container_details.txt | cut -d'-' -f2)
        default_interface=$(ip -o -4 route show to default | awk '{print $5}')
        if [[ "$SRIOV" == "enabled" ]];then
           network_type="SRIOV"
        elif [[ "$default_interface" == "br0" ]];then
           network_type="Macvlan"
        elif [[ "$default_interface" == "macvtap0" ]];then
           network_type="Macvtap"
        else
           network_type="Unknown"
        fi
	if [ -f /usr/lib/systemd/system/$container_name.service ];then
		ram=`grep -Ei 'MemoryLimit|MemoryMax' /usr/lib/systemd/system/$container_name.service |cut -d= -f2|sed 's/[^0-9]*//g'`
                swap=`grep -i 'MemorySwapMax' /usr/lib/systemd/system/$container_name.service |cut -d= -f2|sed 's/[^0-9]*//g'`
		#ram=$(( ramInBytes / 1024 / 1024 / 1024 ))
		cpu=`grep -iE "CPUAffinity|AllowedCPUs" /usr/lib/systemd/system/$container_name.service |cut -d= -f2 |wc -w`
                cputypeVsGroup=`cat /usr/lib/systemd/system/$container_name.service | grep  -i Description |awk -F '[()]' '{print $4}'`
                cpuType=`echo $cputypeVsGroup |cut -d"-" -f1`
                cpugroup=`echo $cputypeVsGroup |cut -d"-" -f2`
                if [[ ! $cpugroup =~ [0-9]  ]]; then
                   cpugroup=0
                fi

		if [ $cpu -eq 0 ] ; then
		   cpuPinned="disabled"
	           cpu=`nproc`
                elif [[ $cpuType == "shared" ]] && [[ $cpu -ne 0 ]] ; then
                   cpuPinned="disabled"
                elif [[ $cpuType == "pinned" ]] && [[ $cpu -ne 0 ]] ; then
                   cpuPinned="enabled"
		else
	           cpuPinned="enabled"
		fi	
                if [[ -z $swap ]]; then
                     swap="default"
                elif [[ $swap -eq 0 ]]; then
                     swap="disabled"
                elif [[ $swap -gt 0 ]]; then
                    swap="enabled"
                fi
	else
		ram=0
		cpu=0
		cpuPinned="disabled"
		cpugroup=0
                swap="default"
	fi
	echo -e $container_name "\t" $pid "\t\t" $ip_addr "\t" $mac_addr "\t" $ram "\t" $curr_status "\t" $hdd_disk_size "\t" $cpu "\t\t" $cpuPinned "\t" $cpugroup "\t" "$swap" "\t" "$network_type"
  done
  exit 0;
}

. /root/container/util/cont_configuration.sh
list=`ls -d $BASE_CONTAINER_DETAILS_FILES_LOCATION/Container* 2>/dev/null`

if [[  $1 == "MI" ]] ; then
    echo -e "Name" "\t\t" "pid" "\t\t" "ip" 
    echo "---------------------------------------------"
    mi_list_container
else
  echo -e "Name" "\t\t" "pid" "\t\t" "ip" "\t\t" "mac" "\t\t\t" "ram" "\t" "status" "\t" "HddSize" "\t" "CPUCores" "\t" "CpuPinned" "\t" "CpuGroup" "\t" "Swap" "\t" "NetworkType"
  echo "-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------"
  list_container
fi


