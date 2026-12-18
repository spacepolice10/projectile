class Search::Selection < ApplicationRecord
  LIMIT = 10

  belongs_to :user
  belongs_to :searchable, polymorphic: true

  validates :selected_at, presence: true

  scope :ordered, -> { order(selected_at: :desc) }

  class << self
    def record!(user:, searchable:)
      transaction do
        selection = find_or_initialize_by(user: user, searchable: searchable)
        selection.update!(selected_at: Time.current)
        where(user: user).ordered.offset(LIMIT).delete_all
      end
    end

    def in_menu(user)
      joined_project_ids = Project.joined_by(user).pluck(:id).to_set
      selections = where(user: user).ordered.limit(LIMIT).to_a
      preload_searchables(selections)
      selections.select do |selection|
        selection.searchable.present? && joined_project_ids.include?(selection.searchable.search_project_id)
      end
    end

    private
      def preload_searchables(selections)
        selections.group_by(&:searchable_type).each do |type, type_selections|
          includes = type.safe_constantize&.search_preload || []
          association = includes.any? ? { searchable: includes } : :searchable

          ActiveRecord::Associations::Preloader.new(
            records: type_selections,
            associations: association
          ).call
        end
      end
  end
end
