#!/usr/bin/zsh -f
#

emulate -L zsh -o extendedglob -o ${TRACE:-noxtrace}

source /usr/share/zsh/site-functions/systemd-common-zsh

readonly prg="${0:t}"

function zshexit () {
    local ret=$?
    if [[ $ret -eq 0 ]]; then
        rm -f $mainfile.backup $zonefile.backup
    else
        restore-backup backup $mainfile $zonefile
    fi
    return $ret
}
function restore-backup () {
    local bck=$1 file; shift
    for file in $@; do
        if [[ -f $file.$bck ]]; then
            flock --exclusive --timeout 10 $file mv -f $file.$bck $file
        elif [[ ! -f $file ]]; then
            touch $file && chown named:named $file
        fi
    done
}

domain=${DOMAIN:-$(hostname -d)}
[[ -n $domain ]] || die "no domain name defined"

mainfile=${TARGET:-"/var/named/zones/$domain.main"}
[[ -f $mainfile ]] || die "no TARGET file exist"
zonefile=${ZONE:-"${mainfile:r}.zone"}
[[ -f $zonefile ]] || die "no ZONE file exists"
basedir=${BASEDIR:-${mainfile:h:h}}
[[ -d $basedir ]] || "no BASEDIR exists"
dnsrand=${DNS_RANDOMIZE:-"no"}
dnstimeout=${DNS_TIMEOUT:=5}
typeset -a nservers=( ${(z)${DNS_SERVERS:-"1.1.1.1 8.8.8.8 9.9.9.9"}} )
[[ $#nservers -eq 0 ]] && die "no name servers defined"
[[ ${dnsrand:-no} == "yes" ]] && nservers=( ${(@f)$(shuf -e $nservers)} )

#sd-info "domain $domain target $mainfile zone $zonefile nameserver ${(j., .)nservers}"

orig_addr=$(awk '$1=="@"&&$3=="A"{print$4}' $mainfile)
[[ $? == 0 && -n $orig_addr ]] || die "failed to get original address"

hew_addr=$(dig +short +timeout=$dnstimeout @${^nservers} $domain. a 2>/dev/null)
[[ $? == 0 && -n $hew_addr ]] || die "failed to get new address"

[[ $orig_addr == $hew_addr ]] && exit 0

flock --exclusive --timeout 10 $mainfile \
    sed -i.backup -e "s/${orig_addr//./\\.}/$hew_addr/" $mainfile || \
    die "failed to change address"
if ! systemd-cat -t $prg -p info named-checkzone -w $basedir $domain $zonefile; then
    restore-backup backup $mainfile
    die "the main zone is broken, restored previous main zone file"
fi

## Get next serial
serial=$(flock --shared --timeout 10 $zonefile awk '$3=="SOA"{getline;print$1}' $zonefile)
[[ $? == 0 && -n $serial ]] || die "no serial found"
curr=$(date +"%Y%m%d")
if [[ ${serial:0:8} == $curr ]]; then
    print -vcurr -f "%s%02d" $curr $[${serial:8:2}+1]
else
    curr+="01"
fi

flock --exclusive --timeout 10 $zonefile \
    sed -i.backup -e "s/\\<$serial\\>/$curr/" $zonefile || \
    die "failed to bump serial"
if ! systemd-cat -t $prg -p info named-checkzone -w $basedir $domain $zonefile; then
    restore-backup backup $mainfile $zonefile
    die "the zone is broken, restored previous zone file"
fi

if ! rndc reload; then
    restore-backup backup $mainfile $zonefile
    die "failed to reload the new named configuration, old config restored"
fi

print "address changed from $orig_addr to $hew_addr, new serial is $curr"

exit

# vim: syn=zsh ts=4 sw=4 smarttab expandtab
### That's all, folks!
