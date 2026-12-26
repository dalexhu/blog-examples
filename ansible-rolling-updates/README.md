# Update and reboot three servers without losing requests

A load balancer (nginx), three servers and a control node, connected over real
SSH. A client sends ten orders a second while Ansible upgrades a package and
reboots the servers. The script shows:

- a package that is upgraded while the old version is still running
- all servers at once, one at a time, and one at a time with draining and a
  check of the service
- a server that doesn't come back, one whose service doesn't start, and what a
  second run does then
- a mistake in the first version of the playbook, `play/rolling-first-try.yml`
- two runs that are green although the job is not done: a package source that can't be
  reached, and a changed file that nginx never loaded

Parts one and two are [ansible-one-server-differs](../ansible-one-server-differs/)
and [ansible-green-but-wrong](../ansible-green-but-wrong/).

## Requirements

Docker, and internet access for the image and packages. No port is opened on
the host. The networks use 198.51.100.0/24, a range reserved for documentation.
Each of the seven scenarios has five small containers of its own, and all run at
the same time. Tested on an arm64 Mac with ansible-core 2.22.1.

## Run

    ./run.sh                  # everything, about a minute, plus the first build
    ./run.sh one rolling      # only some: restart all one rolling lost service quiet

## Expected output

    == Upgraded, but not restarted
      web1: installed 1.1, running 1.0
      /run/reboot-required exists: yes

    == All three at once
      web1: ok=2 changed=2 failed=0
      web2: ok=2 changed=2 failed=0
      web3: ok=2 changed=2 failed=0
      81 orders, 65 failed, 0 took over 1 s, slowest 0.4 s

    == One at a time, nothing else
      web1: ok=2 changed=2 failed=0
      web2: ok=2 changed=2 failed=0
      web3: ok=2 changed=2 failed=0
      221 orders, 5 failed, 0 took over 1 s, slowest 0.5 s

    == One at a time: out of the load balancer, updated, checked, back in
      web1: ok=14 changed=6 failed=0
      web2: ok=14 changed=6 failed=0
      web3: ok=14 changed=6 failed=0
      291 orders, 0 failed, 0 took over 1 s, slowest 0.5 s
      web1: installed 1.1, running 1.1
      web2: installed 1.1, running 1.1
      web3: installed 1.1, running 1.1
      load balancer: web1, web2, web3
      run again:
      web1: ok=8 changed=0 failed=0
      web2: ok=8 changed=0 failed=0
      web3: ok=8 changed=0 failed=0

    == web2 does not come back from its reboot
      web1: ok=14 changed=6 failed=0
      web2: ok=9 changed=3 failed=1
      web3: ok=1 changed=0 failed=0
      stopped at: Rebooted
      305 orders, 0 failed, 0 took over 1 s, slowest 0.5 s
      web1: installed 1.1, running 1.1
      web2: off
      web3: installed 1.0, running 1.0
      load balancer: web1, web2 down, web3
      run again, web2 still off:
      web1: ok=1 changed=0 failed=0
      web2: ok=0 changed=0 unreachable=1 failed=0
      web3: ok=1 changed=0 failed=0
      stopped at: The service answers
      web2 repaired, run again (first version of the playbook):
      web1: ok=3 changed=0 failed=0
      web2: ok=3 changed=0 failed=0
      web3: ok=12 changed=6 failed=0
      load balancer: web1, web2 down, web3
      the corrected version:
      web1: ok=8 changed=0 failed=0
      web2: ok=8 changed=2 failed=0
      web3: ok=8 changed=0 failed=0
      web1: installed 1.1, running 1.1
      web2: installed 1.1, running 1.1
      web3: installed 1.1, running 1.1
      load balancer: web1, web2, web3

    == web2 comes back, but its service was never enabled
      web1: ok=14 changed=6 failed=0
      web2: ok=10 changed=4 failed=1
      web3: ok=1 changed=0 failed=0
      stopped at: The service answers again
      296 orders, 0 failed, 0 took over 1 s, slowest 0.6 s
      web1: installed 1.1, running 1.1
      web2: installed 1.1, running nothing
      web3: installed 1.0, running 1.0
      load balancer: web1, web2 down, web3

    == web1 can't reach its package source
      first version of the playbook:
      web1: ok=3 changed=0 failed=0
      web2: ok=12 changed=6 failed=0
      web3: ok=12 changed=6 failed=0
      web1: installed 1.0, running 1.0
      web2: installed 1.1, running 1.1
      web3: installed 1.1, running 1.1
      the corrected version:
      web1: ok=1 changed=0 failed=1
      web2: ok=1 changed=0 failed=0
      web3: ok=1 changed=0 failed=0
      stopped at: Package lists are fresh
      source repaired, run again:
      web1: ok=14 changed=6 failed=0
      web2: ok=8 changed=0 failed=0
      web3: ok=8 changed=0 failed=0
      web1: installed 1.1, running 1.1
    == An earlier run stopped after changing the file, before the reload
      load balancer: web1, web2, web3
      answers come from: web1, web2
      run again:
      web1: ok=8 changed=0 failed=0
      web2: ok=8 changed=0 failed=0
      web3: ok=8 changed=0 failed=0
      answers come from: web1, web2, web3

The number of orders varies between runs. In four runs, "one at a time, nothing
else" lost 5, 12, 25 and 26. The last method should always lose none. The script compares the
other results itself and ends with an error if one is different.

## Notes

- A container can't reboot. `demo_reboot` in `play/inventory.yml` ends its first
  process instead, and Docker starts it again. Leave both `demo_` settings out
  on real servers.
- The service starts two seconds after SSH, on purpose. See `node/boot.sh`.
- The package `zlab-app` is made up. It comes from a local repository in the
  image, so the result doesn't depend on what Debian released today.
- All containers share one SSH key, which is created when the image is built.
  Don't do that with real servers.

## Clean up

The script removes its containers and networks when it ends. The image stays, so
the next run starts faster:

    docker rmi zlab-roll-node

If the script was killed:

    docker rm -fv $(docker ps -aq --filter name=zlab-roll-)
    docker network rm $(docker network ls -q --filter name=zlab-roll-)
