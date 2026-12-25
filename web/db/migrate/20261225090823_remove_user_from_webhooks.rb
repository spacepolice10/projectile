class RemoveUserFromWebhooks < ActiveRecord::Migration[8.1]
  def change
    remove_reference :webhooks, :user, foreign_key: true
  end
end
