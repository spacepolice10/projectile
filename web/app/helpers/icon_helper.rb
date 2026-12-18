module IconHelper
  def icon(name, **options)
    icon_name = name.to_s
    raise ArgumentError, "invalid icon name" unless icon_name.match?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/)

    tag.span(
      tag.i(class: "icon", style: "--icon-mask: var(--icon-#{icon_name});", aria: { hidden: true }),
      **options,
      data: (options[:data] || {}).merge(icon: icon_name),
      class: class_names("icon-wrap", options[:class])
    )
  end
end
