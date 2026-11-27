require "test_helper"
require "base64"

class ProjectWorkflowsTest < ActionDispatch::IntegrationTest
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
    assert_includes response.body, "Project description"
    assert_select "p", text: /Members:/, count: 0

    2.times { post project_following_path(project), params: { role: "creator" } }
    membership = project.project_memberships.find_by!(user: follower)
    assert membership.follower?
    assert_equal 1, project.project_memberships.where(user: follower).count
    assert_includes Project.followed_by(follower), project
    assert_includes follower.joined_projects, project
    get project_path(project)
    assert_response :success
    assert_includes response.body, "Project description"
    assert_select "button", text: "Join project", count: 0
    assert_select "p", text: /Members:/

    delete project_following_path(project)
    assert_redirected_to project_path(project)
    get project_path(project)
    assert_response :success
    assert_includes response.body, "Project description"
    assert_select "p", text: /Members:/, count: 0
    assert_select "button", text: "Join project"
    post project_following_path(project)
    assert_redirected_to project_path(project)

    patch project_path(project), params: { project: { name: "Hijacked" } }
    assert_response :not_found
    assert_equal "Workspace", project.reload.name

    sign_in_as(owner)
    patch project_path(project), params: { project: { visibility: "private" } }
    assert_redirected_to project_path(project)

    sign_in_as(follower)
    assert_includes Project.joined_by(follower), project
    get project_path(project)
    assert_response :success
    assert_includes response.body, "Project description"
    assert_select "img[src=?]", project_avatar_path(project)

    delete project_following_path(project)
    assert_redirected_to project_path(project)
    assert_not_includes Project.joined_by(follower), project
    get projects_path
    assert_response :success
    assert_select "a[href=?]", project_path(project), text: "Private project"
    assert_not_includes response.body, "Workspace"
    assert_not_includes response.body, "avatar.png"
    get project_path(project)
    assert_response :success
    assert_select "h1", text: "Private project"
    assert_not_includes response.body, "Workspace"
    assert_not_includes response.body, "Project description"
    assert_not_includes response.body, "avatar.png"
    assert_select "button", text: "Join project", count: 0
    assert_select "img[src=?]", project_avatar_path(project)
    get project_avatar_path(project)
    assert_response :success
    assert_equal "image/webp", response.media_type

    post project_following_path(project)
    assert_response :not_found
  end

  test "a creator grants and changes membership roles without creating duplicate memberships" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Private workspace")

    sign_in_as(member)
    get project_path(project)
    assert_response :success
    assert_select "h1", text: "Private project"
    assert_not_includes response.body, "Private workspace"

    sign_in_as(owner)
    post project_memberships_path(project), params: { email_address: member.email_address, role: "viewer" }
    membership = project.project_memberships.find_by!(user: member)
    assert membership.viewer?
    assert_includes Project.joined_by(member), project

    sign_in_as(member)
    get project_path(project)
    assert_response :success
    post project_following_path(project)
    assert_redirected_to project_path(project)
    assert membership.reload.viewer?

    sign_in_as(owner)
    patch project_membership_path(project, membership), params: { role: "contributor" }
    assert_redirected_to project_path(project)
    assert membership.reload.contributor?
    assert_includes Project.contributed_by(member), project
    assert_not_includes Project.followed_by(member), project
    assert_equal 1, project.project_memberships.where(user: member).count

    sign_in_as(member)
    get edit_project_path(project)
    assert_response :not_found
    patch project_path(project), params: { project: { visibility: "public" } }
    assert_response :not_found
    patch project_membership_path(project, membership), params: { role: "creator" }
    assert_response :not_found
    delete project_path(project)
    assert_response :not_found
    assert project.reload.visibility_private?

    sign_in_as(owner)
    patch project_membership_path(project, membership), params: { role: "follower" }
    assert_redirected_to project_path(project)
    assert membership.reload.follower?
    assert_includes Project.joined_by(member), project
    assert_not_includes Project.contributed_by(member), project

    delete project_membership_path(project, membership)
    assert_redirected_to project_path(project)
    assert_not_includes Project.joined_by(member), project
    sign_in_as(member)
    get project_path(project)
    assert_response :success
    assert_select "h1", text: "Private project"
    assert_not_includes response.body, "Private workspace"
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
    assert_select "a", text: other_project.name
    assert_select "a", text: project.name, count: 0
  end
end
