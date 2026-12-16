# [Unreleased]


# [0.1.1] - 2026-12-16

-   Reject detached HEAD before staging or committing, and honor configured upstream remotes even when their remote-tracking ref is absent.
-   Remove unused ActiveSupport and String extensions; declare the logger dependency explicitly for Ruby versions that no longer bundle it.

-   Reject repository subdirectories and unfinished Git operations before staging, preventing unrelated commits or accidental completion of merges.

-   Rename the gem and executable to `git_snap`, the Ruby class to `GitSnap`, and settings to `GIT_SNAP_LOG` and `GIT_SNAP_ENV_PATH`.
-   Fix scheduled snapshots of new, staged and deleted files, dirty submodule handling, push retries, and failure reporting to cron.


# [0.1.0] - 2022-10-22

-   Initial release
