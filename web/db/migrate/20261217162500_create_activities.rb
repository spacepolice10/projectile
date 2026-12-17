class CreateActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :activities do |t|
      t.references :project, null: false, foreign_key: true
      t.references :creator, null: false, foreign_key: { to_table: :users }
      t.references :activityable, polymorphic: true, null: false
      t.string :action, null: false
      t.json :particulars, default: {}, null: false
      t.timestamps

      t.index [ :project_id, :created_at, :id ]
    end
  end
end
