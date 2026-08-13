#!/bin/bash

checkstatus()
{
   exit_status=$1
   if [ "$exit_status" -ne 0 ]; then
      exit 1;
   fi
}

create_bond0()
{
    ip link add bond0 type bond; checkstatus $?
    ip link set bond0 type bond miimon 1000 mode active-backup primary_reselect always; checkstatus $?
    ip link set bond0 type bond primary vf_eth0 updelay 5000; checkstatus $?
    ip link set vf_eth0 down; checkstatus $?
    ip link set vf_eth0 master bond0; checkstatus $?
    ip link set vf_eth1 down; checkstatus $?
    ip link set vf_eth1 master bond0; checkstatus $?
    ip link set bond0 up; checkstatus $?
}

main(){
    create_bond0
}
main

