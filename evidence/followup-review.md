# Follow-up source and deployment audit — 2026-12-20

## Operator confirmation

The original Dell Inspiron 5502 operator reports that the machine is working well with both local fixes installed. This is a qualitative report from the same test host, not independent hardware reproduction. Earlier local logs and test windows are described in [results.md](results.md). The known longer-suspend display wake/UCSI issue has not been declared fixed. No new local package replacement, firmware change, or reboot was requested solely for this review.

## Mutter source review

Reference: GNOME upstream tag [51.0](https://github.com/GNOME/mutter/tree/51.0). The retrieved source files are identified by their SHA256 below; the exact Ubuntu package source comparison was completed independently (see below).

| File under src/backends/native/ | SHA256 from upstream tag |
|---|---|
| meta-kms-connector.c | `f8e3e6af05e6ee2ebc7c15e562ebeda6c267fb491072403608654aabe6b70d36` |
| meta-kms-device.c | `e819461918129786bf9f49d12df6fc5a294638a61a3ddc1528b9a82ef3d9d070` |
| meta-kms.c | `96a3a7632c83fdb2489ec6dac364f37c0b36fe8c945505931d5440290a3ecf1e` |
| meta-thread.c | `9c7f83ef6139230ec58f3432b48d26c6e5b46c3b6fc0e1820c0b624ee29f6548` |
| meta-thread-impl.c | `23a4fce30a36ec38798f5d067741d36b676d7fb64a108144bd6a941d1005f2d3` |

1. [Upstream commit de07dcb1](https://github.com/GNOME/mutter/commit/de07dcb15332e0cbca1cf99d14809ad1f7b6b9ce) changes the connector callback from updating the implementation device directly to updating through the KMS device wrapper. The 51.0 tag's [connector callback](https://github.com/GNOME/mutter/blob/51.0/src/backends/native/meta-kms-connector.c#L1105-L1132) already uses the wrapper. The [wrapper](https://github.com/GNOME/mutter/blob/51.0/src/backends/native/meta-kms-device.c#L253-L280) refreshes the CRTCs, connectors and planes when changes occur. This is direct evidence of the prerequisite in the upstream tag, with exact Ubuntu byte-comparison evidence reported below.
2. The two-hunk patch transfers precisely the extra reference in `update_connector` into `update_connector_in_impl`. The latter's scoped GObject reference is released as the callback returns, including a normal return reporting no resource changes. The [synchronous wrapper](https://github.com/GNOME/mutter/blob/51.0/src/backends/native/meta-kms.c#L149-L158) forwards to `meta_thread_run_impl_task_sync`.
3. Both [synchronous task implementations](https://github.com/GNOME/mutter/blob/51.0/src/backends/native/meta-thread.c#L1176-L1276) enqueue a task with no user-data destructor and wait for its feedback; they have no cancellable argument, early error return, or ordinary timeout. The [implementation dispatcher](https://github.com/GNOME/mutter/blob/51.0/src/backends/native/meta-thread-impl.c#L518-L566) calls the task while `in_impl_task` is true, then reports its result/error and clears that flag. This places the scoped release inside the required context, not in feedback or on the caller's stack. GLib's scope cleanup also runs on a normal callback error return. The termination sentinel is distinct from a normal task; the analysis does not prove correctness under concurrent thread destruction or abnormal queue shutdown. The synchronous caller must be operating on a live thread.
4. This is evidence for the reference transfer, not proof of all connector races. The original source-level fix for resource-list updates remains credited to its author, Michel Dänzer; the lifetime fix approach remains credited to Peter Uithoven.

## Independent package transaction experiment

[CI run 50637246035](https://github.com/lbudzynowski/mutter-kms-connector-fix/actions/runs/50637246035) at [7cf01a3c64c084714453af9b48153578a4fa1f54](https://github.com/lbudzynowski/mutter-kms-connector-fix/tree/7cf01a3c64c084714453af9b48153578a4fa1f54) completed successfully. It obtains signed, pinned exact Ubuntu source, prints source hashes and relevant functions, builds with tests enabled, simulates and actually installs the four local packages in a disposable Ubuntu container, simulates and actually restores the four stock packages, restores automatic/manual flags, and checks dpkg/APT consistency. **SUCCESS — see the verified full log and details below.** A container does not establish a successful GNOME session restart or the physical MST suspend/hotplug reproduction. The installation gate remains subject to independent review.

### Exact Ubuntu source comparison completed

[CI run 50638373041 / job 156252667069](https://github.com/lbudzynowski/mutter-kms-connector-fix/actions/runs/50638373041/job/156252667069), commit `bcdcc5ddb2c726297cec61f49551f0d76c3252c2`, **SUCCESS**. Signed Ubuntu snapshot `20261219T230000Z`, source `mutter=51.0-1ubuntu3` extracted, exact version confirmed. All five SHA256 checks against the upstream tag above **matched byte for byte**; the job also printed the relevant callback, resource wrapper, synchronous functions, dispatcher and queue. Full log inspected: `All five exact-source files byte-match upstream tag`, and the actual callback uses `meta_kms_device_update_states_in_impl`. This closes the prerequisite source comparison and supports scoped normal callback lifetime analysis. Concurrent destruction remains outside the proof. Separate package transaction CI 50637246035 succeeded; actual session and MST remain untested outside the original host's historical observations.


## Same-device follow-up — 2026-12-20

The operator supplied a read-only post-boot check on the original host (Linux 7.3.0-15-generic). The boot journal observation extends from 12:34 to at least 15:47 local time (over three hours). System and user failed-unit lists were empty. These are filtered logs from the original host, not independent hardware reproduction or a new controlled install/rollback test.

All four Mutter packages (`gir1.2-mutter-51`, `libmutter-51-0`, `mutter-common`, `mutter-common-bin`) were at `51.0-1ubuntu3+haiyan1`. No matching `meta_kms_impl_device_unhold_fd`, `libmutter:ERROR` or `SIGABRT` appeared in the supplied current-boot journal filter. The exact MST scenario and a stock-session rollback were not re-tested; the previous longer-suspend display wake issue remains open.

## Completed package transaction CI

[Job 156249170724](https://github.com/lbudzynowski/mutter-kms-connector-fix/actions/runs/50637246035/job/156249170724) at commit `7cf01a3c64c084714453af9b48153578a4fa1f54`: **SUCCESS**, full log inspected. Meson reported 189 passed + 97 passed, zero failed in both summaries. The checksums of the four original and four rebuilt packages matched the manifests. Both simulated plans contained only the four intended packages; actual APT installation upgraded all four to `51.0-1ubuntu3+haiyan1`, then actual rollback restored all four to `51.0-1ubuntu3`. Original automatic/manual marks restored, `dpkg --audit` empty, `apt-get check` passed. Final marker: `PACKAGE INSTALL AND ROLLBACK PASS (container only, no graphical session or hardware)`.

| Package (amd64 except mutter-common) | Stock SHA256 | Patched CI SHA256 |
|---|---|---|
| gir1.2-mutter-51 | `4a6219dadf83adf438005754c1a23844d79b4451c5124070290ecf597b968159` | `f598181e9a6363c1f310f07e3ec638e84b39fc909180d105760fb19e0f799b8c` |
| libmutter-51-0 | `9628f740a15a41135005d98fee031e7cb7953459357af2c4033e6ad5a172dc6d` | `18739b5119323a206008a00ae9decede39574b9a42110744527d66943784791e` |
| mutter-common-bin | `3522b6e1a2dd972c582fb3aeced820c7ed52d6e730f7cbb21552697d2af2ed3a` | `109e7d1adf53206a275132fc22fdb0ec0caafdff028a29da4fb1d235d8fd6c4a` |
| mutter-common | `f9bdbf9515a31043dab9dd0e518b68cf2b2e058ea1af40f66e7c42b629ba7899` | `1c51605577d5a78d6ebf5dba95d7cc37c456aadf8912078d51dcb0b5fd602233` |

These hashes identify the CI artifacts, not a byte-identical comparison with the historical host build. A working graphical session after install and after rollback on a recoverable physical system remains a separate gate.
