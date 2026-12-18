class Search::Highlight
  class << self
    def call(html, search_term)
      term_list = Search::TermBuilder.term_list(search_term)
      return html if term_list.empty?

      pattern = pattern_of(term_list)
      fragment = Loofah.html5_fragment(html.to_s)
      changed = false

      fragment.xpath(".//text()").to_a.each do |node|
        next if node.content.blank?
        next unless node.content.match?(pattern)
        next if node.ancestors.any? { |ancestor| ancestor.element? && ancestor.name.in?(%w[ mark script style ]) }

        node.replace(marked(node.content, pattern))
        changed = true
      end

      changed ? fragment.to_html.html_safe : html
    end

    private
      def pattern_of(term_list)
        alternation = term_list.sort_by { |term| -term.length }.map { |term| Regexp.escape(term) }.join("|")
        /(?<![\p{L}\p{N}])(?:#{alternation})[\p{L}\p{N}]*/i
      end

      def marked(text, pattern)
        cursor = 0
        pieces = +""

        text.scan(pattern) do
          match = Regexp.last_match
          pieces << ERB::Util.html_escape(text[cursor...match.begin(0)])
          pieces << "<mark>#{ERB::Util.html_escape(match[0])}</mark>"
          cursor = match.end(0)
        end

        pieces << ERB::Util.html_escape(text[cursor..])
        pieces
      end
  end
end
