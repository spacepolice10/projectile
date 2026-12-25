class RemoveCustomLists < ActiveRecord::Migration[8.1]
  def change
    remove_reference :records, :list, foreign_key: true
    drop_table :lists do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.timestamps
    end
  end
end
