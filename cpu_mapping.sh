#!/bin/bash


#script use to set cpu affinity with numa awareness for following Cpu group split
# ------------------------------------------------------------------------------------------------------------------------------------------------------------------------
# | 1 - (There is no group split happens in this type , based on input it will decide which type of containers to be created i.e either shared or pinned container )     |
# ------------------------------------------------------------------------------------------------------------------------------------------------------------------------
# | 2 - ( Total Host's Cpu split by 2 , based on input it will decide which type of containers to be created i.e either shared or pinned container )                     |
# ------------------------------------------------------------------------------------------------------------------------------------------------------------------------
# | 3 - ( Total Host's Cpu split by 3 , based on input it will decide which type of containers to be created i.e either shared or pinned container )                     |
# ------------------------------------------------------------------------------------------------------------------------------------------------------------------------
# | 4 - ( Total Host's Cpu split by 4 , based on input it will decide which type of containers to be created i.e either shared or pinned container )                     |
# ------------------------------------------------------------------------------------------------------------------------------------------------------------------------



# -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
# | CPU Mapping Flow                                                                                                                                                                |
# |----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
# |1. input precheck  --> validating provided  totalCpuSplitCount & cpu_group_no combination are valid or not.                                                                      |
# |                                                                                                                                                                                 |
# |2. get_numa_count --> check numa count is supported and also validate provided ContainerHost Usage type is eligible or not.                                                      |
# |                                                                                                                                                                                 |
# |3. write_cpu_cores_to_tmp_file --> write all cpu cores in /tmp/node$i file based on the numa count and totalCpuSplitCount.                                                       |
# |                                                                                                                                                                                 |
# |    based on numa count and totalCpuSplitCount , function for writing all cpu cores in /tmp/node$i file will vary.                                                               |
# |       i) convert_two_to_three_numa_nodes                                                                                                                                        |
# |      ii) convert_one_to_three_numa_nodes                                                                                                                                        |
# |                                                                                                                                                                                 |
# |4. select_cpu_core_for_container  --> select available cpu core for container based on ContainerHost Usage Type.                                                                 |
# |   Note : cores will be allocated from least used numa node.                                                                                                                     |
# |                                                                                                                                                                                 |
# |    for shared --> directly allocate cpu core present in  /tmp/node$((cpu_group_no -1 )) file.                                                                                   |
# |                                                                                                                                                                                 |
# |    for pinned --> |--> validate_cpu --> check the provided cpu is supported or not.                                                                                             |          
# |                   |--> removed already allocated core and select needed cpu core from remaining available cpu cores based on numaawareness.                                     |
# |                   |--> select_least_used_numa  --> Iterate all numa nodes, find least used numa node.(this method only enough for redis/dedicated host type)                    |
# |                       |---> cpu_selector --> Iterate from selected numa node to total numa node. To check needed cpu available in any of the numa node.                         |
# |                                                                                                                                                                                 |
# |                                                                                                                                                                                 |
# | 5. cpu_affinity_check --> check CPUAFF value is empty.                                                                                                                          |
# |                                                                                                                                                                                 |
# |                                                                                                                                                                                 |
# |                                                                                                                                                                                 |
# |                                                                                                                                                                                 |
# |                                                                                                                                                                                 |
# -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------


#This array is used store current available cores per numa.
CURRENTAVLCPUCORESPERNUMA=()

#This array is used store current available cores count  per numa.
FINALAVLCPUCOUNTPERNUMA=()

#This array is used store supported cpu's
SUPPORTED_CPUS=(2 4 8 16)

validate_cpu(){
for scpu in "${SUPPORTED_CPUS[@]}"; do
    if [ $scpu -eq $cpu ]; then
        return;
    fi
done
log "CPU : $cpu not supported , so container creation aborted"
exit 1;
}


