module AvatarServing
  extend ActiveSupport::Concern

  private
    def serve_avatar(record, own:)
      response.headers["Vary"] = [ response.headers["Vary"], "Cookie" ].compact.join(", ")
      if own
        expires_in 0.seconds, public: false
        response.cache_control[:no_cache] = true
      else
        expires_in 30.minutes, public: false, stale_while_revalidate: 1.week
      end

      response.etag = [ record.class.name, record.avatar_version, Avatarable::VARIANT_VERSION ]
      return head :not_modified if request.fresh?(response)

      if record.avatar.attached?
        send_data record.avatar.variant(:thumbnail).processed.download, type: "image/webp", disposition: "inline"
      else
        render "avatars/placeholder", formats: [ :svg ], content_type: "image/svg+xml", locals: { project: record.is_a?(Project) }
      end
    end
end
