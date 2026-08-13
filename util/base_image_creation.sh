#!/bin/bash
#Image folder creations for non-overlay

function_name=$1
mnt_pt=$2
Linux_distro=$3

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}
centos_copyfiles()
{

	cp -p -r /etc/rc.d/init.d/functions $mnt_pt/etc/init.d
	if [ $? -eq 0 ];then
           log "functions copied to $mnt_pt Sucessfully"
        else
           log "functions not copied to $mnt_pt,Container base image creation aborted."
         exit 1;
        fi

        cp -p -r /root/container/os_changes/centos/rc.local $mnt_pt/etc/rc.d/ 
        if [ $? -eq 0 ];then
                log "rc.local copied to $mnt_pt Sucessfully"
        else
                log "rc.local not copied to $mnt_pt,Container base image creation aborted."
                exit 1;
        fi

        cp -p -r /usr $mnt_pt/usr
	if [ $? -eq 0 ];then
		log "/usr copied to $mnt_pt Sucessfully"
	else 
		log "/usr not copied to $mnt_pt,Container base image creation aborted." 	
		exit 1;
	fi  
 
	cd $mnt_pt;ln -s usr/bin bin;ln -s usr/sbin sbin;ln -s usr/lib lib;ln -s usr/lib64 lib64;
	if [ $? -eq 0 ];then
		log "bin,sbin,lib,lib64 directries are soft linked with respective usr directries in $mnt_pt"
	else
		log "bin,sbin,lib,lib64 directries are not soft linked with respective usr directries in $mnt_pt,Container base image creation aborted."
                exit 1;
	fi
	
}
debian_copyfiles()
{        
        cp -p -r /root/container/os_changes/debian/rc.local $mnt_pt/etc/
          if [ $? -eq 0 ];then
                log "rc.local copied to $mnt_pt Sucessfully"
        else
                log "rc.local not copied to $mnt_pt,Container base image creation aborted."
                exit 1;
        fi
        
        cp -p -r /usr $mnt_pt/usr
	if [ $? -eq 0 ];then
		log "/usr copied to $mnt_pt Sucessfully"
	else 
		log "/usr not copied to $mnt_pt,Container base image creation aborted." 	
		exit 1;
	fi  

        Linux_version=`cat /etc/os-release | grep -iw "VERSION" | cut -d "\"" -f2 | awk '{print $1}'`
        if [[ "$Linux_distro" == "debian" && "$Linux_version" -ge 12 ]]; then
                cd $mnt_pt;ln -s usr/bin bin;ln -s usr/sbin sbin;ln -s usr/lib lib;ln -s usr/lib32 lib32;ln -s usr/lib64 lib64;
                if [ $? -eq 0 ];then
                      log "bin,sbin,lib,lib32,lib64 directories are soft linked with respective usr directories in $mnt_pt"
                else
                      log "bin,sbin,lib,lib32,lib64 directories are not soft linked with respective usr directories in $mnt_pt,Container base image creation aborted."
                      exit 1;
                fi
        elif [[ "$Linux_distro" == "debian" && "$Linux_version" -lt 12 ]]; then
                cd $mnt_pt;ln -s usr/bin bin;ln -s usr/sbin sbin;ln -s usr/lib lib;ln -s usr/lib32 lib32;ln -s usr/libx32 libx32;ln -s usr/lib64 lib64;
                if [ $? -eq 0 ];then
                      log "bin,sbin,lib,lib32,libx32,lib64 directories are soft linked with respective usr directories in $mnt_pt"
                else
                      log "bin,sbin,lib,lib32,libx32,lib64 directories are not soft linked with respective usr directories in $mnt_pt,Container base image creation aborted."
                      exit 1;
                fi
        else
               log "Unknown debian version - $Linux_version. Container base image creation aborted."
               exit 1;
        fi
}
common_copyfiles()
{    
        log "Creating Container Image in $mnt_pt ..."
        mkdir -p $mnt_pt/home $mnt_pt/root $mnt_pt/var
        mkdir -p $mnt_pt/etc $mnt_pt/etc/init.d $mnt_pt/proc $mnt_pt/sys $mnt_pt/tmp
        mkdir -p $mnt_pt/dev $mnt_pt/dev/pts $mnt_pt/dev/hugepages $mnt_pt/dev/shm
        mkdir -p $mnt_pt/run $mnt_pt/run/lvm $mnt_pt/srv $mnt_pt/opt   $mnt_pt/etc/cron.hourly $mnt_pt/etc/cron.daily $mnt_pt/etc/cron.weekly $mnt_pt/etc/cron.monthly 
       
         if [ $Linux_distro == "centos" ]; then
        mkdir -p $mnt_pt/etc/sysconfig $mnt_pt/etc/rc.d/init.d  $mnt_pt/etc/cron.d
        fi
     
     
       cp /root/container/os_changes/$Linux_distro/init_image.sh $mnt_pt
        if [ $? -eq 0 ];then
           log "init_image.sh copied to $mnt_pt Sucessfully"
        else
           log "init_image.sh not copied to $mnt_pt,Container base image creation aborted."
         exit 1;
        fi

        for file in `cat /root/container/os_changes/$Linux_distro/etc_files`
        do
        #log "copying $file to images folder"
        cp -p -r /etc/$file $mnt_pt/etc/$file
        done
        
        cp -p -r /root/container/os_changes/$Linux_distro/init.d $mnt_pt/etc
         if [ $? -eq 0 ];then
                log "init.d copied to $mnt_pt Sucessfully"
        else
                log "init.d not copied to $mnt_pt,Container base image creation aborted."
                exit 1;
        fi
        if [ $Linux_distro == "centos" ]; then
           centos_copyfiles
        elif [ $Linux_distro == "debian" ] ; then
           debian_copyfiles
           cp -p -r /root/container/os_changes/debian/cron.d $mnt_pt/etc/
           if [ $? -eq 0 ];then
                log "cron.d files copied to $mnt_pt Sucessfully"
          else
                log "cron.d files not copied to $mnt_pt,Container base image creation aborted."
                exit 1;
          fi
          
          Linux_version=`cat /etc/os-release | grep -iw "VERSION" | cut -d "\"" -f2 | awk '{print $1}'`
          if [ "$Linux_version" -ge 13 ]; then
             cp -p /etc/locale.conf $mnt_pt/etc/
             if [ $? -eq 0 ]; then
                  log "copied locale.conf to $mnt_pt/etc Successfully."
             else  
                  log "Cannot copy locale.conf to $mnt_pt/etc. Stopping container creation."
                  exit 1
             fi
          fi
          
        fi
        
        if [ ! -f $mnt_pt/etc/init.d/wazuh-agent ] ; then      
             log "wazuh-agent service file not present under $mnt_pt/etc/init.d/wazuh-agent, Container base image creation aborted."
             exit 1;
        else
             log "wazuh-agent service file present under $mnt_pt/etc/init.d."  
        fi
        
        if [ ! -f $mnt_pt/usr/lib/locale/locale-archive ] ; then
             log "locale-archive was not present under $mnt_pt/usr/lib/locale, Container base image creation aborted."
             exit 1;
        else
             log "locale-archive present under $mnt_pt/usr/lib/locale."
        fi
 
        cp -p -r /home/patcher/python3.8 $mnt_pt/
        if [ $? -eq 0 ];then
                log "Python3.8 copied to $mnt_pt Sucessfully"
        else
                log "Python3.8 not copied to $mnt_pt,Container base image creation aborted."
                exit 1;
        fi

	
	#chmod -R 777 $mnt_pt/tmp
        #chmod o+t  $mnt_pt/tmp
        #if [ $? -eq 0 ];then
         #       log "tmp permisson gave sucessfully"
        #else
         #       log "tmp permisson not setted,Container base image creation aborted."
	#	exit 1;
        #fi

	rm -rf $mnt_pt/etc/rsyslog.d/listen.conf
	if [ $? -eq 0 ];then
		log "rsyslog.d/listen.conf removed from $mnt_pt Sucessfully"
	else
		log "rsyslog.d/listen.conf not removed from $mnt_pt,Container base image creation aborted. "
		exit 1;
	fi
}
changePassword()
{
        if [ -f $mnt_pt/etc/shadow ];  then
                if [ -f /root/container/defaultpass ];then
                        source /root/container/defaultpass
                        grep $saspass $mnt_pt/etc/shadow || sed -i -e  "s,^sas:[^:]\+:,sas:$saspass:," $mnt_pt/etc/shadow
                        grep $rootpass $mnt_pt/etc/shadow || sed -i -e  "s,^root:[^:]\+:,root:$rootpass:," $mnt_pt/etc/shadow
			if [ $? -eq 0 ];then
                                log "default password updated sucessfully in $mnt_pt shadow"
                        else
                                log "default password not updated in $mnt_pt shadow,Container base image creation aborted."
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
        if [ -f $mnt_pt/etc/ssh/sshd_config ];  then
                sed -i 's/^PermitRootLogin yes/PermitRootLogin no/g' $mnt_pt/etc/ssh/sshd_config
		if [ $? -eq 0 ];then
		 log "direct Root login disabled Sucessfully in $mnt_pt sshd_config"
		else
		  log "not able to disble direct Root login in $mnt_pt sshd_config,Container base image creation aborted."
		exit 1;
		fi
        else
                log "Unable to disableDirectRootLogin in images/common/etc/ssh/sshd_config, make sure file available,Container base image creation aborted."
		exit 1;
        fi
}
CreateContainerLimitsConf ()
{
        cat << EOF >$mnt_pt/etc/security/limits.conf
##Container Instance limits.conf
* soft nofile 32768
* hard nofile 65536
EOF
	if [ $? -eq 0 ];then
	  log "$mnt_pt limits.conf updated Sucessfully"
	else
	  log "$mnt_pt limits.conf not updated ,Container base image creation aborted."
	 exit 1;
	fi
        cat << EOF >$mnt_pt/etc/security/limits.d/20-nproc.conf
##Container Instance 20-nproc.conf
* soft nproc 3047
* hard nproc 16384
EOF
	if [ $? -eq 0 ];then
          log "$mnt_pt 20-nproc.conf updated Sucessfully"
        else
          log "$mnt_pt 20-nproc.conf not updated ,Container base image creation aborted."
	exit 1;
	fi

}
modify_virt_what(){
puppetversion=`puppet --version |cut -c 1-3`
	if [[ $puppetversion > "3.8" ]];then
	
	cp -p -r /opt/puppetlabs $mnt_pt/opt
        if [ $? -eq 0 ];then
              log "/opt/puppetlabs copied into $mnt_pt Sucessfully"
        else
              log "/opt/puppetlabs not copied into $mnt_pt,Container base image creation aborted. "
              exit 1;
        fi

        cat $mnt_pt/opt/puppetlabs/puppet/bin/virt-what | grep "zohocontainer" > /dev/null
        if [ $? -ne 0 ];then
        cat <<EOF >> $mnt_pt/opt/puppetlabs/puppet/bin/virt-what
# zoho container
if [ -f "/.zohocontainer" ]; then
        echo "container"
fi
EOF
	if [ $? -eq 0 ];then
	  log "puppet version is $puppetversion,so virt-what modified in $mnt_pt /opt/puppetlabs/puppet/bin/virt-what"
	else
	  log "virt-what not modified in $mnt_pt,Container base image creation aborted."
	exit 1;
	fi
fi
	cat $mnt_pt/usr/sbin/virt-what | grep "zohocontainer" > /dev/null
        if [ $? -ne 0 ];then
        cat <<EOF >> $mnt_pt/usr/sbin/virt-what
# zoho container
if [ -f "/.zohocontainer" ]; then
        echo "container"
fi
EOF
        if [ $? -eq 0 ];then
          log "puppet version is $puppetversion,so virt-what modified in $mnt_pt /usr/sbin/virt-what"
        else
          log "virt-what not modified in /usr/sbin/virt-what,Container base image creation aborted."
        exit 1;
        fi
fi
	rm -rf $mnt_pt/etc/puppetlabs/puppet/ssl
	if [ $? -eq 0 ];then
                log "puppet cert removed from $mnt_pt Sucessfully"
        else
                log "puppet cert not removed from $mnt_pt,Container base image creation aborted. "
                exit 1;
        fi
	rm -rf $mnt_pt/opt/puppetlabs/puppet/cache
        if [ $? -eq 0 ];then
                log "puppet cache folder removed from $mnt_pt Sucessfully"
        else
                log "puppet cache folder not removed from $mnt_pt,Container base image creation aborted. "
                exit 1;
        fi

else
        cat $mnt_pt/usr/sbin/virt-what | grep "zohocontainer" > /dev/null
        if [ $? -ne 0 ];then
        cat <<EOF >> $mnt_pt/usr/sbin/virt-what
# zoho container
if [ -f "/.zohocontainer" ]; then
        echo "container"
fi
EOF
	if [ $? -eq 0 ];then
	  log "puppet version is $puppetversion,so virt-what modified in $mnt_pt /usr/sbin/virt-what"
	else
	  log "virt-what not modified in /usr/sbin/virt-what,Container base image creation aborted."
	exit 1;
	fi
fi
	#rm -rf $mnt_pt/var/lib/puppet/ssl
      #  if [ $? -eq 0 ];then
       #         log "puppet cert removed from $mnt_pt Sucessfully"
      #  else
       #         log "puppet cert not removed from $mnt_pt,Container base image creation aborted. "
      #          exit 1;
      #  fi
fi
}

