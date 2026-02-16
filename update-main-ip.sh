#! /bin/zsh -f
#

emulate -L zsh -o extendedglob -o ${TRACE:-noxtrace}

readonly prg="${0:t}"

function die () { print -u2 "$prg fail: $@"; exit 1 }
function zshexit () {
    local ret=$?
    [[ $ret -eq 0 ]] && return 0
    [[ -f $TARGET.old ]] && mv -f $TARGET.old $TARGET
    [[ -f $ZONE.old ]] && mv -f $ZONE.old $ZONE
    return $ret
}

: ${DOMAIN:=$(hostname -d)}
[[ -n $DOMAIN ]] || die "no domain name defined"

: ${TARGET:="/var/named/zones/$DOMAIN.main"}
: ${ZONE:="/var/named/zones/$DOMAIN.zone"}
: ${DNS_RANDOMIZE:=0}
: ${DNS_TIMEOUT:=5}
typeset -a DNS=( ${(z)${DNS_SERVERS:-"1.1.1.1 8.8.8.8 9.9.9.9"}} )
[[ $DNS_RANDOMIZE == 1 ]] && DNS=( ${(@f)$(shuf -e $DNS)} )

[[ -f $TARGET ]] || die "no $TARGET found"

ORIG=$(awk '{print $4}' $TARGET)
[[ $? == 0 && -n $ORIG ]] || die "failed to get original address"

NEW=$(dig +short ${DNS_TIMEOUT:++timeout=$DNS_TIMEOUT} @${^DNS} $DOMAIN. a 2>/dev/null)
[[ $? == 0 && -n $NEW ]] || die "failed to get new address"

[[ $ORIG == $NEW ]] && exit 0

## Get next serial
serial=$(grep -w -A1 SOA $ZONE | tail -1 | grep -Eo "[[:digit:]]+")
[[ $? == 0 && -n $serial ]] || die "no serial found"

tstamp=$(date +"%Y%m%d")

suffix=1
[[ ${serial:0:8} == $tstamp ]] && suffix=$[${serial:8:2}+1]
print -vnewserial -f "%s%02d" $tstamp $suffix

sed -i.old -e "s/${ORIG//./\\.}/$NEW/" $TARGET || die "failed to change address"
sed -i.old -e "s/\\<$serial\\>/$newserial/" $ZONE || die "failed to bump serial"

if ! rndc reload; then
    die "failed to reload the new named configuration, old config restored"
fi

print "address changed from $ORIG to $NEW, new serial is $newserial"

exit

# vim: syn=zsh ts=4 sw=4 smarttab expandtab
### That's all, folks!
