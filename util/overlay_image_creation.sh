#!/bin/bash
#Image folder creations for overlay

Linux_distro=$1
HOST_BASE_DIR=/home/container
IMAGE_DIR=/home/container/images/common

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}
centos_copyfiles()
{
	mkdir -p $HOST_BASE_DIR/images/common/var/empty/sshd $HOST_BASE_DIR/images/common/var/lib/rsyslog $HOST_BASE_DIR/images/common/var/lib/dhclient
	cp -p -r /etc/rc.d/init.d/functions $IMAGE_DIR/etc/init.d
	if [ $? -eq 0 ];then
           log "functions copied to $IMAGE_DIR Sucessfully"
        else
           log "functions not copied to $IMAGE_DIR,Container base image creation aborted."
         exit 1;
        fi

	cp -p -r /usr $IMAGE_DIR/usr
	if [ $? -eq 0 ];then
		log "/usr copied to $IMAGE_DIR Sucessfully"
	else 
		log "/usr not copied to $IMAGE_DIR,Container base image creation aborted." 	
		exit 1;
	fi  
 
	cd $IMAGE_DIR;ln -s usr/bin bin;ln -s usr/sbin sbin;ln -s usr/lib lib;ln -s usr/lib64 lib64;
	if [ $? -eq 0 ];then
		log "bin,sbin,lib,lib64 directries are soft linked with respective usr directries in $IMAGE_DIR"
	else
		log "bin,sbin,lib,lib64 directries are not soft linked with respective usr directries in $IMAGE_DIR,Container base image creation aborted."
	fi
	
	cp -p -r /var/lib/rpm $IMAGE_DIR/var/lib
	if [ $? -eq 0 ];then
                log "/var/lib/rpm copied to $IMAGE_DIR Sucessfully"
        else
                log "/var/lib/rpm not copied to $IMAGE_DIR,Container base image creation aborted."
		exit 1;
        fi
	cp -p -r /var/lib/yum	$IMAGE_DIR/var/lib
	if [ $? -eq 0 ];then
                log "/var/lib/yum copied to $IMAGE_DIR Sucessfully"
        else
                log "/var/lib/yum not copied to $IMAGE_DIR,Container base image creation aborted."
		exit 1;
        fi
}
debian_copyfiles()
{ 
	mkdir -p  $HOST_BASE_DIR/images/common/var/lib/rsyslog $HOST_BASE_DIR/var/lib/man-db 
        touch $HOST_BASE_DIR/images/common/var/lib/man-db/auto-update
        cp -p -r /usr $IMAGE_DIR/usr
        if [ $? -eq 0 ];then
                log "/usr copied to $IMAGE_DIR Sucessfully"
        else
                log "/usr not copied to $IMAGE_DIR,Container base image creation aborted."
                exit 1;
        fi

        cd $IMAGE_DIR;ln -s usr/bin bin;ln -s usr/sbin sbin;ln -s usr/lib lib;ln -s usr/lib32 lib32;ln -s usr/libx32 libx32;ln -s usr/lib64 lib64;
        if [ $? -eq 0 ];then
                log "bin,sbin,lib,lib32,libx32,lib64 directories are soft linked with respective usr directries in $IMAGE_DIR"
        else
                log "bin,sbin,lib,lib64,lib32,libx32 directories are not soft linked with respective usr directries in $IMAGE_DIR,Container base image creation aborted."
        fi

        cp -p -r /var/lib/dpkg   $IMAGE_DIR/var/lib
        if [ $? -eq 0 ];then
             log "/var/lib/dpkg copied to $IMAGE_DIR Sucessfully"
        else
             log "/var/lib/dpkg not copied to $IMAGE_DIR,Container base image creation aborted."
             exit 1;
        fi
        cp -p -r /var/lib/apt   $IMAGE_DIR/var/lib
        if [ $? -eq 0 ];then
             log "/var/lib/apt copied to $IMAGE_DIR Sucessfully"
        else
             log "/var/lib/apt not copied to $IMAGE_DIR,Container base image creation aborted."
             exit 1;
        fi
        cp -p -r /var/cache/apt   $IMAGE_DIR/var/cache
        if [ $? -eq 0 ];then
             log "/var/cache/apt copied to $IMAGE_DIR Sucessfully"
        else
             log "/var/cache/apt not copied to $IMAGE_DIR,Container base image creation aborted."
             exit 1;
        fi
}
common_copyfiles()
{
        log "Creating Container Image in $IMAGE_DIR ..."
	mkdir -p $HOST_BASE_DIR/images $HOST_BASE_DIR/images/common $HOST_BASE_DIR/images/common/home $HOST_BASE_DIR/images/common/root
	mkdir -p $HOST_BASE_DIR/images/common/etc $HOST_BASE_DIR/images/common/proc $HOST_BASE_DIR/images/common/sys $HOST_BASE_DIR/images/common/tmp
	mkdir -p $HOST_BASE_DIR/images/common/dev $HOST_BASE_DIR/images/common/dev/pts $HOST_BASE_DIR/images/common/dev/hugepages $HOST_BASE_DIR/images/common/dev/shm
        mkdir -p $HOST_BASE_DIR/images/common/run $HOST_BASE_DIR/images/common/run/lvm $HOST_BASE_DIR/images/common/srv $HOST_BASE_DIR/images/common/opt $HOST_BASE_DIR/images/common/etc/rc.d/init.d $HOST_BASE_DIR/images/common/etc/cron.d $HOST_BASE_DIR/images/common/etc/cron.hourly $HOST_BASE_DIR/images/common/etc/cron.daily $HOST_BASE_DIR/images/common/etc/cron.weekly $HOST_BASE_DIR/images/common/etc/cron.monthly 
	mkdir -p $HOST_BASE_DIR/images/common/var $HOST_BASE_DIR/images/common/var/run $HOST_BASE_DIR/images/common/var/log $HOST_BASE_DIR/images/common/var/lib/lxcfs $HOST_BASE_DIR/images/common/var/spool $HOST_BASE_DIR/images/common/var/spool/anacron $HOST_BASE_DIR/images/common/var/spool/cron $HOST_BASE_DIR/images/common/var/lib/logrotate 
	touch $HOST_BASE_DIR/images/common/var/log/sas.log
	touch $HOST_BASE_DIR/images/common/var/log/wtmp
	touch $HOST_BASE_DIR/images/common/var/log/btmp
	touch $HOST_BASE_DIR/images/common/.overlayimage
	touch /home/patcher/.hw/CONTAINERHOST
	mkdir -p /home/sas/zcontainerslog
	mkdir -p /var/lib/lxcfs
        if [ $Linux_distro == "centos" ]; then
           mkdir -p $HOST_BASE_DIR/images/common/etc/sysconfig
        fi
        cp /root/container/os_changes/$Linux_distro/init_image.sh $IMAGE_DIR
        if [ $? -eq 0 ];then
           log "init_image.sh copied to $IMAGE_DIR Sucessfully"
        else
           log "init_image.sh not copied to $IMAGE_DIR,Container base image creation aborted."
         exit 1;
        fi
        for file in `cat /root/container/os_changes/$Linux_distro/etc_files`
        do
#       log "copying $file to images folder"
        cp -p -r /etc/$file $IMAGE_DIR/etc/$file
        done
        cp -p -r /root/container/os_changes/$Linux_distro/rc.local $IMAGE_DIR/etc/rc.d
          if [ $? -eq 0 ];then
                log "rc.local copied to $IMAGE_DIR Sucessfully"
        else
                log "rc.local not copied to $IMAGE_DIR,Container base image creation aborted."
                exit 1;
        fi
        cp -p -r /root/container/os_changes/$Linux_distro/init.d $IMAGE_DIR/etc
         if [ $? -eq 0 ];then
                log "init.d copied to $IMAGE_DIR Sucessfully"
        else
                log "init.d not copied to $IMAGE_DIR,Container base image creation aborted."
                exit 1;
        fi
        if [ $Linux_distro == "centos" ]; then
           centos_copyfiles
        elif [ $Linux_distro == "debian" ] ; then
           debian_copyfiles
        fi

        cp -p -r /home/patcher/python3.8 $IMAGE_DIR/
        if [ $? -eq 0 ];then
                log "Python3.8 copied to $IMAGE_DIR Sucessfully"
	   else
                log "Python3.8 not copied to $IMAGE_DIR,Container base image creation aborted."
                exit 1;
           fi

	chmod -R 777 $IMAGE_DIR/tmp
        chmod o+t  $IMAGE_DIR/tmp
        if [ $? -eq 0 ];then
                log "tmp permisson gave sucessfully"
        else
                log "tmp permisson not setted,Container base image creation aborted."
		exit 1;
        fi

	rm -rf $IMAGE_DIR/etc/rsyslog.d/listen.conf
	if [ $? -eq 0 ];then
		log "rsyslog.d/listen.conf removed from $IMAGE_DIR Sucessfully"
	else
		log "rsyslog.d/listen.conf not removed from $IMAGE_DIR,Container base image creation aborted. "
		exit 1;
	fi
}
changePassword()
{
        if [ -f $IMAGE_DIR/etc/shadow ];  then
                if [ -f /root/container/defaultpass ];then
                        source /root/container/defaultpass
                        grep $saspass $IMAGE_DIR/etc/shadow || sed -i -e  "s,^sas:[^:]\+:,sas:$saspass:," $IMAGE_DIR/etc/shadow
                        grep $rootpass $IMAGE_DIR/etc/shadow || sed -i -e  "s,^root:[^:]\+:,root:$rootpass:," $IMAGE_DIR/etc/shadow
			if [ $? -eq 0 ];then
                                log "default password updated sucessfully in $IMAGE_DIR shadow"
                        else
                                log "default password not updated in $IMAGE_DIR shadow,Container base image creation aborted."
			exit 1;
                        fi
                else
                        log "/root/container/defaultpass file not found,Container base image creation aborted."
		exit 1;
                fi
        else
                log "default password not changed in images/common/etc/shadow, make sure file available,Container base image creation aborted."
		exit 1;
        fi
}
disableDirectRootLogin() 
{
        if [ -f $IMAGE_DIR/etc/ssh/sshd_config ];  then
                sed -i 's/^PermitRootLogin yes/PermitRootLogin no/g' $IMAGE_DIR/etc/ssh/sshd_config
		if [ $? -eq 0 ];then
		 log "direct Root login disabled Sucessfully in $IMAGE_DIR sshd_config"
		else
		  log "not able to disble direct Root login in $IMAGE_DIR sshd_config,Container base image creation aborted."
		exit 1;
		fi
        else
                log "Unable to disableDirectRootLogin in images/common/etc/ssh/sshd_config, make sure file available,Container base image creation aborted."
		exit 1;
        fi
}
CreateContainerLimitsConf ()
{
        cat << EOF >$IMAGE_DIR/etc/security/limits.conf
##Container Instance limits.conf
* soft nofile 32768
* hard nofile 65536
EOF
	if [ $? -eq 0 ];then
	  log "$IMAGE_DIR limits.conf updated Sucessfully"
	else
	  log "$IMAGE_DIR limits.conf not updated ,Container base image creation aborted."
	 exit 1;
	fi
        cat << EOF >$IMAGE_DIR/etc/security/limits.d/20-nproc.conf
##Container Instance 20-nproc.conf
* soft nproc 3047
* hard nproc 16384
EOF
	if [ $? -eq 0 ];then
          log "$IMAGE_DIR 20-nproc.conf updated Sucessfully"
        else
          log "$IMAGE_DIR 20-nproc.conf not updated ,Container base image creation aborted."
	exit 1;
	fi

}
modify_virt_what(){
puppetversion=`puppet --version |cut -c 1-3`
	if [[ $puppetversion > "3.8" ]];then
	
	cp -p -r /opt/puppetlabs $IMAGE_DIR/opt
        if [ $? -eq 0 ];then
              log "/opt/puppetlabs copied into $IMAGE_DIR Sucessfully"
        else
              log "/opt/puppetlabs not copied into $IMAGE_DIR,Container base image creation aborted. "
              exit 1;
        fi

        cat $IMAGE_DIR/opt/puppetlabs/puppet/bin/virt-what | grep "zohocontainer" > /dev/null
        if [ $? -ne 0 ];then
        cat <<EOF >> $IMAGE_DIR/opt/puppetlabs/puppet/bin/virt-what
# zoho container
if [ -f "/.zohocontainer" ]; then
        echo "container"
fi
EOF
	if [ $? -eq 0 ];then
	  log "puppet version is $puppetversion,so virt-what modified in $IMAGE_DIR /opt/puppetlabs/puppet/bin/virt-what"
	else
	  log "virt-what not modified in $IMAGE_DIR,Container base image creation aborted."
	exit 1;
	fi
fi
	cat $IMAGE_DIR/usr/sbin/virt-what | grep "zohocontainer" > /dev/null
        if [ $? -ne 0 ];then
        cat <<EOF >> $IMAGE_DIR/usr/sbin/virt-what
# zoho container
if [ -f "/.zohocontainer" ]; then
        echo "container"
fi
EOF
        if [ $? -eq 0 ];then
          log "puppet version is $puppetversion,so virt-what modified in $IMAGE_DIR /usr/sbin/virt-what"
        else
          log "virt-what not modified in /usr/sbin/virt-what,Container base image creation aborted."
        exit 1;
        fi
fi
	rm -rf $IMAGE_DIR/etc/puppetlabs/puppet/ssl
	if [ $? -eq 0 ];then
                log "puppet cert removed from $IMAGE_DIR Sucessfully"
        else
                log "puppet cert not removed from $IMAGE_DIR,Container base image creation aborted. "
                exit 1;
        fi
	rm -rf $IMAGE_DIR/opt/puppetlabs/puppet/cache
        if [ $? -eq 0 ];then
                log "puppet cache folder removed from $IMAGE_DIR Sucessfully"
        else
                log "puppet cache folder not removed from $IMAGE_DIR,Container base image creation aborted. "
                exit 1;
        fi

else
        cat $IMAGE_DIR/usr/sbin/virt-what | grep "zohocontainer" > /dev/null
        if [ $? -ne 0 ];then
        cat <<EOF >> $IMAGE_DIR/usr/sbin/virt-what
# zoho container
if [ -f "/.zohocontainer" ]; then
        echo "container"
fi
EOF
	if [ $? -eq 0 ];then
	  log "puppet version is $puppetversion,so virt-what modified in $IMAGE_DIR /usr/sbin/virt-what"
	else
	  log "virt-what not modified in /usr/sbin/virt-what,Container base image creation aborted."
	exit 1;
	fi
fi
	rm -rf $IMAGE_DIR/var/lib/puppet/ssl
        if [ $? -eq 0 ];then
                log "puppet cert removed from $IMAGE_DIR Sucessfully"
        else
                log "puppet cert not removed from $IMAGE_DIR,Container base image creation aborted. "
                exit 1;
        fi
fi
}

