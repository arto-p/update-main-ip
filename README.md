# update-main-ip

Update the external ip for domain.

There is the script update-main-ip.sh, it check the external ip of the domain
and if it not the same as in zone's configuration, replace the one, bump the
zone's serial number and then reload the named.

Named configuration:

 1. Zone's file `/var/named/zones/domain.zone`:

 ```
 ...
 @       IN  SOA     ns.domain. hostmaster.domain. (
                    2026020828  ; serial number
 ...
 $INCLUDE "zones/domain.main"
 ...
 ```

 The serial number has format `YYYYMMDDNN` where `YYYY` - year, `MM` - month,
 `DD` - day and `NN` - running number.

 2. Record for main address: `/var/named/zones/domain.main`:

 ```
 @           IN A    ip-address
 ```

The script is running by `update-main-ip.service` periodically.


## Parameters

These parameters are enviroment variables, can be configured through the `Enviromnet=` or
`EnvironmentFile=` statement in the `*.service` unit.

 - `DOMAIN` - domain name (mandatory) use for determine the named'
   configuration files. (default `hostname -d`)
 - `MAIN_ZONE_FILE` - the __main__ zone file for ip address. (default
   `/var/named/zones/<domain>.main`).
 - `MASTER_ZONE_FILE` - the zone file with serial number. (default
   `/var/named/zones/<domain>.zone`).
 - `DNS_SERVERS` - the list of dns addresses (default `"1.1.1.1 8.8.8.8 9.9.9.9"`).
 - `DNS_RANDOMIZE` - use dns servers in random order (default `"no"`).
 - `DNS_TIMEOUT` - the dig's query timeout (default `5`).
 - `ZONES_BASEDIR` - the base direcroty for `named-checkzone(1)`. (default `/var/named`)
