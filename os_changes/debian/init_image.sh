#cat /etc/mtab |grep -i "proc"
#exit_stat=$?
#if [ $exit_stat -eq 0 ] ; then 
#	mount -n -t sysfs sysfs /sys
#	mount -n -t proc proc /proc #hidepid=2
#	mount -n -t devpts -o newinstance -o gid=5,mode=620,ptmxmode=666 none /dev/pts
#	rm /dev/ptmx
#	ln -s /dev/pts/ptmx /dev/ptmx
#	mount -n -t tmpfs none /dev/shm 
#else
mnt_pt=$1
is_datasafe=$2

echo "mount point $1 ,Datasafe flag - $is_datasafe"
if [ $is_datasafe -eq 1 ] ; then
  rm -rf /home/patcher/python3.8 > /dev/null 2>&1
  exit_status=$?
  checkstatus $exit_status "rm -rf /home/patcher/python3.8"
fi

checkstatus()
{
#params $1 exit_status, $2 comand
	exit_status=$1
	if [ $exit_status -ne 0 ]; then
		echo "$2 cmd failed with status $exit_status"
		exit 1;
	fi
}

test -h /etc/mtab 
if [  $? -ne 0 ] ; then
   rm -f /etc/mtab > /dev/null 2>&1
   exit_status=$?
   checkstatus $exit_status "rm -f /etc/mtab"
    
fi


if [ -f  /proc/self/mounts ] ; then
        cat  /proc/self/mounts |grep -i "/proc" > /dev/null 2>&1
        if [ $? -ne 0 ] ; then 
           mount  -t proc -o noexec,nosuid,nodev proc /proc
           exit_status=$?
           checkstatus $exit_status "mount  -t proc -o noexec,nosuid,nodev proc /proc"
        fi
        
         cat  /proc/self/mounts |grep -i "/sys" > /dev/null 2>&1
        if [ $? -ne 0 ] ; then 
           mount  -t sysfs -o noexec,nosuid,nodev sysfs /sys
           exit_status=$?
           checkstatus $exit_status "mount  -t sysfs -o noexec,nosuid,nodev sysfs /sys"
        fi
        
        cat  /proc/self/mounts |grep -i "/dev/pts" > /dev/null 2>&1
        if [ $? -ne 0 ] ; then 
          mount  -t devpts  -o newinstance -o gid=5,mode=620,ptmxmode=666 devpts /dev/pts
          exit_status=$?
          checkstatus $exit_status "mount  -t devpts  -o noexec,nosuid,nodev,newinstance -o gid=5,mode=620,ptmxmode=666 devpts /dev/pts"
   
          rm /dev/ptmx
          exit_status=$?
          checkstatus $exit_status "rm /dev/ptmx"
   
	  ln -s /dev/pts/ptmx /dev/ptmx
	  exit_status=$?
          checkstatus $exit_status  "ln -s /dev/pts/ptmx /dev/ptmx"
   
	  
        fi
        
        cat  /proc/self/mounts |grep -i "/dev/shm" > /dev/null 2>&1
        if [ $? -ne 0 ] ; then 
          mount -t tmpfs -o noexec,nosuid,nodev none /dev/shm
          exit_status=$?
          checkstatus $exit_status "mount -t tmpfs -o noexec,nosuid,nodev none /dev/shm"
   
        fi
else
      mount  -t proc -o noexec,nosuid,nodev proc /proc
      exit_status=$?
      checkstatus $exit_status  " mount  -t proc -o noexec,nosuid,nodev proc /proc"
      mount  -t sysfs -o noexec,nosuid,nodev sysfs /sys
      exit_status=$?
      checkstatus $exit_status  " mount  -t sysfs -o noexec,nosuid,nodev sysfs /sys"
   
      mount  -t devpts -o newinstance -o gid=5,mode=620,ptmxmode=666 none /dev/pts
      exit_status=$?
      checkstatus $exit_status "mount  -t devpts -o noexec,nosuid,nodev,newinstance -o gid=5,mode=620,ptmxmode=666 none /dev/pts"
      
     
   
      rm /dev/ptmx
      exit_status=$?
      checkstatus $exit_status  "rm /dev/ptmx"
   
      ln -s /dev/pts/ptmx /dev/ptmx
      exit_status=$?
      checkstatus $exit_status "ln -s /dev/pts/ptmx /dev/ptmx"
   
   
      mount -t tmpfs -o noexec,nosuid,nodev none /dev/shm
      exit_status=$?
      checkstatus $exit_status  "mount -t tmpfs -o noexec,nosuid,nodev none /dev/shm"
   

