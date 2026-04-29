# frozen_string_literal: true

require 'digest'
require 'zlib'

module Suika
  # Tagger is a class that tokenizes Japanese text.
  #
  # @example
  #   require 'suika'
  #
  #   tagger = Suika::Tagger.new
  #   tagger.parse('すもももももももものうち').each { |token| puts token }
  #
  #   # すもも  名詞,一般,*,*,*,*,すもも,スモモ,スモモ
  #   # も      助詞,係助詞,*,*,*,*,も,モ,モ
  #   # もも    名詞,一般,*,*,*,*,もも,モモ,モモ
  #   # も      助詞,係助詞,*,*,*,*,も,モ,モ
  #   # もも    名詞,一般,*,*,*,*,もも,モモ,モモ
  #   # の      助詞,連体化,*,*,*,*,の,ノ,ノ
  #   # うち    名詞,非自立,副詞可能,*,*,*,うち,ウチ,ウチ
  #
  class Tagger
    # Create a new tagger by loading the built-in binary dictionary.
    def initialize
      raise IOError, 'SHA1 digest of dictionary file does not match.' unless Digest::SHA1.file(DICTIONARY_PATH).to_s == DICTIONARY_KEY

      @sysdic = Marshal.load(Zlib::GzipReader.open(DICTIONARY_PATH, &:read))
    end

    # Parse the given sentence.
    # @param sentence [String] Japanese text to be parsed.
    # @return [Array<String>]
    def parse(sentence) # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
      lattice = Lattice.new(sentence.length)
      start = 0
      terminal = sentence.length

      while start < terminal
        step = terminal - start

        max_len = [max_word_len, terminal - start].min
        min_match_len = INT_MAX
        1.upto(max_len) do |len|
          word = sentence[start, len]
          entries = dict[word]
          next unless entries

          entries.each do |el|
            lattice.insert(start, start + len, word, false, el[0], el[1], el[2], el[3..-1])
          end
          min_match_len = len if len < min_match_len
        end
        step = min_match_len if min_match_len != INT_MAX

        word = sentence[start] || ''
        char_cate = CharDef.char_category(sentence[start] || '')
        char_type = CharDef.char_type(sentence[start] || '')
        if char_cate[:invoke]
          unk_terminal = start + (char_cate[:group] ? CharDef::MAX_GROUPING_SIZE : char_cate[:length])
          unk_terminal = terminal if terminal < unk_terminal
          pos = start + 1
          while pos < unk_terminal && char_type == CharDef.char_type(sentence[pos] || '')
            word << (sentence[pos] || '')
            pos += 1
          end
        end
        unknowns[char_type].each do |el|
          lattice.insert(start, start + word.length, word, true,
                         el[0].to_i, el[1].to_i, el[2].to_i, el[3..-1])
        end
        step = word.length if word.length < step

        start += step
      end

      viterbi(lattice)
    end

    def inspect
      to_s
    end

    private

    DICTIONARY_PATH = File.expand_path('../../dict/sysdic.gz', __dir__)
    DICTIONARY_KEY = '666834cc79a7643018d3302923137152c69e1bc1'
    INT_MAX = 2**(([42].pack('i').size * 16) - 2) - 1

    private_constant :DICTIONARY_PATH, :DICTIONARY_KEY, :INT_MAX

    def dict
      @sysdic[:dict]
    end

    def max_word_len
      @sysdic[:max_word_len]
    end

    def unknowns
      @sysdic[:unknowns]
    end

    def connect_cost(r_id, l_id)
      @sysdic[:concosts][r_id][l_id]
    end

    def viterbi(lattice)
      bos = lattice.end_nodes[0][0]
      bos.min_cost = 0
      bos.min_prev = nil

      (lattice.length + 1).times do |n|
        lattice.begin_nodes[n].each do |rnode|
          rnode.min_cost = INT_MAX
          rnode.min_prev = nil
          lattice.end_nodes[n].each do |lnode|
            cost = lnode.min_cost + connect_cost(lnode.right_id, rnode.left_id) + rnode.cost
            if cost < rnode.min_cost
              rnode.min_cost = cost
              rnode.min_prev = lnode
            end
          end
        end
      end

      eos = lattice.begin_nodes[-1][0]
      prev_node = eos.min_prev
      res = []
      until prev_node.nil?
        res.push("#{prev_node.surface}\t#{prev_node.attrs.join(',')}") if prev_node.surface != 'BOS' && prev_node.surface != 'EOS'
        prev_node = prev_node.min_prev
      end

      res.reverse
    end
  end
end