modify_ping_file_permision(){
# To check and set capabilities for ping binary

   getcap $IMAGE_DIR/usr/bin/ping |grep cap_net_admin
   status=`echo $?`
	if [ $status -ne 0 ]; then
           setcap cap_net_admin,cap_net_raw+p $IMAGE_DIR/usr/bin/ping
	   if [ $? -eq 0 ]; then
	     log "ping file permission setted Sucessfully in $IMAGE_DIR/usr/bin/ping"
	   else
	     log "ping file permission set failed in $IMAGE_DIR/usr/bin/ping,Container base image creation aborted."
	  exit 1;
	   fi
        fi
   getcap $IMAGE_DIR/bin/ping |grep cap_net_admin
   status=`echo $?`
	if [ $status -ne 0 ]; then
           setcap cap_net_admin,cap_net_raw+p $IMAGE_DIR/bin/ping
	   if [ $? -eq 0 ]; then
	      log "ping file permission setted Sucessfully in $IMAGE_DIR/bin/ping"
	   else
	      log "ping file permission set failed in $IMAGE_DIR/bin/ping,Container base image creation aborted."
	   exit 1;
	   fi
	   
        fi
}

modify_dmesg_file_permission(){
	
	if [ $(stat -c "%a" "$IMAGE_DIR/usr/bin/dmesg") == "750" ]
	   then
	     log  "dmesg binary already have a needed permission"
	   else
	     chmod 750 $IMAGE_DIR/usr/bin/dmesg
		if [ $? -eq 0 ]; then
		 log "dmesg binary file permissions updated" 
		else
	         log "dmesg binary file permission set failed ,Container base image creation aborted."
		exit 1;
             fi
	fi
}
kernel_msg_disable(){
	if [ -f $IMAGE_DIR/etc/rsyslog.conf ];  then
		sed -i '/imklog/s/^/#/g' $IMAGE_DIR/etc/rsyslog.conf
		if [ $? -eq 0 ];then
                 log "kernel msg  disabled Sucessfully in $IMAGE_DIR rsyslog.conf"
                else
                  log "not able to disble kernel msg in $IMAGE_DIR rsyslog.conf,Container base image creation aborted."
                exit 1;
                fi
        else
                log "Unable to disable kernel msg in $IMAGE_DIR/etc/rsyslog.conf, make sure file available,Container base image creation aborted."
                exit 1;
        fi
}
		
rsyslog_file_permission(){

        if [ -f $IMAGE_DIR/etc/rsyslog.conf ];  then
            sed -i '5 i $FileCreateMode 0600' $IMAGE_DIR/etc/rsyslog.conf
        if [ $? -eq 0 ];then
                 log "file permission inserted  in $IMAGE_DIR rsyslog.conf"
                else
                  log "not able to insert file permission in $IMAGE_DIR rsyslog.conf,Container base image creation aborted."
                exit 1;
                fi
        else
                log "Unable to insert file permission in $IMAGE_DIR/etc/rsyslog.conf, make sure file available,Container base image creation aborted."
                exit 1;
        fi
 }


main()
{
        if [ -z $Linux_distro ] ||  ([ $Linux_distro != "centos" ] && [ $Linux_distro != "debian" ]) ;then
            log "Linux distro rule violated. Container creation aborted."
            exit 1;
        fi
        common_copyfiles
	##changePassword
	disableDirectRootLogin
	CreateContainerLimitsConf
	modify_virt_what
	modify_ping_file_permision
	modify_dmesg_file_permission
	kernel_msg_disable
	rsyslog_file_permission
}
main
