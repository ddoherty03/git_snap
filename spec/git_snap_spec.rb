# frozen_string_literal: true

RSpec.describe GitSnap do
  let(:test_env_fname) { File.expand_path("#{__dir__}/files/test_env") }
  let(:ga) { GitSnap.new(__dir__, File.expand_path("~/..")) }

  it "has a version number" do
    expect(GitSnap::VERSION).not_to be_nil
  end

  it 'initializes with a list of directories' do
    expect(ga.dirs).to include(__dir__)
    expect(ga.dirs).to include(File.expand_path("~/.."))
  end

  it "reads environment variables from ENV GIT_SNAP_ENV_PATH" do
    expect(ga.getenv['HOME']).to match(/#{ENV['USER']}/)
  end

  # it "merges in environment variables from files in GIT_SNAP_ENV_PATH" do
  # end
end
