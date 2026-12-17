module Checksumdir
  class CLI
    def self.run(argv)
      new(argv).run
    end

    def initialize(argv)
      @argv = argv.dup
    end

    def run
      if @argv.empty? || @argv.include?("--help") || @argv.include?("-h")
        print_help
        return 0
      end
      case @argv.first
      when "gen" then cmd_gen(@argv[1..])
      when "verify" then cmd_verify(@argv[1..])
      when "--version", "-v" then puts Checksumdir::VERSION; 0
      else
        STDERR.puts "Unknown command: #{@argv.first}"
        print_help
        2
      end
    rescue OptionParser::ParseError, ArgumentError => e
      STDERR.puts "error: #{e.message}"
      2
    rescue => e
      STDERR.puts "error: #{e.message}"
      1
    end

    private

    def cmd_gen(args)
      args = args.dup
      opts = { algorithm: "sha256", ignores: [], output: nil }
      parser = OptionParser.new do |o|
        o.banner = "Usage: checksumdir gen [DIR] [options]"
        o.on("-a", "--algorithm NAME", "hash algorithm (default sha256)") { |v| opts[:algorithm] = v }
        o.on("-i", "--ignore PATTERN", "ignore glob (repeatable)") { |v| opts[:ignores] << v }
        o.on("-o", "--output FILE", "write manifest to FILE") { |v| opts[:output] = v }
      end
      parser.parse!(args)
      dir = args.shift || "."
      raise ArgumentError, "unexpected arguments: #{args.join(" ")}" unless args.empty?
      raise ArgumentError, "not a directory: #{dir}" unless File.directory?(dir)
      Hasher.validate_algorithm!(opts[:algorithm])
      entries = Manifest.generate(dir, ignores: opts[:ignores], algorithm: opts[:algorithm])
      text = Manifest.format(entries)
      if opts[:output]
        File.write(opts[:output], text)
      else
        print text
      end
      0
    end

    def cmd_verify(args)
      args = args.dup
      opts = { algorithm: "sha256", ignores: [], strict: false }
      parser = OptionParser.new do |o|
        o.banner = "Usage: checksumdir verify MANIFEST [DIR] [options]"
        o.on("-a", "--algorithm NAME", "hash algorithm (default sha256)") { |v| opts[:algorithm] = v }
        o.on("-i", "--ignore PATTERN", "ignore glob (repeatable)") { |v| opts[:ignores] << v }
        o.on("-s", "--strict", "report files not listed in manifest") { opts[:strict] = true }
      end
      parser.parse!(args)
      manifest_path = args.shift
      dir = args.shift || "."
      raise ArgumentError, "unexpected arguments: #{args.join(" ")}" unless args.empty?
      unless manifest_path && File.exist?(manifest_path)
        STDERR.puts "manifest file required and must exist"
        return 2
      end
      raise ArgumentError, "not a directory: #{dir}" unless File.directory?(dir)
      Hasher.validate_algorithm!(opts[:algorithm])
      entries = Manifest.parse(File.read(manifest_path))
      results = Manifest.verify(entries, dir, algorithm: opts[:algorithm])
      ok = true
      results.each do |r|
        case r[:status]
        when :ok then puts "OK       #{r[:entry].path}"
        when :missing then (puts "MISSING  #{r[:entry].path}"; ok = false)
        when :mismatch then (puts "FAILED   #{r[:entry].path} (expected #{r[:entry].hash}, got #{r[:actual]})"; ok = false)
        when :invalid then (puts "INVALID  #{r[:entry].path}"; ok = false)
        end
      end
      if opts[:strict]
        actual_entries = Manifest.generate(dir, ignores: opts[:ignores], algorithm: opts[:algorithm])
        actual_paths = actual_entries.map(&:path).to_set
        manifest_paths = entries.select { |e| Manifest.safe_path?(e.path) }.map(&:path).to_set
        (actual_paths - manifest_paths).sort.each do |x|
          puts "EXTRA    #{x}"
          ok = false
        end
      end
      total_ok = results.count { |r| r[:status] == :ok }
      puts "#{total_ok}/#{results.size} ok"
      ok ? 0 : 1
    end

    def print_help
      puts <<~HELP
        checksumdir - generate and verify directory checksum manifests

        Usage:
          checksumdir gen [DIR] [options]
          checksumdir verify MANIFEST [DIR] [options]

        Commands:
          gen      Generate a manifest for DIR (default: .)
          verify   Verify MANIFEST against DIR (default: .)

        Options:
          -a, --algorithm NAME   hash algorithm (default: sha256)
          -i, --ignore PATTERN   ignore glob (repeatable)
          -o, --output FILE      write manifest to FILE (gen only)
          -s, --strict           report extra files (verify only)
          -h, --help             show this help
          -v, --version          show version
      HELP
    end

    def validate_algorithm!(name)
      Hasher.validate_algorithm!(name)
    end
  end
end