modify_ping_file_permision(){
# To check and set capabilities for ping binary

   getcap $mnt_pt/usr/bin/ping |grep cap_net_admin
   status=`echo $?`
	if [ $status -ne 0 ]; then
           setcap cap_net_admin,cap_net_raw+p $mnt_pt/usr/bin/ping
	   if [ $? -eq 0 ]; then
	     log "ping file permission setted Sucessfully in $mnt_pt/usr/bin/ping"
	   else
	     log "ping file permission set failed in $mnt_pt/usr/bin/ping,Container base image creation aborted."
	  exit 1;
	   fi
        fi
   getcap $mnt_pt/bin/ping |grep cap_net_admin
   status=`echo $?`
	if [ $status -ne 0 ]; then
           setcap cap_net_admin,cap_net_raw+p $mnt_pt/bin/ping
	   if [ $? -eq 0 ]; then
	      log "ping file permission setted Sucessfully in $mnt_pt/bin/ping"
	   else
	      log "ping file permission set failed in $mnt_pt/bin/ping,Container base image creation aborted."
	   exit 1;
	   fi
	   
        fi
}
modify_dmesg_file_permission(){
	
	if [ $(stat -c "%a" "$mnt_pt/usr/bin/dmesg") == "750" ]
	   then
	     log  "dmesg binary already have a needed permission"
	   else
	     chmod 750 $mnt_pt/usr/bin/dmesg
		if [ $? -eq 0 ]; then
		 log "dmesg binary file permissions updated" 
		else
	         log "dmesg binary file permission set failed ,Container base image creation aborted."
		exit 1;
             fi
	fi
}		 
kernel_msg_disable(){
	if [ -f $mnt_pt/etc/rsyslog.conf ];  then
		sed -i '/imklog/s/^/#/g' $mnt_pt/etc/rsyslog.conf
		if [ $? -eq 0 ];then
                 log "kernel msg  disabled Sucessfully in $mnt_pt rsyslog.conf"
                else
                  log "not able to disble kernel msg in $mnt_pt rsyslog.conf,Container base image creation aborted."
                exit 1;
                fi
        else
                log "Unable to disable kernel msg in $mnt_pt/etc/rsyslog.conf, make sure file available,Container base image creation aborted."
                exit 1;
        fi
}
rsyslog_file_permission(){

	if [ -f $mnt_pt/etc/rsyslog.conf ];  then
	    sed -i '5 i $FileCreateMode 0600' $mnt_pt/etc/rsyslog.conf
	if [ $? -eq 0 ];then
                 log "file permission inserted  in $mnt_pt rsyslog.conf"
                else
                  log "not able to insert file permission in $mnt_pt rsyslog.conf,Container base image creation aborted."
                exit 1;
                fi
        else
                log "Unable to insert file permission in $mnt_pt/etc/rsyslog.conf, make sure file available,Container base image creation aborted."
                exit 1;
        fi
 }
