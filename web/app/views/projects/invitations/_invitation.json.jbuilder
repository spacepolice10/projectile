json.id invitation.id
json.email_address invitation.email_address
json.role invitation.role
json.inviter do
  json.partial! "users/user", user: invitation.inviter
end
json.created_at invitation.created_at
json.url invitation_url(invitation.code)
