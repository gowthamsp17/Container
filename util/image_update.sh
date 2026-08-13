#!/bin/bash

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}
# patching for sudoers.d in image directory

cp -r /etc/sudoers.d  /home/container/images/common/etc
	if [ $? -eq 0 ];then
           log "sudoers.d copied to $IMAGE_DIR Sucessfully"
        else
           log "sudoers.d not copied to $IMAGE_DIR"
         exit 1;
        fi
	
