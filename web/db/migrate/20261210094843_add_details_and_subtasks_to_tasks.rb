class AddDetailsAndSubtasksToTasks < ActiveRecord::Migration[8.1]
  def change
    add_column :tasks, :deadline, :date

    create_table :tasklists do |t|
      t.references :task, null: false, foreign_key: true, index: { unique: true }
      t.timestamps
    end

    create_table :subtasks do |t|
      t.references :tasklist, null: false, foreign_key: true
      t.string :name, null: false
      t.boolean :completed, null: false, default: false
      t.timestamps
    end
  end
end
