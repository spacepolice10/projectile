json.id @user.id
json.name @user.name
json.email_address @user.email_address
json.avatar_url user_avatar_url(@user)
json.onboarding_finished @user.onboarding_finished?
json.created_at @user.created_at
json.updated_at @user.updated_at
