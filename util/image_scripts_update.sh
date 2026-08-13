#!/bin/bash

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
#                echo ". . . $@ . . ."
}
	
copy_container_details_file()
{
         if [[ ! -d /home/sas/zcontainers ]]; then
              mkdir -p /home/sas/zcontainers
              if [ $? -eq 0 ]; then
                   log "/home/sas/zcontainers directory created successfully."
              else
                   log "Not able to create /home/sas/zcontainers directory."
                   exit 1;
              fi
              cp -r /Container-* /home/sas/zcontainers
              if [ $? -eq 0 ]; then
                   log "Successfully copied Container details directory to /home/sas/zcontainers."
              else
                   log "Cannot copy Container details directory to /home/sas/zcontainers. Container details copy failed."
                   rm -rf /home/sas/zcontainers
                   if [ $? -ne 0 ]; then
                        log "Removed /home/sas/zcontainers from host. Kindly retry copying the Container details file."
                   else
                       log "Not able to remove /home/sas/zcontainers. Kindly remove manually from host before retrying it."
                   fi
                   exit 1;
              fi
         else
               log "Container details files are already present in /home/sas/zcontainers directory."
         fi
         chattr -R +i /home/sas/zcontainers/Container-*
         if [ $? -eq 0 ]; then
              log "Children of /home/sas/zcontainers directory is set with immutable attribute (i) ."
         else
              log "Children of /home/sas/zcontainers directory is cannot be set with immutable attribute (i) ."
              exit 1;
         fi
}

enable_contfsck()
{
    if [[ -f /usr/lib/systemd/system/contfsck.service ]]; then
       log "contfsck.service is already present in the Container Host."
    else
       cp /root/container/os_changes/contfsck.service /usr/lib/systemd/system/
       if [ $? -eq 0 ]; then
            log "copied contfsck.service to host"
       else
            log "cannot copy contfsck.service to host."
            exit 1;
       fi
       systemctl daemon-reload > /dev/null 2>&1
       systemctl enable contfsck.service > /dev/null 2>&1
       if [ $? -eq 0 ]; then
               log "contfsck.service enabled sucessfully"
       else
               log "cannot enable contfsck.service."
               exit 1;
      fi
   fi
}

main()
{
        copy_container_details_file
        enable_contfsck
}
main


