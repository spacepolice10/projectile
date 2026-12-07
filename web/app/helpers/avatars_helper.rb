module AvatarsHelper
  def avatar(record, size: 48, fresh: false)
    options = fresh ? { v: record.avatar_version } : {}
    image_tag polymorphic_path([ record, :avatar ], **options), alt: "", width: size, height: size, class: "avatar"
  end

  def project_sidebar_avatar(project, fresh: false)
    if project.avatar.attached?
      avatar project, fresh: fresh
    else
      initials = project.name.strip.each_grapheme_cluster.first(2).join.upcase
      tag.span initials, class: "project-sidebar-initials", aria: { hidden: true }
    end
  end
end
