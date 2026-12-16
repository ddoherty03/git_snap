# frozen_string_literal: true

require 'open3'
require 'logger'
require 'date'
require 'socket'
require 'shellwords'
require 'fileutils'

require_relative "git_snap/version"
require_relative "git_snap/git_snap"

# Gem Overview (extracted from README.org by gem_docs)
#
# * Introduction
#
# GitSnap records timestamped snapshots of directories for use from cron. Each
# run stages additions, modifications and deletions and commits them with a message
# such as =autocommit 2026-12-16T03:11:00-06:00=. It initializes repositories when
# needed and respects =.gitignore=.
#
# Pass repository root directories, not subdirectories of an existing repository.
# GitSnap refuses to snapshot while a merge, rebase, cherry-pick, revert, or bisect
# is in progress; finish or abort that operation before the next scheduled run.
# Detached checkouts are also rejected: check out a branch so snapshots remain
# attached to a branch and can be pushed.
module GitSnap
end