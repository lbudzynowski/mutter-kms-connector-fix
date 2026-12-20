# Review status and unresolved reproduction gates

The two-hunk patch was printed and dry-run successfully by the original operator, then the four Ubuntu packages were rebuilt and installed. The historical build summaries report 189 + 97 successful tests, zero failed. No fresh independent build, byte-identical binary comparison or hardware reproduction was conducted here.

- Confirm signed snapshot/official archive availability of the exact source and four rollback packages. The candidate timestamp in README is unverified.
- Inspect exact Ubuntu 51.0-1ubuntu3 source to determine whether the resource-list fix upstream commit de07dcb15332e0cbca1cf99d14809ad1f7b6b9ce (or equivalent) is already present, and verify synchronous task ownership for error/cancellation paths. The original source itself is not in this repository; the historical dry run alone is insufficient proof.
- Run the new build and simulation helpers from a clean isolated matching Ubuntu environment, verify all four built versions and rollback plan against the saved original manifests.
- The owner documented two batches of display hotplug logs with no recurrence of the assertion (two UCSI error bursts in the second batch); one explicit suspend/resume had no new Mutter assertion. These logs are not an exact reproduction of the reporter's sequence. Longer suspend display wake and UCSI errors remain unresolved.
- Maintain credit to Peter Uithoven; the 51.0 two-hunk adaptation is a local attempt, not an upstream release.
- Do not direct readers to deploy as a proven fix until these gates are addressed. No public upstream response is implied by posting this research repository.
