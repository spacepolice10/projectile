class CreateRecordsAndTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :tasks do |t|
      t.boolean :completed, default: false, null: false

      t.timestamps
    end

    create_table :records do |t|
      t.references :project, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.references :recordable, polymorphic: true, null: false, index: { unique: true }

      t.timestamps
    end
  end
end
