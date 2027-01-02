module Checksumdir
  class Hasher
    DEFAULT_ALGORITHM = "sha256"
    CHUNK_SIZE = 64 * 1024

    def self.digest(path, algorithm: DEFAULT_ALGORITHM, root: nil)
      path = path.to_s
      return nil if symlink_path_component?(path, root: root)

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
        return nil if symlink_path_component?(path, root: root)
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
      return nil if symlink_path_component?(path, root: root)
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

    def self.symlink_path_component?(path, root: nil)
      path = path.to_s
      return check_symlink_components(path) if root.nil?

      root = root.to_s
      return check_symlink_components(path) if root.empty?

      begin
        expanded_root = File.expand_path(root)
      rescue ArgumentError, TypeError
        return true
      end

      begin
        expanded_path =
          if path.start_with?(File::SEPARATOR) || (File::ALT_SEPARATOR && path.start_with?(File::ALT_SEPARATOR))
            File.expand_path(path)
          else
            File.expand_path(path, expanded_root)
          end
      rescue ArgumentError, TypeError
        return true
      end

      prefix = expanded_root == File::SEPARATOR ? File::SEPARATOR : expanded_root + File::SEPARATOR
      return true unless expanded_path == expanded_root || expanded_path.start_with?(prefix)

      root = expanded_root

      begin
        return true if File.lstat(root).symlink?
      rescue SystemCallError, ArgumentError, TypeError
        return true
      end

      separator = File::SEPARATOR
      alt = File::ALT_SEPARATOR
      regexp = alt ? /#{Regexp.escape(separator)}|#{Regexp.escape(alt)}/ : /#{Regexp.escape(separator)}/

      if path.start_with?(separator) || (alt && path.start_with?(alt))
        root_prefix = root == separator ? separator : root + separator
        if path == root
          relative_parts = []
        elsif path.start_with?(root_prefix)
          relative_parts = path[root_prefix.length..].split(regexp)
        else
          return true
        end
      else
        relative_parts = path.split(regexp)
      end

      current = root
      relative_parts.each do |part|
        next if part.nil? || part.empty? || part == "."
        current = File.join(current, part)
        begin
          return true if File.lstat(current).symlink?
        rescue SystemCallError, ArgumentError, TypeError
          return true
        end
      end
      false
    rescue SystemCallError, ArgumentError, TypeError
      true
    end

    def self.check_symlink_components(path)
      separator = File::SEPARATOR
      regexp = File::ALT_SEPARATOR ? /#{Regexp.escape(separator)}|#{Regexp.escape(File::ALT_SEPARATOR)}/ : /#{Regexp.escape(separator)}/
      current = path.start_with?(separator) || (File::ALT_SEPARATOR && path.start_with?(File::ALT_SEPARATOR)) ? separator : ""
      path.split(regexp).each do |part|
        next if part.nil? || part.empty? || part == "."
        current = File.join(current, part)
        begin
          return true if File.lstat(current).symlink?
        rescue SystemCallError, ArgumentError, TypeError
          return true
        end
      end
      false
    end
    private_class_method :check_symlink_components
  end
end
