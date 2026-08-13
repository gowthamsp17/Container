# USAGE :
# bash create_all_cont.sh <RAM_SIZE_IN_GB> <CONTAINER_COUNT>
#
ram=$1
no_of_containers_needed=$2

Created_Cont_Count=`cat /etc/rc.local |grep "^bash /root/container/create_container.sh Container-"|wc -l`
Lvm_Count=`lvdisplay  |grep "LV Name" |awk '{print $3}' |awk -F / '{print $4}'|sort|wc -l`
Available_Unused_Lvm_Count=$(( Lvm_Count - Created_Cont_Count))

log()
{   
	logger -p local2.info -t \($USER\) $0 [$$] "$@"
		echo ". . . $@ . . ."
} 

argumentCheck() {

	if [ $# -ne 2 ];then
        alertUsage $@
    fi
}

checkRAMavailability(){
	
	totalMem=`grep -i MemTotal /proc/meminfo|tr -d '[[ MemTotal:space:kB ]]'`
	freeMem=`grep -i MemAvailable /proc/meminfo|tr -d '[[ MemAvailable:space:kB ]]'`
	contMemKB=$(( ram * 1024 * 1024 ))
	canStart=$((freeMem - (1024 * 1024)  - contMemKB))
	totalRamUsed=0 #total ram used by existing containers
	for i in `grep -i "Container" /etc/rc.local |cut -d" " -f4`; do totalRamUsed=$((totalRamUsed+$i)); done	
	totalRamUsed=$(( totalRamUsed * 1024 * 1024 ))
	RequiredRam=$(( contMemKB * no_of_containers_needed  ))
	AvailableFreeRam=$(( totalMem - totalRamUsed - (1024 * 1024) ))
	if [ $RequiredRam -lt $AvailableFreeRam ];then
		continue
	else
		echo "ERROR: No RAM available to create $no_of_containers_needed number of Container in this Server"
        echo "ERROR: Available Unused/Free RAM is $Available_free_Ram G"
        echo "exiting with non zero status"
        exit 3
	fi
}

checkDiskAvailability(){


	if [ $Created_Cont_Count -eq $Lvm_Count ]
    then
        echo "WARNING: Already all the Container are created and you can't create additional Container in this server"
        exit 2
    fi
	## Existing Container count check
    if [[ $no_of_containers_needed -lt $Available_Unused_Lvm_Count || $no_of_containers_needed -eq $Available_Unused_Lvm_Count ]]
    then
            continue
    else
            echo "ERROR: No disk space available to create $no_of_containers_needed number of Container in this Server"
            echo "ERROR:  You can create only $Available_Unused_Lvm_Count number of Container"
            echo "exiting with non zero status"
            exit 2
    fi

}

checkResourceAvailability() {

	checkDiskAvailability
	checkRAMavailability

}

alertUsage(){
	clear
    echo "###############################################################################"
    echo "WARNING::Create Container required following args, but count of args passed is $# ($@)"
    echo "Usage  : bash $0 <memorysize_in_GB> <NUMBER_OF_CONTAINERS_TO_BE_CREATED>"
    echo "Example: ${bold}bash $0 8 5${normal}"
    echo "###############################################################################"
    echo "exiting with non zero status"
    exit 1
}

initiateContainerCreation () {

	for cont in `seq 1 $no_of_containers_needed`;
	do

		bash /root/container/start_container.sh $ram > /dev/null
		if [ $? -eq 0 ];then
        	echo "$cont Created"
        else
            echo "$cont - Failed"
        fi


	done

}

main() {

	argumentCheck $@
	echo ""
    echo "INFO: Number of Container(s) already created = $Created_Cont_Count"
    echo ""
    checkResourceAvailability
    initiateContainerCreation
    bash /root/container/util/list_containers.sh
}

main $@
