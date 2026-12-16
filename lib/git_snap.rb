# frozen_string_literal: true

require 'open3'
require 'logger'
require 'date'
require 'socket'
require 'shellwords'
require 'fileutils'

require_relative "git_snap/version"
require_relative "git_snap/git_snap"
