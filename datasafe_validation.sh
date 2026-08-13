#!/bin/bash

log()
{
        logger -p local2.info -t \($USER\) $0 [$$] "$@"
}


addToOutput(){
        OUTPUT="$OUTPUT'$1' : '$2', "
}

returnOutput(){
        echo "{${OUTPUT%,*}}"
}


datasafe_disk_validation(){

containers_with_data=()
residue_disks=()

for c in $(lvs --noheadings -o lv_name | cut -d'-' -f1 | sort -u); do
    num=${c#cont}
    svc="/usr/lib/systemd/system/Container-${num}"

    [ -e "$svc" ] && continue

    container_has_issue=0

    while read lv vg; do
        suffix=${lv#${c}-}
        [[ "$suffix" == home || "$suffix" == disk* ]] && continue

        if dumpe2fs -h "/dev/$vg/$lv" 2>/dev/null | \
           awk '/Inode count/{t=$3} /Free inodes/{f=$3} END{exit ((t-f)>11)?0:1}'; then

            residue_disks+=("/dev/$vg/$lv")

            container_has_issue=1
        fi

    done < <(lvs --noheadings -o lv_name,vg_name | awk -v c="$c" '$1 ~ "^"c"-"')

    if [ "$container_has_issue" -eq 1 ]; then
        containers_with_data+=("$c")
    fi
done

INVALID_CONTAINERS=$(IFS=,; echo "${containers_with_data[*]}")
RESIDUE_DISKS=$(IFS=,; echo "${residue_disks[*]}")
}

main(){

    datasafe_disk_validation

    addToOutput dataCheckFailedContainers "$INVALID_CONTAINERS"
    addToOutput residueDisks "$RESIDUE_DISKS"

    log "Datasafe Validation Details: $(returnOutput)"
    returnOutput
}

main $@
