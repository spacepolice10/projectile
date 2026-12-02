class CreateActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :activities do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :record, null: true, foreign_key: { on_delete: :nullify }
      t.references :creator, null: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :action, null: false
      t.string :record_name, null: false
      t.string :creator_name, null: false
      t.json :particulars, null: false, default: {}

      t.timestamps
      t.index [ :project_id, :id ]
    end
  end
end
