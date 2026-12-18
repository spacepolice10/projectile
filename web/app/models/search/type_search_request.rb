class Search::TypeSearchRequest
  CANDIDATE_LIMITS = 100
  MAXIMUM_TERM_NUMBER = 8
  MAXIMUM_TERM_LENGTH = 32
  MAXIMUM_CORRECTIONS = 16

  def self.call(user:, search_term:)
    new(user: user, search_term: search_term).call
  end

  def initialize(user:, search_term:)
    @user = user
    @term_list = Search::TermBuilder.term_list(search_term).map { |term| vocabulary_term(term) }
  end

  def call
    return Search::Record.none if @term_list.empty? || @term_list.size > MAXIMUM_TERM_NUMBER

    Search::Record.ensure_fts5_triggers!

    expressions = @term_list.map do |term|
      alternatives = [ "\"#{term}\"*" ]
      corrections(term).each { |word| alternatives << "\"#{word}\"" } if term.length.between?(3, MAXIMUM_TERM_LENGTH)
      "(#{alternatives.join(" OR ")})"
    end

    Search::Record.search_expression(user: @user, expression: expressions.join(" AND "), limits: CANDIDATE_LIMITS)
  end

  private
    # Match unicode61's Latin accent folding while preserving other scripts.
    def vocabulary_term(term)
      term.unicode_normalize(:nfd).gsub(/(\p{Latin})\p{M}+/, '\1').unicode_normalize(:nfc)
    end

    def corrections(term)
      patterns = edit_patterns(term)
      condition = patterns.map { "vocabulary.term GLOB ?" }.join(" OR ")
      sql = Search::Record.sanitize_sql_array([ correction_sql(condition), *patterns, @user.id, MAXIMUM_CORRECTIONS ])
      Search::Record.connection.select_values(sql)
    end

    def correction_sql(condition)
      <<~SQL
        SELECT vocabulary.term FROM search_vocabulary AS vocabulary
        WHERE (#{condition})
          AND EXISTS (
            SELECT 1 FROM search_records_fts5
            JOIN search_records ON search_records.id = search_records_fts5.rowid
            JOIN project_memberships ON project_memberships.project_id = search_records.project_id
            WHERE search_records_fts5 MATCH ('"' || vocabulary.term || '"')
              AND project_memberships.user_id = ?
          )
        LIMIT ?
      SQL
    end

    def edit_patterns(term)
      patterns = []
      term.length.times do |index|
        prefix = term[0...index]
        suffix = term[(index + 1)..]
        patterns << "#{prefix}?#{suffix}"
        patterns << "#{prefix}#{suffix}"
      end
      (0..term.length).each { |index| patterns << "#{term[0...index]}?#{term[index..]}" }
      (patterns + transpositions(term)).uniq
    end

    def transpositions(term)
      term.chars.each_cons(2).with_index.map do |(left, right), index|
        "#{term[0...index]}#{right}#{left}#{term[(index + 2)..]}"
      end
    end
end