input_precheck(){
 if [[ $totalCpuSplitCount -eq 1 ]]; then
    if [[ $cpu_group_no -gt 0  ]];then
        log "Invalid cpu group, mention proper cpu group"
        exit 1;
    fi
elif [[ $totalCpuSplitCount -eq 2 ]]; then
    if [[ $cpu_group_no -eq 1 && $cpu -ne 0 ]] || [[ $cpu_group_no -gt 2 ]];then
       log "Invalid cpu group, mention proper cpu group"
       exit 1;
    fi
elif [[ $totalCpuSplitCount -eq 3 ]]; then
     if [[ $cpu_group_no -le 2 && $cpu -ne 0 ]] || [[ $cpu_group_no -gt 3 ]];then
          log "Invalid cpu group, mention proper cpu group"
          exit 1;
     fi
elif [[ $totalCpuSplitCount -eq 4 ]]; then
     if [[ $cpu_group_no -le 3 && $cpu -ne 0 ]] || [[ $cpu_group_no -gt 4 ]];then
          log "Invalid cpu group, mention proper cpu group"
          exit 1;
     fi
fi
}

power() {
    echo "scale=2; $1^$2" | bc
}


validateCHUsageType(){
    pinnedCpuCount=$(( 4 - sharedDistribOf25PercentCount))
    if [[ $totalCpuSplitCount -eq 1  || ($totalCpuSplitCount -eq $numaCount  &&  `expr $totalCpuSplitCount % 2` == 0) ||  $numaCount -lt 3 ]] ; then
	       echo "1"		
              return;
    fi
    pow=$(power 2 $pinnedCpuCount)
    calculation=$((numaCount * $((4 / totalCpuSplitCount))))
    echo "$( ((calculation == pow)) && echo "1" || echo "0" )"
    return ;
}

#This method used to get numa count of host.
get_numa_count(){
  numaCount=`lscpu | grep -i  "NUMA node(s)" |awk '{print $3}'`
   if [[ -z $numaCount  ]] || [[ ! $numaCount =~ [0-9] ]]; then
      log "Unable to fetch Numa count, container creation aborted"
      exit 1;
   fi
   if [[ $numaCount -gt  4 || $numaCount -eq 3 ]]; then
         log "We have supported only 1,2,4 numa servers.But server have numa node count : $numaCount, so container creation aborted."
         exit 1;
   fi
   resultcode=$(validateCHUsageType)
   resultcode=$((resultcode + 0))
   if [ $resultcode -eq 0 ] ; then
      log "NUMA Awareness not possible for selected Usage type, so container creation aborted."
      exit 1;
   fi
}

# Iterate all the numa nodes and select the least used  numa node. After that, cpu_selector will check needed cpu is present or not.
select_least_used_numa(){
      local selected_numa=$1
      for (( ncount=$selected_numa; ncount<$numaCount; ncount++ ))
      do
          if [ ! -z "${CURRENTAVLCPUCORESPERNUMA[$ncount]}" ] ; then
          for (( fcount=$ncount; fcount<$((numaCount - 1 )); fcount++ ))
          do
            if [[ ${FINALAVLCPUCOUNTPERNUMA[$fcount]} -ge ${FINALAVLCPUCOUNTPERNUMA[$(( fcount + 1 ))]} ]] ; then
                 cpu_selector $cpu $fcount
                 return;
            fi
          
          done
          cpu_selector $cpu $((numaCount -1 )) # To check last numa node having needed cpu.
          return;         
          fi
             
      done
      log "All cpu's used by existing containers ,no CPU availble in machine."
      exit 1;
}

