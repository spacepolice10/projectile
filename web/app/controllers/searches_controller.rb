class SearchesController < ApplicationController
  def show
    @search_term = params[:search_term].to_s.strip
    @jumps = if @search_term.present? && !request.format.json?
      Search::JumpRequest.call(user: Current.user, search_term: @search_term)
    else
      []
    end
    @records = if @search_term.present?
      Search::GlobalRequest.call(user: Current.user, search_term: @search_term)
    else
      Search::Selection.in_menu(Current.user).filter_map(&:searchable)
    end
  end
end
