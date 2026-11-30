require "test_helper"

class JsonApiCollaborationAndProfileTest < ActionDispatch::IntegrationTest
  setup do
    @creator = users(:one)
    @invitee = users(:two)
    @creator_headers = bearer_headers(@creator)
    @invitee_headers = bearer_headers(@invitee)
  end

  test "profile read and update over JSON" do
    get profile_path, headers: @creator_headers
    assert_response :ok
    assert_equal @creator.email_address, response.parsed_body["email_address"]
    assert_equal @creator.name, response.parsed_body["name"]
    assert_equal true, response.parsed_body["onboarding_finished"]

    patch profile_path,
      params: { user: { name: "Alex Updated" } },
      headers: @creator_headers,
      as: :json
    assert_response :ok
    assert_equal "Alex Updated", response.parsed_body["name"]

    patch profile_path,
      params: { user: { name: "" } },
      headers: @creator_headers,
      as: :json
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body["name"], :present?
  end

  test "invitation, acceptance, people listing, role update, and removal over JSON" do
    project = @creator.projects.create!(name: "Collab", visibility: :private)

    post project_invitations_path(project),
      params: { project_invitation: { email_address: @invitee.email_address, role: "contributor" } },
      headers: @creator_headers,
      as: :json
    assert_response :created
    invitation = response.parsed_body
    assert_equal @invitee.email_address, invitation["email_address"]
    assert_equal "contributor", invitation["role"]

    get project_invitations_path(project), headers: @creator_headers
    assert_response :ok
    assert_equal [ invitation["id"] ], response.parsed_body.map { |i| i["id"] }

    code = ProjectInvitation.find(invitation["id"]).code

    get invitation_path(code), headers: @invitee_headers
    assert_response :ok
    assert_equal project.id, response.parsed_body.dig("project", "id")
    assert_equal false, response.parsed_body["accepted"]

    post invitation_acceptance_path(code), headers: @creator_headers, as: :json
    assert_response :unprocessable_entity
    assert_predicate response.parsed_body["error"], :present?

    post invitation_acceptance_path(code), headers: @invitee_headers, as: :json
    assert_response :ok
    assert_equal project.id, response.parsed_body["id"]
    assert_equal "contributor", response.parsed_body["role"]

    get project_people_path(project), headers: @invitee_headers
    assert_response :ok
    assert_equal 2, response.parsed_body.size
    assert response.parsed_body.all? { |m| m.dig("user", "email_address").nil? }

    invitee_membership = response.parsed_body.find { |m| m.dig("user", "id") == @invitee.id }

    patch project_membership_path(project, invitee_membership["id"]),
      params: { role: "follower" },
      headers: @creator_headers,
      as: :json
    assert_response :ok
    assert_equal "follower", response.parsed_body["role"]

    delete project_membership_path(project, invitee_membership["id"]), headers: @creator_headers
    assert_response :no_content

    get project_people_path(project), headers: @invitee_headers
    assert_response :not_found
  end

  test "following and unfollowing a public project over JSON" do
    project = @creator.projects.create!(name: "Open", visibility: :public)

    post project_following_path(project), headers: @invitee_headers, as: :json
    assert_response :created
    assert_equal "follower", response.parsed_body["role"]
    assert_equal @invitee.id, response.parsed_body.dig("user", "id")

    delete project_following_path(project), headers: @invitee_headers
    assert_response :no_content
  end

  private
    def bearer_headers(user)
      code = user.access_codes.create!(description: "Test CLI")
      {
        "Accept" => "application/json",
        "Authorization" => "Bearer #{code.code}"
      }
    end
end
