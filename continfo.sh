CONTAINERNAME=`df -h --output=source |grep mapper |cut -f 4 -d "/" |cut -f 2 -d "-"| cut -d't' -f2`
	echo "NAME=Container-$CONTAINERNAME" > /home/patcher/.container_info
CONFILESYSNNAME=`df -h --output=source |grep mapper |cut -f 4 -d "/"`
MEMORY=`cat /meminfo |grep "^MemTotal" | tr -d ' ' | cut -f 2 -d ":"| cut -d'k' -f1` 
	echo "MEMSIZE=$MEMORY" >> /home/patcher/.container_info
DISK=`df -k |grep $CONFILESYSNNAME |awk '{print $2}'`
	echo "DISKSIZE=$DISK" >> /home/patcher/.container_info
DEVID=`dmsetup info $CONFILESYSNNAME |grep -i Major |awk '{ print $4 }'`
	echo "DEVMAPPERID=dm-$DEVID" >> /home/patcher/.container_info
DEVIFCNAME=`ip addr show | awk '/inet.*brd/{print $NF}'`
	echo "IFCNAME=$DEVIFCNAME" >> /home/patcher/.container_info
