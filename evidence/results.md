# Sanitized observed results — 19–20 Dec 2026

This document is a manually reduced reproduction record from operator terminal output, not raw crash data. Hostname, timestamps unrelated to diagnosis, process IDs, account names, addresses and unrelated errors were omitted.

## Before

    ExecutablePath: /usr/bin/gnome-shell
    Package: gnome-shell 51.0-2ubuntu3
    SignalName: SIGABRT
    libmutter:ERROR:../src/backends/native/meta-kms-impl-device.c:2530:meta_kms_impl_device_unhold_fd: assertion failed: (meta_kms_in_impl_task (kms))

Relevant nearby kernel messages: i915 MST link address error (-5), USB Type-C UCSI GET_PDOS failure (-5). The original crash stack showed GLib assertion abort and libmutter-51. This does not establish a causal link to UCSI.

## Build and after

Original source: Ubuntu mutter 51.0-1ubuntu3; local build 51.0-1ubuntu3+haiyan1; dry run of the adapted two-hunk patch succeeded with --fuzz=0. Original package archive SHA256 verification succeeded before installation. Built with dpkg-buildpackage -us -uc -b -j4 (tests enabled).

    Ok: 189
    Fail: 0
    Ok: 97
    Fail: 0

After installation/reboot:

    gir1.2-mutter-51  51.0-1ubuntu3+haiyan1
    libmutter-51-0    51.0-1ubuntu3+haiyan1
    mutter-common    51.0-1ubuntu3+haiyan1
    mutter-common-bin 51.0-1ubuntu3+haiyan1

Both system and user failed units: 0. External DP-2, DP-3 and internal eDP connected. Multiple display reconnects and one documented suspend/resume were followed by no matching KMS assertion in log samples; UCSI errors remained, and after longer suspension external monitors sometimes required a cable reconnect. No claim of permanent fix, identical reproduction to original report, complete upstream test coverage, or independently repeated local build. The patch and reproduction helpers need an independent reviewer.
