require "minitest/autorun"
require "checksumdir"
require "tmpdir"
require "fileutils"

class TestManifest < Minitest::Test
  def setup
    @dir = Dir.mktmpdir
    File.write(File.join(@dir, "a.txt"), "hello")
    FileUtils.mkdir_p(File.join(@dir, "sub"))
    File.write(File.join(@dir, "sub", "b.txt"), "world")
  end

  def test_generate_sorted
    entries = Checksumdir::Manifest.generate(@dir)
    assert_equal ["a.txt", "sub/b.txt"], entries.map(&:path)
  end

  def test_generate_skips_symlink
    File.symlink(File.join(@dir, "a.txt"), File.join(@dir, "link.txt"))
    entries = Checksumdir::Manifest.generate(@dir)
    assert_equal ["a.txt", "sub/b.txt"], entries.map(&:path)
  end

  def test_format_roundtrip
    entries = Checksumdir::Manifest.generate(@dir)
    text = Checksumdir::Manifest.format(entries)
    parsed = Checksumdir::Manifest.parse(text)
    assert_equal entries.map(&:path), parsed.map(&:path)
    assert_equal entries.map(&:hash), parsed.map(&:hash)
  end

  def test_verify_ok
    entries = Checksumdir::Manifest.generate(@dir)
    parsed = Checksumdir::Manifest.parse(Checksumdir::Manifest.format(entries))
    results = Checksumdir::Manifest.verify(parsed, @dir)
    assert results.all? { |r| r[:status] == :ok }
  end

  def test_verify_detects_change
    entries = Checksumdir::Manifest.generate(@dir)
    parsed = Checksumdir::Manifest.parse(Checksumdir::Manifest.format(entries))
    File.write(File.join(@dir, "a.txt"), "changed")
    results = Checksumdir::Manifest.verify(parsed, @dir)
    mism = results.find { |r| r[:entry].path == "a.txt" }
    assert_equal :mismatch, mism[:status]
  end

  def test_verify_missing
    entries = Checksumdir::Manifest.generate(@dir)
    parsed = Checksumdir::Manifest.parse(Checksumdir::Manifest.format(entries))
    File.delete(File.join(@dir, "a.txt"))
    results = Checksumdir::Manifest.verify(parsed, @dir)
    assert results.any? { |r| r[:status] == :missing }
  end

  def test_ignore
    entries = Checksumdir::Manifest.generate(@dir, ignores: ["sub/*"])
    assert_equal ["a.txt"], entries.map(&:path)
  end
end
