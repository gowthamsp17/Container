#!/bin/bash
#Using this script ,we will create vlan interface in containerhost

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
#                echo ". . . $@ . . ."
}

cont_name=$1
vlanid=$2
def_interface=$(ip -o -4 route show to default | awk '{print $5}')
NETWORK_IF_DIR="/etc/sysconfig/network-scripts/"
DEBIAN_INTERFACES_FILE="/etc/network/interfaces"
create_vlan()
{

	log "****VLAN interface creation started****"

	if [[ $def_interface == br0 ]];then
	   log "Container Host has bridge interface.Bridge interface will be used"
	   vlan_interface="br${vlanid}"
	else
 	   log "Container Host has macvtap interface.Bond interface will be used"
	   vlan_interface="bond0.${vlanid}"
	fi
	
	createAndBringUpInterfaces 
	if [ $? -ne 0 ]; then
	   log "Error while trying to create and bringing up interface for VLAN ID - $vlanid of $cont_name "
	 exit 1;
	fi

}

createAndBringUpInterfaces(){
	
	 if [ $vlanid -ne 0 ]; then

                createBondInterface 

                if [ $def_interface == "br0" ]; then
                        createBridgeInterface 
                fi

                bringUpInterfaces 
                return $?
        fi
        log  "VLAN ID is 0. Default interfaces will be used."

}

createBondInterface(){
        ch_os=$(cat /etc/os-release | grep -iw "NAME" | cut -d "\"" -f2 | awk '{print $1}')
        if [ $ch_os == "CentOS" ]; then
        bond_file=${NETWORK_IF_DIR}"ifcfg-bond0.$vlanid"

        if [ -f $bond_file ] ; then
                log "Bond Interface ifcfg-bond0.$vlanid already exist"
        else
                log "Creating Bond Interface ifcfg-bond0.$vlanid for $ch_os"
                cat <<EOF >$bond_file
DEVICE=bond0.$vlanid
ONBOOT=yes
BOOTPROTO=none
USERCTL=no
VLAN=yes
EOF

                if [ $def_interface == "br0" ]; then
                        echo "BRIDGE=br$vlanid" >> $bond_file
                fi
        log "Bond Interface ifcfg-bond0.$vlanid created"
        fi
        elif [ $ch_os == "Debian" ]; then 
		cat $DEBIAN_INTERFACES_FILE | grep -wq bond0.$vlanid
		if [ $? -eq 0 ]; then
			log "Bond Interface bond0.$vlanid already exists in $DEBIAN_INTERFACES_FILE file"
		else
		log "Creating Bond Interface bond0.$vlanid for $ch_os OS in $DEBIAN_INTERFACES_FILE file"		
		echo -e "\n\n# Created by ZAC for CN-VLAN change\nauto bond0.$vlanid\niface bond0.$vlanid inet manual" >> $DEBIAN_INTERFACES_FILE
		fi
	else
		log "OS type - $ch_os not supported. Unable to create Bond Interface bond0.$vlanid."		
	fi
}
createBridgeInterface(){

        bridge_file=${NETWORK_IF_DIR}"ifcfg-br$vlanid"

        if [ -f $bridge_file ] ; then
                log "Bridge Interfce ifcfg-br$vlanid already exist"
        else
                cat <<EOF >$bridge_file
DEVICE=br$vlanid
TYPE=Bridge
ONBOOT=yes
BOOTPROTO=none
EOF
                log "Interfce ifcfg-br$vlanid created"
        fi
}
bringUpInterfaces() {

        bringUPBondInterface 

        if [ $? -ne 0 ]; then
                return 1;
        fi

        if [ $def_interface == "br0" ]; then
                bringUPBridgeInterface 
                if [ $? -ne 0 ]; then
                        return 2;
                fi
        fi

}
bringUPBondInterface(){

        bond_interface=`ifconfig |awk '{ print $1 }'| grep -w bond0.$vlanid | cut -d: -f1`


        if [ ! -z "$bond_interface" ]; then
                log"Bond Interface bond0.$vlanid is already up"
        else
                log "Brining up Bond Interface bond0.$vlanid"
                message=$(ifup bond0.$vlanid 2>&1)
                if [ $? -eq 0 ]; then
                        log "Bond Interface bond0.$vlanid is up now"
                else
                        log "Error while starting the bond interface bond0.$vlanid. $message"
                        return 1
                fi
        fi

}
bringUPBridgeInterface(){
        bridge_interface=`ifconfig |awk '{ print $1 }'| grep -w br$vlanid | cut -d: -f1`

        if [ ! -z "$bridge_interface" ]; then
                log "Bridge Interface ifcfg-br$vlanid is already up"
        else
                log "Brining up Bridge Interface ifcfg-br$vlanid"
                message=$(ifup br$vlanid 2>&1)
                if [ $? -eq 0 ]; then
                        log "Bridge Interface ifcfg-br$vlanid is up now"
                else
                        log "Error while starting the bridge interface br$vlanid. $message"
                        return 1
                fi
        fi
}

main()
{
	
	create_vlan
}
main


