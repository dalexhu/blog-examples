# SonicWall metrics and logs with snmp_exporter, Alloy and Loki

No firewall needed: a container stands in for it. It answers SNMPv3 with made-up values under the SonicWall OIDs,
and sends made-up syslog lines over UDP. All addresses are documentation ranges and all passwords are fake.

The script checks that:

- the alert rules stay quiet during a VPN rekey, and that a silent firewall gives one alert, not two (`promtool`)
- snmp_exporter reads CPU, connections, interfaces and a VPN tunnel over SNMPv3
- a wrong user, authentication password or privacy password gives no metrics, and what the error looks like
- Alloy drops outbound connection records and browsing records, and turns `pri` into a `level` label
- a LogQL query finds intrusion prevention cutting traffic between two internal networks
- 200 different source addresses do not create 200 Loki streams

## Files

| File | What it is |
|---|---|
| `snmp-module.yml`, `snmp-auth.yml` | snmp_exporter module and SNMPv3 credentials (fake) |
| `config.alloy` | syslog receiver, filters, labels |
| `rules.yml`, `rules-test.yml` | Prometheus alerts and their tests |
| `firewall/` | the stand-in firewall and the checks |

## Requirements

Docker with Compose v2, and internet access the first time to pull images and build the stand-in.
No port is published on the host.

## Run

```sh
./run.sh
```

## Expected output

`SUCCESS` from promtool, then the metrics, the lines that were kept, and nothing but `ok` in front of the checks.
A failed check prints `FAIL`, and the script then returns a non-zero exit code.

## Clean up

`run.sh` removes its containers, network and the image it built. If it was interrupted:

```sh
docker compose down --volumes --rmi local
```

## Before using it on a real device

Replace the credentials, addresses and interface names (`X1` is assumed to be the internet port).
Compare the event numbers and texts with real lines from your own firmware version.
