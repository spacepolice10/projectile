class AddDefaultProjectsAndOnboarding < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :name, :string
    add_column :users, :onboarding_finished_at, :datetime
    add_column :projects, :default, :boolean, default: false, null: false
    add_index :projects, :user_id, unique: true, where: '"default" = 1', name: "index_projects_on_default_owner"

  end
end
