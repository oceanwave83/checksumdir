module Checksumdir
  class Hasher
    DEFAULT_ALGORITHM = "sha256"
    CHUNK_SIZE = 64 * 1024

    def self.digest(path, algorithm: DEFAULT_ALGORITHM)
      begin
        original_stat = File.lstat(path)
      rescue SystemCallError, ArgumentError, TypeError
        return nil
      end
      return nil unless original_stat.file?

      begin
        klass = validate_algorithm!(algorithm)
      rescue ArgumentError
        return nil
      end

      digest = klass.new
      flags = File::RDONLY
      flags |= File::BINARY if File.const_defined?(:BINARY)
      flags |= File::NOFOLLOW if File.const_defined?(:NOFOLLOW)
      flags |= File::NONBLOCK if File.const_defined?(:NONBLOCK)

      File.open(path, flags) do |f|
        f.set_encoding(Encoding::BINARY) if f.respond_to?(:set_encoding)
        opened_stat = f.stat
        return nil unless opened_stat.file?
        if !(opened_stat.dev == original_stat.dev && opened_stat.ino == original_stat.ino) &&
           !(original_stat.dev.zero? && original_stat.ino.zero?)
          return nil
        end
        while (chunk = f.read(CHUNK_SIZE))
          digest.update(chunk)
        end
      end
      digest.hexdigest
    rescue Errno::ENOENT, Errno::EISDIR, Errno::EACCES, Errno::EPERM,
           Errno::ENXIO, Errno::ENOTDIR, Errno::ELOOP, NameError, ArgumentError,
           IOError, SystemCallError, EncodingError
      nil
    end

    def self.regular_file?(path)
      File.lstat(path).file?
    rescue SystemCallError, ArgumentError, TypeError
      false
    end

    def self.validate_algorithm!(name)
      raise ArgumentError, "unknown hash algorithm: #{name}" unless name.to_s.match?(/\A[A-Za-z0-9_]+\z/)
      klass = Digest.const_get(name.to_s.upcase, false)
      raise ArgumentError, "unknown hash algorithm: #{name}" unless klass.is_a?(Class) && klass < Digest::Class
      instance = klass.new
      unless instance.respond_to?(:update) && instance.respond_to?(:hexdigest)
        raise ArgumentError, "unknown hash algorithm: #{name}"
      end
      klass
    rescue NameError, TypeError, NoMethodError, ArgumentError
      raise ArgumentError, "unknown hash algorithm: #{name}"
    end
  end
end