fi


if [ ! -f /etc/mtab ] ; then
    ln -s /proc/self/mounts /etc/mtab 
    exit_status=$?
    checkstatus $exit_status  "ln -s /proc/self/mounts /etc/mtab"
   
fi

#mount -o ro -t sysfs sysfs /sys

if [ ! -d /dev/fd ]; then
	ln -s /proc/self/fd /dev/fd
	ln -s /proc/self/fd/0 /dev/stdin
	ln -s /proc/self/fd/1 /dev/stdout
	ln -s /proc/self/fd/2 /dev/stderr
	ln -s /proc/kcore /dev/core
fi

 cat  /proc/self/mounts  |grep -i "/proc/meminfo" > /dev/null 2>&1
if [ $? -ne 0 ] ; then 
 mount -n --bind /var/lib/lxcfs/proc/meminfo /proc/meminfo
 exit_status=$?
 checkstatus $exit_status "mount -n --bind /var/lib/lxcfs/proc/meminfo /proc/meminfo"
fi  
 cat  /proc/self/mounts |grep -i "/proc/uptime" > /dev/null 2>&1
if [ $? -ne 0 ] ; then
 mount -n --bind /var/lib/lxcfs/proc/uptime /proc/uptime
 exit_status=$?
 checkstatus $exit_status "mount -n --bind /var/lib/lxcfs/proc/uptime /proc/uptime"
   
fi

Lxcfs_version=$(/usr/local/zoho/bin/lxcfs --version 2>&1)
exit_status=$?
checkstatus $exit_status "/usr/local/zoho/bin/lxcfs --version"
if [[ "$Lxcfs_version" == "\"6.0.2\"" || "$Lxcfs_version" == "\"6.0.5\"" ]] ; then
     cat  /proc/self/mounts |grep -i "/proc/loadavg" > /dev/null 2>&1
     if [ $? -ne 0 ] ; then
          mount -n --bind /var/lib/lxcfs/proc/loadavg /proc/loadavg
          exit_status=$?
          checkstatus $exit_status "mount -n --bind /var/lib/lxcfs/proc/loadavg /proc/loadavg"
     fi  
     cat  /proc/self/mounts |grep -i "/proc/swaps" > /dev/null 2>&1
     if [ $? -ne 0 ] ; then
          mount -n --bind /var/lib/lxcfs/proc/swaps /proc/swaps
          exit_status=$?
          checkstatus $exit_status "mount -n --bind /var/lib/lxcfs/proc/swaps /proc/swaps"
     fi
    
     Debian_version=`cat /etc/os-release | grep -iw "VERSION" | cut -d "\"" -f2 | awk '{print $1}'`
     if [[ -n "$Debian_version" && "$Debian_version" -ge 13 ]] 2>/dev/null ; then
          cat  /proc/self/mounts |grep -i "/proc/stat" > /dev/null 2>&1
          if [ $? -ne 0 ] ; then
               mount -n --bind /var/lib/lxcfs/proc/stat /proc/stat
               exit_status=$?
               checkstatus $exit_status "mount -n --bind /var/lib/lxcfs/proc/stat /proc/stat"
          fi
          cat  /proc/self/mounts |grep -i "/proc/cpuinfo" > /dev/null 2>&1
          if [ $? -ne 0 ] ; then
               mount -n --bind /var/lib/lxcfs/proc/cpuinfo /proc/cpuinfo
               exit_status=$?
               checkstatus $exit_status "mount -n --bind /var/lib/lxcfs/proc/cpuinfo /proc/cpuinfo"
          fi
     fi 
fi      

fdisk -l > fdisk_output

