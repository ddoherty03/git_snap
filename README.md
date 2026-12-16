# GitSnap

GitSnap records timestamped snapshots of directories for use from cron. Each
run stages additions, modifications and deletions and commits them with a message
such as `autocommit 2026-12-16T03:11:00-06:00`. It initializes repositories when
needed and respects `.gitignore`.

Pass repository root directories, not subdirectories of an existing repository.
GitSnap refuses to snapshot while a merge, rebase, cherry-pick, revert, or bisect
is in progress; finish or abort that operation before the next scheduled run.
Detached checkouts are also rejected: check out a branch so snapshots remain
attached to a branch and can be pushed.

## Installation

Build and install from this checkout (the renamed gem has not been published):

```sh
gem build git_snap.gemspec
gem install --local ./git_snap-0.1.1.gem
```

## Usage

```sh
git_snap /absolute/path/to/stow /absolute/path/to/work
```

Runs with no stageable changes do not create commits. Dirty files inside a
submodule are not recorded by the parent repository; run GitSnap separately on
that submodule if it needs its own snapshots. Changed submodule commit IDs are
recorded by the parent.

GitSnap pushes using the repository's configured upstream and push settings,
or to the current branch on `origin` when no upstream is set. With neither an
upstream nor `origin`, snapshots remain local. Failed pushes are retried on the
next run even when there are no new changes. GitSnap does not pull, merge,
rewrite history, or force-push.

Use an explicit Ruby and checkout path in cron to avoid shell startup files,
Ruby version-manager shims, and the unrelated gem executable. For example,
adjust these paths for the host:

```cron
11 3 * * * /absolute/path/to/ruby -I /home/ded/src/git_snap/lib /home/ded/src/git_snap/bin/git_snap /home/ded/stow /home/ded/work
```

The default log is `~/log/git_snap.log`, rotated monthly. Set `GIT_SNAP_LOG` to
change it. Command failures produce stderr output and exit status 2, including
when wrapped in `chronic`. Other directories are still processed after a
failure. Concurrent GitSnap runs for the same repository are rejected.

SSH/GPG agent variables are read from `~/.keychain/<hostname>-sh` and
`~/.keychain/<hostname>-sh-gpg`. Override these files with a colon-separated
`GIT_SNAP_ENV_PATH`. Agents must already be running and able to authenticate
without interactive input. Configure the Git author identity for the cron user.

For failures, check the log's command, exit status, and stderr. GitHub push
rejections do not undo local commits. A rejected oversized file or pack requires
separate repository maintenance; retrying the same push cannot resolve it.

## Migrating from GitAuto

The executable and Ruby require path are now `git_snap`, and the Ruby class is
`GitSnap`. Update cron commands and any scripts accordingly. Rename
`GIT_AUTO_LOG` to `GIT_SNAP_LOG` and `GIT_AUTO_ENV_PATH` to `GIT_SNAP_ENV_PATH`.
The default log is now `~/log/git_snap.log`; set `GIT_SNAP_LOG` explicitly if
you want to keep writing to the previous log. Repository history is unchanged.
The checkout directory and GitHub repository are now named `git_snap`.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/ddoherty03/git_snap.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
