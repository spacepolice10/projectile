class RenameProjectInvitationTokenToCode < ActiveRecord::Migration[8.1]
  def change
    remove_index :project_invitations, name: "index_project_invitations_on_token"
    rename_column :project_invitations, :token, :code
    add_index :project_invitations, :code, unique: true
  end
end
