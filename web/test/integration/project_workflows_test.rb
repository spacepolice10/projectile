require "test_helper"
require "base64"

class ProjectWorkflowsTest < ActionDispatch::IntegrationTest
  test "a personal project follows the owner profile and neither owner nor another user can delete it" do
    owner = User.create!(name: "Owner", identity: Human.create!(email_address: "owner@example.com", onboarding_finished_at: Time.current))
    project = owner.ensure_personal_project!
    other = users(:two)
    sign_in_as owner

    assert project.personal?
    assert_equal "Owner", project.name

    get project_path(project)
    assert_response :success
    assert_select "button", text: "Delete project", count: 0

    get edit_project_path(project)
    assert_response :success
    assert_select "input[name='project[name]']", count: 0
    assert_select "input[name='project[avatar]']", count: 0
    assert_select "a[href=?]", edit_profile_path

    patch project_path(project), params: { project: { name: "My tasks", personal: false, description: "Personal space" } }
    assert_redirected_to project_path(project)
    assert Project.find(project.id).personal?
    assert_equal "Owner", project.reload.name
    assert_equal "Personal space", project.description

    delete project_avatar_path(project)
    assert_response :not_found

    image = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jr1sAAAAASUVORK5CYII=")
    upload = Rack::Test::UploadedFile.new(StringIO.new(image), "image/png", original_filename: "avatar.png")
    patch profile_path, params: { user: { avatar: upload } }
    assert_redirected_to edit_profile_path
    get project_avatar_path(project)
    assert_response :success
    assert_equal "image/webp", response.media_type

    post project_tasks_path(project), params: { task: { body: "Keep this task" } }
    record = project.records.sole
    assert_redirected_to project_task_path(project, record)
    assert_no_difference [ "Project.count", "Record.count", "Task.count", "ProjectMembership.count" ] do
      delete project_path(project)
      assert_response :forbidden
      assert_not project.reload.destroy
    end
    assert_equal "Owner", project.reload.name
    assert_equal "Keep this task", record.reload.task.body.to_plain_text

    sign_in_as other
    get project_path(project)
    assert_response :not_found
    get project_tasks_path(project)
    assert_response :not_found
    delete project_path(project)
    assert_response :not_found

    sign_in_as owner
    ordinary = owner.projects.create!(name: "Personal")
    delete project_path(ordinary)
    assert_redirected_to projects_path
    assert_not Project.exists?(ordinary.id)
    assert Project.exists?(project.id)
    assert Record.exists?(record.id)
  end

  test "a public personal project cannot accept collaborators" do
    owner = users(:one)
    other = users(:two)
    project = owner.ensure_personal_project!
    sign_in_as owner
    patch project_path(project), params: { project: { visibility: "public" } }
    assert_redirected_to project_path(project)
    post project_invitations_path(project), params: { project_invitation: { email_address: other.email_address, role: "contributor" } }
    assert_response :not_found
    assert_not project.project_memberships.build(user: other).valid?

    sign_in_as other
    get project_path(project)
    assert_response :success
    assert_select "button", text: "Join project", count: 0
    post project_following_path(project)
    assert_response :not_found
    get project_tasks_path(project)
    assert_response :forbidden
    assert_equal 1, project.project_memberships.count
  end

  test "a public follower retains private access until leaving, without being able to manage the project" do
    owner = users(:one)
    follower = users(:two)

    sign_in_as(owner)
    image = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jr1sAAAAASUVORK5CYII=")
    upload = Rack::Test::UploadedFile.new(StringIO.new(image), "image/png", original_filename: "avatar.png")
    post projects_path, params: { project: {
      name: "Workspace", description: "Project description", avatar: upload, visibility: "public", user_id: follower.id
    } }
    project = owner.projects.find_by!(name: "Workspace")
    assert_redirected_to project_path(project)
    creator = project.project_memberships.find_by!(user: owner)
    assert creator.creator?
    assert_includes Project.created_by(owner), project

    sign_out
    get project_path(project)
    assert_redirected_to new_authentication_path

    sign_in_as(follower)
    get project_path(project)
    assert_response :success
    assert_nil project.project_memberships.find_by(user: follower)
    assert_not_includes Project.joined_by(follower), project
    assert_select "h1", text: "Workspace"
    assert_select "img[src=?]", project_avatar_path(project)
    assert_select "button", text: "Join project"
    assert_not_includes response.body, "Project description"
    assert_select "#posts", count: 0

    2.times { post project_following_path(project), params: { role: "creator" } }
    membership = project.project_memberships.find_by!(user: follower)
    assert membership.follower?
    assert_equal 1, project.project_memberships.where(user: follower).count
    assert_includes Project.followed_by(follower), project
    assert_includes follower.joined_projects, project
    get project_path(project)
    assert_response :success
    assert_select "button", text: "Join project", count: 0
    assert_select "#posts"

    delete project_following_path(project)
    assert_redirected_to project_path(project)
    get project_path(project)
    assert_response :success
    assert_select "#posts", count: 0
    assert_select "button", text: "Join project"
    post project_following_path(project)
    assert_redirected_to project_path(project)

    patch project_path(project), params: { project: { name: "Hijacked" } }
    assert_response :forbidden
    assert_equal "Workspace", project.reload.name

    sign_in_as(owner)
    patch project_path(project), params: { project: { visibility: "private" } }
    assert_redirected_to project_path(project)

    sign_in_as(follower)
    assert_includes Project.joined_by(follower), project
    get project_path(project)
    assert_response :success
    assert_select "h1", text: "Workspace"
    assert_select "#posts"
    assert_select "img[src=?]", project_avatar_path(project)

    delete project_following_path(project)
    assert_redirected_to projects_path
    assert_not_includes Project.joined_by(follower), project
    get projects_path
    assert_response :success
    assert_select "a[href=?]", project_path(project), count: 0
    assert_not_includes response.body, "Workspace"
    assert_not_includes response.body, "avatar.png"
    get project_path(project)
    assert_response :not_found
    get project_avatar_path(project)
    assert_response :not_found

    post project_following_path(project)
    assert_response :not_found
  end

  test "a creator grants and changes membership roles without creating duplicate memberships" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Private workspace")

    sign_in_as(member)
    get project_path(project)
    assert_response :not_found

    sign_in_as(owner)
    membership = project.project_memberships.create!(user: member, role: :viewer)
    assert membership.viewer?
    assert_includes Project.joined_by(member), project

    sign_in_as(member)
    get project_path(project)
    assert_response :success
    get project_people_path(project)
    assert_response :success
    assert_select "header.page-header h1", text: "People"
    assert_select "[data-tabs]", count: 0
    assert_select ".person-info small", text: "Creator"
    assert_select ".person-info small", text: "Viewer"
    assert_select "a[href=?]", new_project_invitation_path(project), count: 0
    assert_select "button", text: "Remove", count: 0
    assert_not_includes response.body, owner.email_address
    get project_invitations_path(project)
    assert_response :forbidden
    post project_following_path(project)
    assert_redirected_to project_path(project)
    assert membership.reload.viewer?

    sign_in_as(owner)
    get project_people_path(project)
    assert_response :success
    assert_select "a[href=?]", new_project_invitation_path(project), text: "Invite"
    assert_select "[data-tabs] a[aria-current='page']", text: "Members"
    assert_select "details[data-list-item] button", text: "Make contributor"
    assert_select "details[data-list-item] button", text: "Remove"
    assert_includes response.body, member.email_address
    patch project_membership_path(project, membership), params: { role: "contributor" }
    assert_redirected_to project_people_path(project)
    assert membership.reload.contributor?
    assert_includes Project.contributed_by(member), project
    assert_not_includes Project.followed_by(member), project
    assert_equal 1, project.project_memberships.where(user: member).count

    sign_in_as(member)
    get edit_project_path(project)
    assert_response :forbidden
    patch project_path(project), params: { project: { visibility: "public" } }
    assert_response :forbidden
    patch project_membership_path(project, membership), params: { role: "creator" }
    assert_response :forbidden
    delete project_path(project)
    assert_response :forbidden
    assert project.reload.visibility_private?

    sign_in_as(owner)
    patch project_membership_path(project, membership), params: { role: "follower" }
    assert_redirected_to project_people_path(project)
    assert membership.reload.follower?
    assert_includes Project.joined_by(member), project
    assert_not_includes Project.contributed_by(member), project

    delete project_membership_path(project, membership)
    assert_redirected_to project_people_path(project)
    assert_not_includes Project.joined_by(member), project
    sign_in_as(member)
    get project_path(project)
    assert_response :not_found
  end

  test "creator membership is protected and deleting a project only removes its own memberships" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Collaboration")
    creator = project.project_memberships.find_by!(user: owner)
    membership = project.project_memberships.create!(user: member, role: :contributor)
    other_project = owner.projects.create!(name: "Another workspace")
    other_membership = other_project.project_memberships.create!(user: member)

    sign_in_as(owner)
    patch project_membership_path(project, membership), params: { role: "creator" }
    assert_response :bad_request
    assert membership.reload.contributor?
    patch project_membership_path(project, creator), params: { role: "viewer" }
    assert_response :not_found
    delete project_membership_path(project, creator)
    assert_response :not_found
    delete project_following_path(project)
    assert_response :not_found
    delete project_membership_path(project, other_membership)
    assert_response :not_found
    assert creator.reload.creator?
    assert_not creator.destroy

    delete project_path(project)
    assert_redirected_to projects_path
    assert_not Project.exists?(project.id)
    assert_not ProjectMembership.exists?(creator.id)
    assert_not ProjectMembership.exists?(membership.id)
    assert ProjectMembership.exists?(other_membership.id)

    sign_in_as(member)
    get projects_path
    assert_select "nav[aria-label='Your projects'] a[href=?][aria-label=?]", project_path(other_project), other_project.name
    assert_select "nav[aria-label='Your projects'] a[href=?]", project_path(project), count: 0
  end

  test "the root path shows visible projects in the sidebar without a separate index page" do
    owner = users(:one)
    other = users(:two)
    mine = owner.projects.create!(name: "Mine")
    public_project = other.projects.create!(name: "Open workspace", visibility: :public)
    private_project = other.projects.create!(name: "Secret workspace")

    sign_in_as(owner)
    get root_path
    assert_response :success
    assert_select "h1", count: 0
    assert_select "nav[aria-label='Your projects'] a[href=?] .project-sidebar-initials", project_path(mine), text: "MI"
    assert_select "nav[aria-label='Your projects'] a[href=?][aria-label=?]", project_path(public_project), public_project.name
    assert_select "nav[aria-label='Your projects'] a[href=?]", new_project_path
    assert_select "nav[aria-label='Your projects'] a[href=?]", project_path(private_project), count: 0
    assert_not_includes response.body, "Secret workspace"

    get projects_path
    assert_response :success
    assert_select "h1", count: 0
    assert_select "nav[aria-label='Your projects'] a[href=?][aria-label=?]", project_path(mine), mine.name
    assert_select "nav[aria-label='Your projects'] a[href=?]", project_path(private_project), count: 0
  end
end
