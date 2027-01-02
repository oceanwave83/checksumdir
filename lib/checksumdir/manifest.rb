module Checksumdir
  class Manifest
    Entry = Struct.new(:hash, :path, keyword_init: true)

    DEFAULT_IGNORE_DIRS = %w[.git .hg .svn].freeze

    def self.generate(root, ignores: [], algorithm: "sha256")
      Hasher.validate_algorithm!(algorithm)
      root = File.expand_path(root)
      entries = []
      Find.find(root) do |p|
        begin
          stat = File.lstat(p)
        rescue SystemCallError, ArgumentError, TypeError
          next
        end

        if stat.symlink?
          Find.prune
          next
        end

        if stat.directory?
          if p != root
            rel = relative_path(root, p)
            if rel.nil? || rel.empty? || !safe_path?(rel) || ignored?(rel, ignores) ||
               DEFAULT_IGNORE_DIRS.include?(File.basename(p)) || symlink_path_component?(root, rel)
              Find.prune
              next
            end
          end
          next
        end

        next unless stat.file?
        rel = relative_path(root, p)
        next if rel.nil? || rel.empty?
        next unless safe_path?(rel)
        next if symlink_path_component?(root, rel)
        next if ignored?(rel, ignores)
        next if DEFAULT_IGNORE_DIRS.include?(File.basename(File.dirname(p)))
        h = Hasher.digest(p, algorithm: algorithm, root: root)
        next if h.nil?
        next if symlink_path_component?(root, rel)
        entries << Entry.new(hash: h, path: rel)
      end
      entries.sort_by(&:path)
    end

    def self.parse(text)
      entries = []
      text.to_s.each_line do |line|
        line = line.strip
        next if line.empty? || line.start_with?("#")
        if line =~ /^([0-9a-fA-F]+)\s+\*?(.+)$/
          entries << Entry.new(hash: $1.downcase, path: $2.strip)
        end
      end
      entries
    end

    def self.verify(entries, root, algorithm: "sha256")
      Hasher.validate_algorithm!(algorithm)
      root = File.expand_path(root)
      results = []
      entries.each do |e|
        unless safe_path?(e.path)
          results << { entry: e, status: :invalid }
          next
        end
        if symlink_path_component?(root, e.path)
          results << { entry: e, status: :missing }
          next
        end
        full = File.join(root, e.path)
        if !Hasher.regular_file?(full)
          results << { entry: e, status: :missing }
        else
          actual = Hasher.digest(full, algorithm: algorithm, root: root)
          if symlink_path_component?(root, e.path)
            results << { entry: e, status: :missing }
          elsif actual == e.hash.to_s.downcase
            results << { entry: e, status: :ok }
          else
            results << { entry: e, status: :mismatch, actual: actual }
          end
        end
      end
      results
    end

    def self.format(entries)
      return "" if entries.nil? || entries.empty?
      entries.map { |e| "#{e.hash}  #{e.path}" }.join("\n") + "\n"
    end

    def self.relative_path(root, p)
      root = root.to_s.chomp(File::SEPARATOR)
      if p == root
        ""
      elsif p.to_s.start_with?(root + File::SEPARATOR)
        p.to_s[(root.length + 1)..]
      else
        p.to_s
      end
    end

    def self.ignored?(rel, ignores)
      (ignores || []).any? do |pat|
        File.fnmatch?(pat, rel, File::FNM_PATHNAME | File::FNM_DOTMATCH) ||
          File.fnmatch?(pat, File.basename(rel), File::FNM_DOTMATCH)
      end
    end

    def self.safe_path?(path)
      return false unless path.is_a?(String)
      return false if path.empty? || path.include?("\0")
      return false if path.bytes.any? { |b| b < 0x20 || b == 0x7f }
      return false if path.start_with?("/") || path.start_with?("\\")
      !path.split(/[\/\\]/).include?("..")
    end

    def self.symlink_path_component?(root, rel)
      return true if rel.nil?
      root = root.to_s
      rel = rel.to_s
      return true if root.empty?

      begin
        expanded_root = File.expand_path(root)
        expanded_path =
          if rel.start_with?(File::SEPARATOR) || (File::ALT_SEPARATOR && rel.start_with?(File::ALT_SEPARATOR))
            File.expand_path(rel)
          else
            File.expand_path(rel, expanded_root)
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

      if rel.start_with?(separator) || (alt && rel.start_with?(alt))
        root_prefix = root == separator ? separator : root + separator
        if rel == root
          relative_parts = []
        elsif rel.start_with?(root_prefix)
          relative_parts = rel[root_prefix.length..].split(regexp)
        else
          return true
        end
      else
        relative_parts = rel.split(regexp)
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
  end
end
