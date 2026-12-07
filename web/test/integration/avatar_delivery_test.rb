require "test_helper"

class AvatarDeliveryTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @other = users(:two)
    @project = @owner.projects.create!(name: "Hidden project")
  end

  test "a project creator can update and remove an avatar that is cached for other viewers" do
    sign_in_as @owner
    patch project_path(@project), params: { project: { avatar: png_upload, visibility: "public" } }
    assert_redirected_to project_path(@project)

    sign_in_as @other

    get project_path(@project)
    assert_response :success
    assert_select "h1", "Hidden project"
    assert_select ".project-sidebar img[src=?]", project_avatar_path(@project), count: 2

    get project_avatar_path(@project)
    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_includes response.headers["Cache-Control"], "max-age=1800"
    assert_includes response.headers["Cache-Control"], "private"
    assert_includes response.headers["Vary"], "Cookie"
    etag = response.headers.fetch("ETag")

    get project_avatar_path(@project), headers: { "If-None-Match" => etag }
    assert_response :not_modified

    sign_in_as @owner
    delete project_avatar_path(@project)
    assert_redirected_to project_path(@project)

    sign_in_as @other
    get project_path(@project)
    assert_select ".project-sidebar .project-sidebar-initials", text: "HI", count: 2
    assert_select ".project-sidebar img[src=?]", project_avatar_path(@project), count: 0

    get project_avatar_path(@project), headers: { "If-None-Match" => etag }
    assert_response :success
    assert_equal "image/svg+xml", response.media_type
  end

  test "own avatar must revalidate and upload and removal change the etag" do
    sign_in_as @owner
    get user_avatar_path(@owner)
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-cache"
    etag = response.headers.fetch("ETag")

    image = Vips::Image.black(32, 32).copy
    image.set_type(Vips::BLOB_TYPE, "xmp-data", "<test>Sample author metadata</test>")
    upload = Rack::Test::UploadedFile.new(StringIO.new(image.jpegsave_buffer), "image/jpeg", original_filename: "avatar.jpg")
    patch profile_path, params: { user: { avatar: upload } }
    assert_redirected_to edit_profile_path

    get user_avatar_path(@owner), headers: { "If-None-Match" => etag }
    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_not_equal etag, response.headers["ETag"]
    uploaded_etag = response.headers.fetch("ETag")
    thumbnail = Vips::Image.new_from_buffer(response.body, "")
    assert_equal [ 256, 256 ], [ thumbnail.width, thumbnail.height ]
    assert_not_includes thumbnail.get_fields, "xmp-data"

    delete user_avatar_path(@owner)
    assert_redirected_to edit_profile_path
    get user_avatar_path(@owner), headers: { "If-None-Match" => uploaded_etag }
    assert_response :success
    assert_equal "image/svg+xml", response.media_type
  end

  test "private project avatars are hidden from nonmembers" do
    sign_in_as @other
    get project_avatar_path(@project)
    assert_response :not_found
  end

  test "other users cannot modify avatars" do
    sign_in_as @other
    delete user_avatar_path(@owner)
    assert_response :not_found
    delete project_avatar_path(@project)
    assert_response :not_found
    patch project_path(@project), params: { project: { avatar: png_upload } }
    assert_response :not_found
    assert_not @project.reload.avatar.attached?
  end

  test "invalid replacement preserves previous avatar" do
    sign_in_as @owner
    patch profile_path, params: { user: { avatar: png_upload } }
    assert_redirected_to edit_profile_path
    previous = @owner.reload.avatar.blob.id

    disguised_upload = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "image/png", original_filename: "invalid.png")
    patch profile_path, params: { user: { avatar: disguised_upload } }
    assert_response :unprocessable_entity
    assert_equal previous, @owner.reload.avatar.blob.id

    patch profile_path, params: { user: { avatar: png_upload(width: 5001, height: 5000) } }
    assert_response :unprocessable_entity
    assert_select "li", text: "Avatar must have no more than 25 megapixels"
    assert_equal previous, @owner.reload.avatar.blob.id
  end

  test "avatar requests require authentication" do
    get user_avatar_path(@owner)
    assert_redirected_to new_authentication_path
    get project_avatar_path(@project)
    assert_redirected_to new_authentication_path
  end

  private
    def png_upload(width: 32, height: 32)
      image = Vips::Image.black(width, height).pngsave_buffer
      Rack::Test::UploadedFile.new(StringIO.new(image), "image/png", original_filename: "avatar.png")
    end
end
