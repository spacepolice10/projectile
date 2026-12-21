class MakeListsTasksOnly < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE records
      SET list_id = NULL
      WHERE list_id IS NOT NULL AND recordable_type != 'Task'
    SQL

    execute <<~SQL
      DELETE FROM lists
      WHERE content_type != 'task'
    SQL

    remove_column :lists, :content_type, :string
  end

  def down
    add_column :lists, :content_type, :string, default: "task", null: false
  end
end