# Iterate from selected numa node to total numa node and select cpu core for container.
cpu_selector(){
    local needed_cpu=$1
    local selected_numa=$2
    for (( ncount=$selected_numa; ncount<$numaCount; ncount++ ))
    do
      if  [[ $needed_cpu -le ${FINALAVLCPUCOUNTPERNUMA[$ncount]} ]]; then
          CPUAFF=`cat /tmp/node$ncount  |awk -v end=$(($needed_cpu / 2)) 'BEGIN { ORS=" " };NR==1, NR==end {print $1,$2}'`
          logContainerandSas  $cont_name "CPU affinity set is '$CPUAFF'"
          return;
      fi
      log "Current availble CPU count of memnode$ncount is ${FINALAVLCPUCOUNTPERNUMA[$ncount]}."
    done
    log "Needed cpu $needed_cpu is not available in any of the memnodes, so container creation aborted."
    exit 1;   
}

#This method helps remove already assigned cores from all available numa nodes.(This method only used for fully dedicated host).
remove_already_assigned_core_for_redis(){
     ALREADYCPUS=`grep -rE "CPUAffinity|AllowedCPUs" /usr/lib/systemd/system/Container-* |cut -d"=" -f2`
     echo "$ALREADYCPUS" > /tmp/alreadycpu
     ALREADYCPUFILE="/tmp/alreadycpu"
       tr -s '[:blank:]' '[\n*]' <  $ALREADYCPUFILE |while IFS= read -r word;
	do
	sed -i "s/\<$word\>//g" /tmp/node*
	sed -i '/^ *$/d'  /tmp/node*
        done
       for (( d=0; d<$numaCount; d++ ))
    do
       CURRENTAVLCPUCORESPERNUMA[$d]=`cat /tmp/node$d`
       FINALAVLCPUCOUNTPERNUMA[$d]=`echo ${CURRENTAVLCPUCORESPERNUMA[$d]} |wc -w`
   done
         
}

#This method helps remove already assigned cores from numa nodes basis.(This method used for partially dedicated host).
remove_already_assigned_core(){
  ALREADYCPUS=`grep -rE "CPUAffinity|AllowedCPUs" /usr/lib/systemd/system/Container-* |cut -d"=" -f2`
  echo "$ALREADYCPUS" > /tmp/alreadycpu
     ALREADYCPUFILE="/tmp/alreadycpu"
       tr -s '[:blank:]' '[\n*]' <  $ALREADYCPUFILE |while IFS= read -r word;
	do
	sed -i "s/\<$word\>//g" /tmp/node*
	sed -i '/^ *$/d'  /tmp/node*
        done
        index=$((cpu_group_no - 1 ))
        CURRENTAVLCPUCORESPERNUMA[$index]=`cat /tmp/node$index`
        FINALAVLCPUCOUNTPERNUMA[$index]=`echo ${CURRENTAVLCPUCORESPERNUMA[$index]} |wc -w`
        #this condition to differentiate 25 % shared + 75 % pinned ContainerHost Usage Type.
        if [[ $sharedDistribOf25PercentCount -eq 1 ]];then
            index=$cpu_group_no
            CURRENTAVLCPUCORESPERNUMA[$index]=`cat /tmp/node$index`
            FINALAVLCPUCOUNTPERNUMA[$index]=`echo ${CURRENTAVLCPUCORESPERNUMA[$index]} |wc -w`
         fi
}

convert_two_to_three_numa_nodes(){
   if [[ $sharedDistribOf25PercentCount -eq 3 ]]; then
      cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"  > /tmp/node0
      numa1_cpu_cores_count=`cat /sys/devices/system/node/node1/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|wc -l`
   cat /sys/devices/system/node/node1/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|awk -v end=$(($numa1_cpu_cores_count / 2)) 'NR==1, NR==end {print $1,$2}'  > /tmp/node1
   cat /sys/devices/system/node/node1/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|awk -v start=$(($(($numa1_cpu_cores_count / 2 )) + 1 )) -v end=$numa1_cpu_cores_count 'NR==start, NR==end {print $1,$2}'  > /tmp/node2
   elif [[ $sharedDistribOf25PercentCount -gt 0 && $sharedDistribOf25PercentCount -le 4 ]]; then
   numa0_cpu_cores_count=`cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|wc -l`
   cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|awk -v end=$(($numa0_cpu_cores_count / 2)) 'NR==1, NR==end {print $1,$2}'  > /tmp/node0
   cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|awk -v start=$(($(($numa0_cpu_cores_count / 2 )) + 1 )) -v end=$numa0_cpu_cores_count 'NR==start, NR==end {print $1,$2}'  > /tmp/node1
   cat /sys/devices/system/node/node1/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"  > /tmp/node2 
   fi
   
}

