#!/bin/bash
#It's used to delete contaienrs from HOST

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
addToOutput(){
        OUTPUT="$OUTPUT'$1' : '$2', "
}

returnOutput(){
        echo "{${OUTPUT%,*}}"
}

replaceWithComma() {
        echo $1 | sed -e 's/\s/,/g'
}



conts=$(echo $1 | sed -e 's/,/ /g')
error_con=()
deleted_con=()
EXISTING_CONTS=$(ls -al /usr/lib/systemd/system/Container-* 2>/dev/null|awk '{print $9}' |cut -d "/" -f6 |cut -d "." -f1)

	for cont in $conts
	do
	logContainerandSas $cont "***Going to delete $cont***"  > /dev/null 2>&1
                echo $EXISTING_CONTS | grep -iqw $cont
                if [ $? -eq 1 ]; then
                        logContainerandSas $cont "$cont not found in host"  > /dev/null 2>&1
                        deleted_con+=("$cont");
                        continue;
                fi
	STATUS=$(systemctl is-active $cont)
        if [ "${STATUS}" = "active" ]; then
          logContainerandSas $cont "Going to stop $cont"  > /dev/null 2>&1
               systemctl stop $cont
                STATUS=$(systemctl is-active $cont)
                        if [ "${STATUS}" != "active" ] ; then
                                logContainerandSas $cont "Container $cont stopped sucessfully"  > /dev/null 2>&1
				sleep 2
                        else
                                logContainerandSas $cont "The Container $cont stop failed"  > /dev/null 2>&1
                        fi
            else
                logContainerandSas $cont "$cont is already stopped"  > /dev/null 2>&1
        fi


	logContainerandSas $cont " Destroying container $cont"  > /dev/null 2>&1
	
	cont_partition_number=`echo $cont|cut -d- -f2`
        hdd_disk_count=`fdisk -l 2>/dev/null|grep -w cont${cont_partition_number} |awk '{print $2}'|tr -d :|wc -l`
        deletionstatus=0
        for i in `seq 1 $hdd_disk_count`; do
        hdd_disk=`fdisk -l 2>/dev/null|grep -w cont${cont_partition_number} |awk '{print $2}'|tr -d : | awk 'NR=='$i''`
        umount $hdd_disk > /dev/null 2>&1
        mkfs.ext4 $hdd_disk > /dev/null 2>&1
	mkst=$?
        if [ $mkst -ne 0 ];then
		logContainerandSas $cont "Unable to wipe data from $hdd_disk"  > /dev/null 2>&1
		deletionstatus=1
                error_con+=("$cont")
                break;
	else
                logContainerandSas $cont "Data wiped from $hdd_disk and $cont deleted Sucessfully "  > /dev/null 2>&1
		echo $hdd_disk | grep  "tmp\|var\|home\|disk*" > /dev/null 2>&1
		if [ $? -eq 0  ] ;then	
			log "$hdd_disk is not a root partition"  > /dev/null 2>&1
		fi
        fi
	done

        . /root/container/util/cont_configuration.sh
        cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont/$CONTAINER_DETAILS_FILE_NAME
        if [[ $deletionstatus -eq 0 && -f "$cFile" ]]; then
                 chattr -R -i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont > /dev/null 2>&1
                 sed -i 's/^IpAddress.*/IpAddress=/' "$cFile" > /dev/null 2>&1
                 sed_status=$?
                 if [ $sed_status -ne 0 ];then
                          logContainerandSas $cont "Unable to remove IpAddress from container_details file."  > /dev/null 2>&1
                          deletionstatus=1
                          error_con+=("$cont")
                else
                        logContainerandSas $cont "Removed IpAddress from container_details file."  > /dev/null 2>&1
                fi
                chattr -R +i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont > /dev/null 2>&1
        fi

	if [ $deletionstatus -eq 0 ] ; then
	       if [ -f /usr/lib/systemd/system/$cont.service ];then
		 rm -f /usr/lib/systemd/system/$cont.service
	       fi
               deleted_con+=("$cont")
	fi
done
	if [ ! -z "${error_con[*]}" ]; then
	addToOutput deleteError $(replaceWithComma "${error_con[*]}")
        addToOutput deleteSuccess $(replaceWithComma "${deleted_con[*]}")
	else
	addToOutput deleteSuccess $(replaceWithComma "${deleted_con[*]}")
	fi
        returnOutput
