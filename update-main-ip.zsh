#!/usr/bin/zsh -f
#

emulate -L zsh -o extendedglob -o ${TRACE:-noxtrace}

source /usr/share/zsh/site-functions/systemd-common-zsh

readonly prg="${0:t}"

function zshexit () {
    local ret=$?
    [[ $ret -eq 0 ]] && return $ret
    [[ -f $TARGET.backup ]] && mv -f $TARGET.backup $TARGET
    [[ -f $ZONE.backup ]]   && mv -f $ZONE.backup $ZONE
    return $ret
}
function restore-backup () {
    local bck=$1 file; shift
    for file in $@; do
        if [[ -f $file.$bck ]]; then
            mv -f $file.$bck $file
        else
            touch $file && chown named:named $file
        fi
    done
}

: ${DOMAIN:=$(hostname -d)}
[[ -n $DOMAIN ]] || die "no domain name defined"

: ${TARGET:="/var/named/zones/$DOMAIN.main"}
: ${ZONE:="${TARGET:r}.zone"}
: ${DNS_RANDOMIZE:="no"}
: ${DNS_TIMEOUT:=5}
: ${BASEDIR:=${TARGET:h:h}}
typeset -a DNS=( ${(z)${DNS_SERVERS:-"1.1.1.1 8.8.8.8 9.9.9.9"}} )
[[ ${DNS_RANDOMIZE:-no} == "yes" ]] && DNS=( ${(@f)$(shuf -e $DNS)} )

[[ -f $TARGET ]] || die "no $TARGET found"

ORIG=$(awk '$1=="@"&&$3=="A"{print$4}' $TARGET)
[[ $? == 0 && -n $ORIG ]] || die "failed to get original address"

NEW=$(dig +short +timeout=$DNS_TIMEOUT @${^DNS} $DOMAIN. a 2>/dev/null)
[[ $? == 0 && -n $NEW ]] || die "failed to get new address"

[[ $ORIG == $NEW ]] && exit 0

sed -i.backup -e "s/${ORIG//./\\.}/$NEW/" $TARGET || die "failed to change address"
if ! systemd-cat -t $prg -p info named-checkzone -w $BASEDIR $DOMAIN $ZONE; then
    restore-backup backup $TARGET
    die "the main zone is broken, restored previous main zone file"
fi

## Get next serial
serial=$(awk '$3=="SOA"{getline;print$1}' $ZONE)
[[ $? == 0 && -n $serial ]] || die "no serial found"
curr=$(date +"%Y%m%d")
if [[ ${serial:0:8} == $curr ]]; then
    print -vcurr -f "%s%02d" $curr $[${serial:8:2}+1]
else
    curr+="01"
fi

sed -i.backup -e "s/\\<$serial\\>/$curr/" $ZONE || die "failed to bump serial"
if ! systemd-cat -t $prg -p info named-checkzone -w $BASEDIR $DOMAIN $ZONE; then
    restore-backup backup $TARGET $ZONE
    die "the zone is broken, restored previous zone file"
fi

if ! rndc reload; then
    restore-backup backup $TARGET $ZONE
    die "failed to reload the new named configuration, old config restored"
fi

print "address changed from $ORIG to $NEW, new serial is $curr"

exit

# vim: syn=zsh ts=4 sw=4 smarttab expandtab
### That's all, folks!
