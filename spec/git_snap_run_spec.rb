# frozen_string_literal: true

require 'tmpdir'

RSpec.describe GitSnap, '#run' do
  let(:root) { Dir.mktmpdir('git-snap-spec') }
  let(:repo) { File.join(root, 'repository') }

  def git(*args, dir: repo)
    out, err, status = Open3.capture3('git', '-C', dir, *args)
    raise err unless status.success?

    out.strip
  end

  around do |example|
    Dir.mkdir(repo)
    old_env = ENV.to_hash
    ENV['GIT_CONFIG_GLOBAL'] = File::NULL
    ENV['GIT_CONFIG_NOSYSTEM'] = '1'
    ENV['GIT_AUTHOR_NAME'] = ENV['GIT_COMMITTER_NAME'] = 'Snapshot Test'
    ENV['GIT_AUTHOR_EMAIL'] = ENV['GIT_COMMITTER_EMAIL'] = 'snapshot@example.test'
    ENV['GIT_SNAP_LOG'] = File.join(root, 'run.log')
    ENV['GIT_SNAP_ENV_PATH'] = ''
    git('init', '-b', 'main')
    example.run
  ensure
    ENV.replace(old_env)
    FileUtils.remove_entry(root)
  end

  def snapshot
    GitSnap.new(repo).run
  end

  def write(name, contents = 'new content')
    File.write(File.join(repo, name), contents)
  end

  it 'commits new files, staged changes, modifications and deletions, with no empty commits' do
    write('first')
    expect(snapshot).to be true
    expect(git('log', '-1', '--format=%s')).to match(/^autocommit \d{4}-/)
    write('first', 'staged')
    git('add', '.')
    expect(snapshot).to be true
    write('first', 'modified')
    expect(snapshot).to be true
    File.delete(File.join(repo, 'first'))
    expect(snapshot).to be true
    expect(snapshot).to be true
    expect(git('rev-list', '--count', 'HEAD')).to eq('4')
  end

  it 'handles empty directories and initializes new repositories' do
    fresh = File.join(root, 'fresh')
    Dir.mkdir(fresh)
    expect(GitSnap.new(fresh).run).to be true
    File.write(File.join(fresh, 'file'), 'content')
    expect(GitSnap.new(fresh).run).to be true
  end

  it 'ignores dirty submodule contents but records changed submodule commits' do
    child = File.join(root, 'child')
    Dir.mkdir(child)
    git('init', dir: child)
    File.write(File.join(child, 'file'), 'original')
    git('add', '.', dir: child)
    git('commit', '-m', 'initial', dir: child)
    git('-c', 'protocol.file.allow=always', 'submodule', 'add', child, 'child')
    expect(snapshot).to be true
    nested = File.join(repo, 'child')
    File.write(File.join(nested, 'file'), 'dirty')
    expect(snapshot).to be true
    expect(git('rev-list', '--count', 'HEAD')).to eq('1')
    git('commit', '-am', 'child change', dir: nested)
    expect(snapshot).to be true
    expect(git('rev-list', '--count', 'HEAD')).to eq('2')
  end

  it 'retries a rejected push on a clean subsequent run and supports main' do
    remote = File.join(root, 'remote.git')
    git('init', '--bare', remote)
    git('remote', 'add', 'origin', remote)
    hook = File.join(remote, 'hooks', 'pre-receive')
    File.write(hook, "#!/bin/sh\nexit 1\n")
    File.chmod(0o755, hook)
    write('first')
    expect { expect(snapshot).to be false }.to output(/Git command failed/).to_stderr
    File.delete(hook)
    expect(snapshot).to be true
    expect(git('rev-parse', 'main', dir: remote)).to eq(git('rev-parse', 'HEAD'))
    expect(git('rev-list', '--count', 'HEAD')).to eq('1')
  end

  it 'reports an invalid directory and still processes later directories' do
    write('first')
    expect {
      expect(GitSnap.new(File.join(root, 'missing'), repo).run).to be false
    }.to output(/Not a directory/).to_stderr
    expect(git('rev-list', '--count', 'HEAD')).to eq('1')
  end

  it 'pushes to a configured upstream even when its remote-tracking ref is absent' do
    remote = File.join(root, 'backup.git')
    git('init', '--bare', remote)
    git('remote', 'add', 'backup', remote)
    git('config', 'branch.main.remote', 'backup')
    git('config', 'branch.main.merge', 'refs/heads/main')
    write('first')

    expect(snapshot).to be true
    expect(git('rev-parse', 'main', dir: remote)).to eq(git('rev-parse', 'HEAD'))
  end

  it 'rejects detached HEAD before staging or committing' do
    write('first')
    expect(snapshot).to be true
    head = git('rev-parse', 'HEAD')
    git('checkout', '--detach')
    write('first', 'pending edit')

    expect { expect(snapshot).to be false }.to output(/Detached HEAD/).to_stderr
    expect(git('rev-parse', 'HEAD')).to eq(head)
    expect(git('diff', '--cached', '--name-only')).to eq('')
    expect(File.read(File.join(repo, 'first'))).to eq('pending edit')
  end

  it 'does not allow overlapping runs to stage or commit' do
    write('first')
    File.open(File.join(repo, '.git', 'git-snap.lock'), 'w') do |lock|
      lock.flock(File::LOCK_EX)
      expect { expect(snapshot).to be false }.to output(/Another git_snap run/).to_stderr
    end
    expect(git('diff', '--cached', '--name-only')).to eq('')
  end

  it 'returns a failing process status for cron' do
    executable = File.expand_path('../bin/git_snap', __dir__)
    lib = File.expand_path('../lib', __dir__)
    _, err, status = Open3.capture3(RbConfig.ruby, '-I', lib, executable, File.join(root, 'missing'))
    expect(status.exitstatus).to eq(2)
    expect(err).to include('Not a directory')
  end

  it 'rejects a subdirectory without committing or staging unrelated changes' do
    write('outside', 'initial')
    expect(snapshot).to be true
    write('outside', 'staged change')
    git('add', 'outside')
    nested = File.join(repo, 'nested')
    Dir.mkdir(nested)
    File.write(File.join(nested, 'inside'), 'new')
    head = git('rev-parse', 'HEAD')

    expect { expect(GitSnap.new(nested).run).to be false }.to output(/repository root/).to_stderr
    expect(git('rev-parse', 'HEAD')).to eq(head)
    expect(git('diff', '--cached', '--name-only')).to eq('outside')
  end

  it 'leaves a pending merge and its index untouched' do
    write('base')
    expect(snapshot).to be true
    git('checkout', '-b', 'topic')
    write('topic')
    git('add', '.')
    git('commit', '-m', 'topic')
    git('checkout', 'main')
    git('merge', '--no-ff', '--no-commit', 'topic')
    write('unrelated')
    head = git('rev-parse', 'HEAD')
    index = git('write-tree')

    expect { expect(snapshot).to be false }.to output(/Git operation in progress/).to_stderr
    expect(git('rev-parse', 'HEAD')).to eq(head)
    expect(git('write-tree')).to eq(index)
    expect(File.exist?(File.join(repo, '.git', 'MERGE_HEAD'))).to be true
  end

  it 'supports linked worktrees with their own Git metadata' do
    write('base')
    expect(snapshot).to be true
    worktree = File.join(root, 'worktree')
    git('worktree', 'add', '-b', 'snapshot-worktree', worktree)
    File.write(File.join(worktree, 'new'), 'worktree content')

    expect(GitSnap.new(worktree).run).to be true
    expect(git('show', 'HEAD:new', dir: worktree)).to eq('worktree content')
    expect(git('rev-list', '--count', 'HEAD')).to eq('1')
  end

  it 'reads quoted keychain values and falls back to the system hostname' do
    ENV.delete('HOSTNAME')
    ENV.delete('GIT_SNAP_ENV_PATH')
    ENV['HOME'] = root
    keychain = File.join(root, '.keychain')
    Dir.mkdir(keychain)
    File.write(
      File.join(keychain, "#{Socket.gethostname}-sh"),
      "  SSH_AUTH_SOCK='/tmp/socket=agent'; export SSH_AUTH_SOCK;\nSSH_BROKEN\n",
    )
    expect(GitSnap.new(repo).getenv['SSH_AUTH_SOCK']).to eq('/tmp/socket=agent')
  end
end
