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
    assert_select "link[rel=preload][href*='green-blur']", count: 0

    get edit_profile_path
    assert_response :success
    assert_select "form[action=?]", profile_wallpaper_path do
      assert_select "input[name=wallpaper][value=cutting-mat][checked]"
      assert_select "input[name=wallpaper][value=spalted-wood]:not([checked])"
      assert_select "input[name=wallpaper][value=green-blur]:not([checked])"
      assert_select "img[src*='cutting-mat-thumb']"
      assert_select "img[src*='spalted-wood-thumb']"
      assert_select "img[src*='green-blur-thumb']"
      assert_select "a[href=?]", "https://unsplash.com/@claudioguglieri"
      assert_select "a[href=?]", "https://unsplash.com/@marinareich"
      assert_select "a[href=?]", "https://unsplash.com/@kunalptll"
    end

    patch profile_wallpaper_path, params: { wallpaper: "green-blur" }
    assert_redirected_to edit_profile_path
    assert_equal "green-blur", @user.reload.wallpaper

    get root_path
    assert_select "body[data-wallpaper=?]", "green-blur"
    assert_select "link[rel=preload][as=image][href*='green-blur']"
    assert_select "link[rel=preload][href*='cutting-mat']", count: 0
    assert_select "link[rel=preload][href*='spalted-wood']", count: 0

    get new_authentication_path
    assert_response :success
    assert_select "body[data-wallpaper=?]", "green-blur"
    assert_select "link[rel=preload][as=image][href*='green-blur']"

    patch profile_wallpaper_path, params: { wallpaper: "not-a-wallpaper" }
    assert_response :unprocessable_entity
    assert_equal "green-blur", @user.reload.wallpaper
    assert_select "body[data-wallpaper=?]", "green-blur"

    sign_in_as @other
    get root_path
    assert_select "body[data-wallpaper=?]", "cutting-mat"
    patch profile_wallpaper_path, params: { wallpaper: "spalted-wood" }
    assert_equal "green-blur", @user.reload.wallpaper
    assert_equal "spalted-wood", @other.reload.wallpaper
  end

  test "wallpaper picking requires authentication" do
    patch profile_wallpaper_path, params: { wallpaper: "spalted-wood" }
    assert_redirected_to new_authentication_path
    assert_nil @user.reload.wallpaper
  end
end
