#!/bin/bash
# all this happens inside namespace..
container_name="$1"
veth_guest_name="$2"
disk_pt=$3
mnt_pt=$4
mac="$5"
ram=$6
Linux_distro=$7
Lxcfs_version=$8

. /root/container/util/cont_configuration.sh
cFile=$BASE_CONTAINER_DETAILS_FILES_LOCATION/$container_name/$CONTAINER_DETAILS_FILE_NAME

log()
{
	logger -p local2.info -t \($USER\) $0 [$$] "$@"
	echo ". . . $@ . . . "
}

contLog()
{
        echo "$(date "+%d/%b/%Y %T"): ""$2" >> /home/sas/zcontainerslog/$1.log
}

logContainerandSas()
{
        contLog $1 "$2"
        log "$2"
}


usage()
{
	if [ $# -lt 4 ] ; then
		log "Count of args passed is $# and not 4. Exiting..."
		log "Usage bash create_image.sh <container_name> <veth_pair> <disk_device_name> <mount_point> <mac address-optional>"
		exit 1
	fi
}

log_container_details() 
{
        if [ ! -f $cFile ]; then
                log $container_name created > $cFile
        fi
        if  grep -w "$2"  $cFile ; then
                log "already $2 availble in $cFile ,so not write the details"
        else
        if grep "$1" $cFile ; then
        if [[ $1 == IpAddress ]];then
                cont_ip=`cat $cFile |grep -iw IpAddress|cut -d "=" -f2`
                if [[ -z "$cont_ip" ]]; then
                        sed -i "/IpAddress/c $1=$2" $cFile
                        logContainerandSas "$container_name" "Container IpAddress was empty, assigned new IpAddress $2 in $cFile"
                else
                        logContainerandSas "$container_name" "Seems IP got changed from $cont_ip to $2, need to check."
                        exit 1;
                fi
        elif [[ $1 == MacAddress ]];then
                log "Seems MAC got changed ,need to check"
	       exit 1;
        fi
        else
            echo "$1 = $2" >> $cFile
        fi
fi

	
	#if [ ! -f $cFile ]; then
	#	echo $container_name created > $cFile
	#fi
	#if  grep "$2"  $cFile ; then
	#	echo "already $2 availble in $cFile ,so not write the details"
	#else
	#echo "$1 = $2" >> $cFile
	#fi
}

checkstatus()
{
#params $1 exit_status, $2 comand,$3 error message
	exit_status=$1
	if [ $exit_status -ne 0 ]; then
		log "$3 cmd $2 failed with status $exit_status"
		exit 1;
	fi
}

enable_network()
{
	log "Going to up interface $veth_guest_name in container $container_name" > /dev/null
	
	ip link set $veth_guest_name up
	exit_status=$?
	checkstatus $exit_status "ip" "ip link set $veth_guest_name up cmd failed"
	ip link set lo up
	exit_status=$?
	checkstatus $exit_status "ip" "ip link set lo up cmd failed"


	if [ ! -d /tmp/$container_name ] ; then
		mkdir -p /tmp/$container_name
	fi
	rm /tmp/$container_name/pf ; rm /tmp/$container_name/lf
	log "before dhclient........"
	dhclient -1 -pf /tmp/$container_name/pf -lf /tmp/$container_name/lf $veth_guest_name  > /dev/null 2>&1
	exit_status=$?

	log "after dhclient........"
	if [ $exit_status -ne 0 ] ; then
	   log "Unable get IP from DHCP server for $container_name. So container creation aborted."
	fi
	checkstatus $exit_status "dhclient" "dhclient -1 -pf /tmp/$container_name/pf -lf /tmp/$container_name/lf $veth_guest_name cmd failed"
	log "dhclient got ip" `ip addr` > /dev/null
	logContainerandSas "$container_name" "Interface $veth_guest_name is activated Sucessfully"

		ip_address=`/sbin/ifconfig | grep -A1 $veth_guest_name | sed -n '2p' | awk '{print $2}' | cut -d ":" -f2`
	##	mac_address=`/sbin/ifconfig | grep -A3 $veth_guest_name | sed -n '4p' | awk '{print $2}'`
		mac_address=`/sbin/ifconfig $veth_guest_name| grep -o -E '([[:xdigit:]]{1,2}:){5}[[:xdigit:]]{1,2}'`
		hostname $ip_address > /dev/null 2>&1
		log_container_details "IpAddress" $ip_address 
		log_container_details "MacAddress" $mac_address
                chattr -R +i $BASE_CONTAINER_DETAILS_FILES_LOCATION/$container_name
                if [ $? -eq 0 ]; then
                    log "Successfully set the immutable attribute (i) to $cFile"
                else
                    log "Unable to set immutable attribute (i) to $cFile"
                    exit 1;
                fi 
}

bindmount_and_check()
{
	mount --bind $1 $2
	exit_status=$?
	checkstatus $exit_status "mount --bind" "mounting $1 to $2 failed"
	log "bind mounted $1 to $2 " > /dev/null
}

dev_file_check(){
    declare -A dev_files=( ["console"]="mknod -m 600 $mnt_pt/dev/console c 5 1" ["initctl"]="mknod -m 600 $mnt_pt/dev/initctl p" ["full"]="mknod -m 666 $mnt_pt/dev/full c 1 7" ["null"]="mknod -m 666 $mnt_pt/dev/null c 1 3" ["zero"]="mknod -m 666 $mnt_pt/dev/zero c 1 5" ["ptmx"]="mknod -m 666 $mnt_pt/dev/ptmx c 5 2" ["random"]="mknod -m 666 $mnt_pt/dev/random c 1 8" ["tty"]="mknod -m 666 $mnt_pt/dev/tty c 5 0" ["tty0"]="mknod -m 666 $mnt_pt/dev/tty0 c 4 0" ["urandom"]="mknod -m 666 $mnt_pt/dev/urandom c 1 9" )

for devfile in "${!dev_files[@]}"
 do

    if [ ! -e $mnt_pt/dev/$devfile ] ; then
     ${dev_files[$devfile]}
     exit_status=$?
     checkstatus $exit_status "${dev_files[$devfile]}" "dev_file_check failed"
    fi
 done

       
}

mount_partitions(){
	log "Going to mount partitions" > /dev/null
	grep -w "$disk_name" $mnt_pt/etc/mtab ; exit_status=$? 
	if [ $exit_status -ne 0 ]; then
	log "$disk_name Writing in mtab $disk_pt" > /dev/null
		
        echo "$disk_pt / ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
        echo "$disk_pt /home ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
        if [ $Linux_distro == "debian" ] ; then
           echo "$disk_pt / ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/fstab
           echo "$disk_pt /home ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/fstab
        fi
	a=`cat $mnt_pt/etc/mtab`
	log "mtab content $a"	

	fi
		bindmount_and_check /bin $mnt_pt/bin
		bindmount_and_check /usr $mnt_pt/usr
		bindmount_and_check /lib $mnt_pt/lib
		bindmount_and_check /lib64 $mnt_pt/lib64

}
mount_overlay(){
        log "Going to mount overlay partitions" > /dev/null

        mkdir -p $mnt_pt/overlay
        mkdir -p $mnt_pt/overlay/{upper,work}
        mount -t overlay -o upperdir=$mnt_pt/overlay/upper,lowerdir=/home/container/images/common,workdir=$mnt_pt/overlay/work overlay $mnt_pt
        exit_status=$?
        checkstatus $exit_status "overlay failed"
        logContainerandSas "$container_name" "overlay mounted" > /dev/null

	log "$disk_name Writing in mtab $disk_pt" > /dev/null
	cont_nm_no="cont`echo $container_name |cut -d"-" -f2`"
        home_part=`fdisk -l|grep -w $cont_nm_no--home|awk '{print $2}'|tr -d :|grep -v disk*`
        if [ ! -z "${home_part// }" ]; then
	echo "overlay / overlay rw,relatime,lowerdir=/home/container/images/common,upperdir=$mnt_pt/overlay/upper,workdir=$mnt_pt/overlay/work 0 0" > $mnt_pt/etc/mtab
	else
	echo "overlay / overlay rw,relatime,lowerdir=/home/container/images/common,upperdir=$mnt_pt/overlay/upper,workdir=$mnt_pt/overlay/work 0 0" > $mnt_pt/etc/mtab
	echo "overlay /home overlay rw,relatime,lowerdir=/home/container/images/common,upperdir=$mnt_pt/overlay/upper,workdir=$mnt_pt/overlay/work 0 0" >> $mnt_pt/etc/mtab
fi
        a=`cat $mnt_pt/etc/mtab;`
        log "mtab content $a"
}



enable_mounts_overlay(){
	
	mount  "$disk_name" $mnt_pt
        exit_status=$?
        checkstatus $exit_status "mounting $mnt_pt failed. check fs created"
        log "mounted $disk_name" > /dev/null

        if [ ! -d $mnt_pt/overlay ];then
		mount_overlay
		additinalhdd
               totalMem=$(( ram * 1024 * 1024 ))
                        echo "MemTotal:         $totalMem kB" > $mnt_pt/meminfo
                echo "$disk_pt" > $mnt_pt/devinfo
		echo `ls -d "$mnt_pt" |cut -d "/" -f2` > $mnt_pt/conname
                else
                  mount_overlay
		 additinalhdd
		totalMem=$(( ram * 1024 * 1024 ))
			echo "MemTotal:         $totalMem kB" > $mnt_pt/meminfo
		         echo "$disk_pt" > $mnt_pt/devinfo
                	echo `ls -d "$mnt_pt" |cut -d "/" -f2` > $mnt_pt/conname
        fi
        dev_file_check
}

mounts_container_baseimage()
{
	mount  "$disk_name" $mnt_pt
        exit_status=$?
        checkstatus $exit_status "mounting $mnt_pt failed. check fs created"
        log "mounted $disk_name" > /dev/null

	if [ ! -d $mnt_pt/home ]; then
        log "Container base image not availble,starting image creation..."
        imagecreation

	 grep -w "$disk_name" $mnt_pt/etc/mtab ; exit_status=$?
        if [ $exit_status -ne 0 ]; then
        log "$disk_name Writing in mtab" > /dev/null
        cont_nm_no="cont`echo $container_name |cut -d"-" -f2`"
        home_part=`fdisk -l|grep -w $cont_nm_no--home|awk '{print $2}'|tr -d :|grep -v disk*`
        if [ ! -z "${home_part// }" ]; then
                echo "$disk_pt / ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
                if [ $Linux_distro == "debian" ] ; then
                 echo "$disk_pt / ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/fstab
                fi
             
        else
                echo "$disk_pt / ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
                echo "$disk_pt /home ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
                
               if [ $Linux_distro == "debian" ] ; then
                echo "$disk_pt / ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/fstab
                echo "$disk_pt /home  ext4    defaults,noatime,nodev,nosuid        0       2" >> $mnt_pt/etc/fstab
               fi
        fi
#        a=`cat $mnt_pt/etc/mtab`
 #       log "mtab content $a"




        fi

		
	else
	log "Container base image availble,Container creation will starting..."
		
	fi
	
	os_partitions_mount
	additinalhdd
	
	totalMem=$(( ram * 1024 * 1024 ))
        echo "MemTotal:         $totalMem kB" > $mnt_pt/meminfo
	echo "$disk_pt" > $mnt_pt/devinfo
	echo `ls -d "$mnt_pt" |cut -d "/" -f2` > $mnt_pt/conname
        
	
	dev_file_check

}

var_partition_mount(){
        log "mounting var partitions... "
        local cont_nm_no=$1
        var_part=`fdisk -l|grep -w $cont_nm_no--var|awk '{print $2}'|tr -d :|grep -v disk*`
        
	if [ ! -z "${var_part// }" ]; then
	  # mount $var_part $mnt_pt/var
	   if [ $Linux_distro == "debian" ] ; then
	      mount -o rw,nosuid,nodev,noatime $var_part $mnt_pt/var
	      exit_status=$?
	   else
	       mount $var_part $mnt_pt/var
	       exit_status=$?
	   fi
           checkstatus $exit_status "mounting $var_part failed. check fs created"
           logContainerandSas "$container_name" "mounted $var_part" > /dev/null
	   grep -w "$var_part" $mnt_pt/etc/mtab ; exit_status=$?
	   if [ $exit_status -ne 0 ]; then
		log "$var_part  Writing in mtab" > /dev/null
        	echo "$var_part /var ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
        	if [ $Linux_distro == "debian" ] ; then
        	echo "$var_part /var   ext4    defaults,noatime,nodev,nosuid        0       2" >> $mnt_pt/etc/fstab
        	fi
	   fi 
	   
	   


	   var_tmp_part=`fdisk -l|grep -w $cont_nm_no--var_tmp|awk '{print $2}'|tr -d :|grep -v disk*`
	   
	   if [ ! -z "${var_tmp_part// }" ]; then
	     mkdir -p  $mnt_pt/var/tmp > /dev/null
	     exit_status=$?
             checkstatus $exit_status "unable to create directory /var/tmp."
        
	     
	     mount -o rw,noexec,nosuid,nodev,noatime $var_tmp_part $mnt_pt/var/tmp
	     exit_status=$?
             checkstatus $exit_status "mounting $var_tmp_part failed. check fs created"
             
             logContainerandSas "$container_name" "mounted $var_tmp_part" > /dev/null
           
	     grep -w "$var_tmp_part" $mnt_pt/etc/mtab ; exit_status=$?
	     if [ $exit_status -ne 0 ]; then
		log "$var_tmp_part  Writing in mtab" > /dev/null
        	echo "$var_tmp_part   /var/tmp    ext4    rw,noatime,nodev,noexec,nosuid  0 0" >> $mnt_pt/etc/mtab
        	if [ $Linux_distro == "debian" ] ; then
        	echo "$var_tmp_part   /var/tmp    ext4    defaults,noatime,nodev,noexec,nosuid        0       2" >> $mnt_pt/etc/fstab
        	fi
	     fi 
	   fi
	   
	   
	   var_log_part=`fdisk -l|grep -w $cont_nm_no--var_log|awk '{print $2}'|tr -d :|grep -v disk*`
	   
	   
	   if [ ! -z "${var_log_part// }" ]; then
	     mkdir -p $mnt_pt/var/log > /dev/null
	     exit_status=$?
             checkstatus $exit_status "unable to create directory /var/log."
        
	      mount -o rw,noexec,nosuid,nodev,noatime $var_log_part $mnt_pt/var/log
	     exit_status=$?
             checkstatus $exit_status "mounting $var_log_part failed. check fs created"
             logContainerandSas "$container_name" "mounted $var_log_part" > /dev/null
           
	     grep -w "$var_log_part" $mnt_pt/etc/mtab ; exit_status=$?
	     if [ $exit_status -ne 0 ]; then
		log "$var_log_part  Writing in mtab" > /dev/null
        	echo "$var_log_part  /var/log     ext4    rw,noatime,nodev,noexec,nosuid  0 0" >> $mnt_pt/etc/mtab
        	if [ $Linux_distro == "debian" ] ; then
        	echo "$var_log_part   /var/log    ext4    defaults,noatime,nodev,noexec,nosuid        0       2" >> $mnt_pt/etc/fstab
        	fi
	     fi 
	   fi
	  
	   var_log_audit_part=`fdisk -l|grep -w $cont_nm_no--var_log_audit|awk '{print $2}'|tr -d :|grep -v disk*`
	   
	   if [ ! -z "${var_log_audit_part// }" ]; then

             mkdir -p $mnt_pt/var/log/audit > /dev/null
	     exit_status=$?
             checkstatus $exit_status "unable to create directory /var/log."
        
             mount -o rw,noexec,nosuid,nodev,noatime $var_log_audit_part $mnt_pt/var/log/audit
	     exit_status=$?
             checkstatus $exit_status "mounting $var_log_audit_part failed. check fs created"
             logContainerandSas "$container_name" "mounted $var_log_audit_part" > /dev/null
           
	     grep -w "$var_log_audit_part" $mnt_pt/etc/mtab ; exit_status=$?
	     if [ $exit_status -ne 0 ]; then
		log "$var_log_audit_part  Writing in mtab" > /dev/null
         	echo "$var_log_audit_part  /var/log/audit    ext4    rw,noatime,nodev,noexec,nosuid  0 0" >> $mnt_pt/etc/mtab
        	echo "$var_log_audit_part  /var/log/audit    ext4    defaults,noatime,nodev,noexec,nosuid        0       2" >> $mnt_pt/etc/fstab
	     fi 
	   fi

	else
           log "separate var partitions not availble"
        fi
        
        if [ ! -d $mnt_pt/var/lib ] ; then
	    mkdir -p $mnt_pt/var/lib
	    varCopyNeeded=1
	else
	     varCopyNeeded=0
        fi
        
        if [ $varCopyNeeded -eq 1 ] ; then
           if [[ $(grep -w "non-overlay" /usr/lib/systemd/system/$container_name.service) ]];then
              bash /root/container/util/base_image_creation.sh varcopy $mnt_pt $Linux_distro
              if [ $? -ne 0 ]; then
                        log "var file copy failed. Container creation aborted."
                        rm -rf $mnt_pt/var
                        exit 1;
              else
                        log "successfully copied var directory files to $mnt_pt"
              fi
             
           fi
        
        fi
        
        if [[ "$Lxcfs_version" == "\"6.0.2\"" || "$Lxcfs_version" == "\"6.0.5\"" ]] ; then
            mount --bind /var/lib/lxcfs/lxcfs-$container_name $mnt_pt/var/lib/lxcfs
            exit_status=$?
            checkstatus $exit_status "mount --bind /var/lib/lxcfs/lxcfs-$container_name $mnt_pt/var/lib/lxcfs" "lxcfs failed"
            logContainerandSas "$container_name" "lxcfs mounted" > /dev/null
        elif [[ "$Lxcfs_version" == "3.0.0" ]] ; then
            mount --bind /var/lib/lxcfs $mnt_pt/var/lib/lxcfs
            exit_status=$?
            checkstatus $exit_status "mount --bind /var/lib/lxcfs $mnt_pt/var/lib/lxcfs" "lxcfs failed"
            logContainerandSas "$container_name" "lxcfs mounted" > /dev/null
        else
            log "Unknown Lxcfs version $Lxcfs_version. Container creation aborted."
             exit 1;
        fi
}

home_partition_mount(){
   log "mounting home partitions... "
   local cont_nm_no=$1
   home_part=`fdisk -l|grep -w $cont_nm_no--home|awk '{print $2}'|tr -d :|grep -v disk*`
   if [ ! -z "${home_part// }" ]; then
	#mount $home_part $mnt_pt/home
	
	if [ $Linux_distro == "debian" ] ; then
	      mount -o rw,nosuid,nodev,noatime $home_part $mnt_pt/home
	      exit_status=$?
	  else
	      mount $home_part $mnt_pt/home
	       exit_status=$?
	  fi
	
        checkstatus $exit_status "mounting $home_part failed. check fs created"
        logContainerandSas "$container_name" "mounted $home_part" > /dev/null
	grep -w "$home_part" $mnt_pt/etc/mtab ; exit_status=$?
	if [ $exit_status -ne 0 ]; then
		log "$home_part  Writing in mtab" > /dev/null
		echo "$home_part /home ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
		if [ $Linux_distro == "debian" ] ; then
		echo "$home_part /home   ext4    defaults,noatime,nodev,nosuid        0       2" >> $mnt_pt/etc/fstab
		fi
	fi
    else 
	log "separate home partitions not availble"
    fi

}

tmp_partition_mount(){
   log "mounting tmp partitions... "
   local cont_nm_no=$1
    tmp_part=`fdisk -l|grep -w $cont_nm_no--tmp|awk '{print $2}'|tr -d :|grep -v disk*`
    
    if [ ! -z "${tmp_part// }" ]; then
	#mount $tmp_part $mnt_pt/tmp
	
	if [ $Linux_distro == "debian" ] ; then
	     mount -o rw,noexec,nosuid,nodev,noatime $tmp_part $mnt_pt/tmp
	     exit_status=$?
	  else
	      mount $tmp_part $mnt_pt/tmp
	       exit_status=$?
	  fi
	  
	  
	checkstatus $exit_status "mounting $tmp_part failed. check fs created"
        logContainerandSas "$container_name" "mounted $tmp_part" > /dev/null
	grep -w "$tmp_part" $mnt_pt/etc/mtab ; exit_status=$?
	if [ $exit_status -ne 0 ]; then
		log "$tmp_part  Writing in mtab" > /dev/null
        	echo "$tmp_part /tmp ext4 rw,nosuid,nodev,noexec,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
        	if [ $Linux_distro == "debian" ] ; then
        	echo "$tmp_part /tmp    ext4    defaults,noatime,nodev,noexec,nosuid        0       2" >> $mnt_pt/etc/fstab
        	fi
	fi

	  else
           log "separate tmp partitions not availble"
        fi

	if [ "$(stat -c '%a' $mnt_pt/tmp)" == "1777" ];then
	       log "already tmp folder have needed permissions"
	else	
	chmod -R 1777 $mnt_pt/tmp
        if [ $? -eq 0 ];then
                log "tmp permisson gave sucessfully"
        else
                log "tmp permisson not setted,Container base image creation aborted."
                exit 1;
        fi
     fi

}

os_partitions_mount(){
   log "mounting available partitions "
   cont_nm_no="cont`echo $container_name |cut -d"-" -f2`"
   
   home_partition_mount $cont_nm_no
	
   var_partition_mount $cont_nm_no	
	
   tmp_partition_mount $cont_nm_no
   

}
additinalhdd()
{
        log "mounting additional disk HDDs ..."
        cont_nm_no="cont`echo $container_name |cut -d"-" -f2`"
        additional_hdd_count=`fdisk -l|grep -w $cont_nm_no |awk '{print $2}'|tr -d : | grep -i disk* |wc -l`
        if [[ $additional_hdd_count -ne 0 ]];then
                for i in `seq 1 $additional_hdd_count`; do
                   additional_hdd=`fdisk -l|grep -w $cont_nm_no |awk '{print $2}'|tr -d : | grep -i disk$((i))`
                mkdir -p $mnt_pt/disk$((i))
                 mount $additional_hdd $mnt_pt/disk$((i))
                exit_status=$?
                checkstatus $exit_status "additional failed"
                logContainerandSas "$container_name" "additional hdd $additional_hdd mounted" > /dev/null
		grep -w "$additional_hdd" $mnt_pt/etc/mtab ; exit_status=$?
		 if [ $exit_status -ne 0 ]; then
                	log "$additional_hdd  Writing in mtab" > /dev/null
                	echo "$additional_hdd /disk$((i)) ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/mtab
                	if [ $Linux_distro == "debian" ] ; then
        	        echo "$additional_hdd /disk$((i)) ext4 rw,noatime,data=ordered 0 0" >> $mnt_pt/etc/fstab
        	         fi
		fi
        done
        else
                logContainerandSas "$container_name" "additinal hdd not availble"
        fi
}



imagecreation()
{
        if [ -f /root/container/util/base_image_creation.sh ] ; then
               bash /root/container/util/base_image_creation.sh main $mnt_pt $Linux_distro
                imagecreation_exitstatus=$?
                if [ $imagecreation_exitstatus -ne 0 ]; then
                        log "Container base image creation(image_creation.sh) failed. Container creation aborted."
                        rm -rf $mnt_pt/* 
                        exit 1;
                else
                        log "Container base image created Sucessfully"
                fi
        else 
                log "Container base image creation script not availble,Container creation aborted."
                exit 1;
        fi
}	
enable_chroot()
{
        is_datasafe=$1
	echo $mnt_pt
	chroot $mnt_pt /bin/bash -x  <<EOF
		bash /init_image.sh $mnt_pt $is_datasafe >> /var/log/init_image_log  
EOF
}

main()
{
	usage $@
	enable_network
		log "Hostname set as" `hostname` "Disk partition is: " $disk_pt "chroot dir is: " $mnt_pt > /dev/null
		disk_name="$disk_pt" 
		fdisk -l $disk_pt |grep -i $disk_name > /dev/null
		 exit_status=$?
		log "disk partitions exist $exit_status" > /dev/null
		if [[ $(grep -w "non-overlay" /usr/lib/systemd/system/$container_name.service) ]];then
			mounts_container_baseimage
		else
			enable_mounts_overlay
		fi
		
		is_datasafe=0
		if [ -f "/tmp/$container_name-datasafe" ]; then
                    log "Datasafe Enabled for $container_name"
                    is_datasafe=1
                fi
		enable_chroot $is_datasafe

}

main $@


