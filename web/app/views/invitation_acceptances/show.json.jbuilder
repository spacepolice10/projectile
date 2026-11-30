json.code @invitation.code
json.email_address @invitation.email_address
json.role @invitation.role
json.accepted @invitation.accepted?
json.project do
  json.id @invitation.project.id
  json.name @invitation.project.name
  json.url project_url(@invitation.project)
end
json.inviter do
  json.partial! "users/user", user: @invitation.inviter
end
