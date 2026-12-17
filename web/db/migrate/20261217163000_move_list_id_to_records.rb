class MoveListIdToRecords < ActiveRecord::Migration[8.1]
  def up
    add_reference :records, :list, foreign_key: true

    execute <<~SQL
      UPDATE records SET list_id = (
        SELECT tasks.list_id FROM tasks WHERE tasks.id = records.recordable_id
      ) WHERE records.recordable_type = 'Task'
    SQL

    execute <<~SQL
      UPDATE records SET list_id = (
        SELECT notes.list_id FROM notes WHERE notes.id = records.recordable_id
      ) WHERE records.recordable_type = 'Note'
    SQL

    remove_reference :tasks, :list, foreign_key: true
    remove_reference :notes, :list, foreign_key: true
    remove_check_constraint :lists, name: "lists_content_type_check"
  end

  def down
    add_check_constraint :lists, "content_type IN ('task', 'note')", name: "lists_content_type_check"
    add_reference :tasks, :list, foreign_key: true
    add_reference :notes, :list, foreign_key: true

    execute <<~SQL
      UPDATE tasks SET list_id = (
        SELECT records.list_id FROM records
        WHERE records.recordable_type = 'Task' AND records.recordable_id = tasks.id
      )
    SQL

    execute <<~SQL
      UPDATE notes SET list_id = (
        SELECT records.list_id FROM records
        WHERE records.recordable_type = 'Note' AND records.recordable_id = notes.id
      )
    SQL

    remove_reference :records, :list, foreign_key: true
  end
end
