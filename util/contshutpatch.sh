#!/bin/bash

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}
cont_name=`ls -al /usr/lib/systemd/system/Container-* |awk '{print $9}' |cut -d "/" -f6 |cut -d "." -f1`
CONTAINERIP=`bash /root/container/util/list_containers.sh   |cut -d ' ' -f5 |grep -v ip > /tmp/conips`
cnips=`cat /tmp/conips`
stopallcont()
{

   bash /root/container/util/stop_allcontainer.sh
	if [ $? -eq 0 ];then
           log "all containers stopped Sucessfully"
        else
           log "issue in all container stop"
         exit 1;
        fi
}

startallcont()
{
   bash /root/container/util/startall_container.sh
	if [ $? -eq 0 ];then
           log "all containers started Sucessfully"
        else
           log "issue in all container start"
        fi
}


emerpatch()
{
	rm -rf /home/container
           if [ $? -eq 0 ];then
           log "base image removed sucessfully"
        else
           log "issue in base image remove"
	 exit 1;
        fi

	if [ ! -d /home/container ]; then
        	log "Container base image not availble,starting image creation..."
		bash /root/container/util/image_creation.sh
                imagecreation_exitstatus=$?
                if [ $imagecreation_exitstatus -ne 0 ]; then
                        log "Container base image creation(image_creation.sh) failed. need to check on this."
                        rm -rf /home/container 
                        exit 1;
                else
                        log "Container base image created Sucessfully"
                fi

	else
        	log "Container base image already availble"
	fi	

}

destroy_all_containers(){
        for i in $cont_name
        do
        cont_partition_number=`echo $i|cut -d- -f2`
        hdd_disk=`fdisk -l|grep -w cont${cont_partition_number} |awk '{print $2}'|tr -d :`
        umount $hdd_disk
        mkfs.ext4 $hdd_disk
        if [ $? -eq 0 ];then
        log "Data wiped successfully from $hdd_disk"
        else
                log "Unable to wipe data from $hdd_disk"
                exit 1
        fi
        sleep 10
done
}
puppet_crtclean(){
read puppetcaname
read puppetcapatcherpassword
for i in $cnips
  do
        rexec -l patcher -p $puppetcapatcherpassword $puppetcaname sudo /usr/bin/puppet cert clean $i
        if [ $? -eq 0 ] ; then
                                log "puppet certificate cleared sucessfully for $i"
                        else
                                log "puppet certficate not cleared for $i"
                        fi
done
}
mieventdisable()
{
        for i in $cnips
          do
         cd /tmp; wget "http://eu1-mi.zohonoc.com/MIEventDisableServlet?apiKey=9af8b23b1ba11eb234c74b636c6a5301&ip=$i" &>/dev/null
        if [ $? -eq 0 ] ; then
                                echo "mi alert disabled sucessfully for $i"
                        else
                                echo "mi alert not disabled for $i,so patching process will not start,aborted"
				exit 1;
                        fi
done

}
detach_mounts()
{
        cat /proc/sys/fs/may_detach_mounts |grep "0"
        if [ $? -eq 0 ] ; then
          echo '1' >  /proc/sys/fs/may_detach_mounts
                if [ $? -eq 0 ] ; then
                    log "detach mounts config applied sucessfully "
                else
                    log "detach mounts config not applied"
                fi
        else
                log "detach mounts config already availble"
        fi
}


main()
{
	mieventdisable	
	stopallcont
	detach_mounts
	destroy_all_containers
	puppet_crtclean
	emerpatch
	startallcont
}
main
	
