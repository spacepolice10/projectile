module Search::TermBuilder
  extend self

  def build(search_term)
    terms = term_list(search_term)
    return if terms.empty?

    terms.map { |term| "\"#{term}\"*" }.join(" AND ")
  end

  def term_list(search_term)
    normalize(search_term).filter_map { |term| escape(term).presence }
  end

  def normalize(search_term)
    search_term.to_s.downcase.gsub(/[^\p{L}\p{N}\s"]/u, " ").split(/\s+/).grep(/\S/)
  end

  private
    def escape(term)
      term.delete('"')
    end
end
