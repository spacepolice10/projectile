class MoveProjectDescriptionToText < ActiveRecord::Migration[8.1]
  def up
    add_column :projects, :description, :text

    rows = select_all(<<~SQL.squish)
      SELECT id, record_id, body
      FROM action_text_rich_texts
      WHERE record_type = 'Project' AND name = 'description'
    SQL

    rows.each do |row|
      plain_text = ActionText::Content.new(row["body"]).to_plain_text.presence
      next unless plain_text

      execute ActiveRecord::Base.sanitize_sql_array([
        "UPDATE projects SET description = ? WHERE id = ?",
        plain_text,
        row["record_id"]
      ])
    end

    execute "DELETE FROM action_text_rich_texts WHERE record_type = 'Project' AND name = 'description'"
  end

  def down
    remove_column :projects, :description
  end
end
