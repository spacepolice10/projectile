json.id membership.id
json.role membership.role
json.user do
  json.partial! "users/user", user: membership.user
end
json.created_at membership.created_at
json.updated_at membership.updated_at
