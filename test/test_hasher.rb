require "minitest/autorun"
require "checksumdir"
require "tmpdir"

class TestHasher < Minitest::Test
  def test_digest_known
    Dir.mktmpdir do |d|
      path = File.join(d, "a.txt")
      File.write(path, "hello")
      expected = "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"
      assert_equal expected, Checksumdir::Hasher.digest(path)
    end
  end

  def test_digest_binary
    Dir.mktmpdir do |d|
      path = File.join(d, "binary.bin")
      data = (0..255).to_a.pack("C*")
      File.binwrite(path, data)
      assert_equal Digest::SHA256.hexdigest(data), Checksumdir::Hasher.digest(path)
    end
  end

  def test_missing_returns_nil
    assert_nil Checksumdir::Hasher.digest("/no/such/file/here")
  end

  def test_digest_invalid_algorithm_returns_nil
    Dir.mktmpdir do |d|
      path = File.join(d, "a.txt")
      File.write(path, "hello")
      assert_nil Checksumdir::Hasher.digest(path, algorithm: "Object")
    end
  end

  def test_digest_directory_returns_nil
    assert_nil Checksumdir::Hasher.digest(Dir.mktmpdir)
  end

  def test_digest_symlink_returns_nil
    Dir.mktmpdir do |d|
      target = File.join(d, "target.txt")
      File.write(target, "hello")
      link = File.join(d, "link.txt")
      File.symlink(target, link)
      assert_nil Checksumdir::Hasher.digest(link)
    end
  end

  def test_digest_fifo_returns_nil
    Dir.mktmpdir do |d|
      path = File.join(d, "fifo")
      File.mkfifo(path)
      assert_nil Checksumdir::Hasher.digest(path)
    end
  end

  def test_validate_algorithm_rejects_non_digest_constant
    assert_raises(ArgumentError) { Checksumdir::Hasher.validate_algorithm!("Object") }
    assert_raises(ArgumentError) { Checksumdir::Hasher.validate_algorithm!("String") }
  end
end
