module Searches
  class SelectionsController < ApplicationController
    def create
      searchable = find_searchable!(params.require(:searchable_type), params.require(:searchable_id))

      Search::Selection.record!(user: Current.user, searchable: searchable)

      head :no_content
    rescue ActiveRecord::RecordNotFound
      head :not_found
    end

    private
      def find_searchable!(type, id)
        Rails.application.eager_load! if Searchable.searchable_models.empty?
        model = Searchable.searchable_models.find { |candidate| candidate.name == type }
        raise ActiveRecord::RecordNotFound unless model

        searchable = model.find(id)
        unless Project.joined_by(Current.user).exists?(id: searchable.search_project_id)
          raise ActiveRecord::RecordNotFound
        end

        searchable
      end
  end
end
