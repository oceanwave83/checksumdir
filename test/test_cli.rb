require "minitest/autorun"
require "checksumdir"
require "tmpdir"
require "fileutils"

class TestCLI < Minitest::Test
  def test_gen_stdout
    dir = Dir.mktmpdir
    File.write(File.join(dir, "a.txt"), "hello")
    out, err = capture_io { Checksumdir::CLI.run(["gen", dir]) }
    assert_match(/a\.txt/, out)
    assert_empty err
  end

  def test_verify_exit_code
    dir = Dir.mktmpdir
    File.write(File.join(dir, "a.txt"), "hello")
    out = capture_io { Checksumdir::CLI.run(["gen", dir, "-o", File.join(dir, "M")]) }.first
    code = Checksumdir::CLI.run(["verify", File.join(dir, "M"), dir])
    assert_equal 0, code
  end
end
