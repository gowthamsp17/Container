#!/bin/bash

log()
{
    logger -p local2.info -t \($USER\) $0 [$$] "$@"
    echo ". . . $@ . . . "
}

lv_list=($(lvdisplay | grep "LV Path" | grep -E "cont[0-9]+" | awk '{print $3}'| sort -V))

for ((i = 0; i < ${#lv_list[@]}; i+=1)); do
  LV_PATH=${lv_list[i]}
  e2fsck -y $LV_PATH
  exit_status=$?
  if [[ $exit_status -ne 0 ]]; then
     log "fsck on lv $LV_PATH exit with status $exit_status"
  else	  
     log "fsck completed on lv $LV_PATH"
  fi
done

