module ApplicationHelper
  def highlight_search_result(text, search_term)
    Search::Highlight.call(ERB::Util.html_escape(text.to_s), search_term)
  end
end
