require "test_helper"
require "base64"

class AvatarDeliveryTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @other = users(:two)
    @project = @owner.projects.create!(name: "Hidden project")
  end

  test "private project avatar is visible without membership and caches independently" do
    sign_in_as @other

    get project_path(@project)
    assert_response :success
    assert_select "h1", "Private project"
    assert_select "img[src=?]", project_avatar_path(@project)

    get project_avatar_path(@project)
    assert_response :success
    assert_equal "image/svg+xml", response.media_type
    assert_includes response.headers["Cache-Control"], "max-age=1800"
    assert_includes response.headers["Cache-Control"], "private"
    assert_includes response.headers["Vary"], "Cookie"
    etag = response.headers.fetch("ETag")

    get project_avatar_path(@project), headers: { "If-None-Match" => etag }
    assert_response :not_modified
  end

  test "own avatar must revalidate and upload and removal change the etag" do
    sign_in_as @owner
    get user_avatar_path(@owner)
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-cache"
    etag = response.headers.fetch("ETag")

    with_png do |upload|
      patch user_avatar_path(@owner), params: { avatar: upload }
      assert_redirected_to profile_path
    end

    get user_avatar_path(@owner), headers: { "If-None-Match" => etag }
    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_not_equal etag, response.headers["ETag"]
    uploaded_etag = response.headers.fetch("ETag")

    delete user_avatar_path(@owner)
    assert_redirected_to profile_path
    get user_avatar_path(@owner), headers: { "If-None-Match" => uploaded_etag }
    assert_response :success
    assert_equal "image/svg+xml", response.media_type
  end

  test "other users cannot modify avatars" do
    sign_in_as @other
    delete user_avatar_path(@owner)
    assert_response :not_found
    delete project_avatar_path(@project)
    assert_response :not_found
  end

  test "project creator can upload and remove an avatar" do
    sign_in_as @owner
    with_png do |upload|
      patch project_avatar_path(@project), params: { avatar: upload }
      assert_redirected_to project_path(@project)
    end
    get project_avatar_path(@project)
    assert_response :success
    assert_equal "image/webp", response.media_type
    delete project_avatar_path(@project)
    assert_redirected_to project_path(@project)
    assert_not @project.reload.avatar.attached?
  end

  test "invalid replacement preserves previous avatar" do
    sign_in_as @owner
    with_png do |upload|
      patch user_avatar_path(@owner), params: { avatar: upload }
      assert_redirected_to profile_path
    end
    previous = @owner.reload.avatar.blob.id

    Tempfile.create([ "invalid", ".png" ]) do |file|
      file.write("not an image")
      file.flush
      patch user_avatar_path(@owner), params: { avatar: Rack::Test::UploadedFile.new(file.path, "image/png") }
      assert_response :unprocessable_entity
    end
    assert_equal previous, @owner.reload.avatar.blob.id
  end

  test "avatar requests require authentication" do
    get user_avatar_path(@owner)
    assert_redirected_to new_authentication_path
    get project_avatar_path(@project)
    assert_redirected_to new_authentication_path
  end

  private
    def with_png
      require "vips"
      Tempfile.create([ "avatar", ".png" ]) do |file|
        Vips::Image.black(32, 32).pngsave(file.path)
        yield Rack::Test::UploadedFile.new(file.path, "image/png")
      end
    end
end
