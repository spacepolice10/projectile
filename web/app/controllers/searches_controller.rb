class SearchesController < ApplicationController
  def show
    @search_term = params[:search_term].to_s.strip
    @records = if @search_term.present?
      Search::GlobalRequest.call(user: Current.user, search_term: @search_term)
    else
      Search::Selection.in_menu(Current.user).filter_map(&:searchable)
    end
  end
end
