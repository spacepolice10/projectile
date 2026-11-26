module AvatarsHelper
  def avatar(record, size: 48, fresh: false)
    options = fresh ? { v: record.avatar_version } : {}
    path = record.is_a?(Project) ? project_avatar_path(record, **options) : user_avatar_path(record, **options)

    image_tag path, alt: "", width: size, height: size
  end
end
