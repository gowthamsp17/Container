#!/bin/bash
cont_name=$1

. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name/$CONTAINER_DETAILS_FILE_NAME

if [ "x$cont_name" == "x" ];then
echo "Specify container name to stop"
echo "Currently running are..."
bash /root/container/util/list_containers.sh |grep -i running
exit 1
fi
if [ -d $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name ] ; then
        if [ -f $cFile ] ; then
                pid=`cat $cFile |grep -iw pid|cut -d "=" -f2`
                SRIOV=$(grep -w "SRIOV" $cFile | cut -d'-' -f2)
                if [[ $SRIOV == "enabled" ]];then
                   vf_eth0=$(grep -w "interface1" $cFile | cut -d' ' -f5)
                   vf_eth1=$(grep -w "interface2" $cFile | cut -d' ' -f5)
                   nsenter -i -m -n -p -u -t $pid ip link set vf_eth0 down
                   nsenter -i -m -n -p -u -t $pid ip link set vf_eth1 down
                   nsenter -i -m -n -p -u -t $pid ip link set vf_eth0 name $vf_eth0
                   nsenter -i -m -n -p -u -t $pid ip link set vf_eth1 name $vf_eth1
                   nsenter -n -t $pid ip link set $vf_eth0 netns 1
                   nsenter -n -t $pid ip link set $vf_eth1 netns 1                   
                fi
		ps aux | grep $pid | egrep $cont_name >> /dev/null
		if [ $? -eq 0 ] ; then
	                kill -9 $pid
		else
			echo "The Container $cont_name is not running"
		fi
        else
                echo "container_details.txt file missing"
        fi
else
        echo "No container of name $cont_name exists"
fi

