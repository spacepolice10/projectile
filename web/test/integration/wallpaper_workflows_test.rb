require "test_helper"

class WallpaperWorkflowsTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @other = users(:two)
  end

  test "a signed-in user picks a served wallpaper that stays on later visits" do
    sign_in_as @user

    get root_path
    assert_response :success
    assert_select "body[data-wallpaper=?]", "cutting-mat"
    assert_select "link[rel=preload][as=image][href*='cutting-mat']"
    assert_select "link[rel=preload][href*='spalted-wood']", count: 0

    get edit_profile_path
    assert_response :success
    assert_select "form[action=?]", profile_wallpaper_path do
      assert_select "input[name=wallpaper][value=cutting-mat][checked]"
      assert_select "input[name=wallpaper][value=spalted-wood]:not([checked])"
      assert_select "img[src*='cutting-mat-thumb']"
      assert_select "img[src*='spalted-wood-thumb']"
      assert_select "a[href=?]", "https://unsplash.com/@claudioguglieri"
      assert_select "a[href=?]", "https://unsplash.com/@marinareich"
    end

    patch profile_wallpaper_path, params: { wallpaper: "spalted-wood" }
    assert_redirected_to edit_profile_path
    assert_equal "spalted-wood", @user.reload.wallpaper

    get root_path
    assert_select "body[data-wallpaper=?]", "spalted-wood"
    assert_select "link[rel=preload][as=image][href*='spalted-wood']"
    assert_select "link[rel=preload][href*='cutting-mat']", count: 0

    patch profile_wallpaper_path, params: { wallpaper: "not-a-wallpaper" }
    assert_response :unprocessable_entity
    assert_equal "spalted-wood", @user.reload.wallpaper
    assert_select "body[data-wallpaper=?]", "spalted-wood"

    get wallpapers_path
    assert_response :success
    assert_select "input[name=wallpaper][value=spalted-wood][checked]"

    get wallpapers_path(format: :json)
    assert_response :success
    catalog = response.parsed_body
    assert_equal %w[ cutting-mat spalted-wood ], catalog.map { |item| item["id"] }
    catalog.each do |item|
      assert_match %r{/assets/wallpapers/#{item["id"]}}, item["url"]
      assert_match %r{/assets/wallpapers/#{item["id"]}-thumb}, item["thumbnail_url"]
      assert_no_match %r{images\.unsplash\.com}, item["url"]
      assert_no_match %r{images\.unsplash\.com}, item["thumbnail_url"]
    end
    wood = catalog.find { |item| item["id"] == "spalted-wood" }
    assert_equal "Marina Reich", wood["photographer"]
    assert_equal "https://unsplash.com/@marinareich", wood["photographer_url"]

    get profile_path(format: :json)
    assert_response :success
    assert_equal "spalted-wood", response.parsed_body["wallpaper"]
    assert_match %r{/assets/wallpapers/spalted-wood}, response.parsed_body["wallpaper_url"]

    patch profile_path, params: { user: { wallpaper: "cutting-mat" } }, as: :json
    assert_response :success
    assert_equal "cutting-mat", response.parsed_body["wallpaper"]
    assert_equal "cutting-mat", @user.reload.wallpaper

    sign_in_as @other
    get root_path
    assert_select "body[data-wallpaper=?]", "cutting-mat"
    patch profile_wallpaper_path, params: { wallpaper: "spalted-wood" }
    assert_equal "cutting-mat", @user.reload.wallpaper
    assert_equal "spalted-wood", @other.reload.wallpaper
  end

  test "wallpaper picking requires authentication" do
    get wallpapers_path
    assert_redirected_to new_authentication_path
    patch profile_wallpaper_path, params: { wallpaper: "spalted-wood" }
    assert_redirected_to new_authentication_path
    assert_nil @user.reload.wallpaper
  end
end
