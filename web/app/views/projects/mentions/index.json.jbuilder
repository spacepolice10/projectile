json.array! @users do |user|
  json.partial! "users/user", user: user
  json.sgid user.attachable_sgid
end
