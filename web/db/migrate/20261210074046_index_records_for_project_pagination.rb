class IndexRecordsForProjectPagination < ActiveRecord::Migration[8.1]
  def change
    add_index :records, %i[ project_id recordable_type created_at id ], name: "index_records_for_project_pagination"
  end
end
