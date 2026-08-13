#!/bin/bash
#Patch updating a Image folder 
 
HOST_BASE_DIR=/home/container
IMAGE_DIR=/home/container/images/common

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}

copyfiles()
{
	log "Patch updating for Container base Image in $IMAGE_DIR ..."


	for file in `cat /root/container/util/etc_files`
	do
	log "updating $file to images folder"
	cp -p -Tufr /etc/$file $IMAGE_DIR/etc/$file
	done
	cp -p -ufr /root/container/os_changes/rc.local $IMAGE_DIR/etc/rc.d
	  if [ $? -eq 0 ];then
                log "rc.local updated to $IMAGE_DIR Sucessfully"
        else
                log "rc.local not updated to $IMAGE_DIR,Container base image update aborted."
                exit 1;
        fi
	cp -p -Tufr /root/container/os_changes/init.d $IMAGE_DIR/etc
	 if [ $? -eq 0 ];then
                log "init.d updated to $IMAGE_DIR Sucessfully"
        else
                log "init.d not updated to $IMAGE_DIR,Container base image update aborted."
		exit 1;
        fi
	cp -p -ufr /etc/rc.d/init.d/functions $IMAGE_DIR/etc/init.d
	if [ $? -eq 0 ];then
           log "functions updated to $IMAGE_DIR Sucessfully"
        else
           log "functions not updated to $IMAGE_DIR,Container base image update aborted."
         exit 1;
        fi

	cp -p -Tufr /usr $IMAGE_DIR/usr
	if [ $? -eq 0 ];then
		log "/usr updated to $IMAGE_DIR Sucessfully"
	else 
		log "/usr not updated to $IMAGE_DIR,Container base image update aborted." 	
	        exit 1;
	fi   
	
	cp -p -Tufr /var/lib/rpm $IMAGE_DIR/var/lib
	if [ $? -eq 0 ];then
                log "/var/lib/rpm updated to $IMAGE_DIR Sucessfully"
        else
                log "/var/lib/rpm not updated to $IMAGE_DIR,Container base image update aborted."
		exit 1;
        fi
	cp -p -Tufr /var/lib/yum	$IMAGE_DIR/var/lib
	if [ $? -eq 0 ];then
                log "/var/lib/yum updated to $IMAGE_DIR Sucessfully"
        else
                log "/var/lib/yum not updated to $IMAGE_DIR,Container base image update aborted."
		exit 1;
        fi
	

	rm -rf $IMAGE_DIR/etc/rsyslog.d/listen.conf
	if [ $? -eq 0 ];then
		log "rsyslog.d/listen.conf removed from $IMAGE_DIR Sucessfully"
	else
		log "rsyslog.d/listen.conf not removed from $IMAGE_DIR,Container base image update aborted. "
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
		  log "not able to disble direct Root login in $IMAGE_DIR sshd_config,Container base image update aborted."
		exit 1;
		fi
        else
                log "Unable to disableDirectRootLogin in images/common/etc/ssh/sshd_config, make sure file available,Container base image update aborted."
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
	  log "$IMAGE_DIR limits.conf not updated ,Container base image update aborted."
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
          log "$IMAGE_DIR 20-nproc.conf not updated ,Container base image update aborted."
	exit 1;
	fi

}
modify_virt_what(){
puppetversion=`puppet --version |cut -c 1-3`
	if [[ $puppetversion > "3.8" ]];then
	
	cp -p -Tr /opt/puppetlabs $IMAGE_DIR/opt
        if [ $? -eq 0 ];then
              log "/opt/puppetlabs copied into $IMAGE_DIR Sucessfully"
        else
              log "/opt/puppetlabs not copied into $IMAGE_DIR,Container base image update aborted. "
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
	  log "virt-what not modified in $IMAGE_DIR,Container base image update aborted."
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
          log "virt-what not modified in /usr/sbin/virt-what,Container base image update aborted."
        exit 1;
        fi
fi

	rm -rf $IMAGE_DIR/etc/puppetlabs/puppet/ssl
	if [ $? -eq 0 ];then
                log "puppet cert removed from $IMAGE_DIR Sucessfully"
        else
                log "puppet cert not removed from $IMAGE_DIR,Container base image update aborted. "
                exit 1;
        fi

	rm -rf $IMAGE_DIR/opt/puppetlabs/puppet/cache
        if [ $? -eq 0 ];then
                log "puppet cache folder removed from $IMAGE_DIR Sucessfully"
        else
                log "puppet cache folder not removed from $IMAGE_DIR,Container base image update aborted. "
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
	  log "virt-what not modified in /usr/sbin/virt-what,Container base image update aborted."
	exit 1;
	fi
fi
	rm -rf $IMAGE_DIR/var/lib/puppet/ssl
        if [ $? -eq 0 ];then
                log "puppet cert removed from $IMAGE_DIR Sucessfully"
        else
                log "puppet cert not removed from $IMAGE_DIR,Container base image update aborted. "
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
	     log "ping file permission set failed in $IMAGE_DIR/usr/bin/ping,Container base image update aborted."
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
	      log "ping file permission set failed in $IMAGE_DIR/bin/ping,Container base image update aborted."
	   exit 1;
	   fi
	   
        fi
}



main()
{
	copyfiles
	disableDirectRootLogin
	CreateContainerLimitsConf
	modify_virt_what
	modify_ping_file_permision
}
main