varcopy(){
        mkdir -p  $mnt_pt/var/run $mnt_pt/var/log $mnt_pt/var/lib/lxcfs $mnt_pt/var/spool $mnt_pt/var/spool/anacron $mnt_pt/var/spool/cron $mnt_pt/var/lib/logrotate
        touch $mnt_pt/var/log/sas.log
        touch $mnt_pt/var/log/wtmp
        touch $mnt_pt/var/log/btmp
        if [ $Linux_distro == "centos" ]; then
           mkdir -p $mnt_pt/var/empty/sshd $mnt_pt/var/lib/rsyslog $mnt_pt/var/lib/dhclient 
          
	   cp -p -r /var/lib/rpm $mnt_pt/var/lib
	   if [ $? -eq 0 ];then
                log "/var/lib/rpm copied to $mnt_pt Sucessfully"
           else
                log "/var/lib/rpm not copied to $mnt_pt,Container base image creation aborted."
		exit 1;
           fi
	   cp -p -r /var/lib/yum	$mnt_pt/var/lib
	   if [ $? -eq 0 ];then
                log "/var/lib/yum copied to $mnt_pt Sucessfully"
           else
                log "/var/lib/yum not copied to $mnt_pt,Container base image creation aborted."
		exit 1;
           fi
        
        elif [ $Linux_distro == "debian" ]; then
           mkdir -p  $mnt_pt/var/lib/man-db $mnt_pt/var/spool/rsyslog $mnt_pt/var/lib/dhcp 
           touch $mnt_pt/var/lib/man-db/auto-update
           
           cp -p -r /var/lib/dpkg   $mnt_pt/var/lib
           if [ $? -eq 0 ];then
              log "/var/lib/dpkg copied to $mnt_pt Sucessfully"
           else
              log "/var/lib/dpkg not copied to $mnt_pt,Container base image creation aborted."
             exit 1;
           fi
           cp -p -r /var/lib/apt   $mnt_pt/var/lib
           if [ $? -eq 0 ];then
             log "/var/lib/apt copied to $mnt_pt Sucessfully"
           else
            log "/var/lib/apt not copied to $mnt_pt,Container base image creation aborted."
           exit 1;
           fi
           cp -p -r /var/cache/apt   $mnt_pt/var/cache
           if [ $? -eq 0 ];then
            log "/var/cache/apt copied to $mnt_pt Sucessfully"
           else
             log "/var/cache/apt not copied to $mnt_pt,Container base image creation aborted."
           exit 1;
           fi
          

        fi
        rm -rf $mnt_pt/var/lib/puppet/ssl
        if [ $? -eq 0 ];then
                log "puppet cert removed from $mnt_pt Sucessfully"
        else
                log "puppet cert not removed from $mnt_pt,Container base image creation aborted. "
                exit 1;
        fi
        
#------------------------------------ WAZUH AGENT RELATED CHANGES STARTS ------------------------------------------------------------
    # To make sure same data persist across reboot/restart.
    if [ ! -d    $mnt_pt/var/ossec ] ; then
         cp -p -r /var/ossec  $mnt_pt/var
         if [ $? -eq 0 ];then
                 log "/var/ossec copied to $mnt_pt Sucessfully"
         else
                 log "/var/ossec not copied to $mnt_pt. So, Container base image creation aborted."
                 exit 1;
         fi
         
         #host wazuh log not needed in containers,so removing entire host wazuh log.
         
         rm -rf $mnt_pt/var/ossec/logs/*.log &&  rm -rf $mnt_pt/var/ossec/logs/wazuh/* && rm -rf $mnt_pt/var/ossec/logs/ossec.json && rm -rf $mnt_pt/var/ossec/backup/*.tar.gz
         if [ $? -eq 0 ];then
                 log "Reinitialized wazuh logs and backup directory to ensure only stores container agent log."
         else
                 log "Unable to reinitialize wazuh logs and backup directory.So, Container base image creation aborted."
                 exit 1;
         fi
         
         #clients.keys generated by hid-register cron script
         
         rm -rf $mnt_pt/var/ossec/etc/client.keys
         if [ $? -eq 0 ];then
                 log "clients.key file Sucessfully removed from $mnt_pt."
         else
                 log "clients.key not removed from $mnt_pt. So, Container base image creation aborted."
                 exit 1;
         fi
         
         
         sed  -i 's/MANAGER_IP/hids-worker/g'  $mnt_pt/var/ossec/etc/ossec.conf
         if [ $? -eq 0 ] ; then
                 log "Successfully changed MANAGER_IP to hids-worker in  $mnt_pt/var/ossec/etc/ossec.conf."
         else
                 log "Unable to change MANAGER_IP to hids-worker in  $mnt_pt/var/ossec/etc/ossec.conf."
                 exit 1;
         fi
    fi
         
#------------------------------------WAZUH AGENT RELATED CHANGES ENDS------------------------------------------------------------
         
        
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
$function_name
