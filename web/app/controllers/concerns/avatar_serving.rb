module AvatarServing
  extend ActiveSupport::Concern

  private
    def serve_avatar(record, own:)
      response.headers["Vary"] = [ response.headers["Vary"], "Cookie" ].compact.join(", ")
      cache_control = own ? { max_age: 0, no_cache: true } : { max_age: 30.minutes, stale_while_revalidate: 1.week }

      if stale?(etag: [ record.class.name, record.avatar_version, Avatarable::VARIANT_VERSION ], cache_control: cache_control)
        if record.avatar.attached?
          send_data record.avatar.variant(:thumbnail).processed.download, type: "image/webp", disposition: "inline"
        else
          render :show, formats: :svg
        end
      end
    end
end
