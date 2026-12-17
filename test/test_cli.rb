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

  def test_unknown_command_exit_code
    assert_equal 2, Checksumdir::CLI.run(["frob"])
  end

  def test_invalid_option_exit_code
    dir = Dir.mktmpdir
    assert_equal 2, Checksumdir::CLI.run(["gen", dir, "--bogus"])
  end

  def test_missing_manifest_exit_code
    dir = Dir.mktmpdir
    assert_equal 2, Checksumdir::CLI.run(["verify", File.join(dir, "nope"), dir])
  end

  def test_invalid_algorithm_exit_code
    dir = Dir.mktmpdir
    File.write(File.join(dir, "a.txt"), "hello")
    assert_equal 2, Checksumdir::CLI.run(["gen", dir, "-a", "notanalgo"])
  end

  def test_extra_arguments_exit_code
    dir = Dir.mktmpdir
    assert_equal 2, Checksumdir::CLI.run(["gen", dir, "extra"])
  end

  def test_verify_strict_reports_extra
    dir = Dir.mktmpdir
    File.write(File.join(dir, "a.txt"), "hello")
    manifest = File.join(dir, "M")
    Checksumdir::CLI.run(["gen", dir, "-o", manifest])
    File.write(File.join(dir, "b.txt"), "x")
    code = nil
    out, err = capture_io { code = Checksumdir::CLI.run(["verify", manifest, dir, "--strict"]) }
    assert_equal 1, code
    assert_match(/EXTRA\s+b\.txt/, out)
    assert_empty err
  end
end