chmod 600 /var/log/btmp
chgrp utmp /var/log/btmp
chgrp utmp /var/log/wtmp
#contname=`mount |grep overlay |cut -f3 -d"=" | cut -d'/' -f2|uniq`
contname=`cat /conname`
changeuid(){
        con_uid=`echo $contname |cut -d"-" -f2`
        #change sas user uid.
	new_uid=$(expr ${con_uid} \* 100 + 2000)
        change_uid_passwd=`sed -i  -e "s/^\(sas:[^:]\):[0-9]*:[0-9]*:/\1:$new_uid:$new_uid:/" /etc/passwd*`
        #change patcher user uid.
        new_patcher_uid=$(expr ${con_uid} \* 100 + 2001)
        change_patcher_uid_passwd=`sed -i  -e "s/^\(patcher:[^:]\):[0-9]*:[0-9]*:/\1:$new_patcher_uid:$new_patcher_uid:/" /etc/passwd*`
        #change grp id for sas.
        current_sasgid=`cat /etc/group |grep -i "sas:"|cut -d: -f3`
        change_gid_grp=`sed -i -e "s/$current_sasgid/$new_uid/" /etc/group*`
        #change grp id for patcher.
        current_patcher_gid=`cat /etc/group |grep -i "patcher:"|cut -d: -f3`
        change_patcher_gid_grp=`sed -i -e "s/$current_patcher_gid/$new_patcher_uid/" /etc/group*`
}
changeuid

changefilepermission(){
 saspermissionfiles=`find /usr/* -uid 1000`
 patcherpermissionfiles=`find /usr/* -uid 1001`
 
 for i in $saspermissionfiles
 do
    chown sas:sas $i
    exit_status=$?
    checkstatus $exit_status  " chown sas:sas $i"
 done
 
 for i in $patcherpermissionfiles
 do
    chown patcher:patcher $i
    exit_status=$?
    checkstatus $exit_status  " chown patcher:patcher $i"
 done
}

changefilepermission 


##For Datasafe OS Reinstall case
check_os_bashrc_condition() {
    local user="$1"

    if grep -qi "debian" /etc/os-release && \
       [ -f /etc/bash.bashrc ] && \
       grep -q "/etc/bashrc" "/home/$user/.bashrc" 2>/dev/null; then
        echo "true"  
    elif grep -qi "centos" /etc/os-release && \
         [ -f /etc/bashrc ] && \
         grep -q "/etc/bash.bashrc" "/home/$user/.bashrc" 2>/dev/null; then
        echo "true"  
    else
        echo "false"  
    fi
}

bashrc_and_bashprofile() {

user=$1
if [ ! -d /home/$user ] || [ $is_datasafe -eq 1 ] ; then
	mkdir -p /home/$user
#cp bashrc here to /home/$user
	grep -w "if [ -f /etc/bash.bashrc ]; then" /home/$user/.bashrc
	if [ $? -ne 0 ] ; then
	if [[ $user == sas ]];then
                echo "if [ -f /etc/bash.bashrc ]; then
                          . /etc/bash.bashrc
                      fi

                      # User specific aliases and functions
                      alias cp='cp -i'
                      alias mv='mv -i'" > /home/$user/.bashrc
          elif [[ $user == patcher ]];then
	if [  -f /.overlayimage ];then
	     cp -r /python3.8 /home/$user/
	  exit_status=$?
                if [ $exit_status -eq 0 ] ; then
                 echo "patcher python3.8 moved sucessfully"
                else
                 echo "patcher python3.8 not moved ,need to be check the issue"
	            exit 1
	        fi
	else
	       if [ ! -d /home/$user/python3.8 ]  ; then
                 mv /python3.8 /home/$user/
                 exit_status=$?
                 if [ $exit_status -eq 0 ] ; then
                  echo "patcher python3.8 moved sucessfully"
                 else
                  echo "patcher python3.8 not moved ,need to be check the issue"
                  exit 1
                fi
              fi
   fi
                 echo "if [ -f /etc/bash.bashrc ]; then
                         . /etc/bash.bashrc
                       fi

                      # User specific aliases and functions
                      alias cp='cp -i'
                      alias mv='mv -i'
                      export PATH=/home/patcher/python3.8/bin:\$PATH" > /home/$user/.bashrc
        fi
fi
#cp bash_profile  here to /home/sas
	grep -w "if [ -f ~/.bashrc ]; then" /home/$user/.bash_profile
	if [ $? -ne 0 ] ; then
		echo "# .bash_profile
		# Get the aliases and functions
		if [ -f ~/.bashrc ]; then
			. ~/.bashrc
		fi
		# User specific environment and startup programs
		PATH=\$PATH:\$HOME/.local/bin:\$HOME/bin
		export PATH" > /home/$user/.bash_profile
	fi
fi
ls -ld /home/$user |awk '{print $3,$4}' |grep -i $user
if [ $? -ne 0 ]; then
  chown -R $user.$user /home/$user
  chmod 750 /home/$user
  chmod 644 /var/log/sas.log
fi

}

