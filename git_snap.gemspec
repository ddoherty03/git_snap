# frozen_string_literal: true

require_relative "lib/git_snap/version"

Gem::Specification.new do |spec|
  spec.name = "git_snap"
  spec.version = GitSnap::VERSION
  spec.authors = ["Daniel E. Doherty"]
  spec.email = ["ded@ddoherty.net"]

  spec.summary = "Automatically commit changes in given directories"
  spec.description = "Create timestamped Git snapshots and push them to configured remotes for scheduled backups."
  spec.homepage = "https://github.com/ddoherty03/git_snap"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.6.0"

  spec.metadata['allowed_push_host'] = 'https://rubygems.org'

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"

  # Include renamed sources even before they have been staged in Git.
  spec.files = Dir.chdir(__dir__) do
    Dir['lib/**/*.rb', 'sig/**/*.rbs', 'bin/git_snap', 'README.{org,md}', 'CHANGELOG.{org,md}', 'LICENSE.txt']
  end
  spec.bindir = "bin"
  spec.executables = ['git_snap']
  spec.require_paths = ["lib"]

  spec.add_dependency "logger", "~> 1.4"
end
