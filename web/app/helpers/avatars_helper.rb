module AvatarsHelper
  def avatar(record, size: 48, fresh: false)
    options = fresh ? { v: record.avatar_version } : {}
    image_tag polymorphic_path([ record, :avatar ], **options), alt: "", width: size, height: size, class: "avatar"
  end
end