bashrc_and_bashprofile sas
bashrc_and_bashprofile patcher

echo "127.0.0.1   localhost localhost.localdomain localhost4 localhost4.localdomain4" > /etc/hosts
echo "::1         localhost localhost.localdomain localhost6 localhost6.localdomain6" >> /etc/hosts
ipaddr=`ip addr show |grep -iw inet|sed -n '2p'|awk '{print $2}'|cut -d"/" -f1`
echo "$ipaddr   $ipaddr" >> /etc/hosts

if diskdir=(/disk*/) && [[ -e ${diskdir[0]} ]]; then
        ls -ld /disk* |awk '{print $3,$4}' |grep -i sas
        if [ $? -ne 0 ]; then
        chown -R sas.sas /disk*
        chmod 750 /disk*
fi
fi


touch "/.zohocontainer"


if [ ! -d /opt/zoho/bin ]; then
        mkdir -p /opt/zoho/bin
fi


if [ ! -f /etc/init.d/sshd ]; then
        ln -s /etc/init.d/ssh /etc/init.d/sshd
        if [ $? -ne 0 ] ; then
           echo "unable to softlink /etc/init.d/ssh file"
           exit 1;
        fi
fi

./etc/rc.local


ip_addr=`hostname`

datawri_continfo(){

contname=`cat /conname`
        echo "NAME=$contname" > /home/patcher/.container_info
MEMORY=`cat /meminfo |grep "^MemTotal" | tr -d ' ' | cut -f 2 -d ":"| cut -d'k' -f1`
        echo "MEMSIZE=$MEMORY" >> /home/patcher/.container_info
DISK=`df -k |awk 'NR==2{print $2}'`
        echo "DISKSIZE=$DISK" >> /home/patcher/.container_info
devicepartname=`cat /devinfo | rev | cut -d'/' -f 1 |rev`
DEVID=`dmsetup info $devicepartname |grep -i Major |awk '{ print $4 }'`
	echo "DEVMAPPERID=dm-$DEVID" >> /home/patcher/.container_info
DEVIFCNAME=`ip addr show | awk '/inet.*brd/{print $NF}'`
	echo "IFCNAME=$DEVIFCNAME" >> /home/patcher/.container_info
cpno=`taskset -pc 1 | tr -d ' ' | cut -f 2 -d ":"`
        echo "$cpno" > /tmp/cpno
cat /tmp/cpno  |grep '-'
exit_status=$?
        if [ $exit_status -eq 0 ];then
            tmcp=`cat /tmp/cpno  |cut -d"-" -f2`
            totcp=$(expr ${tmcp} + 1)
         echo "CPUCORES=$totcp" >> /home/patcher/.container_info
         rm -f /tmp/cpno
        else
            totcp=`taskset -pc 1 | tr -d ' ' | cut -f 2 -d ":"|sed "s/,/ /g"|wc -w`
            echo "CPUCORES=$totcp" >> /home/patcher/.container_info
            rm -f /tmp/cpno
        fi
}

datawri_continfo

if [  -f /.overlayimage ];then
	dpkg -s  fuse-overlayfs > /dev/null 2>&1
 	exit_status=$?
	if [ $exit_status -ne 0 ] ; then
        apt-get install  fuse-overlayfs  -y > /dev/null 2>&1
        exit_status=$?
        if [ $exit_status -eq 0 ] ; then
           echo "fuse-overlay installed sucessfully"
        else
            echo "fuse-overlay not installed,need to be check the issue"
            exit 1
        fi
	else
        echo "fuse-overlay  already installed"
fi
/sbin/sysctl -p > /dev/null 2>&1 || exit 0
fi
