class AddDefaultProjectsAndOnboarding < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :name, :string
    add_column :users, :onboarding_finished_at, :datetime
    add_column :projects, :default, :boolean, default: false, null: false
    add_index :projects, :user_id, unique: true, where: '"default" = 1', name: "index_projects_on_default_owner"

    reversible do |direction|
      direction.up do
        execute <<~SQL
          INSERT INTO projects (user_id, name, "default", visibility, created_at, updated_at)
          SELECT id, 'Личное', 1, 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM users
        SQL
        execute <<~SQL
          INSERT INTO project_memberships (project_id, user_id, role, created_at, updated_at)
          SELECT id, user_id, 3, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM projects WHERE "default" = 1
        SQL
      end
    end
  end
end
