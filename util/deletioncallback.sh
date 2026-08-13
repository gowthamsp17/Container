#!/bin/bash



log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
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

#Constants

AUTH_KEY_FOR_CONTAINERS=15


setParameterValue(){
contNames=$1
zacip=$2
wfhid=$3
nodeId=$4
}

success_status=0
error_status=1
timeout_status=2
deleted_status=3

send_status_to_zac(){

 for node in "${!callback_nodes[@]}"
 do
        message=$(curl --connect-timeout 30 -kfsw " Code:%{http_code}" --data "${callback_nodes[$node]}&chostNodeId=$nodeId&wfhId=$wfhid" https://$zacip/api/server/contdeletion/status)
        log "Status sent to ZAC. Response from ZAC: $message"
        echo $message| grep -q 'Code:200' #Finding code:200 to see if ZAC has updated the data successfully.
        if [ $? -ne 0 ]; then     
                log "Unable to update status - $status for $node in ZAC. Will be handled during timeout or next callback."
        else
             unset callback_nodes[$node]
        fi
  done
}





EXISTING_CONTS=$(ls -al /usr/lib/systemd/system/Container-* 2>/dev/null|awk '{print $9}' |cut -d "/" -f6 |cut -d "." -f1)

deletioncallbacktoZac(){
        if [ $# -lt 5 ]; then
           log "Invalid container deletion parameters count. Count - $#"
           exit 1;
        fi
        sleep 5
        log "parameter received :  $1 ,$2 ,$3 ,$4,$5"
        setParameterValue $1 $2 $3 $4 $5
        declare -A callback_nodes=()
        conts=$(echo $contNames | sed -e 's/,/ /g')
        IFS=',' read -a authKeys <<< $5
        authIndex=0
        contCount=0
        authkey=${authKeys[$authIndex]}
	for cont in $conts
	  do
          if [ $contCount -gt $AUTH_KEY_FOR_CONTAINERS ]; then
             contCount=0
             authIndex=$(expr $authIndex + 1)
             authkey=${authKeys[$authIndex]}
          fi
	  logContainerandSas $cont "***Going to delete $cont***"  > /dev/null 2>&1
          echo $EXISTING_CONTS | grep -iqw $cont
          if [ $? -eq 1 ]; then
                    logContainerandSas $cont "$cont not found in host"  > /dev/null 2>&1
                    callback_nodes[$cont]="contName=$cont&contStatus=$deleted_status&otkey=$authkey"
                    contCount=$(expr $contCount + 1)
                    send_status_to_zac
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
                 callback_nodes[$cont]="contName=$cont&contStatus=$error_status&otkey=$authkey"
                 deletionstatus=1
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
                            callback_nodes[$cont]="contName=$cont&contStatus=$error_status&otkey=$authkey"
                            deletionstatus=1
                    else
                            logContainerandSas $cont "Cleared IpAddress value from $cFile" > /dev/null 2>&1
                    fi
                    chattr -R +i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont > /dev/null 2>&1
          fi

	  if [ $deletionstatus -eq 0 ] ; then
	       if [ -f /usr/lib/systemd/system/$cont.service ];then
		 rm -f /usr/lib/systemd/system/$cont.service
	       fi
	       callback_nodes[$cont]="contName=$cont&contStatus=$success_status&otkey=$authkey"
	  fi
	  contCount=$(expr $contCount + 1)
          send_status_to_zac
        done
        send_status_to_zac
}

onTimeOut(){
     log "parameter received :  $1"
     success_con=()
     timeout_con=()
     conts=$(echo $1 | sed -e 's/,/ /g')
     if [ -z "$conts"  ] ; then
        log "container names cannot be empty."
        exit 1;
     fi
     for cont in $conts
        do
          if [ ! -f /usr/lib/systemd/system/$cont.service ] ; then
               success_con+=("$cont")
          else
              timeout_con+=("$cont")
          fi
    done
    if [ ! -z "${success_con[*]}" ] && [ ! -z "${timeout_con[*]}" ]; then
    addToOutput deletionTimeout $(replaceWithComma "${timeout_con[*]}")
    addToOutput deleteSuccess $(replaceWithComma "${success_con[*]}")
    elif [ ! -z "${success_con[*]}" ] ; then
        addToOutput deleteSuccess $(replaceWithComma "${success_con[*]}")
    else
       addToOutput deletionTimeout $(replaceWithComma "${timeout_con[*]}")
    fi
    returnOutput
}

main () {
	log "****** Action: $1 started ******"
	case "$1" in
		deletionCallBack)
	           deletioncallbacktoZac $2 $3 $4 $5 $6;; 
	        onTimeOut)
	           onTimeOut $2;; 
	esac
	log "****** Action: $1 completed ******"
}

main $@
