cat /etc/mtab |grep -i "proc"
exit_stat=$?
if [ $exit_stat -eq 0 ] ; then 
	mount -n -t sysfs sysfs /sys
	mount -n -t proc proc /proc #hidepid=2
	mount -n -t devpts -o newinstance -o gid=5,mode=620,ptmxmode=666 none /dev/pts
	rm /dev/ptmx
	ln -s /dev/pts/ptmx /dev/ptmx
	mount -n -t tmpfs none /dev/shm
else
	mount  -t sysfs sysfs /sys
	mount  -t proc proc /proc
	mount  -t devpts -o newinstance -o gid=5,mode=620,ptmxmode=666 none /dev/pts
	rm /dev/ptmx
	ln -s /dev/pts/ptmx /dev/ptmx
	mount  -t tmpfs none /dev/shm

fi

#mount -o ro -t sysfs sysfs /sys

if [ ! -d /dev/fd ]; then
	ln -s /proc/self/fd /dev/fd
	ln -s /proc/self/fd/0 /dev/stdin
	ln -s /proc/self/fd/1 /dev/stdout
	ln -s /proc/self/fd/2 /dev/stderr
	ln -s /proc/kcore /dev/core
fi

mount -n --bind /var/lib/lxcfs/proc/meminfo /proc/meminfo
mount -n --bind /var/lib/lxcfs/proc/uptime /proc/uptime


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


bashrc_and_bashprofile() {

user=$1
if [ ! -d /home/$user ] ; then
	mkdir -p /home/$user
#cp bashrc here to /home/$user
	grep -w "if [ -f /etc/bashrc ]; then" /home/$user/.bashrc
	if [ $? -ne 0 ] ; then
	if [[ $user == sas ]];then
                echo "if [ -f /etc/bashrc ]; then
                        . /etc/bashrc
                        fi
                      # User specific aliases and functions
                      alias cp='cp -i'
                      alias mv='mv -i'" >> /home/$user/.bashrc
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
             mv /python3.8 /home/$user/
                exit_status=$?
                if [ $exit_status -eq 0 ] ; then
                 echo "patcher python3.8 moved sucessfully"
                else
                 echo "patcher python3.8 not moved ,need to be check the issue"
            exit 1
        fi
   fi
                 echo "if [ -f /etc/bashrc ]; then
                        . /etc/bashrc
                        fi
                      # User specific aliases and functions
                      alias cp='cp -i'
                      alias mv='mv -i'
                      export PATH=/home/patcher/python3.8/bin:\$PATH" >> /home/$user/.bashrc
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
		export PATH" >> /home/$user/.bash_profile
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

if [ ! -f /etc/rc.local ]; then
        ln -s /etc/rc.d/rc.local /etc/rc.local
fi

if [ ! -f /etc/rc.d/init.d/wazuh-agent ]; then
        ln -s /etc/init.d/wazuh-agent /etc/rc.d/init.d/wazuh-agent
        if [ $? -eq 0 ] ; then
          echo "Sucessfully linked wazuh-agent file."
        else
           echo "Unable to link wazuh-agent file."
           exit 1;
        fi
fi
./etc/rc.d/rc.local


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
	/bin/rpm -q yum-plugin-ovl
	exit_status=$?
	if [ $exit_status -ne 0 ] ; then
        touch /var/lib/rpm/*
        yum install yum-plugin-ovl -y > /dev/null
        exit_status=$?
        if [ $exit_status -eq 0 ] ; then
           echo "yum-plugin-ovl installed sucessfully"
        else
            echo "yum-plugin-ovl not installed,need to be check the issue"
            exit 1
        fi
	else
        echo "yum-plugin-ovl alredy installed"
fi
/sbin/sysctl -p > /dev/null 2>&1 || exit 0
fi