convert_one_to_three_numa_nodes(){
   numa0_cpu_cores_count=`cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|wc -l`
   if [[ $sharedDistribOf25PercentCount -eq 3 ]]; then
       cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g" |awk -v end=$(($numa0_cpu_cores_count / 4 * 2 )) 'NR==1, NR==end {print $1,$2}'  > /tmp/node0
      cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g" |awk -v start=$(($numa0_cpu_cores_count / 4 * 2 + 1 )) -v end=$(($numa0_cpu_cores_count / 4 * 3 )) 'NR==start, NR==end {print $1,$2}'  > /tmp/node1
      cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g" |awk -v start=$(($numa0_cpu_cores_count / 4 * 3 + 1 )) -v end=$numa0_cpu_cores_count 'NR==start, NR==end {print $1,$2}'  > /tmp/node2
   elif [[ $sharedDistribOf25PercentCount -gt 0 && $sharedDistribOf25PercentCount -le 4 ]] ; then
      cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g" |awk -v end=$(($numa0_cpu_cores_count / 4 )) 'NR==1, NR==end {print $1,$2}'  > /tmp/node0
      cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g" |awk -v start=$(($numa0_cpu_cores_count / 4  + 1 )) -v end=$(($numa0_cpu_cores_count / 4 * 2 )) 'NR==start, NR==end {print $1,$2}'  > /tmp/node1
      cat /sys/devices/system/node/node0/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g" |awk -v start=$(($numa0_cpu_cores_count / 4 * 2 + 1 )) -v end=$numa0_cpu_cores_count 'NR==start, NR==end {print $1,$2}'  > /tmp/node2      
   fi
   
}

convert_one_to_multiple_numa_nodes(){
    local numa_no=$1
    local split_count=$2
    local cores_per_numa=`cat /sys/devices/system/node/node$numa_no/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g"|wc -l`
    for (( cnt=0; cnt<$split_count; cnt++))
    do 
   cat /sys/devices/system/node/node$numa_no/cpu*/topology/thread_siblings_list | sort -n|uniq |sed "s/[,-]/ /g" |awk -v start=$(($cores_per_numa / $split_count  * $cnt  + 1)) -v end=$(($cores_per_numa / $split_count * $(($cnt + 1 )))) 'NR==start, NR==end {print $1,$2}'  > /tmp/node$count
   count=$(($count + 1))
    done
}
 
write_cpu_cores_to_tmp_file(){
      count=0 # global variable to increment /tmp/node$count
      if [[ $numaCount == 1 ]] ; then
         numa_split_count=$(( $totalCpuSplitCount * $numaCount ))
      else
         numa_split_count=$(( $totalCpuSplitCount / $numaCount  ))
         if [[ $sharedDistribOf25PercentCount == 0 ]] ; then
           numa_split_count=1
         fi
      fi
      for (( ncount=0; ncount<$numaCount; ncount++ ))
      do
         convert_one_to_multiple_numa_nodes $ncount $numa_split_count
      done
}

cpu_affinity_check(){
   if [[ -z $CPUAFF ]] ; then
   log "CPU AFFINITY value is empty , container creation aborted."
   exit 1;
   fi
}

