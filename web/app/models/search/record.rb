class Search::Record < ApplicationRecord
  SEARCH_CONTENT_SIZE = 32.kilobytes

  belongs_to :project
  belongs_to :searchable, polymorphic: true

  validates :project_id, :searchable_type, :searchable_id, presence: true

  scope :visible_to, ->(user) { where(project_id: Project.joined_by(user).select(:id)) }

  class << self
    def search(user:, search_term:, limits: 50)
      Sqlite.search(user: user, search_term: search_term, limits: limits)
    end

    def search_expression(user:, expression:, limits: 50)
      Sqlite.search_expression(user: user, expression: expression, limits: limits)
    end

    def matching(expression) = Sqlite.matching(expression)
    def ensure_fts5_triggers! = Sqlite.ensure_fts5_triggers!
    def install_fts5_triggers! = Sqlite.install_fts5_triggers!
    def rebuild_fts5_index! = Sqlite.rebuild_fts5_index!
    def fts5_trigger_installed? = Sqlite.fts5_trigger_installed?

    def upsert!(attributes)
      upsert(
        attributes,
        unique_by: %i[ searchable_type searchable_id ]
      )
    end
  end
end
