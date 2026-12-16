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

  def test_missing_returns_nil
    assert_nil Checksumdir::Hasher.digest("/no/such/file/here")
  end
end
