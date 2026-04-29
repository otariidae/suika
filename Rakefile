# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rspec/core/rake_task'

require 'digest'
require 'fileutils'
require 'tmpdir'
require 'zlib'

RSpec::Core::RakeTask.new(:spec)

require 'rubocop/rake_task'

RuboCop::RakeTask.new

task default: %i[rubocop spec]

desc 'Build suika system dictionary from mecab-ipadic source'
task :dictionary do # rubocop:disable Metrics/BlockLength
  base_dir = "#{__dir__}/dict/mecab-ipadic-2.7.0-20070801"
  unless File.directory?(base_dir)
    puts "Download mecab-ipadic file and expand that under dict directory:  #{__dir__}/dict/mecab-ipadic-2.7.0-20070801"
    puts
    puts 'Example:'
    puts 'wget -O dict/mecab-ipadic.tgz https://drive.google.com/uc?export=download&id=0B4y35FiV1wh7MWVlSDBCSXZMTXM'
    puts 'cd dict'
    puts 'tar xzf mecab-ipadic.tgz'
    puts 'cd ../'
    next # exit
  end

  File.open("#{base_dir}/Reiwa.csv", 'w') do |f|
    f.puts('令和,1288,1288,5904,名詞,固有名詞,一般,*,*,*,令和,レイワ,レイワ')
  end

  unknowns = {}
  File.open("#{base_dir}/unk.def", encoding: 'EUC-JP') do |f|
    f.each_line do |line|
      row = line.chomp.encode('UTF-8').split(',')
      unknowns[row[0]] ||= []
      unknowns[row[0]] << [row[1].to_i, row[2].to_i, row[3].to_i, *row[4..-1]]
    end
  end

  dict = {}
  Dir.glob("#{base_dir}/*.csv").each do |filename|
    File.open(filename, encoding: 'EUC-JP') do |f|
      f.each_line do |line|
        row = line.chomp.encode('UTF-8').split(',')
        dict[row[0]] ||= []
        dict[row[0]] << [row[1].to_i, row[2].to_i, row[3].to_i, *row[4..-1]]
      end
    end
  end

  max_word_len = dict.keys.map(&:length).max

  concosts = nil
  File.open("#{base_dir}/matrix.def") do |f|
    n_entries = f.readline.chomp.split.map(&:to_i).first
    concosts = Array.new(n_entries) { Array.new(n_entries) }
    f.each_line do |line|
      row, col, cost = line.chomp.split.map(&:to_i)
      concosts[row][col] = cost
    end
  end

  ipadic = {
    dict: dict,
    max_word_len: max_word_len,
    unknowns: unknowns,
    concosts: concosts
  }

  Zlib::GzipWriter.open("#{__dir__}/dict/sysdic.gz", Zlib::BEST_SPEED) { |f| f.write(Marshal.dump(ipadic)) }

  puts 'The system dictionary has been successfully built:'
  puts "#{__dir__}/dict/sysdic.gz"
  puts Digest::SHA1.file("#{__dir__}/dict/sysdic.gz")
end

namespace :wasm do
  RUNTIME_VERSION = '2.9.3-2.9.4'
  RUNTIME_PACKAGE = "@ruby/4.0-wasm-wasi@#{RUNTIME_VERSION}"
  DIST_DIR = "#{__dir__}/dist"
  RUNTIME_WASM = "#{DIST_DIR}/ruby+stdlib.wasm"
  PACKED_WASM = "#{DIST_DIR}/suika.wasm"
  BROWSER_WASM = "#{__dir__}/examples/browser/suika.wasm"

  desc "Download prebuilt #{RUNTIME_PACKAGE} into dist/ruby+stdlib.wasm"
  task :fetch_runtime do
    if File.exist?(RUNTIME_WASM)
      puts "Already fetched: #{RUNTIME_WASM}"
      next
    end

    FileUtils.mkdir_p(DIST_DIR)
    Dir.mktmpdir do |tmpdir|
      sh "cd '#{tmpdir}' && npm pack '#{RUNTIME_PACKAGE}'"
      tarball = Dir.glob("#{tmpdir}/*.tgz").first
      raise 'npm pack did not produce a tarball' unless tarball

      sh "tar xzf '#{tarball}' -C '#{tmpdir}'"
      FileUtils.mv("#{tmpdir}/package/dist/ruby+stdlib.wasm", RUNTIME_WASM)
    end
    puts "Fetched: #{RUNTIME_WASM}"
  end

  desc 'Pack suika lib + dict into dist/suika.wasm via rbwasm'
  task pack: :fetch_runtime do
    sh "rbwasm pack '#{RUNTIME_WASM}' --dir '#{__dir__}/lib::/lib' --dir '#{__dir__}/dict::/dict' -o '#{PACKED_WASM}'"
    FileUtils.mkdir_p(File.dirname(BROWSER_WASM))
    FileUtils.cp(PACKED_WASM, BROWSER_WASM)
    puts "Packed: #{PACKED_WASM}"
    puts "Copied to: #{BROWSER_WASM}"
  end

  desc 'Build wasm artifacts (fetch_runtime + pack)'
  task build: %i[fetch_runtime pack]

  desc 'Serve examples/browser locally on http://localhost:8765'
  task :serve do
    puts 'Open http://localhost:8765 in your browser. Ctrl-C to stop.'
    sh "cd '#{__dir__}/examples/browser' && python3 -m http.server 8765"
  end

  desc 'Remove wasm build artifacts'
  task :clean do
    [RUNTIME_WASM, PACKED_WASM, BROWSER_WASM].each do |path|
      next unless File.exist?(path)

      File.delete(path)
      puts "Removed: #{path}"
    end
  end
end
