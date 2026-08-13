#!/bin/bash


cont_name=$1

. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name/$CONTAINER_DETAILS_FILE_NAME

if [ "x$cont_name" = "x" ]; then
echo "Give a container name to switch to."

echo "Running containers list"
bash /root/container/util/list_containers.sh
exit 0
fi
if [[ -d /$cont_name && -d $BASE_CONTAINER_DETAILS_FILES_LOCATION/$cont_name ]] ; then
	if [ -f $cFile ] ; then
		pid=`cat $cFile |grep -iw pid|cut -d "=" -f2`	
		nsenter -i -m -n -p -u -t $pid chroot /$cont_name /bin/bash 

	else
		echo "container_details.txt file missing"
	fi
else
	echo "No container of name $cont_name exists"
fi