select_cpu_core_for_container(){
  if [[ $cpu -ne 0 ]] && [[ $cn_cpu_type == "pinned" ]]; then
     validate_cpu
     remove_already_assigned_core $cpu_group_no
     #cpu_selector $cpu $((cpu_group_no - 1 ))
     select_least_used_numa $((cpu_group_no - 1 )) 
     cpuPinned=1
  elif [[ $cpu -eq 0 ]] && [[ $cn_cpu_type == "shared" ]] ; then
     CPUAFF=`cat /tmp/node$(($cpu_group_no - 1 ))  |awk 'BEGIN { ORS=" " }; {print $1,$2}'`
     logContainerandSas  $cont_name "CPU affinity set is '$CPUAFF'"
     cpuPinned=0
  else 
     log "Invalid cpu and container type combination."
  fi
  
}


redis_or_dedicated_cores(){
   validate_cpu
   get_numa_count 
   write_cpu_cores_to_tmp_file 
   remove_already_assigned_core_for_redis $numaCount
   select_least_used_numa 0
   cpu_affinity_check
   cpu=`echo $CPUAFF | wc -w`
   cpuPinned=1
}


two_groups(){
 get_numa_count
 if [[ $numaCount == 2 ]] && [[ $sharedDistribOf25PercentCount -eq 1 ]]; then
       convert_two_to_three_numa_nodes
       numaCount=$((totalCpuSplitCount + 1 ))
  elif [[ $numaCount == 1 ]] && [[ $sharedDistribOf25PercentCount -eq 1 ]]; then
       convert_one_to_three_numa_nodes
       numaCount=$((totalCpuSplitCount + 1 ))
  else
     write_cpu_cores_to_tmp_file
  fi
  select_cpu_core_for_container $cpu $cn_cpu_type $cpu_group_no
  cpu_affinity_check
  cpu=`echo $CPUAFF | wc -w`
}

three_groups(){
   get_numa_count
   if [[ $numaCount == 2 ]] ; then
      convert_two_to_three_numa_nodes
   elif [[ $numaCount == 1 ]] ; then
      convert_one_to_three_numa_nodes
   fi
   numaCount=$totalCpuSplitCount
   select_cpu_core_for_container $cpu $cn_cpu_type $cpu_group_no
   cpu_affinity_check
   cpu=`echo $CPUAFF | wc -w`
}


four_groups(){
  get_numa_count
  write_cpu_cores_to_tmp_file
  numaCount=$totalCpuSplitCount
  select_cpu_core_for_container $cpu $cn_cpu_type $cpu_group_no
  cpu_affinity_check
  cpu=`echo $CPUAFF | wc -w`
}

cpu_mappings() {
        cont_name=$1
        cpu=$2
        totalCpuSplitCount=$3 # Total cpu split by what, will be denoted as totalCpuSplitCount.
        cpu_group_no=$4  # eg. 50%S + 50%D --> In this type there are two groups,in which part container needs to be created is represented as cpu_group_no..In this example cpu_group_no either 1 or 2.
        cn_cpu_type=$5 # either shared or pinned 
        sharedDistribOf25PercentCount=$6 
         # How many 25%S presented in ContainerHost Usage Type will be denoted as sharedDistribOf25PercentCount. eg: 50%s % 50%d --> here totally 50%s of shared so based on 25%s we can say count should be 2.
        input_precheck
        case "$totalCpuSplitCount" in
                1)  if [[ $cpu -eq 0 ]] && [[ $cpu_group_no -eq 0 ]]; then 
                        cpu=`nproc`
                        cpuPinned=0
                    else
                    redis_or_dedicated_cores $cpu $cpu_group_no 
                    fi;;
               2)two_groups $cpu $cpu_group_no $cn_cpu_type $sharedDistribOf25PercentCount;;
               3)three_groups $cpu $cpu_group_no $cn_cpu_type $sharedDistribOf25PercentCount;;
               4)four_groups $cpu $cpu_group_no $cn_cpu_type;;
               *)log "Invalid cpu Type,Mention proper cpu type"
                   exit 1 ;;
        esac
}

