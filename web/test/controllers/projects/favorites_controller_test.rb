require "test_helper"

class Projects::FavoritesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @member = users(:two)
    @project = Project.create!(name: "Projectile", user: @owner, visibility: :public)
    @record = @project.records.create!(user: @owner, recordable: Task.new(body: "Ship favorites"))
    sign_in_as @owner
  end

  test "favorites and unfavorites a record via turbo stream updating only the favorite frame" do
    assert_difference "Favorite.count", 1 do
      post project_record_favorite_path(@project, @record), as: :turbo_stream
    end

    assert_response :success
    assert_equal Mime[:turbo_stream].to_s, response.media_type
    assert @record.favorited_by?(@owner)
    assert_select "turbo-stream[action='replace'][targets=?]", "##{dom_id(@record, :favorite)}" do
      assert_select "turbo-frame##{dom_id(@record, :favorite)} button.task-favorite--active[aria-pressed='true']"
    end
    assert_select "turbo-stream[targets=?]", "##{dom_id(@record, :rail)}", count: 0

    assert_no_difference "Favorite.count" do
      post project_record_favorite_path(@project, @record), as: :turbo_stream
      assert_response :success
    end

    assert_difference "Favorite.count", -1 do
      delete project_record_favorite_path(@project, @record), as: :turbo_stream
    end

    assert_response :success
    assert_not @record.favorited_by?(@owner)
    assert_select "turbo-stream[action='replace'][targets=?]", "##{dom_id(@record, :favorite)}" do
      assert_select "turbo-frame##{dom_id(@record, :favorite)} button.task-favorite[aria-pressed='false']"
    end

    assert_no_difference "Favorite.count" do
      delete project_record_favorite_path(@project, @record), as: :turbo_stream
      assert_response :success
    end
  end

  test "favorites are per user and available to followers while blocked for nonmembers and other projects" do
    @project.project_memberships.create!(user: @member, role: :follower)
    post project_record_favorite_path(@project, @record), as: :turbo_stream
    assert @record.favorited_by?(@owner)
    assert_not @record.favorited_by?(@member)

    sign_in_as @member
    post project_record_favorite_path(@project, @record), as: :turbo_stream
    assert_response :success
    assert @record.favorited_by?(@member)
    assert @record.favorited_by?(@owner)

    delete project_record_favorite_path(@project, @record), as: :json
    assert_response :no_content
    assert_not @record.favorited_by?(@member)
    assert @record.favorited_by?(@owner)

    other_project = Project.create!(name: "Other", user: @owner)
    sign_in_as @owner
    post project_record_favorite_path(other_project, @record), as: :turbo_stream
    assert_response :not_found

    @project.project_memberships.find_by!(user: @member).destroy!
    sign_in_as @member
    post project_record_favorite_path(@project, @record), as: :turbo_stream
    assert_response :forbidden
  end
end
