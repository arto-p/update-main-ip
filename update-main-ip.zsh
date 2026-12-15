#!/usr/bin/zsh -f
#

emulate -L zsh -o extendedglob -o ${TRACE:-noxtrace}

source /usr/share/zsh/site-functions/systemd-common-zsh

readonly prg="${0:t}"

function zshexit () {
    local ret=$?
    if [[ $ret -eq 0 ]]; then
        rm -f $main_zone.backup $master_zone.backup
    else
        restore-backup backup $main_zone $master_zone
    fi
    return $ret
}
function restore-backup () {
    local bck=$1 file; shift
    for file in $@; do
        if [[ -f $file.$bck ]]; then
            mv -f $file.$bck $file
        elif [[ ! -f $file ]]; then
            touch $file && chown named:named $file
        fi
    done
}
function mdig () {
    local dom=$1 addr dns; shift
    for dns in $@; do
        addr=$(dig +short +timeout=$dnstimeout @$dns $dom. a 2>/dev/null)
        [[ $? == 0 && -n $addr ]] || continue;
        print $addr
        return
    done
    return 1
}

domain=${${DOMAIN:-$(hostname -d)}%%.}
[[ -n $domain ]] || die "no domain name defined"

lockdir="${XDG_RUNTIME_DIR:-/run}/${(L)prg}"
[[ -d $lockdir ]] || mkdir -p $lockdir
lockfile="$lockdir/${(L)domain}.lock"

integer lockfd
exec {lockfd}>>$lockfile
flock --exclusive --timeout 10 $lockfd || die "another service is runnig"

main_zone=${MAIN_ZONE_FILE:-"/var/named/zones/$domain.main"}
[[ -f $main_zone ]] || die "no MAIN file exist"
master_zone=${MASTER_ZONE_FILE:-"${main_zone:r}.zone"}
[[ -f $master_zone ]] || die "no ZONE file exists"
basedir=${ZONES_BASEDIR:-${main_zone:h:h}}
[[ -d $basedir ]] || die "no BASEDIR exists"
dnsrand=${DNS_RANDOMIZE:-"no"}
dnstimeout=${DNS_TIMEOUT:=5}
typeset -a nservers=( ${(z)${DNS_SERVERS:-"1.1.1.1 8.8.8.8 9.9.9.9"}} )
[[ $#nservers -eq 0 ]] && die "no name servers defined"
[[ ${dnsrand:-no} == "yes" ]] && nservers=( ${(@f)$(shuf -e $nservers)} )

orig_addr=$(awk '$1=="@"&&$3=="A"{print$4;last}' $main_zone)
[[ $? == 0 && -n $orig_addr ]] || die "failed to get original address"

new_addr=$(mdig $domain $nservers)
[[ $? == 0 && -n $new_addr ]] || die "failed to get new address"

[[ $orig_addr == $new_addr ]] && exit 0

## Get next serial
serial=$(awk '$3=="SOA"{getline;print$1;last}' $master_zone)
[[ $? == 0 && -n $serial && $#serial == 10 ]] || die "no serial found"
curr=$(date +"%Y%m%d")
if [[ ${serial:0:8} == $curr ]]; then
    ss=$[${serial:8:2}+1]
    [[ $ss -ge 100 ]] && sd-warn "serial too big"
    print -vcurr -f "%s%02d" $curr $[ss%100]
else
    curr+="01"
fi

# Change the ip-address in the whole file
sed -i.backup -e "s/\\<${orig_addr//./\\.}\\>/$new_addr/" $main_zone || \
    die "failed to change address"
sed -i.backup -e "s/\\<$serial\\>/$curr/" $master_zone || \
    die "failed to bump serial"
if ! systemd-cat -t $prg -p info named-checkzone -w $basedir $domain $master_zone; then
    restore-backup backup $main_zone $master_zone
    die "the new zone is broken, restored previous zone file"
fi

if ! rndc reload $domain; then
    restore-backup backup $main_zone $master_zone
    rndc reload $domain
    die "failed to reload the new named configuration, old config restored"
fi

print "address changed from $orig_addr to $new_addr, new serial is $curr"

exit

# vim: syn=zsh ts=4 sw=4 smarttab expandtab
### That's all, folks!
