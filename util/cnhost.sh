#!/bin/bash
#Container host machine configs for containers

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
                echo ". . . $@ . . ."
}

Linux_distro=$1
Linux_version=$2

enable_fsck(){
       cp /root/container/os_changes/contfsck.service /usr/lib/systemd/system/
       systemctl daemon-reload
       systemctl enable contfsck.service
       if [ $? -eq 0 ]; then
               log "contfsck.service enabled sucessfully"
       else
               log "contfsck.service not enabled,Container base image creation aborted."
               exit 1;
       fi
}

get_cgroup_version(){
       Cgroup_version=$(stat -fc %T /sys/fs/cgroup)
       if [ $? -ne 0 ]; then
              log "Unable to fetch cgroup version. Container creation aborted."
               exit 1;
       fi
       if [[ "$Cgroup_version" == "cgroup2fs" ]]; then
              log "Cgroup Version 2 enabled"
       elif [[ "$Cgroup_version" == "tmpfs" ]]; then 
              log "Cgroup Version 1 enabled"
       else
              log "Cgroup not enabled. Container creation aborted."
              exit 1;
       fi
       if [[ "$Linux_distro" == "debian" && "$Linux_version" -ge 12 && "$Cgroup_version" != "cgroup2fs" ]]; then
              log "Enable Cgroup Version 2 for debian 12 or greater versions. Container creation aborted."
              exit 1;
       fi
}

lxcfs_config(){
       if [[ $Linux_distro == "centos" ]] ;then
            rpm -q fuse fuse-devel
            package_installed=$?
       elif  [[ "$Linux_distro" == "debian" && "$Linux_version" -ge 12 && "$Cgroup_version" == "cgroup2fs" ]]; then
           dpkg -s fuse3 libfuse3-dev > /dev/null 2>&1
           package_installed=$?
       elif  [[ $Linux_distro ==  "debian" && "$Linux_version" -lt 12 ]] ;then
           dpkg -s fuse libfuse-dev > /dev/null 2>&1
           package_installed=$?
       else
           log "Linux distro rule violated. Container creation aborted."
           exit 1;            
        fi

        #rpm -q fuse fuse-devel
        if [ $package_installed -ne 0 ];then
                log "fuse & fuse-devel pkgs not installed,installing fuse & fuse-devel pkgs"
                if [[ $Linux_distro == "centos" ]] ;then
                    yum install fuse fuse-devel -y > /dev/null
                    package_status=$?
                elif  [[ "$Linux_distro" == "debian" && "$Linux_version" -ge 12 && "$Cgroup_version" == "cgroup2fs" ]]; then
                    apt-get install fuse3 libfuse3-dev -y > /dev/null 2>&1
                    package_status=$?
                elif [[ $Linux_distro == "debian" && "$Linux_version" -lt 12 ]] ;then
                    apt-get install fuse libfuse-dev -y > /dev/null 2>&1
                    package_status=$?
                fi
                if [ $package_status -eq 0 ];then
                        log " fuse & fuse-devel pkgs installed sucessfully"
                else
                        log " fuse & fuse-devel pkgs not installed,need to check the issue"
                        exit 1;
                fi
        else
                log "fuse & fuse-devel pkgs already installed"
        fi
        if [ ! -f /usr/local/zoho/bin/lxcfs ] || [ ! -d /usr/local/lib/lxcfs ] || [ ! -f /usr/lib/systemd/system/lxcfs.service ];then
              if [[ "$Linux_distro" == "debian" && "$Linux_version" -ge 13 && "$Cgroup_version" == "cgroup2fs" ]]; then

                    cp -p -r /root/container/os_changes/lxcfs_version_6.0.5/usr/local/zoho/bin/lxcfs /usr/local/zoho/bin
                    if [ $? -eq 0 ]; then
                            log "lxcfs 6.0.5 binary copied to host"
                    else
                            log "lxcfs 6.0.5 binary not copied to host."
                            exit 1;
                    fi
                    cp -p -r /root/container/os_changes/lxcfs_version_6.0.5/usr/local/lib/lxcfs /usr/local/lib
                    if [ $? -eq 0 ]; then
                            log "liblxcfs.so 6.0.5 copied to host"
                    else
                            log "liblxcfs.so 6.0.5 not copied to host."
                            exit 1;
                    fi

              elif [[ "$Linux_distro" == "debian" && "$Linux_version" -eq 12 && "$Cgroup_version" == "cgroup2fs" ]]; then

                    cp -p -r /root/container/os_changes/lxcfs_version_6.0.2/usr/local/zoho/bin/lxcfs /usr/local/zoho/bin
                    if [ $? -eq 0 ]; then
                            log "lxcfs 6.0.2 binary copied to host"
                    else
                            log "lxcfs 6.0.2 binary not copied to host."
                            exit 1;
                    fi
                    cp -p -r /root/container/os_changes/lxcfs_version_6.0.2/usr/local/lib/lxcfs /usr/local/lib
                    if [ $? -eq 0 ]; then
                            log "liblxcfs.so 6.0.2 copied to host"
                    else
                            log "liblxcfs.so 6.0.2 not copied to host."
                            exit 1;
                    fi

              elif ([ "$Linux_distro" == "debian" ] && [ "$Linux_version" -lt 12 ]) || [ "$Linux_distro" == "centos" ] ; then

                    cp -p -r /root/container/os_changes/usr/local/zoho/bin/lxcfs /usr/local/zoho/bin
                    cp -p -r /root/container/os_changes/usr/local/lib/lxcfs /usr/local/lib
                    cp /root/container/os_changes/lxcfs.service /usr/lib/systemd/system/
                    systemctl daemon-reload
                    systemctl start lxcfs.service
                    systemctl enable lxcfs.service
                    systemctl status lxcfs > /dev/null 2>&1
                    if [ $? -eq 0 ]; then
                          log "lxcfs running sucessfully"
                    else
                          log "lxcfs not running,Container base image creation aborted."
                          exit 1;
                    fi
              else
                   log "Linux distro rule violated. Container creation aborted."
                   exit 1;
              fi
        fi
}
host_folder_files()
{
	touch /home/patcher/.hw/CONTAINERHOST
	mkdir -p /home/sas/zcontainerslog
	mkdir -p /var/lib/lxcfs
	
}

check_locale() {
    if [ ! -f /usr/lib/locale/locale-archive ]; then
        log "locale-archive was not found in Container Host. Container creation aborted."
        exit 1
    else
        log "locale-archive is present in Container Host."
    fi
}

main()
{
        check_locale
        enable_fsck
	get_cgroup_version
        host_folder_files
	lxcfs_config
}
main

