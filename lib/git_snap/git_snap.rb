# frozen_string_literal: true

# Class to encapsulate git operations on directories specified in the
# initializer.
class GitSnap
  attr_accessor :run_stat
  attr_reader :dirs, :run_output

  def initialize(*indirs)
    @dirs = indirs.map { |d| File.expand_path(d) }
              .uniq
    @run_stat = nil
  end

  def getenv
    hostname = ENV['HOSTNAME'].to_s.empty? ? Socket.gethostname : ENV['HOSTNAME']
    env_paths = ENV['GIT_SNAP_ENV_PATH']&.split(':') ||
                ["~/.keychain/#{hostname}-sh", "~/.keychain/#{hostname}-sh-gpg"]
    result = ENV.to_hash
    env_paths.each do |path|
      fname = File.expand_path(path)
      next unless File.readable?(fname)

      File.foreach(fname) do |line|
        match = line.match(/\A\s*(?:export\s+)?((?:SSH|GPG)[A-Z0-9_]*)=(.*?)(?:;|$)/)
        next unless match

        values = Shellwords.split(match[2])
        result[match[1]] = values.first if values.length == 1
      end
    end
    result
  end

  # Run the given command, log its output to the logger, and return whether
  # the command succeeded. Set the class instance variable @run_stat to the
  # resulting status from running the command for access by the caller.
  def run_and_log?(cmd, logger = nil, expected: [0])
    logger ||= Logger.new($stderr)
    logger.info "Running: #{cmd.inspect}"
    stdout_str, stderr_str, status = Open3.capture3(getenv, *Array(cmd))
    self.run_stat = status
    @run_output = stdout_str
    level = expected.include?(status.exitstatus) ? :info : :error
    logger.public_send(level, "Exit status: #{status.exitstatus || status.inspect}")
    logger.public_send(level, "Stdout: #{stdout_str}") unless stdout_str.empty?
    logger.public_send(level, "Stderr: #{stderr_str}") unless stderr_str.empty?
    status.success?
  end

  def ensure_git_dir?(logger = nil)
    return true if run_and_log?(%w[git rev-parse --git-dir], logger, expected: [0, 128])

    run_and_log?(%w[git init], logger)
  end

  def snapshot_ready?(dir, logger)
    return false unless run_and_log?(%w[git rev-parse --show-toplevel], logger)

    unless File.realpath(run_output.strip) == File.realpath(dir)
      raise 'Use the repository root directory to avoid committing unrelated staged files'
    end

    %w[MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply sequencer BISECT_LOG].each do |state|
      return false unless run_and_log?(['git', 'rev-parse', '--git-path', state], logger)
      next unless File.exist?(run_output.strip)

      raise "Git operation in progress (#{state}); finish or abort it before taking snapshots"
    end
    unless run_and_log?(%w[git symbolic-ref --quiet --short HEAD], logger, expected: [0, 1])
      raise 'Detached HEAD; check out a branch before taking snapshots' if run_stat.exitstatus == 1

      return false
    end
    true
  end

  # Use the index after staging: dirty submodule contents cannot be committed
  # by the parent repository, but changed submodule commit IDs can be.
  def git_changes?(logger = nil)
    run_and_log?(%w[git diff --cached --quiet --exit-code], logger, expected: [0, 1])
    return true if run_stat.exitstatus == 1
    return false if run_stat.success?

    raise "git diff failed: #{run_stat.inspect}"
  end

  def git_has_remote?(logger = nil)
    raise 'Cannot list remotes' unless run_and_log?(%w[git remote], logger)

    run_output.lines.map(&:strip).include?('origin')
  end

  def push_changes?(logger)
    unless run_and_log?(%w[git rev-parse --verify --quiet HEAD], logger, expected: [0, 1])
      return true if run_stat.exitstatus == 1

      return false
    end
    return false unless run_and_log?(%w[git symbolic-ref --quiet --short HEAD], logger)

    branch = run_output.strip
    # Read configuration rather than resolving @{upstream}: the tracking ref
    # may be absent before the first push, or after a remote branch is deleted.
    if run_and_log?(['git', 'config', '--get', "branch.#{branch}.remote"], logger, expected: [0, 1])
      return run_and_log?(%w[git push], logger)
    end
    return false unless run_stat.exitstatus == 1

    unless git_has_remote?(logger)
      logger.info 'No origin or upstream configured; keeping commits locally'
      return true
    end
    run_and_log?(['git', 'push', 'origin', "HEAD:refs/heads/#{branch}"], logger)
  end

  # Construct a centered banner that is width chars wide after taking into
  # account the size of title.
  def banner(title, width: 80)
    padsize = [2, (width - title.size) / 2 - 2].max
    head_left = "\n" + '=' * padsize + ' '
    head_right = ' ' + '=' * padsize
    head_left + title + head_right
  end

  def run_directory(dir, logger)
    raise "Not a directory: #{dir}" unless File.directory?(dir)

    Dir.chdir(dir) do
      logger.info banner("#{dir} at #{DateTime.now}")
      return false unless ensure_git_dir?(logger)

      # Prevent overlapping scheduled runs from sharing the index.
      return false unless run_and_log?(%w[git rev-parse --git-path git-snap.lock], logger)

      File.open(run_output.strip, File::RDWR | File::CREAT, 0o600) do |lock|
        raise "Another git_snap run is active for #{dir}" unless lock.flock(File::LOCK_EX | File::LOCK_NB)
        return false unless snapshot_ready?(dir, logger)
        return false unless run_and_log?(%w[git add --all -- .], logger)

        if git_changes?(logger)
          return false unless run_and_log?(['git', 'commit', '--quiet', '-m', "autocommit #{DateTime.now}"], logger)
        else
          logger.info 'No staged changes to commit (dirty submodule contents are not snapshotted)'
        end
        # Retry a previously failed push even when there are no new changes.
        push_changes?(logger)
      end
    end
  end

  def run
    log_name = File.expand_path(ENV['GIT_SNAP_LOG'] || '~/log/git_snap.log')
    FileUtils.mkdir_p(File.dirname(log_name))
    logger = Logger.new(log_name, 'monthly')
    raise 'Usage: git_snap DIRECTORY [DIRECTORY ...]' if dirs.empty?

    success = true
    dirs.each do |dir|
      next if run_directory(dir, logger)

      raise 'Git command failed; see command output in the log'
    rescue StandardError => e
      success = false
      warn "git_snap: #{dir}: #{e.message} (log: #{log_name})"
      logger.error(e.full_message)
    end
    success
  rescue StandardError => e
    warn "git_snap: #{e.message}"
    logger&.error(e.full_message)
    false
  ensure
    logger&.close
  end
end
