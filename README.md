# Mutter KMS connector reference lifetime — Ubuntu 26.10 reproduction

Independent reproduction and adaptation of Peter Uithoven's connector-reference lifetime fix for Mutter 51.0. **This is a local, experimental downstream patch, not a released upstream fix.** It is intended for Ubuntu 26.10 (stonking), amd64, specifically the Ubuntu source package `mutter 51.0-1ubuntu3`. Do not install these packages on another release, a different Mutter ABI, or a system that has already received a superseding fix.

**Review status (2026-12-20):** independent review approves sharing a limited research observation, not installation. An isolated GitHub-hosted CI build and APT installation simulation succeeded. **Do not install based on this note; this is not an approved fix.** Physical session/rollback and targeted MST validation are outstanding; source audit and container package rollback have since passed.

## Problem

The GNOME Wayland compositor (GNOME Shell 51) aborted with SIGABRT when the native KMS connector state changed with external DisplayPort displays:

    meta_kms_impl_device_unhold_fd: assertion failed: (meta_kms_in_impl_task (kms))

Peter Uithoven previously diagnosed the connector reference lifetime problem in Mutter 46.2: an extra reference held by the main thread can become the last reference after a connector disappears, so finalization occurs outside the KMS implementation task. The [original Ubuntu report LP #2170900](https://bugs.launchpad.net/bugs/2170900) and [GNOME issue #5136](https://gitlab.gnome.org/GNOME/mutter/-/issues/5136) describe the cause and proposed fix. See also the [public bug notification](https://www.mail-archive.com/desktop-bugs@lists.ubuntu.com/msg835544.html). Credit for the primary diagnosis and reference-transfer approach belongs to Peter Uithoven.

The two-hunk adaptation in [patches/kms-connector-reference.patch](patches/kms-connector-reference.patch) transfers ownership of the connector to the synchronous implementation task via `g_steal_pointer`, and uses a scoped reference there to release it on that task. It is reconstructed verbatim from the unified diff printed during the successful local source dry run, not a copy of the original report's patch or independently extracted installed source. The original 46.2 patch also backports resource-list updates (de07dcb1); the 51.0 local patch only contains the two lifetime hunks. Check source and upstream history before applying to another release.

## Tested configuration and results

- Dell Inspiron 5502, Ubuntu 26.10 amd64, GNOME Shell 51.0-2ubuntu3, Linux 7.3.0-15-generic.
- Integrated Intel display (i915) and DP MST external displays. The crash occurred near a failed MST link-address operation and USB-C UCSI errors. This correlation is not proof of cause.
- Local rebuilt version: 51.0-1ubuntu3+haiyan1. Two Meson summaries: 189 passed, 0 failed; 97 passed, 0 failed. These counts describe the original build; the follow-up CI independently reported the same counts.
- Reboot, display reconnects, and suspend/resume: no repeat of the assertion observed in these test windows; no failed system or user units observed after reboot.
- Longer suspend can still leave monitors asleep until the cable is reconnected. USB-C UCSI errors remain. This patch is not a solution to those problems, nor proof that every KMS race is fixed.

**Independent build:** [GitHub Actions run 50626756500, job 156216311172](https://github.com/lbudzynowski/mutter-kms-connector-fix/actions/runs/50626756500/job/156216311172) succeeded using Ubuntu's signed snapshot `20261219T230000Z`, with tests enabled, package manifest/version checks and APT simulation. The [CI commit](https://github.com/lbudzynowski/mutter-kms-connector-fix/tree/5bf9567aedfa7b7ddf3c9a9bef7f72e323947deb) differs from the [reviewed patch revision](https://github.com/lbudzynowski/mutter-kms-connector-fix/tree/cf7d01ae035d97f6eb1b8b71c6f305ca5108a6c6) only by a workflow file. Full logs could not be independently retrieved through the connector; no separate CI test counts or individual DEB hashes are asserted. The CI job does not install the patched compositor or reproduce the physical display scenario.

[Sanitized evidence and limitations](evidence/results.md) · [Review and remaining gates](REVIEW.md)


**Follow-up independent review (2026-12-20):** the upstream 51.0 source prerequisite and normal synchronous callback ownership reasoning were corroborated. See [source audit and package transaction experiment](evidence/followup-review.md). The exact Ubuntu source comparison passed in [CI job 156252667069](https://github.com/lbudzynowski/mutter-kms-connector-fix/actions/runs/50638373041/job/156252667069) (all five files byte-match upstream 51.0); package transaction CI completed successfully; build-only reproduction in isolation is acceptable with limitations, but installation on hardware remains gated pending actual session/rollback and targeted MST tests on a recoverable test system.

Independent package transaction [CI](https://github.com/lbudzynowski/mutter-kms-connector-fix/actions/runs/50637246035/job/156249170724) subsequently passed both test suites (189 + 97, zero failures), actual install and rollback of all four packages, marks restoration and package-manager checks in an isolated container. The same-host follow-up shows all four patched versions active and no matching Mutter abort in over three hours of current-boot logs. See [detailed evidence](evidence/followup-review.md). This does not verify physical MST or a graphical session after stock rollback.

## Research reproduction on the same software version — installation not approved

**Before starting:** Save work and maintain a usable local text console (Ctrl+Alt+F3), a recovery boot option, and a backup. A bad compositor build can prevent GUI login. These instructions deliberately stop on version drift. Never use `apt --allow-unauthenticated`, `--force`, or remove packages to force this build. All commands below run on your own test machine, not a remote-only session. The source/package versions must still be available through a trusted, signed Ubuntu archive; if not, obtain the exact versions from an official Ubuntu archive/snapshot or stop.

The operator obtained the exact source and four binaries through signed Ubuntu stonking APT sources during the original December 19–20 build. If the live index has moved on, the [Ubuntu Snapshot Service](https://snapshot.ubuntu.com/) supports time-pinned archive selection. Snapshot `20261219T230000Z` (original source/build window) was used successfully by the isolated signed-source CI job. The later package transaction CI full log was retrieved; hashes and test counts are recorded in the follow-up evidence. In a disposable isolated test VM, add `Snapshot: 20261219T230000Z` to **each** official Ubuntu deb822 stanza for the required stonking pockets (preserving Signed-By; see [configuration documentation](https://ubuntu.com/os/docs/latest/how-to/software/updates/snapshot-service/#configuring-the-snapshot-service-for-specific-repositories)); disable unrelated repositories in that disposable VM only. Then run `sudo apt update`, `apt-cache policy libmutter-51-0 mutter-common mutter-common-bin gir1.2-mutter-51` and, with deb-src enabled, `apt-cache showsrc mutter`. Keep that same pinned configuration for the whole run, including build dependencies, binary downloads, source download and package simulations; do not switch to live indexes. Never pin a daily-use machine to outdated packages just to apply this experimental patch. Confirm all four binary versions and the exact source version `51.0-1ubuntu3`, from the official signed archive. Expected source control file: `mutter_51.0-1ubuntu3.dsc` in the main mutter package pool. Stop if unavailable; do not rely on an unverified raw URL. A successful isolated build and simulation are recorded above; the physical graphical-session and targeted display tests, including after rollback, remain review blockers.

1. Check the baseline:

    ```bash
    cat /etc/os-release
    dpkg-query -W -f='${binary:Package}\t${Version}\n' \
      gir1.2-mutter-51 libmutter-51-0 mutter-common mutter-common-bin
    gnome-shell --version
    ```

    Expect Ubuntu 26.10 (stonking), all four Mutter packages exactly `51.0-1ubuntu3` and GNOME 51. Do not mix package versions.

2. In the official Ubuntu deb822 sources file (normally `/etc/apt/sources.list.d/ubuntu.sources`), use `sudoedit` to add `deb-src` to the existing `Types: deb` line(s) for the official stonking distribution/archive already in use. Preserve existing suites, components and `Signed-By`; do not add third-party or proposed repositories. Then:

    ```bash
    sudo apt update
    sudo apt-get -s install build-essential git devscripts dpkg-dev patch
    sudo apt-get -s build-dep mutter=51.0-1ubuntu3
    ```

    Review the simulations; stop if they remove/downgrade unrelated packages. Install build tools and dependencies explicitly (no automatic confirmation):

    ```bash
    sudo apt-get --no-remove install build-essential git devscripts dpkg-dev patch
    sudo apt-get --no-remove build-dep mutter=51.0-1ubuntu3
    ```

3. Clone this repository, then create the rollback bundle **before** building/installation:

    ```bash
    git clone https://github.com/lbudzynowski/mutter-kms-connector-fix.git
    cd mutter-kms-connector-fix
    # Record exact revision; approved reviewed commit must be supplied by reviewer.
    git rev-parse HEAD
    bash scripts/build.sh "$HOME/mutter-kms-reference-work"
    ```

    The script checks exact installed/source versions, downloads original DEBs, saves SHA256 and original automatic/manual installation state, extracts the source, checks and stages the quilt patch, assigns version `51.0-1ubuntu3+haiyan1`, builds as a normal user with tests enabled, and checks all four output archives. No root actions, package installation or reboot are done by the script. It requires a new work directory; do not reuse an incomplete build directory. Review `build.log` and the test summary. Do not proceed if a build or test fails.

4. Compare the planned installation with the four expected upgrades:

    ```bash
    bash scripts/packages.sh "$HOME/mutter-kms-reference-work" install
    ```

    **Installation remains STOP. Do not execute the printed installation command on the basis of this repository.** Independent technical review and a recoverable test environment are required. The helper runs a dry run only and rejects a removal or any package set other than the expected four. Review it. It also checks an exact four-file manifest and prints a checksum command and exact apt command, which you may run manually from a local TTY if you explicitly choose to install. It must not remove packages or upgrade/downgrade other package families. Reboot after installation (save work first). No daemon/service is automatically restarted by this repository.

5. Confirm the four packages are now the local version, and test the original failure scenario from a local console. To test live, first save work; a compositor abort loses the current graphical session. Do not test exclusively via SSH:
    - Note start time (`START=$(date +%s)`), exercise external monitor reconnect and normal suspend/resume.
    - If appropriate, reproduce the original MST dock disappearance while suspended as described in LP #2170900; this is a separate targeted reproduction, not a claim that the original report's exact sequence was run here.
    - After each attempt inspect `sudo journalctl -b --since "@$START" --no-pager | grep -Ei 'meta_kms|libmutter:ERROR|assertion failed|SIGABRT|i915|ucsi'`.
    - Verify all four packages, attached displays and failed services: `dpkg-query -W libmutter-51-0 gir1.2-mutter-51 mutter-common mutter-common-bin`, `grep -H . /sys/class/drm/card*-*/status`, `systemctl --failed --no-pager`, `systemctl --user --failed --no-pager`.
    - Repeated absence of a log entry is evidence only for those test windows. Report any black screen, crashes, or other regressions.

## Roll back

The original packages are in `$HOME/mutter-kms-reference-work/rollback`, independently of the patched build. If the GUI fails, switch to a local TTY/recovery environment with filesystem access; do not remove GNOME. Run:

```bash
bash scripts/packages.sh "$HOME/mutter-kms-reference-work" rollback
```

The helper verifies checksums, requires the currently installed package set to be exactly the patched version, simulates rollback, and prints the exact apt command with `--allow-downgrades --no-remove`. If a later system update has already replaced these versions, **stop** rather than downgrade the current system blindly. Execute the printed command after review; reboot. Recheck all versions. Original auto/manual flags saved under rollback; restore each original auto package with `sudo apt-mark auto NAME`, and original manual packages with `sudo apt-mark manual NAME`. Do not run autoremove as part of this procedure.

## Source and license

Ubuntu source is obtained from the signed archive; no upstream source tarball or binary DEBs are redistributed here. The original file is licensed GPL-2.0-or-later; its existing copyright and notices apply. This adaptation and helper scripts are GPL-2.0-or-later; see [COPYING](COPYING) and [NOTICE](NOTICE.md). No claim that this is upstream-approved. Original patch approach: Peter Uithoven (LP #2170900). Local reproduction and adaptation: Łukasz Budzynowski, with AI-assisted analysis (Athena).
