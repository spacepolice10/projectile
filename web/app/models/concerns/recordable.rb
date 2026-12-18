module Recordable
  extend ActiveSupport::Concern

  included do
    has_one :record, as: :recordable, touch: true, inverse_of: :recordable

    after_save :sync_record_search_index
  end

  private
    def sync_record_search_index
      record&.sync_search_index!
    end
end
