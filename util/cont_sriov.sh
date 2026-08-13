#!/bin/bash

cont_name=$1
function_name=$2
. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name/$CONTAINER_DETAILS_FILE_NAME

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
        echo ". . . $@ . . ."
}

get_physical_interfaces()
{
      read phy_interface1 phy_interface2 <<< $(awk -F': ' '/Slave Interface/ {printf "%s ",$2}' /proc/net/bonding/bond0 | awk '{print $1, $2}')
      if [[ -z "$phy_interface1" || -z "$phy_interface2" || "$phy_interface1" == "$phy_interface2" ]]; then
         log "Unable to get Interface details from bond. Container creation of network type SRIOV aborted."
         exit 1;
      fi
}

get_vf_details_from_host()
{
      get_physical_interfaces
      if [ $? -ne 0 ]; then
         exit 1;
      fi
      cont_no=$(cut -d "-" -f 2 <<< "$cont_name")
      vf_no=$((cont_no - 1))
      vf_eth0=$(ls /sys/class/net/$phy_interface1/device/virtfn$vf_no/net)
      if [[ $? -ne 0 || -z "$vf_eth0" ]]; then
         log "Unable to get virtual function for $cont_name. virtual function - $vf_no not available in $phy_interface1"
         exit 1;
      fi
      vf_eth1=$(ls /sys/class/net/$phy_interface2/device/virtfn$vf_no/net)
      if [[ $? -ne 0 || -z "$vf_eth1" ]]; then
         log "Unable to get virtual function for $cont_name. virtual function - $vf_no not available in $phy_interface2"
         exit 1;
      fi
}

sriov_check()
{
      get_physical_interfaces
      if [ $? -ne 0 ]; then
         exit 1;
      fi
      if [[ -f "/sys/class/net/$phy_interface1/device/sriov_totalvfs" &&  -f "/sys/class/net/$phy_interface2/device/sriov_totalvfs" ]]; then
          log "SR-IOV enabled in both $phy_interface1 and $phy_interface2"
          num_vfs1=$(cat /sys/class/net/$phy_interface1/device/sriov_numvfs)
          num_vfs2=$(cat /sys/class/net/$phy_interface2/device/sriov_numvfs)
          if [[ -z "$num_vfs1" || -z "$num_vfs2" ]]; then
              log "Not able to get no of virtual functions available."
              exit 1;
          fi
          if [[ "$num_vfs1" -eq 0 || "$num_vfs2" -eq 0 ]]; then
              log "SR-IOV sevice is enabled and active but virtual functions are not created."
               exit 1;
          fi
      else
         log "Interfaces $phy_interface1 and $phy_interface2 are not SR-IOV enabled."
         exit 1;
      fi
}

validate_vfs()
{
      get_vf_details_from_host
      if [ $? -ne 0 ]; then
          exit 1;
      fi
      vf_name0=$(grep -w "interface1" $cFile | cut -d' ' -f5)
      if [[ -z "$vf_name0" ]]; then
          log "Unable to get details for vf_eth0 of SRIOV container from container_details.txt. Container creation aborted."
          exit 1;
      fi
      vf_name1=$(grep -w "interface2" $cFile | cut -d' ' -f5)
      if [[ -z "$vf_name1" ]]; then
          log "Unable to get details for vf_eth0 of SRIOV container from container_details.txt. Container creation aborted."
          exit 1;
      fi
      if [[ "$vf_eth0" != "$vf_name0" ]]; then
       sed -i "s/\<$vf_name0\>/$vf_eth0/g" $cFile
       if [ $? -ne 0 ]; then
          log "sed command to change SRIOV interface name $vf_eth0 in $cFile failed. Container creation aborted."
          exit 1;
       fi
       log "SRIOV interface name changed from $vf_name0 to $vf_eth0. So details overwritten in container_details.txt."
      fi
      if [[ "$vf_eth1" != "$vf_name1" ]]; then
       sed -i "s/\<$vf_name1\>/$vf_eth1/g" $cFile
       if [ $? -ne 0 ]; then
          log "sed command to change SRIOV interface name $vf_eth1 in $cFile failed. Container creation aborted."
          exit 1;
       fi
       log "SRIOV interface name changed from $vf_name1 to $vf_eth1. So details overwritten in container_details.txt."
      fi
      log "SRIOV interface details validation completed successfully."
}

allocate_vfs()
{
      get_vf_details_from_host
      if [ $? -ne 0 ]; then
         exit 1;
      fi
      echo "SRIOV-enabled" >> $cFile
      echo "interface1 - $phy_interface1 $vf_no $vf_eth0" >> $cFile
      echo "interface2 - $phy_interface2 $vf_no $vf_eth1" >> $cFile
      log "SRIOV virtual functions allocated for $cont_name"
}

$function_name


