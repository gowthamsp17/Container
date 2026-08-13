#!/bin/bash

# CAUSTION : DO NOT RUN MANUALLY 

#This script must be called by a lxcfs.service only.
#This script stop all containers, whenever lxcfs service stopped/restarted.

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}

cont_name=`ls -al /usr/lib/systemd/system/Container-* 2>/dev/null|awk '{print $9}' |cut -d "/" -f6 |cut -d "." -f1`

stop_all_containers(){
	for i in $cont_name
	do 
			systemctl stop $i
			if [ $? -eq 0 ] ; then
				log "$i stopped sucessfully."
			else
				log "The Container $i is not running."
			fi
done
}


mount | grep "lxcfs"  >/dev/null   2>&1
exit_status=$?
if [ $exit_status -eq 0 ] ; then
   /usr/bin/fusermount -u /var/lib/lxcfs
  log "sucessfully  unmounted  /var/lib/lxcfs"
fi

log "Due to lxcfs restart/stop, Going to stop all the containers.."
stop_all_containers
log "Successfully stopped all the containers present in the host."
