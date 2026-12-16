module Checksumdir
  class Hasher
    DEFAULT_ALGORITHM = "sha256"
    CHUNK_SIZE = 64 * 1024

    def self.digest(path, algorithm: DEFAULT_ALGORITHM)
      digest = Digest.const_get(algorithm.upcase).new
      File.open(path, "rb") do |f|
        while (chunk = f.read(CHUNK_SIZE))
          digest.update(chunk)
        end
      end
      digest.hexdigest
    rescue Errno::ENOENT, Errno::EISDIR, Errno::EACCES, NameError
      nil
    end
  end
end
