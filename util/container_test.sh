#!/bin/bash
#To check container file system hierarchy and services inside a container.
#check whether able to install package inside a container.
#check whether sas user id greater than 2000.
#check whether separate home mounted inside a container.
os=$1
check_directory(){
declare -a DIR
flag=1
#echo "started execution of container_test script"
if [ $os == "centos" ]
then 
   DIR=(bin dev etc home lib lib64 opt proc root run sbin srv sys tmp usr var )
elif [ $os == "debian" ]
then 
  DIR=(bin dev etc home lib lib32 libx32 lib64 opt proc root run sbin srv sys tmp usr var )
fi
for x in ${DIR[@]}
 do
  if [ -d $x ]
  then
      if [ $x == "bin" -o $x == "lib" -o $x == "lib64" -o $x == "sbin" -o $x == "lib32" -o $x == "libx32" ]
       then
          if [ "$(readlink -f $x)" ==  "/usr/"$x ]
          then 
            continue
          else 
            echo -e "'\e[31m$x' directory Symbolic  link doesn't match\e[0m"
            flag=0
            break
          fi
      elif [ $x == "tmp" ]
       then 
         if [ "$(stat -c '%a' $x)" == "1777" ]
           then
           echo -e "\e[32m'$x' directory have enough permission\e[0m"
             continue
         else
             echo -e "\e[31m'$x' directory doesn't have enough permission\e[0m"
             flag=0
             break
         fi
    
      fi
   continue
  else
     echo -e "\e[31m'$x' not present in / directory\e[0m"
     flag=0
     break
  fi
done
if [ $flag -eq 1 ]
   then
   echo -e "\e[32mAll the directory present under / directory\e[0m"
fi
}

check_process_running_or_not(){
count=1
declare -a SERVICES 
if [ $os == "centos" ]
then 
   SERVICES=(sshd rsyslogd crond puppet )
elif [ $os == "debian" ]
then 
SERVICES=(sshd rsyslogd cron puppet )
fi
for x in ${SERVICES[@]}
 do

if pgrep -x "$x"  > /dev/null 
then
  echo -e "\e[32m'$x' service running\e[0m"
    continue
else
    echo -e "\e[31m'$x' service not running\e[0m"
fi
done
}

check_id(){
if [ $(grep -i "sas:x" /etc/passwd | cut -d ":" -f  3 ) -gt  2000 ]
then
    echo -e "\e[32mid greater than 2000\e[0m"
else
   echo -e "\e[31mid less than 2000\e[0m"
fi
}

check_home_partition(){

if [ -z "$(df -a | grep -i "/home")" ]
 then 
   echo -e "\e[31mHome partition not  present\e[0m"
else
  echo -e "\e[32mHome partition is present\e[0m"
fi 
}

check_wazuh_process(){
WAZUH_SERVICES=( wazuh-execd wazuh-agentd wazuh-syscheckd wazuh-logcollector wazuh-modulesd )
for x in ${WAZUH_SERVICES[@]}
 do

ps aux | grep -iEv "grep" |grep "$x"  > /dev/null
if [ $? -eq 0 ] ; then 
  echo -e "\e[32m'$x' service running\e[0m"
    continue
else
    echo -e "\e[31m'$x' service not running\e[0m"
fi
done
}
check_package_installer(){
if [ $os == "centos" ]
then
   yum install httpd -y  > /dev/null 2>&1
   status=$?
  if [ $status -ne 0 ]; then
                echo -e "\e[31mnot able to install package , inside a container\e[0m"
                exit 1;
  elif [ $status -eq 0 ]; then
                echo -e "\e[32mpackage installed successfully\e[0m"
  fi

elif [ $os == "debian" ]
then
  apt install apache2 -y > /dev/null 2>&1
  status=$?
  if [ $status -ne 0 ]; then
                echo -e "\e[31mnot able to install package , inside a container\e[0m"
                exit 1;
  elif [ $status -eq 0 ]; then 
                echo -e "\e[32mpackage installed successfully\e[0m"
  fi


fi

}
remove_installed_package(){
    if [ $os == "centos" ]
then
   yum remove httpd -y  > /dev/null 2>&1
   status=$?
  if [ $status -ne 0 ]; then
                echo -e "\e[31mnot able to remove package from  container\e[0m"
                exit 1;
  elif [ $status -eq 0 ]; then
                echo -e "\e[32mpackage removed successfully\e[0m"
  fi

elif [ $os == "debian" ]
then
  apt remove apache2  -y > /dev/null 2>&1
  status=$?
  if [ $status -ne 0 ]; then
                echo -e "\e[31mnot able to remove package from  container\e[0m"
                exit 1;
  elif [ $status -eq 0 ]; then
                echo -e "\e[32mpackage removed successfully\e[0m"
  fi


fi
}

echo "container_test script executio started..."
echo -e "\n---------------- check directory starts ----------------------"
check_directory
echo -e "\n---------------- check directory ends ----------------------"
echo -e "\n-------------- check service status starts--------------------"
check_process_running_or_not
check_wazuh_process
echo -e "\n-------------- check service status ends--------------------"
echo -e "\n----------- check sas user id starts ----------------------"
check_id
echo -e "\n----------- check sas user id ends ----------------------"
echo -e "\n---------------- home partition check starts -----------------"
check_home_partition
echo -e "\n---------------- home partition check ends -----------------"
echo -e "\n------------------ package installer check starts -----------------------"
check_package_installer
echo -e "\n------------------ package installer check ends -----------------------"
echo -e "\n------------------ remove package check starts --------------------"
remove_installed_package
echo -e "\n------------------ remove package check ends --------------------"

echo -e "\n container_test script executed successfully."
