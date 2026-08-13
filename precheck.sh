#!/bin/bash

#MEM_TOTAL=`awk '/MemTotal:/{print $2}' /proc/meminfo |awk '{print $1 / 1000 / 1000}' |awk -F. '{print $1}'`
MEM_TOTAL=`awk '/MemTotal/ { printf "%d \n", $2 / 1024 / 1024 }' /proc/meminfo`
LOGICAL_VOL=`lvdisplay  |grep "LV Name" |awk '{print $3}'|grep -v 'disk*\|home\|tmp\|var'|cut -d- -f1|sort --version-sort`
#EXISTING_CON=`bash /root/container/util/list_containers.sh |grep -w "Running\|Stopped" |awk '{print $1}'|cut -d- -f2 |sed 's/^/cont/g'`
EXISTING_CON=$(ls -al /usr/lib/systemd/system/Container-* 2>/dev/null|awk '{print $9}' |cut -d "/" -f6 |cut -d "-" -f2 |cut -d "." -f1|sort -n|sed 's/^/cont/g')

CNHOST_TOTAL_CPU=`lscpu |awk /'^CPU\(s\):'/'{print $2}'`

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
}


addToOutput(){
        OUTPUT="$OUTPUT'$1' : '$2', "
}

returnOutput(){
        echo "{${OUTPUT%,*}}"
}

replaceWithComma() {
        echo $1 | sed -e 's/\s/,/g'
}


getRunningContainerMemory()
{

        used_mem_from_container=0 #total ram used by existing containers
        for i in `grep -Ei 'MemoryLimit|MemoryMax' /usr/lib/systemd/system/Container-* 2>/dev/null|cut -d "=" -f2|sed 's/[^0-9]*//g'`;
	do 
	used_mem_from_container=$((used_mem_from_container+$i)); 
	done 
	#to convert kb to GB
	#used_mem_from_container=$((used_mem_from_container / (1000 * 1000 * 1000) ))
		
	CONTAINER_USED_MEM=$used_mem_from_container
}
getFreeMemory()
{
        if [[ $MEM_TOTAL -le 96 ]] ; then
	     MEM_TOTAL=$(expr $MEM_TOTAL \* 96 / 100 )
	else
	     MEM_TOTAL=$(expr $MEM_TOTAL \* 98 / 100 )
	fi
	  FREE_MEM=$(expr $MEM_TOTAL - $CONTAINER_USED_MEM)
	  TOTAL_MEM=$MEM_TOTAL
}

getFreeContainers(){

        for lv in $LOGICAL_VOL
        do
        echo $EXISTING_CON | grep -iqw $lv
                if [ $? -eq 1 ]; then
			FREE_CON+=("$lv")
			lvnumber=`echo "$lv" |grep -i cont | grep -o '[[:digit:]]*'`
			if [ ! -z "${lvnumber// }" ];then
			      FREE_CONNAME+=("Container-"$lvnumber"")
			fi

                fi
        done
}

getCPUDetails(){

	shared_con_cpus=
        pinned_con_cpus=
        pinned_con_count=0
        for con in $(ls -al /usr/lib/systemd/system/Container-* 2>/dev/null|awk '{print $9}' |cut -d "/" -f6 |cut -d "." -f1)  ;
        do
                cpu_no=$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2 |wc -w)
                cpu_core=`nproc`
                cputypeVsGroup=`cat /usr/lib/systemd/system/$con.service | grep  -i Description |awk -F '[()]' '{print $4}'`
                cpuType=`echo $cputypeVsGroup |cut -d"-" -f1`
                cpugroup=`echo $cputypeVsGroup |cut -d"-" -f2`
                if [[ $cpu_no == 0 ]] ; then
                    con_count=`nproc`
		    con_cpu_pin=`lscpu |grep -i On-line |awk '{print $4}'`
                con_cpu_details=$con@$cpu_core
                shared_con_cpus+=$con_cpu_details@$con_cpu_pin,
                elif [[ $cpuType == "shared" ]] && [[ $cpu_no -ne 0 ]] ; then
                cpu_core=$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2 |wc -w)
                con_cpu_pin="node$cpugroup"
                con_cpu_details=$con@$cpu_core
                shared_con_cpus+=$con_cpu_details@$con_cpu_pin,
                elif [[ $cpuType == "pinned" ]] && [[ $cpu_no -ne 0 ]] ; then
                 con_cpu_details=$con@$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2 |wc -w)
                 con_cpu_pin=$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2)
                 con_count=$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2 |wc -w)
                 pin_value=$(echo $con_cpu_pin | sed -e 's/\s/-/g')
                 pinned_con_cpus+=$con_cpu_details@$pin_value,
                 pinned_con_count=$(($pinned_con_count + $con_count))
                
                else 
                 con_cpu_details=$con@$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2 |wc -w)
                con_cpu_pin=$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2)
                con_count=$(cat /usr/lib/systemd/system/$con.service  |grep -iE "CPUAffinity|AllowedCPUs" |cut -d '=' -f2 |wc -w)
                 pin_value=$(echo $con_cpu_pin | sed -e 's/\s/-/g')
                 pinned_con_cpus+=$con_cpu_details@$pin_value,
                 pinned_con_count=$(($pinned_con_count + $con_count))
                fi

        done;
}

getFreeVfs()
{
         read phy_interface <<< $(awk -F': ' '/Slave Interface/ {printf "%s ",$2}' /proc/net/bonding/bond0 2>/dev/null| awk '{print $1}')
         used_vfs=$(ls -d /usr/lib/systemd/system/Container-* 2>/dev/null| wc -l)
         total_vfs=$(cat /sys/class/net/$phy_interface/device/sriov_totalvfs 2>/dev/null)
         
         if [[ -z "$total_vfs" ]]; then
                free_vfs=-1
         else
                free_vfs=$((total_vfs - used_vfs))
         fi

}

sriovCheck(){
        SRIOV=$(systemctl is-enabled sriov_vf.service 2>&1)
        if [[ "$SRIOV" == "enabled" ]]; then
           getFreeVfs                              
           addToOutput freevfs $free_vfs
        fi
}

ContainerHostDetails(){

        total_lv=`lvs --noheadings |grep -v 'disk*\|home\|tmp'| wc -l`
        addToOutput totalLV $total_lv

        addToOutput freeLV ${#FREE_CON[*]}

        used_lv=$(expr $total_lv - ${#FREE_CON[*]})
        addToOutput usedLV $used_lv

        addToOutput freeMem $FREE_MEM

        addToOutput totalMem $TOTAL_MEM

        addToOutput freeLVName $(replaceWithComma "${FREE_CON[*]}")

	addToOutput freeContainerName $(replaceWithComma "${FREE_CONNAME[*]}")
	
	
        addToOutput cpu $CNHOST_TOTAL_CPU

        getCPUDetails

        addToOutput CPUSharedContainers $(echo ${shared_con_cpus%,*})

        addToOutput CPUPinnedContainers $(echo ${pinned_con_cpus%,*})

        addToOutput pinnedCPUCount $pinned_con_count

	free_cpu=$(expr $CNHOST_TOTAL_CPU - $pinned_con_count)
	
	addToOutput freecpu $free_cpu
	
	numaCount=`lscpu | grep -i  "NUMA node(s)" |awk '{print $3}'`
	
	addToOutput numaCount $numaCount

        sriovCheck

        log "ContainerHost Details: $(returnOutput)"
        returnOutput

}

main () {
        getRunningContainerMemory
        getFreeMemory
        getFreeContainers

        case "$1" in
                ContainerHostDetails)ContainerHostDetails;;
        esac
}

main $@

