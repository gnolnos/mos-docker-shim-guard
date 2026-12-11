# docker-shim-guard (MOS plugin)

Keeps a **known-broken** [`docker-shim`](https://github.com/ich777/mos-docker-shim)
patched across reboots, OS updates and plugin reinstalls.

Written for MOS nodes whose management LAN lives on a **bridge + VLAN**
(`br0.100`, `br1`, or a renamed bridge) instead of a plain `br0`.

## The bug it guards against

Upstream `docker-shim` 0.0.2 (the version MOS ships) hardcodes the interface:

```sh
interface_name="br0"
host_ip=$(ip -o -f inet addr show ${interface_name} | awk '{print $4}' ...)
```

On a node where the LAN is `br0.100`, `br0` does not exist:

```
docker-shim: Device "br0" does not exist.
Cannot find device "shim-br0"
```

No shim ⇒ macvlan containers cannot reach their own host ⇒ a reverse proxy on
macvlan (Caddy) returns **502** for every vhost that points at its own node.

Upstream fix PR: <https://github.com/ich777/mos-docker-shim/pull/1>

## What this plugin does

At boot (and after dockerd is up) it inspects the *installed* file
`/boot/optional/plugins/docker-shim/<ver>/functions`:

| installed file | action |
|---|---|
| md5 matches the vendored patch | nothing |
| upstream 0.0.2 stock md5, or lacks `shim_ensure()` **and** still hardcodes `br0` | back up, install the patch, run `shim_ensure` |
| anything else (a newer upstream build) | **left untouched** — logged, no pinning |

It never pins our code over a real upstream fix: an unknown file without the
`br0` hardcode is treated as a newer attempt and skipped.

## Install

```sh
scp -r . root@<node>:/tmp/docker-shim-guard
ssh root@<node> 'sh /tmp/docker-shim-guard/install.sh'
```

Files land in `/boot/optional/plugins/docker-shim-guard/0.1.0/`, which survives
reboots (`/boot` is a separate persistent partition on MOS).

## Why an overlay instead of a fork

`functions` is sourced straight from `/boot` by `start_autostart_plugins()` in
`/usr/local/bin/mos-start`, so a patched file already survives reboots. The one
thing that silently reverts it is a **plugin reinstall/update** from the MOS UI,
which unpacks the `.deb` again. A separate guard plugin survives that, keeps the
upstream plugin in place, and gets out of the way the moment upstream ships its
own fix.

Autostart order matters: `docker-shim` sorts before `docker-shim-guard`, so the
upstream hook has already run (and possibly created a broken/absent shim) by the
time the guard patches and re-runs `shim_ensure`.

## Verified on

MOS nodes with `br0.100` (VLAN 100 management) + `br1` storage backbone:
detection resolves `br0.100`, 8 `/32` container routes each carrying `src`,
gateway/DNS/HTTPS unaffected, and the reconcile cron (`shim_ensure`, every
minute) is reinstalled after a boot where DHCP had not answered yet.

## Uninstall

```sh
rm -rf /boot/optional/plugins/docker-shim-guard
```

The patched `functions` stays in place; remove
`/boot/optional/plugins/docker-shim/<ver>/functions.guard-bak-*` files to clean
up backups.
