json.extract! webhook, :id, :name, :project_id, :code_prefix, :active, :created_at, :updated_at
json.url project_webhook_url(@project, webhook)
json.creator do
  json.partial! "users/user", user: webhook.user
end
