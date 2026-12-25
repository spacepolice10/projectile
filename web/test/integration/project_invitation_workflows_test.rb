require "test_helper"

class ProjectInvitationWorkflowsTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  test "a creator invites by email and the address stays pending until accepted" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workshop")
    sign_in_as(owner)

    get project_path(project)
    assert_select ".project-sidebar a[href=?]", new_project_invitation_path(project), count: 0
    assert_select ".project-navigation-actions a[href=?]", project_people_path(project), text: "People"
    assert_select "input[value=?]", "Add member", count: 0

    get project_people_path(project)
    assert_response :success
    assert_select ".project-content a[href=?]", new_project_invitation_path(project), text: "Invite"

    get project_invitations_path(project)
    assert_response :success
    assert_select "[data-tabs] a[aria-current='page']", text: /Pending/
    assert_select "p", text: "No pending invitations."

    get new_project_invitation_path(project)
    assert_response :success
    assert_select ".project-navigation-actions a[href=?][aria-current='page']", project_people_path(project), text: "People"
    assert_select "h1", "Invite someone"
    assert_select "header.page-header a[href=?][aria-label=?]", project_people_path(project), "Back to people"
    assert_select "input[type=email][name=?]", "project_invitation[email_address]"
    assert_select "select[name=?]", "project_invitation[role]" do
      assert_select "option", "Viewer"
      assert_select "option", "Follower"
      assert_select "option", "Contributor"
    end
    assert_select "input[type=submit][value=?]", "Send invitation"

    assert_no_difference [ "User.count", "ProjectMembership.count" ] do
      assert_difference "ProjectInvitation.count", 1 do
        @mail = deliver_invitation(project, email_address: " Person@Example.com ", role: "contributor")
      end
    end
    invitation = project.project_invitations.pending.sole
    assert_equal "person@example.com", invitation.email_address
    assert invitation.contributor?
    assert_equal owner, invitation.inviter
    assert_nil invitation.accepted_at
    assert_redirected_to project_invitations_path(project)
    follow_redirect!
    assert_select "[role=status]", text: "Invitation sent."
    assert_select "li", text: /person@example.com/
    assert_select "button", text: "Revoke"

    assert_equal [ "person@example.com" ], @mail.to
    assert_equal "Invitation to Workshop", @mail.subject
    assert_includes @mail.text_part.body.decoded, "/invitations/#{invitation.code}"
    assert_includes @mail.text_part.body.decoded, "contributor"

    assert_no_difference "ProjectInvitation.count" do
      assert_no_enqueued_jobs do
        post project_invitations_path(project), params: invitation_params(" person@example.com ", "viewer")
      end
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /already has a pending invitation/

    assert_no_enqueued_jobs do
      post project_invitations_path(project), params: invitation_params("not-an-email", "follower")
    end
    assert_response :unprocessable_entity

    assert_no_enqueued_jobs do
      post project_invitations_path(project), params: invitation_params(owner.email_address, "follower")
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /is already a member of this project/

    project.project_memberships.create!(user: users(:two), role: :viewer)
    assert_no_enqueued_jobs do
      post project_invitations_path(project), params: invitation_params(users(:two).email_address, "contributor")
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /is already a member of this project/

    assert_no_difference "ProjectInvitation.count" do
      post project_invitations_path(project), params: invitation_params("another@example.com", "creator")
    end
    assert_response :bad_request
  end

  test "only the creator of a non-personal project can invite or revoke" do
    owner = users(:one)
    other = users(:two)
    project = owner.projects.create!(name: "Shared", visibility: :public)
    project.project_memberships.create!(user: other, role: :follower)
    invitation = project.project_invitations.create!(inviter: owner, email_address: "pending@example.com", role: :viewer)

    sign_in_as(other)
    get project_path(project)
    assert_select "a", text: "Invite", count: 0
    get new_project_invitation_path(project)
    assert_response :forbidden
    post project_invitations_path(project), params: invitation_params("stranger@example.com", "contributor")
    assert_response :forbidden
    delete project_invitation_path(project, invitation)
    assert_response :forbidden
    assert ProjectInvitation.exists?(invitation.id)

    personal = owner.ensure_personal_project!
    sign_in_as(owner)
    get project_path(personal)
    assert_select "a[href=?]", edit_project_path(personal), text: "Settings"
    assert_select "a", text: "Invite", count: 0
    get new_project_invitation_path(personal)
    assert_response :not_found
    get project_people_path(personal)
    assert_response :not_found
    post project_invitations_path(personal), params: invitation_params(other.email_address, "contributor")
    assert_response :not_found
    assert_not personal.project_memberships.exists?(user: other)
  end

  test "a new address accepts after sign-in and onboarding, once" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workshop")
    sign_in_as(owner)
    deliver_invitation(project, email_address: "new@example.com", role: "contributor")
    invitation_code = project.project_invitations.pending.sole.code
    sign_out

    assert_no_difference [ "User.count", "Project.count", "ProjectMembership.count" ] do
      get invitation_path(invitation_code)
      assert_redirected_to new_authentication_path
      @code = request_code_for("new@example.com")
      post authentication_confirmation_path, params: { code: "invalid" }
    end
    assert_not Human.exists?(email_address: "new@example.com")

    assert_difference [ "User.count", "Human.count", "Project.count", "ProjectMembership.count" ], 1 do
      post authentication_confirmation_path, params: { code: @code }
    end
    user = Human.find_by!(email_address: "new@example.com").user
    assert_redirected_to onboarding_path
    follow_redirect!
    patch onboarding_path, params: { user: { name: "New" } }
    assert_redirected_to invitation_path(invitation_code)
    follow_redirect!
    assert_select "h1", "Workshop"
    assert_select "p", text: "Contributor"
    assert_select "button", text: "Accept invitation"
    assert_not project.project_memberships.exists?(user: user)

    assert_difference -> { project.project_memberships.count }, 1 do
      post invitation_acceptance_path(invitation_code)
    end
    assert_redirected_to project_path(project)
    follow_redirect!
    assert_select "[role=status]", text: "You joined Workshop."
    membership = project.project_memberships.find_by!(user: user)
    assert membership.contributor?
    assert project.project_invitations.find_by!(code: invitation_code).accepted_at.present?

    assert_no_difference "ProjectMembership.count" do
      post invitation_acceptance_path(invitation_code)
    end
    assert_redirected_to project_path(project)
    get invitation_path(invitation_code)
    assert_select "a[href=?]", project_path(project), text: "Open project"
    assert_select "p", text: /already joined/
  end

  test "an existing user accepts, a different user cannot, and revoke removes the link" do
    owner = users(:one)
    member = users(:two)
    outsider = User.create!(name: "Outsider", identity: Human.create!(email_address: "outsider@example.com", onboarding_finished_at: Time.current))
    project = owner.projects.create!(name: "Open workshop", visibility: :public)
    sign_in_as(owner)
    deliver_invitation(project, email_address: member.email_address, role: "contributor")
    invitation = project.project_invitations.pending.sole

    sign_in_as(outsider)
    get invitation_path(invitation.code)
    assert_response :success
    assert_select "p", text: "This invitation was sent to #{member.email_address}."
    assert_no_difference "ProjectMembership.count" do
      post invitation_acceptance_path(invitation.code)
    end
    assert_response :unprocessable_entity
    assert_nil invitation.reload.accepted_at
    get invitation_path(invitation.code)
    assert_response :success

    sign_in_as(member)
    post project_following_path(project)
    assert project.project_memberships.find_by!(user: member).follower?
    assert_no_difference "ProjectMembership.count" do
      post invitation_acceptance_path(invitation.code)
    end
    assert_redirected_to project_path(project)
    assert project.project_memberships.find_by!(user: member).contributor?
    assert invitation.reload.accepted_at.present?

    sign_in_as(owner)
    deliver_invitation(project, email_address: "later@example.com", role: "viewer")
    pending = project.project_invitations.pending.sole
    delete project_invitation_path(project, pending)
    assert_redirected_to project_invitations_path(project)
    follow_redirect!
    assert_select "[role=status]", text: "Invitation revoked."
    assert_not ProjectInvitation.exists?(pending.id)

    sign_in_as(member)
    get invitation_path(pending.code)
    assert_response :not_found
    assert_not project.project_memberships
      .joins(:user)
      .joins("INNER JOIN humans ON users.identity_type = 'Human' AND users.identity_id = humans.id")
      .exists?(humans: { email_address: "later@example.com" })
  end

  private
    def invitation_params(email_address, role)
      { project_invitation: { email_address: email_address, role: role } }
    end

    def deliver_invitation(project, email_address:, role:)
      mail = capture_emails do
        perform_enqueued_jobs(only: ActionMailer::MailDeliveryJob) do
          post project_invitations_path(project), params: invitation_params(email_address, role)
        end
      end.sole
      mail
    end

    def request_code_for(email_address)
      mail = capture_emails do
        perform_enqueued_jobs(only: SendAuthCodeJob) do
          post authentication_path, params: { email_address: email_address }
        end
      end.sole
      assert_redirected_to new_authentication_confirmation_path
      mail.text_part.body.decoded.match(/is ([A-Z0-9]{6})\./)[1]
    end
end
